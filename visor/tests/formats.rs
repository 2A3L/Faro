//! Cada formato nuevo se abre por la misma vía que usa el visor, con
//! archivos generados aquí: un rectángulo de color conocido.

use std::io::Cursor;
use std::path::{Path, PathBuf};
use std::process::Command;

use faro_visor::{decode_path, Decoded};
use image::{ImageFormat, Rgb, RgbImage};

const W: u32 = 40;
const H: u32 = 24;
const RED: [u8; 3] = [220, 30, 30];

struct Dir(PathBuf);
impl Drop for Dir {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn dir() -> Dir {
    let path = std::env::temp_dir().join(format!("faro-formatos-{}-{:?}", std::process::id(), std::thread::current().id()));
    std::fs::create_dir_all(&path).unwrap();
    Dir(path)
}

fn red() -> RgbImage {
    RgbImage::from_pixel(W, H, Rgb(RED))
}

fn encoded(format: ImageFormat) -> Vec<u8> {
    let mut out = Vec::new();
    let image = image::DynamicImage::ImageRgb8(red());
    let image = if format == ImageFormat::OpenExr || format == ImageFormat::Hdr {
        // Luz lineal equivalente al rojo sRGB.
        let mut linear = image.to_rgb32f();
        for c in linear.iter_mut() {
            *c = if *c <= 0.04045 { *c / 12.92 } else { ((*c + 0.055) / 1.055).powf(2.4) };
        }
        image::DynamicImage::ImageRgb32F(linear)
    } else {
        image
    };
    image.write_to(&mut Cursor::new(&mut out), format).unwrap();
    out
}

/// Devuelve (ancho, alto, píxel central ARGB).
fn open(path: &Path) -> (u32, u32, u32) {
    match decode_path(path) {
        Ok(Decoded::Still(p)) => (p.width, p.height, p.data[(p.height / 2 * p.width + p.width / 2) as usize]),
        Ok(Decoded::Animation(f)) => (f[0].pixels.width, f[0].pixels.height, f[0].pixels.data[0]),
        Err(e) => panic!("{}: {}", path.display(), e.message()),
    }
}

fn close_to(argb: u32, rgb: [u8; 3], tolerance: i32) -> bool {
    let c = [(argb >> 16) as u8, (argb >> 8) as u8, argb as u8];
    argb >> 24 == 0xff && c.iter().zip(rgb).all(|(&a, b)| (a as i32 - b as i32).abs() <= tolerance)
}

fn check(dir: &Path, name: &str, data: &[u8], size: (u32, u32), tolerance: i32) {
    let path = dir.join(name);
    std::fs::write(&path, data).unwrap();
    let (w, h, center) = open(&path);
    assert_eq!((w, h), size, "{name}");
    assert!(close_to(center, RED, tolerance), "{name}: {center:08x}");
}

#[test]
fn svg_and_svgz() {
    if !sandbox_available() {
        eprintln!("Sin bubblewrap o FFmpeg: se omite SVG");
        return;
    }
    let d = dir();
    let svg = format!(r##"<?xml version="1.0"?>
<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}"><rect width="100%" height="100%" fill="rgb(220,30,30)"/></svg>"##);
    for (name, data) in [("dibujo.svg", svg.clone().into_bytes()), ("dibujo.svgz", gzip(svg.as_bytes()))] {
        let path = d.0.join(name);
        std::fs::write(&path, data).unwrap();
        let (w, h, center) = open(&path);
        assert!(w == 2048 && (1228..=1229).contains(&h), "{name}: {w}×{h}");
        assert!(close_to(center, RED, 1), "{name}: {center:08x}");
    }
    // Muy alto para dibujarse a 2048 px de ancho: se dibuja a 2048 de alto.
    let tall = r##"<svg xmlns="http://www.w3.org/2000/svg" width="100" height="2000"><rect width="100" height="2000" fill="rgb(220,30,30)"/></svg>"##;
    let path = d.0.join("alto.svg");
    std::fs::write(&path, tall).unwrap();
    let (w, h, center) = open(&path);
    assert!(h == 2048 && (102..=103).contains(&w), "alto.svg: {w}×{h}");
    assert!(close_to(center, RED, 1), "alto.svg: {center:08x}");
    // Un SVG no puede leer archivos del disco: la imagen azul enlazada no aparece.
    let blue = d.0.join("azul.png");
    RgbImage::from_pixel(W, H, Rgb([0, 0, 255])).save(&blue).unwrap();
    let linked = format!(r##"<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{W}" height="{H}"><rect width="100%" height="100%" fill="rgb(220,30,30)"/><image width="100%" height="100%" xlink:href="file://{}"/></svg>"##, blue.display());
    let path = d.0.join("enlace.svg");
    std::fs::write(&path, linked).unwrap();
    let (_, _, center) = open(&path);
    assert!(close_to(center, RED, 1), "enlace.svg: {center:08x}");
}

#[test]
fn camera_raw_preview() {
    let d = dir();
    // TIFF little-endian sin orientación, una miniatura y la vista previa.
    let mut raw = b"II*\0\x08\0\0\0\0\0\0\0".to_vec();
    let mut small = Vec::new();
    RgbImage::from_pixel(8, 4, Rgb([0, 0, 255])).write_to(&mut Cursor::new(&mut small), ImageFormat::Jpeg).unwrap();
    raw.extend_from_slice(&small);
    raw.extend_from_slice(&encoded(ImageFormat::Jpeg));
    for name in ["foto.nef", "foto.CR2", "foto.dng", "foto.arw"] {
        check(&d.0, name, &raw, (W, H), 12);
    }
    // Sin vista previa: un mensaje propio, no «dañada».
    std::fs::write(d.0.join("vacia.nef"), b"II*\0\x08\0\0\0\0\0").unwrap();
    assert!(matches!(decode_path(&d.0.join("vacia.nef")), Err(faro_visor::Failure::NoPreview)));
}

#[test]
fn rust_decoded_formats() {
    let d = dir();
    check(&d.0, "a.qoi", &encoded(ImageFormat::Qoi), (W, H), 0);
    check(&d.0, "a.tga", &encoded(ImageFormat::Tga), (W, H), 0);
    check(&d.0, "a.ppm", &encoded(ImageFormat::Pnm), (W, H), 0);
    check(&d.0, "a.pnm", &encoded(ImageFormat::Pnm), (W, H), 0);
    // HDR y EXR son lineales: el rojo se ve como su codificación sRGB.
    check(&d.0, "a.exr", &encoded(ImageFormat::OpenExr), (W, H), 2);
    check(&d.0, "a.hdr", &encoded(ImageFormat::Hdr), (W, H), 3);
    // DDS DXT1 de un solo bloque repetido: color0 = color1 = rojo en RGB565.
    let mut dds = b"DDS ".to_vec();
    let mut header = [0u32; 31];
    header[0] = 124;
    header[1] = 0x1 | 0x2 | 0x4 | 0x1000 | 0x80000;
    header[2] = H;
    header[3] = W;
    header[4] = W.div_ceil(4) * H.div_ceil(4) * 8;
    header[18] = 32;
    header[19] = 0x4;
    header[20] = u32::from_le_bytes(*b"DXT1");
    header[26] = 0x1000;
    for v in header {
        dds.extend_from_slice(&v.to_le_bytes());
    }
    let c565: u16 = (220 >> 3) << 11 | (30 >> 2) << 5 | (30 >> 3);
    for _ in 0..W.div_ceil(4) * H.div_ceil(4) {
        dds.extend_from_slice(&c565.to_le_bytes());
        dds.extend_from_slice(&c565.to_le_bytes());
        dds.extend_from_slice(&[0, 0, 0, 0]);
    }
    check(&d.0, "a.dds", &dds, (W, H), 8);
}

/// gzip mínimo sin compresión (bloques «stored»), suficiente para SVGZ.
fn gzip(data: &[u8]) -> Vec<u8> {
    let mut out = vec![0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff];
    let chunks: Vec<&[u8]> = data.chunks(65535).collect();
    for (i, chunk) in chunks.iter().enumerate() {
        out.push((i + 1 == chunks.len()) as u8);
        out.extend_from_slice(&(chunk.len() as u16).to_le_bytes());
        out.extend_from_slice(&(!(chunk.len() as u16)).to_le_bytes());
        out.extend_from_slice(chunk);
    }
    let mut crc = 0xffff_ffffu32;
    for &b in data {
        crc ^= b as u32;
        for _ in 0..8 {
            crc = if crc & 1 != 0 { (crc >> 1) ^ 0xedb8_8320 } else { crc >> 1 };
        }
    }
    out.extend_from_slice(&(!crc).to_le_bytes());
    out.extend_from_slice(&(data.len() as u32).to_le_bytes());
    out
}

fn sandbox_available() -> bool {
    Path::new("/usr/bin/bwrap").exists() && Path::new("/usr/bin/ffmpeg").exists()
}

#[test]
fn psd_and_jpeg2000_through_ffmpeg() {
    if !sandbox_available() {
        eprintln!("Sin bubblewrap o FFmpeg: se omite PSD y JPEG 2000");
        return;
    }
    let d = dir();
    // PSD RGB de 8 bits sin compresión ni capas.
    let mut psd = b"8BPS\0\x01\0\0\0\0\0\0\0\x03".to_vec();
    psd.extend_from_slice(&H.to_be_bytes());
    psd.extend_from_slice(&W.to_be_bytes());
    psd.extend_from_slice(&[0, 8, 0, 3]);
    psd.extend_from_slice(&[0; 12]);
    psd.extend_from_slice(&[0, 0]);
    for channel in RED {
        psd.extend(std::iter::repeat_n(channel, (W * H) as usize));
    }
    check(&d.0, "capa.psd", &psd, (W, H), 0);
    // JPEG 2000 sin pérdida creado con FFmpeg a partir de un PNG.
    let png = d.0.join("origen.png");
    std::fs::write(&png, encoded(ImageFormat::Png)).unwrap();
    for (name, extra) in [("a.jp2", &[][..]), ("a.j2k", &["-f", "image2", "-c:v", "jpeg2000"][..])] {
        let out = d.0.join(name);
        let status = Command::new("ffmpeg")
            .args(["-nostdin", "-loglevel", "error", "-y", "-i"])
            .arg(&png)
            .args(["-c:v", "jpeg2000", "-pred", "1"])
            .args(extra)
            .arg(&out)
            .status()
            .unwrap();
        assert!(status.success(), "ffmpeg {name}");
        let (w, h, center) = open(&out);
        assert_eq!((w, h), (W, H), "{name}");
        assert!(close_to(center, RED, 2), "{name}: {center:08x}");
    }
}
