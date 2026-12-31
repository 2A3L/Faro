//! Visor de imágenes de Faro.
//!
//! El hilo de interfaz (NASM) llama a las funciones `fv_*`. La lectura y el
//! escalado ocurren en hilos propios; los resultados se publican en una cola y
//! solo el hilo de interfaz los incorpora, de modo que ningún búfer se libera
//! mientras Cairo lo está pintando.

mod decode;
mod ffi;
mod format;
mod pixels;
mod raw;
mod sandbox;
mod state;

pub use ffi::*;
pub use format::Kind;
pub use pixels::Pixels;

/// Expuesto para las pruebas de integración del crate.
pub fn decode_path(path: &std::path::Path) -> Result<decode::Decoded, decode::Failure> {
    decode::decode_path(path)
}
pub use decode::{Decoded, Failure};
