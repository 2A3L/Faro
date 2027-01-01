//! Estado del visor. Solo el hilo de interfaz toca `Viewer`; los trabajadores
//! reciben copias de la clave y, como mucho, una referencia compartida a la
//! imagen completa para reescalarla.

use std::collections::{HashMap, VecDeque};
use std::borrow::Cow;
use std::ffi::{CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

use crate::decode::{self, Decoded, Failure, Frame};
use crate::pixels::Pixels;

const WORKERS: usize = 2;
const KEEP_ENTRIES: usize = 8;
/// Bytes que pueden ocupar las imágenes ya vistas que no son la actual ni sus vecinas.
const KEEP_BYTES: usize = 128 * 1024 * 1024;
const MIN_ZOOM: f64 = 0.02;
const MAX_ZOOM: f64 = 16.0;
const STEP: f64 = 1.25;

#[derive(Clone, PartialEq, Eq, Hash, Debug)]
pub struct Key {
    pub base: CString,
    pub name: CString,
    pub size: i64,
    pub mtime: i64,
}

#[derive(Clone)]
pub enum Full {
    Still(Arc<Pixels>),
    Animation(Arc<Vec<Frame>>),
}

struct Job {
    key: Key,
    ticket: u64,
    generation: u64,
    /// Escala pedida; `None` ajusta la imagen a `fit_box`.
    scale: Option<f64>,
    fit_box: (u32, u32),
    keep_full: bool,
    source: Option<Arc<Pixels>>,
}

struct Product {
    dims: (u32, u32),
    scaled: Option<(Arc<Pixels>, f64)>,
    full: Option<Full>,
}

struct Done {
    key: Key,
    ticket: u64,
    result: Result<Product, Failure>,
}

#[derive(Default)]
struct Queue {
    jobs: VecDeque<Job>,
    done: Vec<Done>,
    started: usize,
    /// Cambia al cerrar el visor: los resultados de antes se descartan.
    generation: u64,
    #[cfg(test)]
    submitted: u64,
}

struct Pool {
    queue: Mutex<Queue>,
    ready: Condvar,
}

fn pool() -> &'static Pool {
    static POOL: OnceLock<Pool> = OnceLock::new();
    POOL.get_or_init(|| Pool { queue: Mutex::new(Queue::default()), ready: Condvar::new() })
}

fn lock() -> std::sync::MutexGuard<'static, Queue> {
    pool().queue.lock().unwrap_or_else(|e| e.into_inner())
}

fn submit(mut job: Job, urgent: bool) {
    let mut queue = lock();
    job.generation = queue.generation;
    #[cfg(test)]
    {
        queue.submitted += 1;
    }
    queue.jobs.retain(|j| j.key != job.key);
    if urgent {
        queue.jobs.push_front(job);
    } else {
        queue.jobs.push_back(job);
    }
    while queue.started < WORKERS {
        queue.started += 1;
        let spawned = std::thread::Builder::new().name("faro-visor".into()).spawn(worker);
        if spawned.is_err() {
            queue.started -= 1;
            break;
        }
    }
    drop(queue);
    pool().ready.notify_one();
}

/// Una imagen vecina que pasa a ser la actual adelanta a las demás.
fn promote(key: &Key) {
    let mut queue = lock();
    if let Some(position) = queue.jobs.iter().position(|j| &j.key == key) {
        if position > 0 {
            let job = queue.jobs.remove(position).unwrap();
            queue.jobs.push_front(job);
        }
    }
}

fn worker() {
    loop {
        let job = {
            let mut queue = lock();
            loop {
                if let Some(job) = queue.jobs.pop_front() {
                    break job;
                }
                queue = pool().ready.wait(queue).unwrap_or_else(|e| e.into_inner());
            }
        };
        let result = catch_unwind(AssertUnwindSafe(|| run(&job))).unwrap_or(Err(Failure::Corrupt));
        let mut queue = lock();
        if queue.generation == job.generation {
            queue.done.push(Done { key: job.key, ticket: job.ticket, result });
            drop(queue);
            crate::ffi::wake();
        } else {
            // El visor se cerró mientras tanto: se libera aquí, fuera del cerrojo.
            drop(queue);
            drop(result);
        }
    }
}

pub fn fit_scale(dims: (u32, u32), area: (u32, u32)) -> f64 {
    let (w, h) = (dims.0.max(1) as f64, dims.1.max(1) as f64);
    (area.0.max(1) as f64 / w).min(area.1.max(1) as f64 / h).min(1.0)
}

/// Devuelve la copia reducida con la escala pedida, no la obtenida: el
/// redondeo de un lado muy corto no debe parecer otra petición pendiente.
/// El dibujo calcula la proporción real de cada eje con las dimensiones.
fn shrink(full: &Arc<Pixels>, scale: f64) -> Result<(Arc<Pixels>, f64), Failure> {
    if scale >= 0.999 {
        return Ok((full.clone(), 1.0));
    }
    match full.scaled(scale) {
        Some(small) => Ok((Arc::new(small), scale)),
        // Una imagen diminuta no se reduce más: el original cumple la petición.
        None => Ok((full.clone(), scale)),
    }
}

fn run(job: &Job) -> Result<Product, Failure> {
    if let Some(source) = &job.source {
        let scaled = shrink(source, job.scale.unwrap_or(1.0))?;
        return Ok(Product { dims: (source.width, source.height), scaled: Some(scaled), full: None });
    }
    let file = decode::open_beneath(&job.key.base, &job.key.name)?;
    let len = decode::check_identity(&file, Some(job.key.size), Some(job.key.mtime))?;
    let decoded = decode::decode_file(file, len, crate::format::classify(job.key.name.to_bytes()))?;
    let dims = decoded.dimensions();
    Ok(match decoded {
        Decoded::Animation(frames) => Product { dims, scaled: None, full: Some(Full::Animation(Arc::new(frames))) },
        Decoded::Still(pixels) => {
            let full = Arc::new(pixels);
            let scale = job.scale.unwrap_or_else(|| fit_scale(dims, job.fit_box));
            let scaled = shrink(&full, scale)?;
            let keep = job.keep_full || Arc::ptr_eq(&scaled.0, &full);
            Product { dims, scaled: Some(scaled), full: keep.then_some(Full::Still(full)) }
        }
    })
}

#[derive(Default)]
struct Entry {
    dims: Option<(u32, u32)>,
    scaled: Option<(Arc<Pixels>, f64)>,
    full: Option<Full>,
    error: Option<Failure>,
    /// Billete y escala del trabajo encolado o en curso.
    pending: Option<(u64, f64)>,
    accepted: u64,
    used: u64,
}

impl Entry {
    fn bytes(&self) -> usize {
        let scaled = self.scaled.as_ref().map_or(0, |(p, _)| p.bytes());
        let full = match &self.full {
            Some(Full::Still(p)) if !self.scaled.as_ref().is_some_and(|(s, _)| Arc::ptr_eq(s, p)) => p.bytes(),
            Some(Full::Animation(list)) => list.iter().map(|f| f.pixels.bytes()).sum(),
            _ => 0,
        };
        scaled + full
    }

    fn still(&self) -> Option<&Arc<Pixels>> {
        match &self.full {
            Some(Full::Still(p)) => Some(p),
            _ => None,
        }
    }
}

#[derive(Clone, Copy, Default, PartialEq)]
pub struct Area {
    pub x: f64,
    pub y: f64,
    pub w: f64,
    pub h: f64,
}

pub struct Viewer {
    entries: HashMap<Key, Entry>,
    current: Option<Key>,
    neighbors: [Option<Key>; 2],
    rotation: u8,
    /// Píxeles del dispositivo por píxel de la imagen. `None` ajusta a la vista.
    zoom: Option<f64>,
    /// Centro visible en coordenadas de la imagen girada.
    center: (f64, f64),
    area: Area,
    device: f64,
    started: Instant,
    clock: u64,
    ticket: u64,
    /// Prestado en los textos fijos, para conservar su dirección en tr_strings.
    pub caption: Cow<'static, CStr>,
}

pub enum Paint<'a> {
    Nothing,
    Error,
    Image {
        pixels: &'a Pixels,
        /// Dimensiones originales, sin girar.
        dims: (u32, u32),
        /// Píxeles de la fuente por píxel de la imagen original.
        source_scale: f64,
        zoom: f64,
        rotation: u8,
        origin: (f64, f64),
        area: Area,
        device: f64,
        next_frame: Option<Instant>,
    },
}

impl Default for Viewer {
    fn default() -> Self {
        Viewer {
            entries: HashMap::new(),
            current: None,
            neighbors: [None, None],
            rotation: 0,
            zoom: None,
            center: (0.0, 0.0),
            area: Area::default(),
            device: 1.0,
            started: Instant::now(),
            clock: 0,
            ticket: 0,
            caption: Cow::default(),
        }
    }
}

fn rotated(dims: (u32, u32), rotation: u8) -> (u32, u32) {
    if rotation % 2 == 1 { (dims.1, dims.0) } else { dims }
}

impl Viewer {
    fn device_area(&self) -> (u32, u32) {
        (((self.area.w * self.device).round().max(1.0)) as u32, ((self.area.h * self.device).round().max(1.0)) as u32)
    }

    /// Caja para ajustar la imagen sin girar.
    fn fit_box(&self, rotation: u8) -> (u32, u32) {
        let (w, h) = self.device_area();
        if rotation % 2 == 1 { (h, w) } else { (w, h) }
    }

    pub fn show(&mut self, current: Option<Key>, previous: Option<Key>, next: Option<Key>) {
        if current != self.current {
            self.current = current;
            self.rotation = 0;
            self.zoom = None;
            self.started = Instant::now();
            // Un fallo pasajero se reintenta al volver a la imagen.
            if let Some(entry) = self.current.as_ref().and_then(|k| self.entries.get_mut(k)) {
                if matches!(entry.error, Some(Failure::Timeout | Failure::Memory)) {
                    entry.error = None;
                }
            }
        }
        self.neighbors = [previous, next];
        self.collect();
        self.clock += 1;
        let wanted: Vec<Key> = self.wanted().cloned().collect();
        for key in &wanted {
            self.entries.entry(key.clone()).or_default().used = self.clock;
        }
        // Los trabajos que ya nadie espera salen de la cola sin ejecutarse.
        let mut dropped = Vec::new();
        lock().jobs.retain(|job| {
            let keep = wanted.contains(&job.key);
            if !keep {
                dropped.push(job.key.clone());
            }
            keep
        });
        for key in dropped {
            if let Some(entry) = self.entries.get_mut(&key) {
                entry.pending = None;
            }
        }
        self.trim(&wanted);
        if self.area.w > 0.0 {
            self.schedule();
        }
    }

    /// Solo la imagen actual conserva la resolución completa. Las demás se
    /// quedan como mucho con la copia ajustada a la ventana, y las que ya no
    /// son vecinas comparten un presupuesto de entradas y de bytes.
    fn trim(&mut self, wanted: &[Key]) {
        let current = self.current.clone();
        let (bw, bh) = self.fit_box(0);
        let fit_pixels = (bw.max(bh) as u64).pow(2) * 5 / 4;
        let known_area = self.area.w > 0.0;
        for (key, entry) in self.entries.iter_mut() {
            if Some(key) == current.as_ref() {
                continue;
            }
            if matches!(entry.full, Some(Full::Still(_))) {
                entry.full = None;
            }
            // Una copia ampliada (o el original visto al 100 %) vuelve a leerse ajustada.
            let oversized = entry.scaled.as_ref().is_some_and(|(p, _)| p.width as u64 * p.height as u64 > fit_pixels);
            if known_area && oversized {
                entry.scaled = None;
            }
            if !wanted.contains(key) && matches!(entry.full, Some(Full::Animation(_))) {
                entry.full = None;
                entry.dims = None;
            }
        }
        let mut ages: Vec<(u64, usize, Key)> = self
            .entries
            .iter()
            .filter(|(k, _)| !wanted.contains(k))
            .map(|(k, e)| (e.used, e.bytes(), k.clone()))
            .collect();
        ages.sort_by_key(|(used, _, _)| *used);
        let mut count = self.entries.len();
        let mut bytes: usize = ages.iter().map(|(_, b, _)| b).sum();
        for (_, size, key) in ages {
            if count <= KEEP_ENTRIES && bytes <= KEEP_BYTES {
                break;
            }
            self.entries.remove(&key);
            count -= 1;
            bytes -= size;
        }
    }

    fn wanted(&self) -> impl Iterator<Item = &Key> {
        self.current.iter().chain(self.neighbors.iter().flatten())
    }

    pub fn close(&mut self) {
        let mut queue = lock();
        queue.jobs.clear();
        queue.generation += 1;
        let stale = std::mem::take(&mut queue.done);
        drop(queue);
        drop(stale);
        *self = Viewer::default();
    }

    fn collect(&mut self) {
        let done = std::mem::take(&mut lock().done);
        for done in done {
            let Some(entry) = self.entries.get_mut(&done.key) else { continue };
            if entry.pending.is_some_and(|(t, _)| t == done.ticket) {
                entry.pending = None;
            }
            if done.ticket < entry.accepted {
                continue;
            }
            entry.accepted = done.ticket;
            match done.result {
                Err(failure) => entry.error = Some(failure),
                Ok(product) => {
                    entry.error = None;
                    entry.dims = Some(product.dims);
                    if let Some(scaled) = product.scaled {
                        entry.scaled = Some(scaled);
                    }
                    if let Some(full) = product.full {
                        entry.full = Some(full);
                    }
                }
            }
        }
    }

    fn next_ticket(&mut self) -> u64 {
        self.ticket += 1;
        self.ticket
    }

    fn fit_zoom(&self, dims: (u32, u32)) -> f64 {
        fit_scale(rotated(dims, self.rotation), self.device_area())
    }

    fn schedule(&mut self) {
        if let Some(key) = self.current.clone() {
            self.schedule_current(&key);
        }
        for key in self.neighbors.clone().into_iter().flatten() {
            let fit_box = self.fit_box(0);
            let ticket = self.next_ticket();
            let entry = self.entries.entry(key.clone()).or_default();
            let empty = entry.scaled.is_none() && entry.full.is_none();
            if empty && entry.error.is_none() && entry.pending.is_none() {
                entry.pending = Some((ticket, 0.0));
                submit(Job { key, ticket, generation: 0, scale: None, fit_box, keep_full: false, source: None }, false);
            }
        }
    }

    fn schedule_current(&mut self, key: &Key) {
        let fit_box = self.fit_box(self.rotation);
        let zoom = self.zoom;
        let rotation = self.rotation;
        let area = self.device_area();
        let ticket = self.next_ticket();
        let entry = self.entries.entry(key.clone()).or_default();
        if entry.error.is_some() || matches!(entry.full, Some(Full::Animation(_))) {
            return;
        }
        let Some(dims) = entry.dims else {
            if entry.pending.is_none() {
                entry.pending = Some((ticket, 0.0));
                submit(Job { key: key.clone(), ticket, generation: 0, scale: None, fit_box, keep_full: false, source: None }, true);
            } else {
                promote(key);
            }
            return;
        };
        let want = zoom.unwrap_or_else(|| fit_scale(rotated(dims, rotation), area)).min(1.0);
        let close = |s: f64| (s - want).abs() <= want * 0.02;
        let satisfied = if want >= 0.999 {
            entry.still().is_some() || entry.scaled.as_ref().is_some_and(|(_, s)| *s >= 0.999)
        } else {
            entry.scaled.as_ref().is_some_and(|(_, s)| close(*s))
        };
        if satisfied || entry.pending.is_some_and(|(_, s)| close(s) || (want >= 0.999 && s >= 0.999)) {
            return;
        }
        let job = match (want >= 0.999, entry.still().cloned()) {
            (true, _) => Job { key: key.clone(), ticket, generation: 0, scale: Some(1.0), fit_box, keep_full: true, source: None },
            (false, Some(full)) => Job { key: key.clone(), ticket, generation: 0, scale: Some(want), fit_box, keep_full: false, source: Some(full) },
            // A partir de la segunda escala se conserva el original para no volver a leerlo.
            (false, None) => {
                Job { key: key.clone(), ticket, generation: 0, scale: Some(want), fit_box, keep_full: entry.scaled.is_some(), source: None }
            }
        };
        entry.pending = Some((ticket, job.scale.unwrap_or(want)));
        submit(job, true);
    }

    pub fn set_area(&mut self, area: Area, device: f64) {
        if area != self.area || device != self.device {
            self.area = area;
            self.device = device;
        }
    }

    /// Prepara el dibujo del fotograma. Devuelve qué pintar y fija el rótulo.
    pub fn paint(&mut self, size_label: impl Fn(i64) -> String) -> Paint<'_> {
        self.collect();
        self.schedule();
        let Some(key) = self.current.clone() else {
            self.caption = Cow::default();
            return Paint::Nothing;
        };
        let rotation = self.rotation;
        let area = self.area;
        let device = self.device;
        let device_area = self.device_area();
        let Some(entry) = self.entries.get(&key) else { return Paint::Nothing };
        if let Some(failure) = entry.error {
            self.caption = Cow::Borrowed(failure.message());
            return Paint::Error;
        }
        let Some(dims) = entry.dims else {
            self.caption = Cow::Borrowed(ui!("Cargando…"));
            return Paint::Nothing;
        };
        let (rw, rh) = rotated(dims, rotation);
        let fit = fit_scale((rw, rh), device_area);
        let zoom = self.zoom.unwrap_or(fit);
        // Centro acotado: la imagen no se separa del borde al desplazarla.
        let k = zoom / device;
        let clamp = |c: f64, extent: u32, view: f64| {
            let half = view / 2.0 / k;
            if extent as f64 <= 2.0 * half { extent as f64 / 2.0 } else { c.clamp(half, extent as f64 - half) }
        };
        let center = match self.zoom {
            None => (rw as f64 / 2.0, rh as f64 / 2.0),
            Some(_) => (clamp(self.center.0, rw, area.w), clamp(self.center.1, rh, area.h)),
        };
        self.center = center;
        let origin = (area.x + area.w / 2.0 - center.0 * k, area.y + area.h / 2.0 - center.1 * k);

        let mut frames = 0;
        let mut next_frame = None;
        let (pixels, source_scale): (&Pixels, f64) = match &entry.full {
            Some(Full::Animation(list)) => {
                frames = list.len();
                let total: Duration = list.iter().map(|f| f.delay).sum();
                let elapsed = self.started.elapsed();
                let cycles = elapsed.as_nanos() / total.as_nanos().max(1);
                let mut at = Duration::from_nanos((elapsed.as_nanos() % total.as_nanos().max(1)) as u64);
                let mut index = 0;
                let mut end = Duration::ZERO;
                for (i, f) in list.iter().enumerate() {
                    end += f.delay;
                    if at < f.delay {
                        index = i;
                        break;
                    }
                    at -= f.delay;
                }
                let base = self.started + total.mul_f64(cycles as f64);
                next_frame = Some(base + end);
                (&list[index].pixels, 1.0)
            }
            _ => {
                let want = zoom.min(1.0);
                let still = entry.still();
                let scaled = entry.scaled.as_ref();
                let exact_scaled = scaled.filter(|(_, s)| (s - want).abs() <= want * 0.02 || (want >= 0.999 && *s >= 0.999));
                match (exact_scaled, still, scaled) {
                    (Some((p, s)), _, _) if zoom < 0.999 || *s >= 0.999 => (p.as_ref(), *s),
                    (_, Some(full), _) => (full.as_ref(), 1.0),
                    (_, None, Some((p, s))) => (p.as_ref(), *s),
                    _ => {
                        self.caption = Cow::Borrowed(ui!("Cargando…"));
                        return Paint::Nothing;
                    }
                }
            }
        };
        let mut caption = format!("{} × {}  ·  {}  ·  {} %", dims.0, dims.1, size_label(key.size), (zoom * 100.0).round() as i64);
        if frames > 1 {
            let word = crate::tr(ui!("fotogramas")).to_string_lossy();
            caption.push_str(&format!("  ·  {frames} {word}"));
        }
        self.caption = Cow::Owned(CString::new(caption).unwrap_or_default());
        Paint::Image { pixels, dims, source_scale, zoom, rotation, origin, area, device, next_frame }
    }

    fn view_state(&self) -> Option<((u32, u32), f64, f64)> {
        let key = self.current.as_ref()?;
        let dims = rotated(self.entries.get(key)?.dims?, self.rotation);
        let fit = self.fit_zoom(self.entries.get(key)?.dims?);
        Some((dims, fit, self.zoom.unwrap_or(fit)))
    }

    fn zoom_to(&mut self, target: f64, point: Option<(f64, f64)>) {
        let Some((dims, fit, zoom)) = self.view_state() else { return };
        let target = target.clamp((fit / 4.0).max(MIN_ZOOM).min(fit), MAX_ZOOM.max(fit));
        let center = if self.zoom.is_some() { self.center } else { (dims.0 as f64 / 2.0, dims.1 as f64 / 2.0) };
        let middle = (self.area.x + self.area.w / 2.0, self.area.y + self.area.h / 2.0);
        let (px, py) = point.unwrap_or(middle);
        let old_k = zoom / self.device;
        let new_k = target / self.device;
        let ix = center.0 + (px - middle.0) / old_k;
        let iy = center.1 + (py - middle.1) / old_k;
        if (target - fit).abs() < 1e-9 {
            self.zoom = None;
        } else {
            self.zoom = Some(target);
            self.center = (ix - (px - middle.0) / new_k, iy - (py - middle.1) / new_k);
        }
        self.schedule();
    }

    pub fn zoom_step(&mut self, direction: i32, point: Option<(f64, f64)>) {
        let Some((_, fit, zoom)) = self.view_state() else { return };
        let mut target = if direction > 0 { zoom * STEP } else { zoom / STEP };
        // Detenerse en el tamaño real y en el ajuste al cruzarlos.
        for stop in [1.0, fit] {
            if (zoom < stop - 1e-9 && target > stop) || (zoom > stop + 1e-9 && target < stop) {
                target = stop;
            }
        }
        self.zoom_to(target, point);
    }

    pub fn fit(&mut self) {
        self.zoom = None;
        self.schedule();
    }

    pub fn actual(&mut self, point: Option<(f64, f64)>) {
        self.zoom_to(1.0, point);
        if self.zoom.is_none() {
            // La imagen ya cabe a tamaño real: el ajuste y el 100 % coinciden.
            self.schedule();
        }
    }

    pub fn toggle(&mut self, point: Option<(f64, f64)>) {
        match self.view_state() {
            Some((_, _, zoom)) if self.zoom.is_some() || (zoom - 1.0).abs() < 1e-9 => self.fit(),
            Some(_) => self.actual(point),
            None => {}
        }
    }

    pub fn rotate(&mut self, clockwise: bool) {
        self.rotation = (self.rotation + if clockwise { 1 } else { 3 }) % 4;
        self.zoom = None;
        self.schedule();
    }

    pub fn pan(&mut self, dx: f64, dy: f64) {
        if let Some(zoom) = self.zoom {
            let k = zoom / self.device;
            self.center.0 -= dx / k;
            self.center.1 -= dy / k;
        }
    }

    pub fn can_pan(&self) -> bool {
        let Some((dims, _, zoom)) = self.view_state() else { return false };
        let k = zoom / self.device;
        dims.0 as f64 * k > self.area.w + 0.5 || dims.1 as f64 * k > self.area.h + 0.5
    }

    pub fn zoom_percent(&self) -> i32 {
        self.view_state().map_or(0, |(_, _, z)| (z * 100.0).round() as i32)
    }
}

pub fn key_from(base: &CStr, name: &CStr, size: i64, mtime: i64) -> Key {
    Key { base: base.to_owned(), name: name.to_owned(), size, mtime }
}


#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::ffi::OsStrExt;
    use std::os::unix::fs::MetadataExt;
    use std::path::Path;

    fn fixture(dir: &Path, name: &str, w: u32, h: u32) -> Key {
        let path = dir.join(name);
        image::RgbImage::from_pixel(w, h, image::Rgb([200, 40, 40])).save(&path).unwrap();
        let meta = std::fs::metadata(&path).unwrap();
        let base = CString::new(dir.as_os_str().as_bytes()).unwrap();
        key_from(&base, &CString::new(name).unwrap(), meta.len() as i64, meta.mtime())
    }

    fn submitted() -> u64 {
        lock().submitted
    }

    /// Pinta como lo haría la interfaz hasta que no queda trabajo.
    fn settle(viewer: &mut Viewer) {
        for _ in 0..400 {
            let _ = viewer.paint(|_| String::new());
            let idle = lock().jobs.is_empty() && viewer.entries.values().all(|e| e.pending.is_none());
            if idle {
                return;
            }
            std::thread::sleep(Duration::from_millis(5));
        }
        panic!("el visor no terminó sus trabajos");
    }

    // Una sola prueba: la cola de trabajos es global.
    #[test]
    fn bounded_work_and_memory() {
        let dir = std::env::temp_dir().join(format!("faro-visor-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let narrow = fixture(&dir, "estrecha.png", 60, 10_000);
        let large = fixture(&dir, "grande.png", 3000, 2000);
        let small = fixture(&dir, "pequeña.png", 300, 200);

        let mut viewer = Viewer::default();
        viewer.set_area(Area { x: 0.0, y: 0.0, w: 1000.0, h: 1080.0 }, 1.0);
        // Un lado ajustado de 6 px no debe pedir otra escala en cada fotograma.
        viewer.show(Some(narrow.clone()), None, None);
        settle(&mut viewer);
        let after_load = submitted();
        for _ in 0..50 {
            let _ = viewer.paint(|_| String::new());
            std::thread::sleep(Duration::from_millis(2));
        }
        assert_eq!(submitted(), after_load, "reescalado repetido de una imagen estrecha");
        assert!(matches!(viewer.paint(|_| String::new()), Paint::Image { .. }));

        // Alejar una imagen de 2×2 tampoco puede pedir otra escala sin fin.
        let tiny = fixture(&dir, "diminuta.png", 2, 2);
        viewer.show(Some(tiny.clone()), None, None);
        settle(&mut viewer);
        viewer.zoom_step(-1, None);
        settle(&mut viewer);
        let zoomed = submitted();
        for _ in 0..50 {
            let _ = viewer.paint(|_| String::new());
            std::thread::sleep(Duration::from_millis(2));
        }
        assert_eq!(submitted(), zoomed, "reescalado repetido de una imagen diminuta");

        // Al 100 % la imagen actual guarda el original; al dejarla, solo la copia ajustada.
        viewer.show(Some(large.clone()), None, None);
        settle(&mut viewer);
        viewer.actual(None);
        settle(&mut viewer);
        assert!(viewer.entries[&large].still().is_some(), "el 100 % necesita el original");
        viewer.show(Some(small.clone()), Some(large.clone()), None);
        settle(&mut viewer);
        let kept = viewer.entries.get(&large).map_or(0, Entry::bytes);
        assert!(kept > 0 && kept < 3000 * 2000 * 4 / 2, "la vecina conserva {kept} bytes");

        // Cerrar descarta lo pendiente y lo que llegue después.
        viewer.show(Some(large.clone()), Some(narrow.clone()), Some(small.clone()));
        viewer.close();
        std::thread::sleep(Duration::from_millis(300));
        assert!(lock().done.is_empty(), "resultados retenidos tras cerrar");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
