//! Visor de imágenes de Faro.
//!
//! El hilo de interfaz (NASM) llama a las funciones `fv_*`. La lectura y el
//! escalado ocurren en hilos propios; los resultados se publican en una cola y
//! solo el hilo de interfaz los incorpora, de modo que ningún búfer se libera
//! mientras Cairo lo está pintando.

use std::ffi::{c_char, CStr};
use std::sync::Mutex;

/// Texto visible de la interfaz. Queda en la sección `tr_strings`, donde
/// `tr` (src/light/i18n.asm) lo reconoce por su dirección. Hay que entregar
/// este mismo puntero a la interfaz: una copia se mostraría sin traducir.
macro_rules! ui {
    ($text:literal) => {{
        const BYTES: &[u8] = concat!($text, "\0").as_bytes();
        // SAFETY: `link_section` solo es seguro si el contenido respeta lo que
        // espera la sección: tr_strings es de solo lectura y guarda textos
        // UTF-8 terminados en NUL, sin NUL interiores (se comprueba abajo).
        // Este static es inmutable, de alineación 1 y sin punteros.
        #[unsafe(link_section = "tr_strings")]
        static TEXT: [u8; BYTES.len()] = match BYTES.first_chunk() {
            Some(bytes) => *bytes,
            None => unreachable!(),
        };
        const _: () = assert!(std::ffi::CStr::from_bytes_with_nul(BYTES).is_ok());
        std::ffi::CStr::from_bytes_with_nul(&TEXT).unwrap_or_default()
    }};
}

/// Traduce un texto de `ui!`: devuelve el mismo puntero o uno a un texto
/// terminado en NUL que vive todo el programa.
pub type Translator = extern "C" fn(*const c_char) -> *const c_char;

static TRANSLATOR: Mutex<Option<Translator>> = Mutex::new(None);

/// Fija el traductor de las palabras que el visor intercala en textos
/// compuestos. `None` vuelve al español.
///
/// # Safety
/// `f` recibe un texto terminado en NUL y devuelve ese mismo puntero o uno a
/// un texto terminado en NUL, inmutable y válido durante todo el programa. Se
/// puede llamar desde cualquier hilo que llame a las funciones `fv_*`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_set_translator(f: Option<Translator>) {
    *TRANSLATOR.lock().unwrap_or_else(|e| e.into_inner()) = f;
}

fn tr(text: &'static CStr) -> &'static CStr {
    let Some(f) = *TRANSLATOR.lock().unwrap_or_else(|e| e.into_inner()) else { return text };
    let translated = f(text.as_ptr());
    if translated.is_null() {
        return text;
    }
    // SAFETY: no es nulo y, por el contrato de `fv_set_translator`, apunta a un
    // texto terminado en NUL, inmutable y válido durante todo el programa.
    unsafe { CStr::from_ptr(translated) }
}

mod decode;
mod ffi;
mod format;
mod pixels;
mod raw;
mod sandbox;
mod state;
mod thumb;

pub use ffi::*;
pub use thumb::{fv_thumbnail, thumbnail, JPEG, PNM, RAW, TGA};
pub use format::Kind;
pub use pixels::Pixels;

/// Expuesto para las pruebas de integración del crate.
pub fn decode_path(path: &std::path::Path) -> Result<decode::Decoded, decode::Failure> {
    decode::decode_path(path)
}
pub use decode::{Decoded, Failure};
