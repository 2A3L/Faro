//! Funciones `fv_*` para el cliente NASM. Todas se llaman desde el hilo de
//! interfaz. Ninguna conserva punteros a `Item` después de volver.

use std::cell::RefCell;
use std::ffi::{c_char, c_int, c_void, CStr};
use std::f64::consts::{FRAC_PI_2, PI};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{Condvar, Mutex, OnceLock};
use std::time::Instant;

use crate::format::{self, MAX_FILE_BYTES};
use crate::pixels::Pixels;
use crate::state::{key_from, Area, Key, Paint, Viewer};
use crate::tr;

/// Copia de `struc Item` en src/light/light.inc.
#[repr(C)]
pub struct Item {
    name: *const c_char,
    label: *const c_char,
    size: i64,
    time: i64,
    mode: u32,
    selected: u32,
    dir: u32,
    padding: u32,
}

#[cfg_attr(test, link(name = "cairo"))]
unsafe extern "C" {
    fn cairo_save(cr: *mut c_void);
    fn cairo_restore(cr: *mut c_void);
    fn cairo_new_path(cr: *mut c_void);
    fn cairo_rectangle(cr: *mut c_void, x: f64, y: f64, w: f64, h: f64);
    fn cairo_clip(cr: *mut c_void);
    fn cairo_translate(cr: *mut c_void, x: f64, y: f64);
    fn cairo_scale(cr: *mut c_void, x: f64, y: f64);
    fn cairo_rotate(cr: *mut c_void, angle: f64);
    fn cairo_set_source(cr: *mut c_void, pattern: *mut c_void);
    fn cairo_set_source_rgb(cr: *mut c_void, r: f64, g: f64, b: f64);
    fn cairo_pattern_create_for_surface(surface: *mut c_void) -> *mut c_void;
    fn cairo_pattern_set_extend(pattern: *mut c_void, extend: c_int);
    fn cairo_pattern_destroy(pattern: *mut c_void);
    fn cairo_image_surface_create_for_data(data: *mut u8, format: c_int, w: c_int, h: c_int, stride: c_int) -> *mut c_void;
    fn cairo_surface_status(surface: *mut c_void) -> c_int;
    fn cairo_surface_destroy(surface: *mut c_void);
    fn cairo_set_source_surface(cr: *mut c_void, surface: *mut c_void, x: f64, y: f64);
    fn cairo_get_source(cr: *mut c_void) -> *mut c_void;
    fn cairo_pattern_set_filter(pattern: *mut c_void, filter: c_int);
    fn cairo_set_operator(cr: *mut c_void, op: c_int);
    fn cairo_fill(cr: *mut c_void);
    fn cairo_user_to_device_distance(cr: *mut c_void, dx: *mut f64, dy: *mut f64);
}

#[cfg_attr(test, link(name = "SDL3"))]
unsafe extern "C" {
    fn SDL_PushEvent(event: *mut c_void) -> bool;
}

const FILTER_GOOD: c_int = 1;
const FILTER_NEAREST: c_int = 3;
const FILTER_BILINEAR: c_int = 4;
const OPERATOR_SOURCE: c_int = 1;
const OPERATOR_OVER: c_int = 2;
const SDL_EVENT_USER: u32 = 0x8000;

thread_local! {
    static VIEWER: RefCell<Viewer> = RefCell::new(Viewer::default());
}

fn with<R>(default: R, f: impl FnOnce(&mut Viewer) -> R) -> R {
    let result = catch_unwind(AssertUnwindSafe(|| VIEWER.with(|v| v.try_borrow_mut().ok().map(|mut v| f(&mut v)))));
    result.ok().flatten().unwrap_or(default)
}

/// Despierta `SDL_WaitEventTimeout` del hilo principal.
/// Falso desde `fv_shutdown`: SDL ya no acepta eventos de otros hilos.
static ALIVE: Mutex<bool> = Mutex::new(true);

pub fn wake() {
    #[repr(C, align(8))]
    struct Event([u8; 128]);
    let mut event = Event([0; 128]);
    event.0[..4].copy_from_slice(&SDL_EVENT_USER.to_ne_bytes());
    // El cerrojo se mantiene durante el envío para que `fv_shutdown` espere.
    let alive = ALIVE.lock().unwrap_or_else(|e| e.into_inner());
    if *alive && cfg!(not(test)) {
        // SAFETY: SDL_Event ocupa 128 bytes; SDL_PushEvent es seguro entre hilos.
        unsafe { SDL_PushEvent(&mut event as *mut Event as *mut c_void) };
    }
}

/// Se llama antes de `SDL_Quit`. Después, los hilos del visor ya no tocan SDL.
#[unsafe(no_mangle)]
pub extern "C" fn fv_shutdown() {
    let _ = catch_unwind(|| {
        *ALIVE.lock().unwrap_or_else(|e| e.into_inner()) = false;
    });
}

struct Timer {
    deadline: Mutex<Option<Instant>>,
    changed: Condvar,
}

fn timer() -> &'static Timer {
    static TIMER: OnceLock<Timer> = OnceLock::new();
    TIMER.get_or_init(|| {
        let _ = std::thread::Builder::new().name("faro-animacion".into()).spawn(|| {
            let timer = timer();
            let mut deadline = timer.deadline.lock().unwrap_or_else(|e| e.into_inner());
            loop {
                match *deadline {
                    None => deadline = timer.changed.wait(deadline).unwrap_or_else(|e| e.into_inner()),
                    Some(at) => {
                        let now = Instant::now();
                        if now >= at {
                            *deadline = None;
                            wake();
                        } else {
                            deadline = timer.changed.wait_timeout(deadline, at - now).unwrap_or_else(|e| e.into_inner()).0;
                        }
                    }
                }
            }
        });
        Timer { deadline: Mutex::new(None), changed: Condvar::new() }
    })
}

fn arm(at: Option<Instant>) {
    let timer = timer();
    let mut deadline = timer.deadline.lock().unwrap_or_else(|e| e.into_inner());
    if *deadline != at {
        *deadline = at;
        timer.changed.notify_one();
    }
}

fn size_label(bytes: i64) -> String {
    let b = bytes.max(0) as f64;
    let (value, unit) = match b {
        b if b < 1e3 => return format!("{bytes} {}", tr(ui!("bytes")).to_string_lossy()),
        b if b < 1e6 => (b / 1e3, "kB"),
        b if b < 1e9 => (b / 1e6, "MB"),
        b => (b / 1e9, "GB"),
    };
    format!("{value:.1} {unit}").replace('.', &decimal_point())
}

/// Separador decimal del locale del proceso, el mismo que usa g_format_size en
/// el resto de Faro.
fn decimal_point() -> String {
    // SAFETY: localeconv devuelve un puntero no nulo a datos estáticos de la
    // libc, válidos hasta el siguiente setlocale; el texto se copia en el acto.
    let point = unsafe { (*libc::localeconv()).decimal_point };
    if point.is_null() {
        return ".".into();
    }
    // SAFETY: decimal_point es una cadena C terminada en NUL.
    let point = unsafe { CStr::from_ptr(point) }.to_string_lossy();
    if point.is_empty() { ".".into() } else { point.into_owned() }
}

/// SAFETY: `item` es nulo o apunta a un `Item` válido durante la llamada.
unsafe fn item_key(base: &CStr, item: *const Item) -> Option<Key> {
    let item = unsafe { item.as_ref()? };
    if item.name.is_null() {
        return None;
    }
    // SAFETY: el modelo garantiza un nombre terminado en NUL.
    Some(key_from(base, unsafe { CStr::from_ptr(item.name) }, item.size, item.time))
}

/// 1 si el visor puede mostrar el elemento: archivo regular, no enlace, con
/// extensión de imagen admitida y dentro del límite de tamaño.
///
/// # Safety
/// `item` es nulo o apunta a un `Item` válido.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_viewable(item: *const Item) -> c_int {
    let Some(item) = (unsafe { item.as_ref() }) else { return 0 };
    if item.name.is_null() || item.dir != 0 || item.mode & 0o170000 != 0o100000 {
        return 0;
    }
    if item.size <= 0 || item.size as u64 > MAX_FILE_BYTES {
        return 0;
    }
    // SAFETY: nombre del modelo terminado en NUL.
    let name = unsafe { CStr::from_ptr(item.name) };
    format::classify(name.to_bytes()).is_some() as c_int
}

/// 1 si el nombre tiene una extensión que el visor admite. La galería lo
/// usa para descartar avisos de archivos que nunca mostraría.
///
/// # Safety
/// `name` es nulo o una cadena terminada en NUL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_image_name(name: *const c_char) -> c_int {
    if name.is_null() {
        return 0;
    }
    // SAFETY: el llamador garantiza una cadena terminada en NUL.
    let name = unsafe { CStr::from_ptr(name) };
    format::classify(name.to_bytes()).is_some() as c_int
}

/// Fija la imagen actual y sus vecinas. Puede llamarse en cada fotograma.
///
/// # Safety
/// `base` es una ruta terminada en NUL. Los `Item` son nulos o válidos.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_show(base: *const c_char, current: *const Item, previous: *const Item, next: *const Item) {
    if base.is_null() {
        return;
    }
    // SAFETY: lo garantiza el llamador.
    let base = unsafe { CStr::from_ptr(base) };
    let keys = unsafe { (item_key(base, current), item_key(base, previous), item_key(base, next)) };
    with((), |v| v.show(keys.0, keys.1, keys.2));
}

/// Libera todas las imágenes y descarta los trabajos pendientes.
#[unsafe(no_mangle)]
pub extern "C" fn fv_close() {
    with((), |v| v.close());
    arm(None);
}

/// Pinta la imagen actual en el rectángulo lógico indicado.
/// 0 mientras carga, 1 pintada, 2 error (el rótulo explica la causa).
///
/// # Safety
/// `cr` es el contexto Cairo del fotograma en curso.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn fv_draw(cr: *mut c_void, x: c_int, y: c_int, w: c_int, h: c_int) -> c_int {
    if cr.is_null() || w <= 0 || h <= 0 {
        return 0;
    }
    let mut dx = 1.0;
    let mut dy = 0.0;
    // SAFETY: `cr` es válido durante la llamada.
    unsafe { cairo_user_to_device_distance(cr, &mut dx, &mut dy) };
    let device = (dx * dx + dy * dy).sqrt().clamp(0.25, 8.0);
    let (code, next) = with((0, None), |viewer| {
        viewer.set_area(Area { x: x as f64, y: y as f64, w: w as f64, h: h as f64 }, device);
        match viewer.paint(size_label) {
            Paint::Nothing => (0, None),
            Paint::Error => (2, None),
            Paint::Image { pixels, dims, source_scale, zoom, rotation, origin, area, device, next_frame } => {
                // SAFETY: los píxeles siguen vivos mientras dure el préstamo de `viewer`.
                unsafe { paint(cr, pixels, dims, source_scale, zoom, rotation, origin, area, device) };
                (1, next_frame)
            }
        }
    });
    arm(next);
    code
}

#[allow(clippy::too_many_arguments)]
unsafe fn paint(
    cr: *mut c_void,
    pixels: &Pixels,
    dims: (u32, u32),
    source_scale: f64,
    zoom: f64,
    rotation: u8,
    origin: (f64, f64),
    area: Area,
    device: f64,
) {
    let k = zoom / device;
    // Alinear al píxel del dispositivo evita difuminar la imagen a escala 1:1.
    let ox = (origin.0 * device).round() / device;
    let oy = (origin.1 * device).round() / device;
    let (pw, ph) = (pixels.width as c_int, pixels.height as c_int);
    unsafe {
        let surface = cairo_image_surface_create_for_data(pixels.data.as_ptr() as *mut u8, 0, pw, ph, pw * 4);
        if cairo_surface_status(surface) != 0 {
            cairo_surface_destroy(surface);
            return;
        }
        cairo_save(cr);
        cairo_new_path(cr);
        cairo_rectangle(cr, area.x, area.y, area.w, area.h);
        cairo_clip(cr);
        if !pixels.opaque {
            checker(cr, dims, rotation, (ox, oy), k);
        }
        cairo_translate(cr, ox, oy);
        cairo_scale(cr, k, k);
        let (w, h) = (dims.0 as f64, dims.1 as f64);
        match rotation {
            1 => {
                cairo_translate(cr, h, 0.0);
                cairo_rotate(cr, FRAC_PI_2);
            }
            2 => {
                cairo_translate(cr, w, h);
                cairo_rotate(cr, PI);
            }
            3 => {
                cairo_translate(cr, 0.0, w);
                cairo_rotate(cr, -FRAC_PI_2);
            }
            _ => {}
        }
        cairo_scale(cr, w / pw as f64, h / ph as f64);
        cairo_set_source_surface(cr, surface, 0.0, 0.0);
        let factor = zoom / source_scale;
        let filter = if (factor - 1.0).abs() < 1e-3 {
            FILTER_NEAREST
        } else if factor > 1.0 {
            if zoom >= 3.0 { FILTER_NEAREST } else { FILTER_BILINEAR }
        } else if factor >= 0.5 {
            FILTER_BILINEAR
        } else {
            FILTER_GOOD
        };
        cairo_pattern_set_filter(cairo_get_source(cr), filter);
        cairo_set_operator(cr, if pixels.opaque { OPERATOR_SOURCE } else { OPERATOR_OVER });
        cairo_new_path(cr);
        cairo_rectangle(cr, 0.0, 0.0, pw as f64, ph as f64);
        cairo_fill(cr);
        cairo_restore(cr);
        cairo_surface_destroy(surface);
    }
}

/// Damero de 8 px de pantalla bajo la imagen, para que el contenido oscuro
/// sobre fondo transparente se distinga del fondo del visor.
unsafe fn checker(cr: *mut c_void, dims: (u32, u32), rotation: u8, origin: (f64, f64), k: f64) {
    const EXTEND_REPEAT: c_int = 1;
    let mut cells = [0u32; 256];
    for (i, cell) in cells.iter_mut().enumerate() {
        let (x, y) = (i % 16 / 8, i / 16 / 8);
        *cell = if (x + y) % 2 == 0 { 0xff5c_5c5c } else { 0xff7a_7a7a };
    }
    let (w, h) = if rotation % 2 == 1 { (dims.1, dims.0) } else { dims };
    unsafe {
        // Cairo solo lee `cells`, que vive hasta el final de la función.
        let surface = cairo_image_surface_create_for_data(cells.as_mut_ptr() as *mut u8, 0, 16, 16, 64);
        let pattern = cairo_pattern_create_for_surface(surface);
        cairo_pattern_set_extend(pattern, EXTEND_REPEAT);
        cairo_pattern_set_filter(pattern, FILTER_NEAREST);
        cairo_set_source(cr, pattern);
        cairo_new_path(cr);
        cairo_rectangle(cr, origin.0, origin.1, w as f64 * k, h as f64 * k);
        cairo_fill(cr);
        // El contexto no debe conservar una fuente que apunta a esta pila.
        cairo_set_source_rgb(cr, 0.0, 0.0, 0.0);
        cairo_pattern_destroy(pattern);
        cairo_surface_destroy(surface);
    }
}

/// Texto para la barra inferior: dimensiones, tamaño y escala, o el error.
/// Válido hasta la siguiente llamada `fv_*`.
#[unsafe(no_mangle)]
pub extern "C" fn fv_caption() -> *const c_char {
    static EMPTY: &CStr = c"";
    with(EMPTY.as_ptr(), |v| v.caption.as_ptr())
}

/// 0 ajustar, 1 tamaño real, 2 girar a la derecha, 3 girar a la izquierda,
/// 4 alternar ajuste y tamaño real, 5 acercar, 6 alejar. `x` o `y`
/// negativos usan el centro de la vista en vez del puntero.
#[unsafe(no_mangle)]
pub extern "C" fn fv_command(command: c_int, x: c_int, y: c_int) {
    let point = (x >= 0 && y >= 0).then_some((x as f64, y as f64));
    with((), |v| match command {
        0 => v.fit(),
        1 => v.actual(point),
        2 => v.rotate(true),
        3 => v.rotate(false),
        4 => v.toggle(point),
        5 => v.zoom_step(1, point),
        6 => v.zoom_step(-1, point),
        _ => {}
    });
}

/// Desplaza la imagen ampliada. Devuelve 1 si se ha movido algo.
#[unsafe(no_mangle)]
pub extern "C" fn fv_pan(dx: c_int, dy: c_int) -> c_int {
    with(0, |v| {
        if !v.can_pan() {
            return 0;
        }
        v.pan(dx as f64, dy as f64);
        1
    })
}

/// 1 si la imagen ampliada sobresale de la vista.
#[unsafe(no_mangle)]
pub extern "C" fn fv_can_pan() -> c_int {
    with(0, |v| v.can_pan() as c_int)
}

/// Escala actual en porcentaje, 0 si aún no se conoce.
#[unsafe(no_mangle)]
pub extern "C" fn fv_zoom_percent() -> c_int {
    with(0, |v| v.zoom_percent())
}

#[cfg(test)]
mod tests {
    use super::*;

    extern "C" fn fake(text: *const c_char) -> *const c_char {
        // SAFETY: `tr` pasa un texto de `ui!`, terminado en NUL.
        match unsafe { CStr::from_ptr(text) }.to_bytes() {
            b"bytes" => c"octets".as_ptr(),
            b"fotogramas" => c"frames".as_ptr(),
            _ => text,
        }
    }

    // Una sola prueba: el traductor es global.
    #[test]
    fn sizes_in_spanish_or_translated() {
        assert_eq!(size_label(512), "512 bytes");
        // Las pruebas corren en el locale C, cuyo separador decimal es el punto.
        assert_eq!(size_label(2_201_107), "2.2 MB");
        assert_eq!(size_label(1500), "1.5 kB");
        assert_eq!(tr(ui!("fotogramas")), c"fotogramas");
        // SAFETY: `fake` devuelve literales estáticos o el puntero recibido.
        unsafe { crate::fv_set_translator(Some(fake)) };
        assert_eq!(size_label(512), "512 octets");
        assert_eq!(tr(ui!("fotogramas")), c"frames");
        // SAFETY: `None` no tiene requisitos.
        unsafe { crate::fv_set_translator(None) };
        assert_eq!(size_label(512), "512 bytes");
    }
}
