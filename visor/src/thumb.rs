//! Miniaturas de la cuadrícula hechas por la biblioteca del visor: JPEG
//! decodificado ya reducido (1/2, 1/4 u 1/8, sin pasar por la foto entera),
//! la vista previa JPEG de los RAW de cámara, Targa (no tiene firma) y los PNM
//! de cualquier tipo. Entrega una superficie Cairo lista para la caché de
//! preview.asm. PNG, WebP y lo que aquí no se pueda leer siguen con gdk-pixbuf.

use std::ffi::{c_int, c_void};
use std::fs::File;
use std::io::Cursor;
use std::os::fd::BorrowedFd;
use std::os::unix::fs::FileExt;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ptr::null_mut;

use image::metadata::Orientation;
use image::{DynamicImage, GrayImage, ImageFormat, ImageReader, RgbImage};
use jpeg_decoder::{CodingProcess, PixelFormat};

use crate::decode::{admit, still_with, Decoded};
use crate::pixels::Pixels;

/// Los mismos números que `%define RAW`, `TGA`, `PNM` y `JPEG` de preview.asm.
pub const RAW: c_int = 28;
pub const TGA: c_int = 29;
pub const PNM: c_int = 30;
pub const JPEG: c_int = 31;
/// Los límites de preview.asm: MAX_PIXELS, MAX_SIDE y MAX_BYTES.
const MAX_PIXELS: u64 = 36_000_000;
const MAX_SIDE: u32 = 16_384;
const MAX_BYTES: u64 = 24 << 20;
/// Las cámaras guardan las vistas previas antes que los datos del sensor:
/// primero 4 MiB y, si ahí no hay una suficiente, hasta 32 MiB.
const RAW_WINDOWS: [u64; 2] = [4 << 20, 32 << 20];

#[cfg_attr(test, link(name = "cairo"))]
unsafe extern "C" {
    fn cairo_image_surface_create(format: c_int, w: c_int, h: c_int) -> *mut c_void;
    fn cairo_surface_status(surface: *mut c_void) -> c_int;
    fn cairo_surface_destroy(surface: *mut c_void);
    fn cairo_surface_flush(surface: *mut c_void);
    fn cairo_surface_mark_dirty(surface: *mut c_void);
    fn cairo_image_surface_get_data(surface: *mut c_void) -> *mut u8;
    fn cairo_image_surface_get_stride(surface: *mut c_void) -> c_int;
}

/// `fd` es un archivo regular ya comprobado y sigue siendo del llamador.
/// Devuelve una superficie ARGB32 que cabe en `size` × `size` y escribe sus
/// bytes en `*cost`; o NULL.
///
/// # Safety
/// `fd` debe seguir abierto durante la llamada y `cost` apuntar a un u64.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_thumbnail(fd: c_int, kind: c_int, size: c_int, cost: *mut u64) -> *mut c_void {
    if fd < 0 || size <= 0 || cost.is_null() {
        return null_mut();
    }
    // SAFETY: el llamador mantiene `fd` abierto; se trabaja sobre un duplicado.
    let borrowed = unsafe { BorrowedFd::borrow_raw(fd) };
    let made = catch_unwind(AssertUnwindSafe(|| {
        let file = File::from(borrowed.try_clone_to_owned().ok()?);
        thumbnail(&file, kind, size as u32)
    }));
    match made {
        // SAFETY: `cost` es escribible según el contrato.
        Ok(Some(pixels)) => unsafe { surface(&pixels, cost) },
        _ => null_mut(),
    }
}

unsafe fn surface(p: &Pixels, cost: *mut u64) -> *mut c_void {
    // SAFETY: superficie propia; se escriben exactamente sus filas.
    unsafe {
        let s = cairo_image_surface_create(0, p.width as c_int, p.height as c_int);
        let data = if cairo_surface_status(s) == 0 { cairo_image_surface_get_data(s) } else { null_mut() };
        if data.is_null() {
            cairo_surface_destroy(s);
            return null_mut();
        }
        cairo_surface_flush(s);
        let stride = cairo_image_surface_get_stride(s) as usize;
        for (y, row) in p.data.chunks_exact(p.width as usize).enumerate() {
            std::ptr::copy_nonoverlapping(row.as_ptr().cast::<u8>(), data.add(y * stride), row.len() * 4);
        }
        cairo_surface_mark_dirty(s);
        *cost = stride as u64 * p.height as u64;
        s
    }
}

/// La miniatura en ARGB32 premultiplicado, dentro de `size` × `size`.
pub fn thumbnail(file: &File, kind: c_int, size: u32) -> Option<Pixels> {
    let size = size.clamp(1, 1024);
    let len = file.metadata().ok()?.len();
    let pixels = match kind {
        RAW => raw(file, len, size)?,
        JPEG if len <= MAX_BYTES && starts_jpeg(file) => jpeg(&read(file, len)?, size, None)?,
        TGA | PNM if len <= MAX_BYTES => {
            let format = if kind == TGA { ImageFormat::Tga } else { ImageFormat::Pnm };
            still(&read(file, len)?, format)?
        }
        _ => return None,
    };
    let scale = (size as f64 / pixels.width as f64).min(size as f64 / pixels.height as f64);
    if scale >= 1.0 { Some(pixels) } else { pixels.scaled(scale) }
}

/// Un PNG o WebP con extensión de JPEG vuelve a gdk-pixbuf sin leerse entero.
fn starts_jpeg(file: &File) -> bool {
    let mut head = [0u8; 3];
    file.read_exact_at(&mut head, 0).is_ok() && head == [0xff, 0xd8, 0xff]
}

fn read(file: &File, len: u64) -> Option<Vec<u8>> {
    let mut bytes = Vec::new();
    bytes.try_reserve_exact(len as usize).ok()?;
    bytes.resize(len as usize, 0);
    file.read_exact_at(&mut bytes, 0).ok()?;
    Some(bytes)
}

fn raw(file: &File, len: u64, size: u32) -> Option<Pixels> {
    // Media miniatura basta: de un DNG, 256 × 171 sí y 160 × 120 no.
    let enough = size as u64 * size as u64 / 2;
    for (i, window) in RAW_WINDOWS.into_iter().enumerate() {
        let n = len.min(window);
        let last = n == len || i + 1 == RAW_WINDOWS.len();
        if let Some(p) = crate::raw::thumbnail(&read(file, n)?, size, enough, last) {
            return Some(p);
        }
        if last {
            break;
        }
    }
    None
}

/// JPEG decodificado ya reducido: la menor escala (1/8, 1/4, 1/2 o 1) que aún
/// cubre `size`. `fallback` orienta las vistas previas de RAW sin EXIF propio.
///
/// Solo secuenciales de hasta cuatro barridos, en RGB o gris. Un progresivo
/// con miles de barridos de refinado cuesta minutos aunque pese poco: esos,
/// los CMYK y los incompletos siguen con gdk-pixbuf, que los lee aislado.
pub(crate) fn jpeg(bytes: &[u8], size: u32, fallback: Option<Orientation>) -> Option<Pixels> {
    let mut budget = bytes.len().saturating_mul(4).max(1 << 20);
    let (_, _, scans, progressive) = crate::raw::parse_jpeg(bytes, 0, &mut budget)?;
    if progressive || scans > 4 {
        return None;
    }
    let mut decoder = jpeg_decoder::Decoder::new(Cursor::new(bytes));
    decoder.read_info().ok()?;
    let info = decoder.info()?;
    let (w, h) = (info.width as u32, info.height as u32);
    if info.coding_process != CodingProcess::DctSequential
        || !matches!(info.pixel_format, PixelFormat::RGB24 | PixelFormat::L8)
        || w == 0
        || h == 0
        || w > MAX_SIDE
        || h > MAX_SIDE
        || w as u64 * h as u64 > MAX_PIXELS
    {
        return None;
    }
    decoder.set_max_decoding_buffer_size(1 << 28);
    let want = size.min(u16::MAX as u32) as u16;
    let (sw, sh) = decoder.scale(want, want).ok()?;
    // Planos reducidos, la imagen RGB y su copia ARGB32.
    let _grant = admit(sw as u64 * sh as u64 * 12 + (1 << 20));
    let data = decoder.decode().ok()?;
    let (sw, sh) = (sw as u32, sh as u32);
    let mut image = match info.pixel_format {
        PixelFormat::RGB24 => DynamicImage::ImageRgb8(RgbImage::from_raw(sw, sh, data)?),
        PixelFormat::L8 => DynamicImage::ImageLuma8(GrayImage::from_raw(sw, sh, data)?),
        _ => return None,
    };
    let own = decoder.exif_data().and_then(crate::raw::tiff_orientation);
    let orientation = own.filter(|o| *o != Orientation::NoTransforms).or(fallback);
    image.apply_orientation(orientation.unwrap_or(Orientation::NoTransforms));
    Pixels::from_dynamic(image)
}

/// Con los límites de la cuadrícula, menores que los del visor.
fn still(bytes: &[u8], format: ImageFormat) -> Option<Pixels> {
    let (w, h) = ImageReader::with_format(Cursor::new(bytes), format).into_dimensions().ok()?;
    if w > MAX_SIDE || h > MAX_SIDE || w as u64 * h as u64 > MAX_PIXELS {
        return None;
    }
    match still_with(bytes, format, None).ok()? {
        Decoded::Still(p) => Some(p),
        Decoded::Animation(_) => None,
    }
}
