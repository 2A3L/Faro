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
        Err(e) => panic!("{}: {}", path.display(), e.message().to_string_lossy()),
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

/// La miniatura de la cuadrícula: (ancho, alto, píxel central ARGB).
fn thumbnail(path: &Path, kind: i32, size: u32) -> Option<(u32, u32, u32)> {
    let p = faro_visor::thumbnail(&std::fs::File::open(path).unwrap(), kind, size)?;
    Some((p.width, p.height, p.data[(p.height / 2 * p.width + p.width / 2) as usize]))
}

fn plain(w: u32, h: u32, rgb: [u8; 3], format: ImageFormat) -> Vec<u8> {
    let mut out = Vec::new();
    image::DynamicImage::ImageRgb8(RgbImage::from_pixel(w, h, Rgb(rgb))).write_to(&mut Cursor::new(&mut out), format).unwrap();
    out
}

fn shows(t: Option<(u32, u32, u32)>, size: (u32, u32), rgb: [u8; 3]) -> bool {
    t.is_some_and(|(w, h, c)| (w, h) == size && close_to(c, rgb, 12))
}

/// TGA RLE válido y de un solo color: pequeño en disco, enorme al decodificar.
fn rle_tga(w: u16, h: u16) -> Vec<u8> {
    let mut out = vec![0, 0, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    out.extend(w.to_le_bytes());
    out.extend(h.to_le_bytes());
    out.extend([24, 0]);
    let mut left = w as u64 * h as u64;
    while left > 0 {
        let run = left.min(128);
        out.extend([0x80 | (run - 1) as u8, 30, 30, 220]);
        left -= run;
    }
    out
}

const TIFF_TURNED: &[u8] = b"II*\0\x08\0\0\0\x01\0\x12\x01\x03\0\x01\0\0\0\x06\0\0\0\0\0\0\0";
const TIFF_PLAIN: &[u8] = b"II*\0\x08\0\0\0\0\0\0\0\0\0";

#[test]
fn grid_thumbnails() {
    use faro_visor::{JPEG, PNM, RAW, TGA};
    const BLUE: [u8; 3] = [30, 30, 220];
    const GREEN: [u8; 3] = [30, 200, 30];
    let d = dir();
    let save = |name: &str, bytes: &[u8]| {
        let path = d.0.join(name);
        std::fs::write(&path, bytes).unwrap();
        path
    };
    // TIFF con orientación 6 y tres vistas previas. Se elige la menor que
    // llena la miniatura, girada como la foto, y no la foto entera.
    let mut nef = TIFF_TURNED.to_vec();
    for (w, h, c) in [(160, 120, BLUE), (400, 300, RED), (1600, 1200, GREEN)] {
        nef.extend(plain(w, h, c, ImageFormat::Jpeg));
    }
    assert!(shows(thumbnail(&save("girada.nef", &nef), RAW, 256), (192, 256), RED));

    // La buena queda pasados los primeros 4 MiB: se amplía la lectura.
    let mut far = TIFF_PLAIN.to_vec();
    far.extend(plain(160, 120, BLUE, ImageFormat::Jpeg));
    far.resize(far.len() + (5 << 20), 0);
    far.extend(plain(400, 300, RED, ImageFormat::Jpeg));
    assert!(shows(thumbnail(&save("lejos.CR2", &far), RAW, 256), (256, 192), RED));

    // Solo la pequeña: se usa sin ampliarla. Sin ninguna, no hay miniatura.
    let small = [TIFF_PLAIN, &plain(160, 120, BLUE, ImageFormat::Jpeg)].concat();
    assert!(shows(thumbnail(&save("chica.arw", &small), RAW, 256), (160, 120), BLUE));
    let empty = [TIFF_PLAIN, b"sin vistas previas".as_slice()].concat();
    assert!(thumbnail(&save("vacia.dng", &empty), RAW, 256).is_none());
    // Una vista previa más ancha que 16384 px no se decodifica.
    let wide = [TIFF_PLAIN, &plain(20000, 16, RED, ImageFormat::Jpeg)].concat();
    assert!(thumbnail(&save("ancha.nef", &wide), RAW, 256).is_none());

    // JPEG de 12 Mpx: sale ya reducido y con la orientación de su EXIF.
    let photo = plain(4000, 3000, RED, ImageFormat::Jpeg);
    assert!(shows(thumbnail(&save("foto.jpg", &photo), JPEG, 76), (76, 57), RED));
    let app1 = [&[0xff, 0xe1, 0, 34][..], b"Exif\0\0", TIFF_TURNED].concat();
    let turned = [&photo[..2], &app1, &photo[2..]].concat();
    assert!(shows(thumbnail(&save("girada.jpg", &turned), JPEG, 76), (57, 76), RED));
    // Progresivos y con barridos de más vuelven a gdk-pixbuf, que los lee
    // aislado: miles de barridos de refinado cuestan minutos aunque pesen poco.
    let small_photo = plain(64, 48, RED, ImageFormat::Jpeg);
    let sof0 = small_photo.windows(2).position(|w| w == [0xff, 0xc0]).unwrap();
    let mut progressive = small_photo.clone();
    progressive[sof0 + 1] = 0xc2;
    assert!(thumbnail(&save("progresiva.jpg", &progressive), JPEG, 76).is_none());
    let sos = small_photo.windows(2).position(|w| w == [0xff, 0xda]).unwrap();
    let eoi = small_photo.len() - 2;
    let scan = &small_photo[sos..eoi];
    let repeated = [&small_photo[..eoi], &scan.repeat(5), &small_photo[eoi..]].concat();
    assert!(shows(thumbnail(&save("un barrido.jpg", &small_photo), JPEG, 76), (64, 48), RED));
    assert!(thumbnail(&save("barridos.jpg", &repeated), JPEG, 76).is_none());
    // Un PNG con nombre de JPEG vuelve a gdk-pixbuf.
    assert!(thumbnail(&save("falsa.jpg", &plain(8, 8, RED, ImageFormat::Png)), JPEG, 76).is_none());

    let tga = save("textura.tga", &plain(640, 480, RED, ImageFormat::Tga));
    assert!(shows(thumbnail(&tga, TGA, 256), (256, 192), RED));
    // Válidos para el visor, fuera de los límites de la cuadrícula.
    assert!(thumbnail(&save("alta.tga", &rle_tga(20000, 200)), TGA, 256).is_none(), "más de 16384 px");
    assert!(thumbnail(&save("enorme.tga", &rle_tga(7000, 6000)), TGA, 256).is_none(), "más de 36 Mpx");
    // P4 y P2 también bajo .pnm, que FFmpeg no distingue por la extensión.
    let p4 = [b"P4\n16 8\n".as_slice(), &[0xff; 16]].concat();
    assert!(shows(thumbnail(&save("trazo.pnm", &p4), PNM, 256), (16, 8), [0, 0, 0]));
    let p2 = thumbnail(&save("gris.pnm", b"P2\n2 1\n255\n128 128\n"), PNM, 256).unwrap();
    assert_eq!((p2.0, p2.1), (2, 1));
    assert!(thumbnail(&save("falso.pnm", b"no es PNM"), PNM, 256).is_none());
    assert!(thumbnail(&tga, 5, 256).is_none(), "otro formato no es de esta vía");
}
