//! RAW de cámara: Faro no revela el sensor, muestra la vista previa JPEG que
//! guardan las cámaras dentro del archivo (DNG, CR2, CR3, NEF, ARW, RAF…).

use image::metadata::Orientation;
use image::ImageFormat;

use crate::decode::{still_with, Decoded, Failure};
use crate::pixels::Pixels;

/// Candidatos y bytes recorridos como mucho, para que un archivo hostil no
/// convierta la búsqueda en un recorrido cuadrático.
const MAX_CANDIDATES: usize = 256;

pub fn decode(bytes: &[u8]) -> Result<Decoded, Failure> {
    let orientation = tiff_orientation(bytes);
    let mut last = Failure::NoPreview;
    // De mayor a menor: si la vista previa grande no se puede leer, otra sí.
    for (start, end) in previews(bytes) {
        match still_with(&bytes[start..end], ImageFormat::Jpeg, orientation) {
            Ok(decoded) => return Ok(decoded),
            Err(e) => last = e,
        }
    }
    Err(last)
}

fn be16(b: &[u8], at: usize) -> Option<u64> {
    Some(u16::from_be_bytes([*b.get(at)?, *b.get(at + 1)?]) as u64)
}

/// Para la cuadrícula: la vista previa menor que aún tiene `enough` píxeles,
/// para no decodificar la foto entera. Si no hay ninguna así y es el último
/// intento (`last`), la mayor de las pequeñas.
pub fn thumbnail(bytes: &[u8], size: u32, enough: u64, last: bool) -> Option<Pixels> {
    let orientation = tiff_orientation(bytes);
    let (large, small): (Vec<_>, Vec<_>) = candidates(bytes).into_iter().partition(|f| f.0 >= enough);
    let small = if last { small } else { Vec::new() };
    for (_, start, end) in large.into_iter().rev().chain(small) {
        if let Some(p) = crate::thumb::jpeg(&bytes[start..end], size, orientation) {
            return Some(p);
        }
    }
    None
}

/// Los JPEG incrustados que `image` sabe leer, de más a menos píxeles.
fn previews(b: &[u8]) -> Vec<(usize, usize)> {
    candidates(b).into_iter().map(|(_, start, end)| (start, end)).collect()
}

/// (píxeles, inicio, fin) de cada JPEG, de más a menos píxeles.
fn candidates(b: &[u8]) -> Vec<(u64, usize, usize)> {
    let mut found: Vec<(u64, usize, usize)> = Vec::new();
    let mut budget = b.len().saturating_mul(4).max(1 << 20);
    let mut at = 0;
    for _ in 0..MAX_CANDIDATES {
        let Some(offset) = b.get(at..).and_then(|rest| rest.windows(3).position(|w| w == [0xff, 0xd8, 0xff])) else { break };
        let start = at + offset;
        match parse_jpeg(b, start, &mut budget) {
            Some((end, area, ..)) => {
                found.push((area, start, end));
                // La miniatura EXIF de esta vista previa queda dentro y es menor.
                at = end;
            }
            None => at = start + 3,
        }
        if budget == 0 {
            break;
        }
    }
    found.sort_by_key(|f| std::cmp::Reverse(f.0));
    found
}

/// Recorre los segmentos de un JPEG desde su SOI. Devuelve el final (tras EOI),
/// los píxeles, los barridos (SOS) y si es progresivo. Rechaza los sin pérdida
/// y aritméticos (el RAW de muchas cámaras va en JPEG sin pérdida), que
/// `image` no decodifica.
pub(crate) fn parse_jpeg(b: &[u8], start: usize, budget: &mut usize) -> Option<(usize, u64, u32, bool)> {
    let mut p = start + 2;
    let mut area: Option<u64> = None;
    let (mut scans, mut progressive) = (0u32, false);
    loop {
        if *b.get(p)? != 0xff {
            return None;
        }
        while *b.get(p)? == 0xff {
            p += 1;
        }
        let marker = *b.get(p)?;
        p += 1;
        match marker {
            0xd9 => return area.map(|a| (p, a, scans, progressive)),
            0x01 | 0xd0..=0xd7 => continue,
            0xd8 => return None,
            _ => {}
        }
        let len = be16(b, p)? as usize;
        let next = p.checked_add(len)?;
        if len < 2 || next > b.len() {
            return None;
        }
        match marker {
            0xc0..=0xc2 => {
                let (h, w) = (be16(b, p + 3)?, be16(b, p + 5)?);
                // `image` solo lee JPEG de 8 bits por muestra.
                if w == 0 || h == 0 || *b.get(p + 2)? != 8 {
                    return None;
                }
                area = Some(w * h);
                progressive = marker == 0xc2;
            }
            0xc3 | 0xc5..=0xc7 | 0xc9..=0xcb | 0xcd..=0xcf => return None,
            _ => {}
        }
        *budget = budget.saturating_sub(len);
        p = next;
        if marker == 0xda {
            area?;
            scans = scans.saturating_add(1);
            // Datos de entropía: 0xFF solo aparece como FF00, reinicio o relleno.
            loop {
                // Se busca solo dentro del presupuesto restante; agotarlo
                // termina también la búsqueda de más candidatos.
                let window = (*budget).min(b.len().saturating_sub(p));
                let Some(rel) = b.get(p..p + window)?.iter().position(|&x| x == 0xff) else {
                    *budget = 0;
                    return None;
                };
                *budget -= rel + 1;
                p += rel;
                match *b.get(p + 1)? {
                    0x00 | 0xd0..=0xd7 => p += 2,
                    0xff => p += 1,
                    _ => break,
                }
            }
        }
        if *budget == 0 {
            return None;
        }
    }
}

/// Orientación de la primera IFD en los RAW con estructura TIFF y en el EXIF
/// de un JPEG. Las vistas previas suelen carecer de EXIF propio y heredan la
/// del archivo.
pub(crate) fn tiff_orientation(b: &[u8]) -> Option<Orientation> {
    let le = match b.get(0..2)? {
        b"II" => true,
        b"MM" => false,
        _ => return None,
    };
    let u16at = |at: usize| {
        let s = b.get(at..at + 2)?;
        Some(if le { u16::from_le_bytes([s[0], s[1]]) } else { u16::from_be_bytes([s[0], s[1]]) })
    };
    let u32at = |at: usize| {
        let s = b.get(at..at + 4)?;
        let a = [s[0], s[1], s[2], s[3]];
        Some(if le { u32::from_le_bytes(a) } else { u32::from_be_bytes(a) })
    };
    let ifd = u32at(4)? as usize;
    let count = u16at(ifd)? as usize;
    for i in 0..count.min(1024) {
        let entry = ifd.checked_add(2 + i * 12)?;
        if u16at(entry)? == 0x0112 {
            return Orientation::from_exif(u16at(entry + 8)? as u8);
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    fn jpeg(w: u32, h: u32) -> Vec<u8> {
        let mut out = Vec::new();
        image::RgbImage::from_pixel(w, h, image::Rgb([200, 30, 30]))
            .write_to(&mut Cursor::new(&mut out), ImageFormat::Jpeg)
            .unwrap();
        out
    }

    #[test]
    fn picks_largest_preview_and_skips_lossless() {
        // Cabecera TIFF big-endian con orientación 6 (girar 90°) en la IFD0.
        let mut raw = b"MM\0\x2a\0\0\0\x08\0\x01\x01\x12\0\x03\0\0\0\x01\0\x06\0\0\0\0\0\0".to_vec();
        raw.extend_from_slice(&jpeg(16, 8));
        raw.extend_from_slice(&[0x12, 0x34, 0xff, 0x00]);
        raw.extend_from_slice(&jpeg(64, 32));
        // Un JPEG sin pérdida (SOF3) no cuenta aunque sea mayor.
        raw.extend_from_slice(&[0xff, 0xd8, 0xff, 0xc3, 0, 11, 8, 0x10, 0, 0x10, 0, 1, 1, 0x11, 0, 0xff, 0xd9]);
        let (s, e) = previews(&raw)[0];
        assert_eq!(e - s, jpeg(64, 32).len());
        let Ok(Decoded::Still(p)) = decode(&raw) else { panic!("vista previa") };
        assert_eq!((p.width, p.height), (32, 64));
    }

    #[test]
    fn without_preview_and_hostile_input() {
        assert!(matches!(decode(b"II*\0\x08\0\0\0\0\0"), Err(Failure::NoPreview)));
        let hostile: Vec<u8> = [0xff, 0xd8, 0xff, 0xfe, 0x00, 0x04].repeat(200_000);
        assert!(matches!(decode(&hostile), Err(Failure::NoPreview)));
        let mut truncated = jpeg(32, 32);
        truncated.truncate(truncated.len() / 2);
        assert!(previews(&truncated).is_empty());
    }

    #[test]
    fn budget_bounds_long_entropy_scans() {
        // Muchas cabeceras que saltan a un SOS común seguido de datos sin 0xFF.
        let (n, mut data) = (256usize, Vec::new());
        for i in 0..n {
            let len = (n * 6 - (i * 6 + 4)) as u16;
            data.extend_from_slice(&[0xff, 0xd8, 0xff, 0xe0]);
            data.extend_from_slice(&len.to_be_bytes());
        }
        data.extend_from_slice(&[0xff, 0xc0, 0, 11, 8, 0, 8, 0, 8, 1, 1, 0x11, 0]);
        data.extend_from_slice(&[0xff, 0xda, 0, 8, 1, 1, 0, 0, 63, 0]);
        data.resize(data.len() + (16 << 20), 0);
        let start = std::time::Instant::now();
        assert!(previews(&data).is_empty());
        assert!(start.elapsed() < std::time::Duration::from_millis(400), "{:?}", start.elapsed());
    }

    #[test]
    fn falls_back_when_the_largest_preview_is_broken() {
        let good = jpeg(16, 8);
        let mut broken = jpeg(64, 32);
        // Se conserva la estructura, pero se dañan las tablas de Huffman.
        let dht = broken.windows(2).position(|w| w == [0xff, 0xc4]).unwrap();
        for b in &mut broken[dht + 5..dht + 21] {
            *b = 0xff;
        }
        let mut raw = good.clone();
        raw.extend_from_slice(&broken);
        assert_eq!(previews(&raw).len(), 2);
        let Ok(Decoded::Still(p)) = decode(&raw) else { panic!("alternativa") };
        assert_eq!((p.width, p.height), (16, 8));
    }
}
