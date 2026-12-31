//! Clasificación por extensión. La firma del contenido se comprueba después.

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    /// Decodificado en Rust, dentro del proceso.
    Native,
    /// AVIF, HEIC y HEIF mediante FFmpeg aislado con bubblewrap.
    Heif,
    /// JPEG XL mediante FFmpeg aislado con bubblewrap.
    Jxl,
    /// SVG y SVGZ, dibujados con resvg. El texto XML no tiene firma binaria.
    Svg,
    /// RAW de cámara: se muestra la vista previa JPEG que llevan dentro.
    Raw,
    /// Targa, el único formato admitido sin firma en la cabecera.
    Tga,
}

/// Tamaño máximo del archivo de entrada.
pub const MAX_FILE_BYTES: u64 = 256 * 1024 * 1024;

pub fn classify(name: &[u8]) -> Option<Kind> {
    let dot = name.iter().rposition(|&b| b == b'.')?;
    let ext = &name[dot + 1..];
    if ext.is_empty() || ext.len() > 4 || name[..dot].ends_with(b"/") || dot == 0 {
        return None;
    }
    let mut lower = [0u8; 4];
    for (slot, &b) in lower.iter_mut().zip(ext) {
        *slot = b.to_ascii_lowercase();
    }
    let ext = &lower[..ext.len()];
    match ext {
        b"jpg" | b"jpeg" | b"jpe" | b"jfif" | b"png" | b"webp" | b"gif" | b"bmp" | b"tif"
        | b"tiff" | b"ico" | b"qoi" | b"pbm" | b"pgm" | b"ppm" | b"pnm" | b"pam" | b"dds"
        | b"hdr" | b"exr" | b"psd" | b"jp2" | b"j2k" | b"j2c" | b"jpf" | b"jpx" => Some(Kind::Native),
        b"avif" | b"heic" | b"heif" => Some(Kind::Heif),
        b"jxl" => Some(Kind::Jxl),
        b"svg" | b"svgz" => Some(Kind::Svg),
        b"tga" => Some(Kind::Tga),
        b"dng" | b"cr2" | b"cr3" | b"crw" | b"nef" | b"nrw" | b"arw" | b"srf" | b"sr2" | b"orf"
        | b"rw2" | b"raf" | b"pef" | b"srw" | b"3fr" | b"iiq" | b"erf" | b"kdc" | b"dcr"
        | b"mos" | b"mef" | b"mrw" | b"x3f" | b"rwl" | b"raw" => Some(Kind::Raw),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn extensions() {
        assert_eq!(classify(b"foto.JPG"), Some(Kind::Native));
        assert_eq!(classify(b"a/b/c.webp"), Some(Kind::Native));
        assert_eq!(classify(b"x.heic"), Some(Kind::Heif));
        assert_eq!(classify(b"x.jxl"), Some(Kind::Jxl));
        assert_eq!(classify(b".png"), None);
        assert_eq!(classify(b"sin_extension"), None);
        assert_eq!(classify(b"nota.txt"), None);
        assert_eq!(classify(b"x.svg"), Some(Kind::Svg));
        assert_eq!(classify(b"x.SVGZ"), Some(Kind::Svg));
        assert_eq!(classify(b"foto.NEF"), Some(Kind::Raw));
        assert_eq!(classify(b"x.tga"), Some(Kind::Tga));
        assert_eq!(classify(b"x.exr"), Some(Kind::Native));
        assert_eq!(classify(b"x.jpeg2"), None);
    }
}
