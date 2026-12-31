//! Superficies ARGB32 premultiplicadas en el orden nativo de Cairo.

use fast_image_resize::{images::Image, images::ImageRef, FilterType, PixelType, ResizeAlg, ResizeOptions, Resizer};
use image::DynamicImage;

/// Píxeles 0xAARRGGBB premultiplicados (CAIRO_FORMAT_ARGB32 en little endian).
pub struct Pixels {
    pub width: u32,
    pub height: u32,
    pub data: Vec<u32>,
    pub opaque: bool,
}

#[inline]
fn premultiply(r: u8, g: u8, b: u8, a: u8) -> u32 {
    if a == 255 {
        return 0xff00_0000 | (r as u32) << 16 | (g as u32) << 8 | b as u32;
    }
    if a == 0 {
        return 0;
    }
    #[inline]
    fn mul(c: u8, a: u8) -> u32 {
        let p = c as u32 * a as u32 + 128;
        (p + (p >> 8)) >> 8
    }
    (a as u32) << 24 | mul(r, a) << 16 | mul(g, a) << 8 | mul(b, a)
}

fn reserve(count: usize) -> Option<Vec<u32>> {
    let mut data = Vec::new();
    data.try_reserve_exact(count).ok()?;
    Some(data)
}

impl Pixels {
    pub fn bytes(&self) -> usize {
        self.data.len() * 4
    }

    pub fn as_bytes(&self) -> &[u8] {
        bytemuck::cast_slice(&self.data)
    }

    /// Convierte sin copias intermedias en los casos habituales (RGB8 y RGBA8).
    pub fn from_dynamic(image: DynamicImage) -> Option<Pixels> {
        let (width, height) = (image.width(), image.height());
        let count = width as usize * height as usize;
        let mut data = reserve(count)?;
        let mut opaque = true;
        match image {
            DynamicImage::ImageRgb8(buffer) => {
                data.extend(buffer.as_raw().chunks_exact(3).map(|p| premultiply(p[0], p[1], p[2], 255)));
            }
            DynamicImage::ImageLuma8(buffer) => {
                data.extend(buffer.as_raw().iter().map(|&l| premultiply(l, l, l, 255)));
            }
            DynamicImage::ImageRgba8(buffer) => {
                for p in buffer.as_raw().chunks_exact(4) {
                    opaque &= p[3] == 255;
                    data.push(premultiply(p[0], p[1], p[2], p[3]));
                }
            }
            other => {
                let buffer = other.into_rgba8();
                for p in buffer.as_raw().chunks_exact(4) {
                    opaque &= p[3] == 255;
                    data.push(premultiply(p[0], p[1], p[2], p[3]));
                }
            }
        }
        Some(Pixels { width, height, data, opaque })
    }

    /// Fila RGBA no premultiplicada (lector aislado o fotogramas).
    pub fn from_rgba(width: u32, height: u32, rgba: &[u8]) -> Option<Pixels> {
        let count = width as usize * height as usize;
        if rgba.len() < count * 4 {
            return None;
        }
        let mut data = reserve(count)?;
        let mut opaque = true;
        for p in rgba[..count * 4].chunks_exact(4) {
            opaque &= p[3] == 255;
            data.push(premultiply(p[0], p[1], p[2], p[3]));
        }
        Some(Pixels { width, height, data, opaque })
    }

    /// Reducción de alta calidad. `scale` debe ser menor que 1.
    pub fn scaled(&self, scale: f64) -> Option<Pixels> {
        let width = ((self.width as f64 * scale).round() as u32).max(1);
        let height = ((self.height as f64 * scale).round() as u32).max(1);
        if width >= self.width && height >= self.height {
            return None;
        }
        let source = ImageRef::new(self.width, self.height, self.as_bytes(), PixelType::U8x4).ok()?;
        let mut target = Image::new(width, height, PixelType::U8x4);
        // Los datos ya están premultiplicados: no se vuelve a multiplicar el alfa.
        let filter = if self.opaque { FilterType::Lanczos3 } else { FilterType::Mitchell };
        let options = ResizeOptions::new().resize_alg(ResizeAlg::Convolution(filter)).use_alpha(false);
        Resizer::new().resize(&source, &mut target, &options).ok()?;
        let bytes = target.into_vec();
        let mut data = reserve(width as usize * height as usize)?;
        data.extend(bytes.chunks_exact(4).map(|c| u32::from_ne_bytes([c[0], c[1], c[2], c[3]])));
        if !self.opaque {
            // Un filtro con lóbulos negativos puede dejar un color mayor que su alfa.
            for px in &mut data {
                let a = *px >> 24;
                let clamp = |c: u32| c.min(a);
                *px = a << 24 | clamp(*px >> 16 & 255) << 16 | clamp(*px >> 8 & 255) << 8 | clamp(*px & 255);
            }
        }
        Some(Pixels { width, height, data, opaque: self.opaque })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn premultiplied_layout() {
        assert_eq!(premultiply(255, 0, 0, 255), 0xffff0000);
        assert_eq!(premultiply(255, 255, 255, 0), 0);
        assert_eq!(premultiply(255, 128, 0, 128), 0x80804000);
    }

    #[test]
    fn scaling_keeps_premultiplied_invariant() {
        let mut rgba = Vec::new();
        for y in 0..64u32 {
            for x in 0..64u32 {
                let alpha = if (x / 8 + y / 8) % 2 == 0 { 255 } else { 0 };
                rgba.extend_from_slice(&[255, 255, 255, alpha]);
            }
        }
        let pixels = Pixels::from_rgba(64, 64, &rgba).unwrap();
        assert!(!pixels.opaque);
        let small = pixels.scaled(0.3).unwrap();
        assert_eq!((small.width, small.height), (19, 19));
        for px in &small.data {
            let a = px >> 24;
            assert!((px >> 16 & 255) <= a && (px >> 8 & 255) <= a && (px & 255) <= a);
        }
    }
}
