//! AVIF, HEIC, JPEG XL, PSD, JPEG 2000 y SVG mediante FFmpeg dentro de
//! bubblewrap, como las miniaturas: sin red, sin la carpeta personal y con el
//! archivo ya abierto como entrada estándar. La salida es un PAM RGBA sin
//! comprimir. Para SVG se montan solo las fuentes, en lectura.

use std::fs::File;
use std::io::{BufRead, BufReader, Read, Seek, SeekFrom};
use std::os::unix::process::{CommandExt, ExitStatusExt};
use std::process::{Command, Stdio};
use std::sync::mpsc;
use std::time::Duration;

use crate::decode::{Failure, MAX_PIXELS, MAX_SIDE};
use crate::pixels::Pixels;

const SANDBOX: &str = "/usr/bin/bwrap";
const FFMPEG: &str = "/usr/bin/ffmpeg";
const DEADLINE: Duration = Duration::from_secs(20);

fn executable(path: &str) -> bool {
    let c = std::ffi::CString::new(path).unwrap();
    // SAFETY: ruta terminada en NUL.
    unsafe { libc::access(c.as_ptr(), libc::X_OK) == 0 }
}

pub fn decode(file: File, demuxer: &'static str) -> Result<Pixels, Failure> {
    if demuxer != "svg_pipe" {
        return run(file, demuxer, &[]);
    }
    // Un SVG se dibuja a 2048 px de ancho para verse nítido a pantalla
    // completa. Si es tan alto que así pasaría del lado máximo, a 2048 de alto.
    let retry = file.try_clone().map_err(|_| Failure::Reader)?;
    match run(file, demuxer, &["-width", "2048", "-keep_ar", "1"]) {
        Err(Failure::Corrupt | Failure::TooManyPixels) => {
            (&retry).seek(SeekFrom::Start(0)).map_err(|_| Failure::Corrupt)?;
            run(retry, demuxer, &["-height", "2048", "-keep_ar", "1"])
        }
        other => other,
    }
}

fn run(file: File, demuxer: &'static str, input: &[&str]) -> Result<Pixels, Failure> {
    if !executable(SANDBOX) || !executable(FFMPEG) {
        return Err(Failure::Reader);
    }
    let mut command = Command::new(SANDBOX);
    command
        .args(["--unshare-all", "--die-with-parent", "--new-session"])
        .args(["--ro-bind", FFMPEG, "/helper", "--ro-bind", "/usr/lib", "/usr/lib"])
        .args(["--symlink", "usr/lib", "/lib", "--symlink", "usr/lib", "/lib64"])
        .args(["--ro-bind-try", "/etc/ld.so.cache", "/etc/ld.so.cache", "--dev", "/dev", "--chdir", "/"]);
    let svg = demuxer == "svg_pipe";
    if svg {
        for dir in ["/etc/fonts", "/usr/share/fonts", "/usr/share/fontconfig", "/var/cache/fontconfig"] {
            command.args(["--ro-bind-try", dir, dir]);
        }
    }
    command
        .args(["--", "/helper", "-nostdin", "-hide_banner", "-loglevel", "error"])
        .args(["-threads", "2", "-max_alloc", "1073741824", "-max_pixels", "100000000"])
        .args(["-protocol_whitelist", "fd"])
        .args(input)
        .args(["-f", demuxer, "-i", "fd:"])
        .args(["-frames:v", "1", "-an", "-sn", "-dn", "-c:v", "pam", "-pix_fmt", "rgba", "-f", "image2pipe", "pipe:1"])
        .env_clear()
        .env("LANG", "C")
        .env("HOME", "/nonexistent")
        .current_dir("/")
        .stdin(Stdio::from(file))
        .stdout(Stdio::piped())
        .stderr(Stdio::null());
    // SAFETY: después de fork solo se usan llamadas al núcleo.
    unsafe {
        command.pre_exec(|| {
            let limit = |resource, value: u64| {
                let rl = libc::rlimit { rlim_cur: value, rlim_max: value };
                libc::setrlimit(resource, &rl)
            };
            if libc::prctl(libc::PR_SET_PDEATHSIG, libc::SIGKILL) != 0
                || limit(libc::RLIMIT_CPU, 30) != 0
                || limit(libc::RLIMIT_CORE, 0) != 0
                || limit(libc::RLIMIT_AS, 3 << 30) != 0
            {
                return Err(std::io::Error::last_os_error());
            }
            Ok(())
        });
    }
    let mut child = command.spawn().map_err(|_| Failure::Reader)?;
    let pid = child.id() as i32;
    let (finished, watch) = mpsc::channel::<()>();
    let watchdog = std::thread::spawn(move || {
        if let Err(mpsc::RecvTimeoutError::Timeout) = watch.recv_timeout(DEADLINE) {
            // SAFETY: el proceso todavía no se ha recogido; el pid sigue reservado.
            unsafe { libc::kill(pid, libc::SIGKILL) };
            return true;
        }
        false
    });
    let output = child.stdout.take().map(read_pam);
    let _ = finished.send(());
    let timed_out = watchdog.join().unwrap_or(false);
    let status = child.wait();
    // Matado por el plazo o por sus límites de CPU o memoria: no se reintenta.
    if timed_out || status.as_ref().is_ok_and(|s| s.signal().is_some()) {
        return Err(Failure::Timeout);
    }
    let pixels = output.ok_or(Failure::Reader)??;
    match status {
        Ok(s) if s.success() => Ok(pixels),
        _ => Err(Failure::Corrupt),
    }
}

fn read_pam(stdout: impl Read) -> Result<Pixels, Failure> {
    let mut reader = BufReader::new(stdout);
    let (mut width, mut height, mut depth, mut maxval) = (0u32, 0u32, 0u32, 0u32);
    let mut line = String::new();
    let mut first = true;
    for _ in 0..16 {
        line.clear();
        // Una línea sin fin de un lector comprometido no puede crecer sin tope.
        if (&mut reader).take(81).read_line(&mut line).map_err(|_| Failure::Corrupt)? == 0 || line.len() > 80 {
            return Err(Failure::Corrupt);
        }
        let text = line.trim_end();
        if first {
            if text != "P7" {
                return Err(Failure::Corrupt);
            }
            first = false;
            continue;
        }
        if text == "ENDHDR" {
            if depth != 4 || maxval != 255 {
                return Err(Failure::Unsupported);
            }
            if width == 0 || height == 0 || width > MAX_SIDE || height > MAX_SIDE || width as u64 * height as u64 > MAX_PIXELS {
                return Err(Failure::TooManyPixels);
            }
            let count = width as usize * height as usize * 4;
            let _grant = crate::decode::admit(count as u64 * 2);
            let mut rgba = Vec::new();
            rgba.try_reserve_exact(count).map_err(|_| Failure::Memory)?;
            reader.take(count as u64).read_to_end(&mut rgba).map_err(|_| Failure::Corrupt)?;
            if rgba.len() != count {
                return Err(Failure::Corrupt);
            }
            return Pixels::from_rgba(width, height, &rgba).ok_or(Failure::Memory);
        }
        let mut parts = text.split_ascii_whitespace();
        let (Some(key), Some(value)) = (parts.next(), parts.next()) else { continue };
        let number = || value.parse::<u32>().map_err(|_| Failure::Corrupt);
        match key {
            "WIDTH" => width = number()?,
            "HEIGHT" => height = number()?,
            "DEPTH" => depth = number()?,
            "MAXVAL" => maxval = number()?,
            _ => {}
        }
    }
    Err(Failure::Corrupt)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pam_header() {
        let mut data = b"P7\nWIDTH 2\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n".to_vec();
        data.extend_from_slice(&[255, 0, 0, 255, 0, 0, 255, 128]);
        let p = read_pam(&data[..]).unwrap();
        assert_eq!((p.width, p.height), (2, 1));
        assert_eq!(p.data[0], 0xffff0000);
        assert!(!p.opaque);
        assert!(read_pam(&b"P7\nWIDTH 2\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nENDHDR\n\x01"[..]).is_err());
    }
}
