#!/usr/bin/env python3
"""Medición visual en Linux x86-64. Uso: python3 tests/bench.py build/faro [--sin-gl]

Requiere Xvfb, xauth, dbus-run-session, xdotool, Pillow y Tesseract con spa.
Tres procesos nuevos por tamaño, alternados, con cachés del SO sin vaciar.
El reloj monotónico incluye el lanzamiento del ELF o del xdotool de la tecla.
Muestrea la cuadrícula cada ~2 ms. El tiempo termina al observar los iconos
esperados. Después se verifica por OCR el total de la barra de estado.
RSS y PSS de Faro proceden de smaps_rollup, antes de navegar. Las pruebas
usan archivos vacíos en /tmp, Cairo y X11 sin compositor. No miden Wayland,
la GPU, el disco en frío ni el tiempo de pintado de filas fuera de pantalla.
El control --sin-gl añade GDK_DISABLE=gl,vulkan únicamente en la sesión aislada.
"""
import ctypes as C
import hashlib
import io
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageOps


class XImage(C.Structure):
    # Prefijo de XImage para Xvfb de 24 bits, píxeles BGRX en x86-64.
    _fields_ = [(key, C.c_int) for key in ("width", "height", "xoffset", "format")]
    _fields_ += [("data", C.c_void_p)]


class Screen:
    def __init__(self):
        self.lib = lib = C.CDLL("libX11.so.6")
        lib.XOpenDisplay.restype = C.c_void_p
        self.display = C.c_void_p(lib.XOpenDisplay(None))
        if not self.display:
            raise RuntimeError("No se pudo abrir Xvfb")
        lib.XDefaultRootWindow.restype = C.c_ulong
        self.root = C.c_ulong(lib.XDefaultRootWindow(self.display))
        lib.XGetImage.restype = C.POINTER(XImage)

    def read(self, x, y, w, h):
        image = self.lib.XGetImage(self.display, self.root, x, y, w, h, C.c_ulong(-1), 2)
        try:
            return C.string_at(image.contents.data, w * h * 4)
        finally:
            self.lib.XDestroyImage(image)

    def icons(self):
        # Trazos de text.svg (#18588b) e image.svg (#0b655e), dos primeras celdas.
        region = self.read(265, 150, 225, 150)
        return region.count(b"\x8b\x58\x18") > 200, region.count(b"\x5e\x65\x0b") > 100

    def wait(self, proc, expected, start):
        while time.monotonic() - start < 10:
            if self.icons() == expected:
                return round((time.monotonic() - start) * 1000, 2)
            if proc.poll() is not None:
                raise RuntimeError(f"Faro terminó con código {proc.returncode}")
            time.sleep(0.002)
        raise TimeoutError(f"Iconos esperados {expected}, observados {self.icons()}")

    def verify_count(self, expected):
        raw = self.read(243, 704, 195, 32)
        image = Image.frombytes("RGB", (195, 32), raw, "raw", "BGRX")
        image = ImageOps.autocontrast(ImageOps.invert(image.convert("L"))).resize((780, 128))
        stream = io.BytesIO()
        image.save(stream, format="PPM")
        result = subprocess.check_output(
            ["tesseract", "stdin", "stdout", "--psm", "7", "-l", "spa"],
            input=stream.getvalue(), timeout=5,
        ).decode().strip()
        if result != expected:
            raise AssertionError(f"Contador esperado {expected!r}, observado {result!r}")


def xdo(*args):
    return subprocess.check_output(["xdotool", *args], text=True, timeout=4).strip()


def address(folder):
    xdo("key", "ctrl+l", "ctrl+a")
    xdo("type", "--delay", "2", "--", str(folder))
    time.sleep(0.08)


def memory(pid):
    values = Path(f"/proc/{pid}/smaps_rollup").read_text().splitlines()
    return {k[:-1].lower() + "_MiB": round(int(v) / 1024, 2)
            for k, v, *_ in map(str.split, values) if k in ("Rss:", "Pss:")}


def trial(binary, digest, screen, folder, control):
    text, picture = (True, False), (False, True)
    if screen.icons() != (False, False):
        raise RuntimeError("Quedó contenido visible de la prueba anterior")
    start = time.monotonic()
    proc = subprocess.Popen([binary, folder], stdout=subprocess.DEVNULL)
    try:
        launch = screen.wait(proc, text, start)
        if hashlib.sha256(Path(f"/proc/{proc.pid}/exe").read_bytes()).hexdigest() != digest:
            raise RuntimeError("Cambió el ejecutable medido")
        win = xdo("search", "--onlyvisible", "--pid", str(proc.pid)).splitlines()[0]
        xdo("windowfocus", "--sync", win)
        time.sleep(0.8)
        samples = []
        for _ in range(3):
            samples.append(memory(proc.pid))
            time.sleep(0.1)
        screen.verify_count(folder.name + " elementos")

        # El control impide atribuir a la navegación un dibujo de la vista inicial.
        address(control)
        xdo("key", "Return")
        screen.wait(proc, picture, time.monotonic())
        address(folder)
        if screen.icons() != picture:
            raise AssertionError("Control inválido antes de pulsar Intro")
        start = time.monotonic()
        xdo("key", "--delay", "0", "Return")
        navigate = screen.wait(proc, text, start)
        time.sleep(0.15)
        screen.verify_count(folder.name + " elementos")

        xdo("key", "ctrl+f")
        time.sleep(0.2)
        if screen.icons() != text:
            raise AssertionError("Control inválido antes de filtrar")
        start = time.monotonic()
        xdo("key", "--delay", "0", "z")
        filtering = screen.wait(proc, picture, start)
        time.sleep(0.12)
        screen.verify_count("1 coincidencia")
        xdo("key", "ctrl+q")
        if proc.wait(timeout=5):
            raise RuntimeError("Error al cerrar Faro")
        return {"inicio_ms": launch, "intro_ms": navigate, "filtro_ms": filtering,
                **{key: statistics.median(s[key] for s in samples) for key in samples[0]}}
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=5)


def benchmark(binary):
    root = Path.cwd()
    if not (root.name.startswith("faro-bench-") and Path.home() == root / "home"
            and Path(os.environ["XAUTHORITY"]).is_relative_to(root)):
        raise RuntimeError("Se requiere una sesión Xvfb aislada")
    digest = hashlib.sha256(binary.read_bytes()).hexdigest()
    print("SHA-256", digest, flush=True)
    print("Xvfb Cairo, GDK_DISABLE =", os.environ.get("GDK_DISABLE", "(sin configurar)"), flush=True)
    screen = Screen()
    control = root / "control"
    control.mkdir()
    (control / "control.png").touch()
    cases = {}
    for amount in (100, 10000):
        folder = root / str(amount)
        folder.mkdir()
        for i in range(amount - 1):
            (folder / f"{i:05d}.txt").touch()
        (folder / "zzz.png").touch()
        cases[folder] = []
    for repeat in range(3):
        for folder, rows in cases.items():
            row = trial(binary, digest, screen, folder, control)
            print(folder.name, repeat + 1, json.dumps(row), flush=True)
            rows.append(row)
    for folder, rows in cases.items():
        print(folder.name, "medianas", json.dumps({
            key: statistics.median(row[key] for row in rows) for key in rows[0]
        }))


def isolated(binary, disable_gl):
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="faro-bench-") as tmp:
        root = Path(tmp)
        env = {
            "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "GTK_A11Y": "none",
            "GDK_BACKEND": "x11", "GSK_RENDERER": "cairo", "GDK_DEBUG": "no-portals",
            "GSETTINGS_BACKEND": "memory", "GIO_USE_VFS": "local", "LIBGL_ALWAYS_SOFTWARE": "1",
        }
        if disable_gl:
            env["GDK_DISABLE"] = "gl,vulkan"
        for key in ("HOME", "TMPDIR", "XDG_RUNTIME_DIR", "XDG_DATA_HOME",
                    "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
            path = root / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        subprocess.run([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24",
            "dbus-run-session", "--", sys.executable, "-B", str(Path(__file__).resolve()),
            str(binary), "--isolated",
        ], env=env, cwd=root, timeout=120, check=True)


if __name__ == "__main__":
    if len(sys.argv) == 2 or (len(sys.argv) == 3 and sys.argv[-1] == "--sin-gl"):
        isolated(Path(sys.argv[1]).resolve(strict=True), len(sys.argv) == 3)
    elif len(sys.argv) == 3 and sys.argv[-1] == "--isolated":
        benchmark(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 tests/bench.py build/faro [--sin-gl]")
