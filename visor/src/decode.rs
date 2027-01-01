//! Apertura sin seguir enlaces y decodificación acotada.

use std::ffi::CStr;
use std::fs::File;
use std::io::{Cursor, Read};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::os::unix::fs::{FileExt, MetadataExt};
use std::path::Path;
use std::sync::{Condvar, Mutex};
use std::time::Duration;

use image::codecs::gif::GifDecoder;
use image::codecs::webp::WebPDecoder;
use image::metadata::Orientation;
use image::{AnimationDecoder, DynamicImage, ImageDecoder, ImageError, ImageFormat, ImageReader, Limits};

use crate::format::{Kind, MAX_FILE_BYTES};
use crate::pixels::Pixels;
use crate::sandbox;

/// Cairo no admite superficies de más de 32 767 píxeles por lado.
pub const MAX_SIDE: u32 = 32_767;
pub const MAX_PIXELS: u64 = 100_000_000;
const ANIMATION_BYTES: usize = 192 * 1024 * 1024;
const MAX_FRAMES: usize = 4096;
/// Memoria transitoria que pueden pedir a la vez las lecturas en curso. Una
/// lectura mayor que el presupuesto espera a quedarse sola.
const DECODE_BUDGET: u64 = 1 << 30;

struct Gate {
    in_flight: Mutex<u64>,
    released: Condvar,
}

static GATE: Gate = Gate { in_flight: Mutex::new(0), released: Condvar::new() };

/// Reserva del presupuesto de lectura; se devuelve al soltarla.
pub struct Grant(u64);

pub fn admit(bytes: u64) -> Grant {
    let mut in_flight = GATE.in_flight.lock().unwrap_or_else(|e| e.into_inner());
    while *in_flight > 0 && *in_flight + bytes > DECODE_BUDGET {
        in_flight = GATE.released.wait(in_flight).unwrap_or_else(|e| e.into_inner());
    }
    *in_flight += bytes;
    Grant(bytes)
}

impl Drop for Grant {
    fn drop(&mut self) {
        let mut in_flight = GATE.in_flight.lock().unwrap_or_else(|e| e.into_inner());
        *in_flight -= self.0;
        drop(in_flight);
        GATE.released.notify_all();
    }
}

pub struct Frame {
    pub pixels: Pixels,
    pub delay: Duration,
}

pub enum Decoded {
    Still(Pixels),
    Animation(Vec<Frame>),
}

impl Decoded {
    pub fn dimensions(&self) -> (u32, u32) {
        match self {
            Decoded::Still(p) => (p.width, p.height),
            Decoded::Animation(f) => (f[0].pixels.width, f[0].pixels.height),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Failure {
    Missing,
    Access,
    NotRegular,
    Changed,
    FileTooLarge,
    TooManyPixels,
    Unsupported,
    Corrupt,
    Memory,
    Reader,
    Timeout,
    NoPreview,
}

impl Failure {
    pub fn message(self) -> &'static CStr {
        match self {
            Failure::Missing => ui!("La imagen ya no está en la carpeta."),
            Failure::Access => ui!("No tienes permiso para leer esta imagen."),
            Failure::NotRegular => ui!("Solo se muestran archivos de imagen normales."),
            Failure::Changed => ui!("La imagen cambió en el disco. Pulsa F5 para actualizar."),
            Failure::FileTooLarge => ui!("La imagen supera los 256 MiB que admite el visor."),
            Failure::TooManyPixels => ui!("La imagen supera los 100 megapíxeles que admite el visor."),
            Failure::Unsupported => ui!("Faro no puede leer este formato de imagen."),
            Failure::Corrupt => ui!("La imagen está dañada o incompleta."),
            Failure::Memory => ui!("No hay memoria suficiente para abrir la imagen."),
            Failure::Reader => ui!("Para este formato hacen falta bubblewrap y FFmpeg."),
            Failure::Timeout => ui!("El lector tardó demasiado en abrir la imagen."),
            Failure::NoPreview => ui!("Este RAW no incluye una vista previa JPEG que Faro pueda mostrar."),
        }
    }
}

fn errno_failure() -> Failure {
    match std::io::Error::last_os_error().raw_os_error() {
        Some(libc::ENOENT) | Some(libc::ENOTDIR) => Failure::Missing,
        Some(libc::EACCES) | Some(libc::EPERM) => Failure::Access,
        Some(libc::ELOOP) | Some(libc::EXDEV) => Failure::NotRegular,
        Some(libc::ENOMEM) => Failure::Memory,
        _ => Failure::Missing,
    }
}

#[repr(C)]
struct OpenHow {
    flags: u64,
    mode: u64,
    resolve: u64,
}
const RESOLVE_NO_SYMLINKS: u64 = 0x04;
const RESOLVE_BENEATH: u64 = 0x08;

/// Abre `name` (relativo, quizá con subcarpetas de una búsqueda) bajo `base`
/// sin atravesar enlaces simbólicos ni salir de la carpeta del panel.
pub fn open_beneath(base: &CStr, name: &CStr) -> Result<File, Failure> {
    // SAFETY: rutas terminadas en NUL; el descriptor devuelto pasa a OwnedFd.
    let anchor = unsafe { libc::open(base.as_ptr(), libc::O_PATH | libc::O_DIRECTORY | libc::O_CLOEXEC) };
    if anchor < 0 {
        return Err(errno_failure());
    }
    // SAFETY: `anchor` es un descriptor válido y exclusivo.
    let anchor = unsafe { OwnedFd::from_raw_fd(anchor) };
    let how = OpenHow {
        flags: (libc::O_RDONLY | libc::O_CLOEXEC | libc::O_NOFOLLOW | libc::O_NONBLOCK) as u64,
        mode: 0,
        resolve: RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS,
    };
    // SAFETY: openat2 lee `how` durante la llamada; el tamaño coincide con la estructura.
    let fd = unsafe {
        libc::syscall(libc::SYS_openat2, anchor.as_raw_fd(), name.as_ptr(), &how as *const OpenHow, size_of::<OpenHow>())
    };
    if fd < 0 {
        return Err(errno_failure());
    }
    // SAFETY: openat2 devolvió un descriptor nuevo.
    Ok(unsafe { File::from_raw_fd(fd as i32) })
}

/// Comprueba que sigue siendo el mismo archivo regular que muestra la carpeta.
pub fn check_identity(file: &File, size: Option<i64>, mtime: Option<i64>) -> Result<u64, Failure> {
    let meta = file.metadata().map_err(|_| Failure::Missing)?;
    if !meta.file_type().is_file() {
        return Err(Failure::NotRegular);
    }
    if size.is_some_and(|s| s != meta.len() as i64) || mtime.is_some_and(|t| t != meta.mtime()) {
        return Err(Failure::Changed);
    }
    if meta.len() > MAX_FILE_BYTES {
        return Err(Failure::FileTooLarge);
    }
    if meta.len() == 0 {
        return Err(Failure::Corrupt);
    }
    Ok(meta.len())
}

/// Para pruebas y herramientas: abre una ruta sin comprobación de identidad.
pub fn decode_path(path: &Path) -> Result<Decoded, Failure> {
    let file = File::open(path).map_err(|_| Failure::Missing)?;
    let len = check_identity(&file, None, None)?;
    let hint = path.file_name().and_then(|n| crate::format::classify(std::os::unix::ffi::OsStrExt::as_bytes(n)));
    decode_file(file, len, hint)
}

enum Route {
    Native(ImageFormat),
    External(&'static str),
    Raw,
}

/// Texto que puede ser SVG (tras BOM y espacios) o un SVGZ comprimido.
fn svg_like(head: &[u8]) -> bool {
    let head = head.strip_prefix(b"\xef\xbb\xbf").unwrap_or(head);
    let start = head.iter().position(|b| !b.is_ascii_whitespace()).unwrap_or(head.len());
    head[start..].starts_with(b"<") || head.starts_with(&[0x1f, 0x8b])
}

/// El contenido decide la ruta, no la extensión: hay HEIC guardados como .jpg.
/// La extensión solo decide lo que no tiene firma (SVG, Targa) y los RAW, que
/// empiezan como un TIFF cualquiera.
fn route(head: &[u8], hint: Option<Kind>) -> Option<Route> {
    match hint {
        Some(Kind::Raw) => return Some(Route::Raw),
        // SVG y SVGZ los dibuja librsvg dentro del aislamiento: un SVG hostil
        // puede pedir memoria y tiempo sin cota, y allí se puede matar.
        Some(Kind::Svg) if svg_like(head) => return Some(Route::External("svg_pipe")),
        _ => {}
    }
    if head.len() >= 12 && &head[4..8] == b"ftyp" {
        let brand = &head[8..12];
        if [b"avif", b"avis", b"mif1", b"msf1", b"heic", b"heix", b"hevc", b"hevx", b"heim", b"heis"]
            .iter()
            .any(|b| b.as_slice() == brand)
        {
            return Some(Route::External("mov"));
        }
    }
    if head.starts_with(&[0xff, 0x0a]) || head.starts_with(&[0, 0, 0, 0x0c, b'J', b'X', b'L', b' ', 0x0d, 0x0a, 0x87, 0x0a]) {
        return Some(Route::External("jpegxl_pipe"));
    }
    // PSD (versión 1; FFmpeg no lee PSB) y JPEG 2000, en contenedor o desnudo.
    if head.starts_with(b"8BPS\0\x01") {
        return Some(Route::External("psd_pipe"));
    }
    if head.starts_with(&[0, 0, 0, 0x0c, b'j', b'P', b' ', b' ', 0x0d, 0x0a, 0x87, 0x0a]) || head.starts_with(&[0xff, 0x4f, 0xff, 0x51]) {
        return Some(Route::External("j2k_pipe"));
    }
    match image::guess_format(head) {
        Ok(
            f @ (ImageFormat::Jpeg
            | ImageFormat::Png
            | ImageFormat::WebP
            | ImageFormat::Gif
            | ImageFormat::Bmp
            | ImageFormat::Tiff
            | ImageFormat::Ico
            | ImageFormat::Qoi
            | ImageFormat::Pnm
            | ImageFormat::Dds
            | ImageFormat::Hdr
            | ImageFormat::OpenExr),
        ) => Some(Route::Native(f)),
        _ if hint == Some(Kind::Tga) => Some(Route::Native(ImageFormat::Tga)),
        _ => None,
    }
}

fn read_all(file: &File, len: u64) -> Result<Vec<u8>, Failure> {
    if len > MAX_FILE_BYTES {
        return Err(Failure::FileTooLarge);
    }
    let mut bytes = Vec::new();
    bytes.try_reserve_exact(len as usize).map_err(|_| Failure::Memory)?;
    file.take(MAX_FILE_BYTES + 1).read_to_end(&mut bytes).map_err(|_| Failure::Corrupt)?;
    if bytes.len() as u64 > MAX_FILE_BYTES {
        return Err(Failure::FileTooLarge);
    }
    Ok(bytes)
}

/// `hint` es la clase que la extensión del nombre sugiere, si la hay.
pub fn decode_file(file: File, len: u64, hint: Option<Kind>) -> Result<Decoded, Failure> {
    let mut head = [0u8; 64];
    let got = file.read_at(&mut head, 0).map_err(|_| Failure::Corrupt)?;
    match route(&head[..got], hint).ok_or(Failure::Unsupported)? {
        Route::External(demuxer) => sandbox::decode(file, demuxer).map(Decoded::Still),
        Route::Native(format) => decode_native(&read_all(&file, len)?, format),
        Route::Raw => crate::raw::decode(&read_all(&file, len)?),
    }
}

fn limits() -> Limits {
    let mut limits = Limits::default();
    limits.max_image_width = Some(MAX_SIDE);
    limits.max_image_height = Some(MAX_SIDE);
    limits.max_alloc = Some(1 << 30);
    limits
}

fn map_error(error: ImageError) -> Failure {
    match error {
        ImageError::Limits(_) => Failure::TooManyPixels,
        ImageError::Unsupported(_) => Failure::Unsupported,
        _ => Failure::Corrupt,
    }
}

fn check_dimensions(width: u32, height: u32) -> Result<(), Failure> {
    if width == 0 || height == 0 {
        return Err(Failure::Corrupt);
    }
    if width > MAX_SIDE || height > MAX_SIDE || width as u64 * height as u64 > MAX_PIXELS {
        return Err(Failure::TooManyPixels);
    }
    Ok(())
}

fn decode_native(bytes: &[u8], format: ImageFormat) -> Result<Decoded, Failure> {
    match format {
        ImageFormat::Gif => {
            let mut decoder = GifDecoder::new(Cursor::new(bytes)).map_err(map_error)?;
            decoder.set_limits(limits()).map_err(map_error)?;
            let (w, h) = decoder.dimensions();
            check_dimensions(w, h)?;
            let _grant = admit(animation_estimate(w, h));
            collect(decoder.into_frames())
        }
        ImageFormat::WebP => {
            let mut decoder = WebPDecoder::new(Cursor::new(bytes)).map_err(map_error)?;
            if decoder.has_animation() {
                decoder.set_limits(limits()).map_err(map_error)?;
                let (w, h) = decoder.dimensions();
                check_dimensions(w, h)?;
                let _grant = admit(animation_estimate(w, h));
                collect(decoder.into_frames())
            } else {
                still(bytes, format)
            }
        }
        ImageFormat::Ico => match ico_png(bytes) {
            Some(png) => still(png, ImageFormat::Png),
            None => still(bytes, format),
        },
        _ => still(bytes, format),
    }
}

/// La entrada mayor de un ICO cuando es un PNG. El lector de `image` solo
/// acepta PNG RGBA dentro de un ICO, pero los RGB o grises también son válidos.
fn ico_png(bytes: &[u8]) -> Option<&[u8]> {
    let u16le = |at: usize| bytes.get(at..at + 2).map(|b| u16::from_le_bytes([b[0], b[1]]));
    let u32le = |at: usize| bytes.get(at..at + 4).map(|b| u32::from_le_bytes([b[0], b[1], b[2], b[3]]));
    if u16le(0)? != 0 || u16le(2)? != 1 {
        return None;
    }
    let mut best: Option<(u32, usize, usize)> = None;
    for i in 0..u16le(4)? as usize {
        let at = 6 + i * 16;
        let side = |b: u8| if b == 0 { 256 } else { b as u32 };
        let area = side(*bytes.get(at)?) * side(*bytes.get(at + 1)?);
        let entry = (area, u32le(at + 12)? as usize, u32le(at + 8)? as usize);
        if best.is_none_or(|(a, _, _)| area > a) {
            best = Some(entry);
        }
    }
    let (_, offset, size) = best?;
    let data = bytes.get(offset..offset.checked_add(size)?)?;
    data.starts_with(b"\x89PNG\r\n\x1a\n").then_some(data)
}

fn still(bytes: &[u8], format: ImageFormat) -> Result<Decoded, Failure> {
    still_with(bytes, format, None)
}

/// `fallback` orienta la imagen cuando no trae la suya (vistas previas de RAW).
pub fn still_with(bytes: &[u8], format: ImageFormat, fallback: Option<Orientation>) -> Result<Decoded, Failure> {
    let mut reader = ImageReader::with_format(Cursor::new(bytes), format);
    reader.limits(limits());
    let mut decoder = reader.into_decoder().map_err(map_error)?;
    let (w, h) = decoder.dimensions();
    check_dimensions(w, h)?;
    let linear = matches!(format, ImageFormat::Hdr | ImageFormat::OpenExr);
    // Decodificado, posible conversión a RGBA8 (o RGBA32F en HDR) y resultado ARGB32.
    let pixels = w as u64 * h as u64;
    let _grant = admit(decoder.total_bytes() + pixels * if linear { 24 } else { 8 });
    let mut orientation = decoder.orientation().unwrap_or(Orientation::NoTransforms);
    if orientation == Orientation::NoTransforms {
        orientation = fallback.unwrap_or(orientation);
    }
    let mut image = DynamicImage::from_decoder(decoder).map_err(map_error)?;
    if linear {
        image = display_linear(image).ok_or(Failure::Memory)?;
    }
    image.apply_orientation(orientation);
    Pixels::from_dynamic(image).map(Decoded::Still).ok_or(Failure::Memory)
}

/// HDR y EXR guardan luz lineal: se recorta a [0, 1] y se codifica en sRGB.
fn display_linear(image: DynamicImage) -> Option<DynamicImage> {
    fn encode(c: f32) -> u8 {
        let c = if c.is_nan() { 0.0 } else { c.clamp(0.0, 1.0) };
        let s = if c <= 0.003_130_8 { 12.92 * c } else { 1.055 * c.powf(1.0 / 2.4) - 0.055 };
        (s * 255.0 + 0.5) as u8
    }
    let source = image.into_rgba32f();
    let (w, h) = source.dimensions();
    let mut out = Vec::new();
    out.try_reserve_exact(w as usize * h as usize * 4).ok()?;
    for p in source.as_raw().chunks_exact(4) {
        let alpha = if p[3].is_nan() { 1.0 } else { p[3].clamp(0.0, 1.0) };
        out.extend_from_slice(&[encode(p[0]), encode(p[1]), encode(p[2]), (alpha * 255.0 + 0.5) as u8]);
    }
    image::RgbaImage::from_raw(w, h, out).map(DynamicImage::ImageRgba8)
}

fn animation_estimate(w: u32, h: u32) -> u64 {
    ANIMATION_BYTES as u64 + w as u64 * h as u64 * 8
}

/// Los fotogramas ya vienen compuestos sobre el lienzo completo.
fn collect(frames: image::Frames<'_>) -> Result<Decoded, Failure> {
    let mut out: Vec<Frame> = Vec::new();
    let mut bytes = 0usize;
    for frame in frames {
        let Ok(frame) = frame else {
            // Un GIF truncado conserva los fotogramas completos que sí llegaron.
            if out.is_empty() {
                return Err(Failure::Corrupt);
            }
            break;
        };
        let (num, den) = frame.delay().numer_denom_ms();
        let ms = num.checked_div(den).unwrap_or(0);
        // Igual que los navegadores: un retardo de 0 a 10 ms equivale a 100 ms.
        let delay = Duration::from_millis(if ms <= 10 { 100 } else { ms as u64 });
        let buffer = frame.into_buffer();
        let pixels = Pixels::from_rgba(buffer.width(), buffer.height(), buffer.as_raw()).ok_or(Failure::Memory)?;
        bytes += pixels.bytes();
        out.push(Frame { pixels, delay });
        if bytes > ANIMATION_BYTES || out.len() >= MAX_FRAMES {
            // Una animación enorme se muestra estática para no agotar la memoria.
            out.truncate(1);
            break;
        }
    }
    match out.len() {
        0 => Err(Failure::Corrupt),
        1 => Ok(Decoded::Still(out.pop().unwrap().pixels)),
        _ => Ok(Decoded::Animation(out)),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn routes_by_content() {
        assert!(matches!(route(b"\xff\xd8\xff\xe0\0\x10JFIF\0", None), Some(Route::Native(ImageFormat::Jpeg))));
        assert!(matches!(route(b"\0\0\0\x1cftypheic\0\0\0\0", None), Some(Route::External("mov"))));
        assert!(matches!(route(b"\0\0\0\x1cftypavif\0\0\0\0", None), Some(Route::External("mov"))));
        assert!(matches!(route(&[0xff, 0x0a, 0, 0], None), Some(Route::External("jpegxl_pipe"))));
        assert!(route(b"<svg xmlns=", None).is_none());
        assert!(route(b"%PDF-1.7", None).is_none());
        assert!(matches!(route(b"\xef\xbb\xbf  <svg xmlns=", Some(Kind::Svg)), Some(Route::External("svg_pipe"))));
        assert!(matches!(route(&[0x1f, 0x8b, 8, 0], Some(Kind::Svg)), Some(Route::External("svg_pipe"))));
        assert!(route(b"%PDF-1.7", Some(Kind::Svg)).is_none());
        // Un RAW empieza como un TIFF, pero la extensión manda.
        assert!(matches!(route(b"II*\0\x08\0\0\0", Some(Kind::Raw)), Some(Route::Raw)));
        assert!(matches!(route(b"II*\0\x08\0\0\0", None), Some(Route::Native(ImageFormat::Tiff))));
        assert!(matches!(route(b"8BPS\0\x01\0\0", None), Some(Route::External("psd_pipe"))));
        assert!(route(b"8BPS\0\x02\0\0", None).is_none());
        assert!(matches!(route(&[0, 0, 0, 0x0c, b'j', b'P', b' ', b' ', 0x0d, 0x0a, 0x87, 0x0a], None), Some(Route::External("j2k_pipe"))));
        assert!(matches!(route(b"qoif\0\0\0\x01", None), Some(Route::Native(ImageFormat::Qoi))));
        assert!(matches!(route(b"\0\0\x02\0\0\0", Some(Kind::Tga)), Some(Route::Native(ImageFormat::Tga))));
        assert!(route(b"\0\0\x02\0\0\0", None).is_none());
    }

    #[test]
    fn ico_with_rgb_png() {
        let mut png = Vec::new();
        image::RgbImage::from_pixel(32, 32, image::Rgb([10, 120, 240]))
            .write_to(&mut Cursor::new(&mut png), ImageFormat::Png)
            .unwrap();
        let mut ico = vec![0, 0, 1, 0, 1, 0, 32, 32, 0, 0, 1, 0, 32, 0];
        ico.extend_from_slice(&(png.len() as u32).to_le_bytes());
        ico.extend_from_slice(&22u32.to_le_bytes());
        ico.extend_from_slice(&png);
        let Ok(Decoded::Still(pixels)) = decode_native(&ico, ImageFormat::Ico) else { panic!("ICO con PNG RGB") };
        assert_eq!((pixels.width, pixels.height, pixels.data[0]), (32, 32, 0xff0a_78f0));
    }
}
