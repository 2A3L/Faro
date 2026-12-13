#!/usr/bin/env python3
"""Uso: python3 -B tests/bench_light.py build/faro [build/faro-gtk]

Xvfb 1440×960, SDL3 por software y, opcionalmente, GTK 4 con Cairo y su
control sin GL/Vulkan. Requiere xauth, xdotool, dbus-run-session, Pillow
y Tesseract con español. Cada proceso usa un perfil nuevo y archivos vacíos
en /tmp. No se vacían las cachés del SO. No mide Wayland ni discos en frío.

Cada tiempo incluye lanzar el ELF o el xdotool de la tecla. Se muestrea la
pantalla cada ~2 ms y se compara con recortes calibrados por OCR fuera del
cronómetro. El inicio y la navegación terminan al ver el primer nombre y,
por separado, los dos primeros ordenados con el total exacto. RSS y PSS
son medianas de tres lecturas de smaps_rollup del proceso de la ventana.
"""
import argparse
from contextlib import contextmanager
from hashlib import sha256
import io
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageOps

from bench import Screen, address, memory, xdo


def check(condition, message):
    if not condition:
        raise RuntimeError(message)


def geometry(process):
    windows = xdo("search", "--sync", "--onlyvisible", "--pid", str(process.pid)).splitlines()
    check(len(windows) == 1, f"Ventanas de Faro inesperadas {windows}")
    xdo("windowfocus", "--sync", windows[0])
    fields = xdo("getwindowgeometry", "--shell", windows[0]).splitlines()
    values = dict(field.split("=", 1) for field in fields)
    x, y, w, h = (int(values[key]) for key in ("X", "Y", "WIDTH", "HEIGHT"))
    check(0 <= x <= 1440 - w and 0 <= y <= 960 - h, "Ventana fuera de Xvfb")
    return x, y, w, h


def labels(screen, rect, expected, footer=False):
    """Localiza palabras en la ventana. Conserva los píxeles de cada etiqueta."""
    x, y, w, h = rect
    box = ((x + w // 5, y + h - 42, w // 4, 37) if footer else
           (x + w // 5, y + h // 6, w // 3, h // 3))
    # Conservar el fotograma que recibió el OCR, incluso si la UI cambia mientras lee.
    frame = Image.frombytes("RGBA", box[2:], screen.read(*box), "raw", "BGRA")
    image = ImageOps.autocontrast(ImageOps.invert(frame.convert("L")))
    stream = io.BytesIO()
    image.resize((image.width * 3, image.height * 3)).save(stream, format="PPM")
    output = subprocess.run(
        ["tesseract", "stdin", "stdout", "-l", "spa", "--psm", "7" if footer else "11", "tsv"],
        input=stream.getvalue(), capture_output=True, timeout=5, check=True,
    )
    words = []
    for line in output.stdout.decode().splitlines():
        if line.startswith("5\t"):
            fields = line.split("\t")
            left, top, width, height = map(int, fields[6:10])
            region = (box[0] + left // 3 - 2, box[1] + top // 3 - 2,
                      width // 3 + 5, height // 3 + 5)
            words.append((fields[-1], region))
    seen = [word for word, _ in words]
    if footer:
        check(seen[:len(expected)] == expected, f"Contador esperado {expected}, leído {seen}")
    marks = []
    for name in expected:
        check(seen.count(name) == 1, f"Se esperaba {name} una vez, leído {seen}")
        region = words[seen.index(name)][1]
        left, top = region[0] - box[0], region[1] - box[1]
        patch = frame.crop((left, top, left + region[2], top + region[3]))
        marks.append((region, patch.tobytes("raw", "BGRA")))
    if not footer and len(marks) == 2:
        first, second = (mark[0] for mark in marks)
        check(first[0] < second[0] and abs(first[1] - second[1]) < 4, "Orden de nombres incorrecto")
    return marks


def matches(screen, marks):
    return all(screen.read(*box) == pixels for box, pixels in marks)


def wait(screen, process, marks, start, goal):
    while time.monotonic() - start < 6:
        if matches(screen, marks):
            return round(1000 * (time.monotonic() - start), 2)
        check(process.poll() is None, f"Faro terminó durante {goal}")
        time.sleep(0.002)
    raise TimeoutError(f"No apareció {goal}")


def verify(process, digest, variant):
    proc = Path(f"/proc/{process.pid}")
    check(sha256((proc / "exe").read_bytes()).hexdigest() == digest, "Cambió el ELF medido")
    maps = (proc / "maps").read_text()
    expected = "libSDL3.so" if variant == "SDL3" else "libgtk-4.so"
    check(expected in maps, f"El proceso {variant} no cargó {expected}")


@contextmanager
def launch(variant, exe, folder):
    env = os.environ.copy()
    if variant != "SDL3":
        env["GSK_RENDERER"] = "cairo"
    if variant == "GTK-sin-GL":
        env["GDK_DISABLE"] = "gl,vulkan"
    with tempfile.TemporaryDirectory(dir=Path.cwd()) as profile:
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
            path = Path(profile) / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        start = time.monotonic()
        process = subprocess.Popen([exe, folder], env=env, stdout=subprocess.DEVNULL)
        try:
            yield process, start
            xdo("key", "ctrl+q")
            check(process.wait(timeout=4) == 0, "Faro no salió correctamente")
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


def calibrate(screen, variant, exe, digest, folder, control):
    with launch(variant, exe, folder) as (process, _):
        rect = geometry(process)
        verify(process, digest, variant)
        time.sleep(0.5)
        names = labels(screen, rect, ["ALFA.txt", "BETA.txt"])
        total = labels(screen, rect, [folder.name, "elementos"], footer=True)
        address(control)
        xdo("key", "Return")
        time.sleep(0.2)
        other = labels(screen, rect, ["OTRO.png"])
        address(folder)
        xdo("key", "Return")
        wait(screen, process, names + total, time.monotonic(), "el regreso a la carpeta")
        xdo("key", "ctrl+f")
        time.sleep(0.12)
        xdo("key", "z")
        time.sleep(0.3)
        hit = labels(screen, rect, ["ZETA.png"])
        hit += labels(screen, rect, ["1", "coincidencia"], footer=True)
        print("Calibrado", variant, folder.name, rect, flush=True)
        return rect, names, total, other, hit


def trial(screen, variant, exe, digest, folder, control, refs):
    rect, names, total, other, hit = refs
    check(not matches(screen, names[:1]), "Sigue visible la ventana anterior")
    with launch(variant, exe, folder) as (process, start):
        first = wait(screen, process, names[:1], start, "ALFA.txt")
        full = wait(screen, process, names + total, start, "los nombres y el total")
        check(geometry(process) == rect, "Cambió la posición o el tamaño de la ventana")
        verify(process, digest, variant)
        time.sleep(0.5)
        samples = []
        for _ in range(3):
            samples.append(memory(process.pid))
            time.sleep(0.08)
        check(all(s.keys() == {"rss_MiB", "pss_MiB"} for s in samples), "Memoria incompleta")
        check(matches(screen, names + total), "La vista inicial cambió en reposo")

        address(control)
        xdo("key", "Return")
        wait(screen, process, other, time.monotonic(), "OTRO.png")
        address(folder)
        check(not matches(screen, names[:1]) and not matches(screen, total), "Control de ruta fallido")
        start = time.monotonic()
        xdo("key", "--delay", "0", "Return")
        intro = wait(screen, process, names[:1], start, "ALFA.txt tras Intro")
        intro_full = wait(screen, process, names + total, start, "el total tras Intro")

        xdo("key", "ctrl+f")
        time.sleep(0.12)
        check(not matches(screen, hit), "Ya estaba visible el resultado del filtro")
        start = time.monotonic()
        xdo("key", "--delay", "0", "z")
        filtering = wait(screen, process, hit, start, "ZETA.png como única coincidencia")
        return {"inicio_ms": first, "inicio_total_ms": full, "intro_ms": intro,
                "intro_total_ms": intro_full, "filtro_ms": filtering,
                **{key: median(s[key] for s in samples) for key in samples[0]}}


def run(binaries, rounds):
    root = Path.cwd()
    check(root.parent == Path("/tmp") and root.name.startswith("faro-light-")
          and root / "home" == Path.home()
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Se requiere Xvfb aislado")
    variants = {"SDL3": binaries[0]}
    if len(binaries) == 2:
        variants.update({"GTK-Cairo": binaries[1], "GTK-sin-GL": binaries[1]})
    digests = {name: sha256(exe.read_bytes()).hexdigest() for name, exe in variants.items()}
    print("SHA-256", json.dumps(digests), flush=True)
    screen = Screen()
    xdo("mousemove", "1430", "950")
    control = root / "control"
    control.mkdir()
    (control / "OTRO.png").touch()
    folders = [root / "100", root / "10000"]
    refs, results = {}, {}
    for folder in folders:
        folder.mkdir()
        # Creación en orden inverso. Las dos primeras etiquetas deben estar ordenadas.
        (folder / "ZETA.png").touch()
        for i in reversed(range(int(folder.name) - 3)):
            (folder / f"lote{i:05d}.txt").touch()
        (folder / "BETA.txt").touch()
        (folder / "ALFA.txt").touch()
        for name, exe in variants.items():
            results[name, folder] = []
            if (exe, folder) not in refs:
                refs[exe, folder] = calibrate(screen, name, exe, digests[name], folder, control)

    check(len({ref[0][2:] for ref in refs.values()}) == 1, "Tamaños de ventana distintos")
    for i in range(rounds):
        # Rotación equilibrada por posición. Al completar tres vueltas se invierte.
        order = list(variants)
        n = i % len(order)
        order = order[n:] + order[:n]
        if (i // len(order)) % 2:
            order.reverse()
        for folder in (folders if i % 2 == 0 else reversed(folders)):
            for name in (order if folder == folders[0] else reversed(order)):
                exe = variants[name]
                row = trial(screen, name, exe, digests[name], folder, control, refs[exe, folder])
                results[name, folder].append(row)
                print("Ronda", i + 1, name, folder.name, json.dumps(row), flush=True)
    for (name, folder), rows in results.items():
        print("Medianas", name, folder.name, json.dumps({
            key: round(median(row[key] for row in rows), 2) for key in rows[0]
        }))


def isolated(binaries, rounds):
    with tempfile.TemporaryDirectory(prefix="faro-light-", dir="/tmp") as tmp:
        env = {
            "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "GDK_BACKEND": "x11",
            "SDL_VIDEO_DRIVER": "x11", "SDL_RENDER_DRIVER": "software", "OMP_THREAD_LIMIT": "1",
            "GTK_A11Y": "none", "GDK_DEBUG": "no-portals", "GSETTINGS_BACKEND": "memory",
            "GIO_USE_VFS": "local", "LIBGL_ALWAYS_SOFTWARE": "1",
        }
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
            path = Path(tmp) / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24",
            "dbus-run-session", "--", sys.executable, "-B", str(Path(__file__).resolve()),
            "--isolated", "--rondas", str(rounds), *binaries,
        ], cwd=tmp, env=env)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("gtk", type=Path, nargs="?")
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.rondas < 1:
        parser.error("Se necesita al menos una ronda")
    paths = [p.resolve(strict=True) for p in (args.faro, args.gtk) if p]
    if args.isolated:
        run(paths, args.rondas)
    else:
        sys.exit(isolated(paths, args.rondas))
