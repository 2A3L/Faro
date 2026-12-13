#!/usr/bin/env python3
"""Compara dos ventanas nuevas en Xvfb. Uso y límites en docs/dolphin.md."""
import argparse
from contextlib import contextmanager
from hashlib import sha256
import io
import json
import os
from pathlib import Path
import re
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageOps

from bench import Screen, memory, xdo
from bench_light import check, geometry, labels, matches, wait


def dolphin_marks(screen, rect, count):
    # Qt por xcb con perfil limpio y locale C. Si la posición, el tipo de
    # letra o el estilo cambian, el OCR debe rechazar los recortes.
    x, y, _, _ = rect
    marks = []
    for left, top, w, h, expected in [
        (183, 125, 83, 19, "ALFA.txt"), (330, 125, 72, 19, "BETA.txt"),
        (149, 715, 120, 23, str(count) + " files")
    ]:
        box = (x + left, y + top, w, h)
        raw = screen.read(*box)
        image = Image.frombytes("RGB", (w, h), raw, "raw", "BGRX")
        image = ImageOps.autocontrast(image.convert("L"))
        stream = io.BytesIO()
        image.resize((3*w, 3*h)).save(stream, format="PPM")
        text = subprocess.check_output(
            ["tesseract", "stdin", "stdout", "-l", "spa", "--psm", "7"],
            input=stream.getvalue(), timeout=5).decode().strip()
        text = re.sub(r"(?<=\d),(?=\d)", "", text)
        check(text.startswith(expected), f"Se esperaba {expected}, se leyó {text!r}")
        # No incluir el espacio libre ni la esquina redondeada tras el contador.
        if top == 715:
            width = 60 if count == 100 else 74
            raw = b"".join(raw[i*4*w:i*4*w+4*width] for i in range(h))
            box = (*box[:2], width, h)
        marks.append((box, raw))
    return marks


@contextmanager
def window(exe, name, folder):
    with tempfile.TemporaryDirectory(dir=Path.cwd()) as tmp:
        env = os.environ.copy()
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
            directory = Path(tmp) / key.lower()
            directory.mkdir(mode=0o700)
            env[key] = str(directory)
        command = [exe]
        if name == "Dolphin":
            command.extend(["-qwindowgeometry", "1170x744+0+0", "--new-window"])
        start = time.monotonic()
        with subprocess.Popen([*command, folder], env=env, stdout=subprocess.DEVNULL) as proc:
            try:
                yield proc, start
                xdo("key", "ctrl+q")
                check(proc.wait(timeout=6) == 0, "Error al cerrar " + name)
            finally:
                if proc.poll() is None:
                    proc.kill()


def cpu_ms(proc):
    fields = Path(f"/proc/{proc.pid}/stat").read_text().rsplit(")", 1)[1].split()
    return (int(fields[11]) + int(fields[12])) * 1000 / os.sysconf("SC_CLK_TCK")


def trial(screen, name, exe, digest, folder, reference=None):
    if reference:
        rect, marks = reference
        check(not matches(screen, marks[:1]), "Quedó visible la ventana anterior")
    with window(exe, name, folder) as (proc, start):
        if reference:
            elapsed = wait(screen, proc, marks, start, name + " con dos nombres y el total")
            startup_cpu = cpu_ms(proc)
        current = geometry(proc)
        check(current[2:] == (1170, 744), f"Geometría inesperada {current}")
        process = Path(f"/proc/{proc.pid}")
        check(sha256((process / "exe").read_bytes()).hexdigest() == digest, "ELF incorrecto")
        lib = "libQt6Widgets" if name == "Dolphin" else "libSDL3"
        check(lib in (process / "maps").read_text(), "Biblioteca inesperada")
        time.sleep(0.8)
        if reference is None:
            if name == "Dolphin":
                marks = dolphin_marks(screen, current, int(folder.name))
            else:
                marks = labels(screen, current, ["ALFA.txt", "BETA.txt"])
                marks += labels(screen, current, [folder.name, "elementos"], footer=True)
            print("Calibrado", name, folder.name, current, flush=True)
            return current, marks
        check(rect == current, "Posición distinta a la calibración")
        before = cpu_ms(proc)
        t0 = time.monotonic()
        samples = []
        for _ in range(3):
            samples.append(memory(proc.pid))
            time.sleep(0.5)
        idle = cpu_ms(proc) - before
        seconds = time.monotonic() - t0
        check(matches(screen, marks), "El contenido dejó de coincidir")
        check(all(s.keys() == {"rss_MiB", "pss_MiB"} for s in samples), "Memoria incompleta")
        return {"visible_ms": elapsed, "cpu_inicio_ms": startup_cpu,
                "cpu_reposo_ms": idle, "reposo_s": round(seconds, 4),
                "cpu_reposo_pct": round(idle / (10 * seconds), 3),
                **{k: median(s[k] for s in samples) for k in samples[0]}}


def run(apps, rounds):
    root = Path.cwd()
    check(root.parent == Path("/tmp") and root.name.startswith("faro-dolphin-")
          and root / "home" == Path.home() and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere Xvfb aislado")
    hashes = {k: sha256(v.read_bytes()).hexdigest() for k, v in apps.items()}
    print("SHA-256", json.dumps(hashes), "CLK_TCK", os.sysconf("SC_CLK_TCK"), flush=True)
    screen = Screen()
    xdo("mousemove", "1430", "950")
    refs, results = {}, {}
    sizes = [100, 10000]
    for n in sizes:
        folder = root / str(n)
        folder.mkdir()
        for i in reversed(range(n-2)):
            (folder / f"lote{i:05d}.txt").touch()
        (folder / "BETA.txt").touch()
        (folder / "ALFA.txt").touch()
        for app, exe in apps.items():
            refs[app, n] = trial(screen, app, exe, hashes[app], folder)
            results[app, n] = []
    for i in range(rounds):
        for n in sizes[::(-1 if i % 2 else 1)]:
            for app in list(apps)[::(-1 if (i % 2) == (n == 100) else 1)]:
                row = trial(screen, app, apps[app], hashes[app], root / str(n), refs[app, n])
                results[app, n].append(row)
                print("Ronda", i+1, app, n, json.dumps(row), flush=True)
    for (app, n), rows in results.items():
        print("Mediana", app, n, json.dumps({
            k: round(median(row[k] for row in rows), 2) for k in rows[0]}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--dolphin", type=Path, default=Path("/usr/bin/dolphin"))
    parser.add_argument("--rondas", type=int, default=4)
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.rondas < 1:
        parser.error("Se requiere al menos una ronda")
    faro, dolphin = args.faro.resolve(strict=True), args.dolphin.resolve(strict=True)
    if args.isolated:
        return run({"Faro": faro, "Dolphin": dolphin}, args.rondas)
    with tempfile.TemporaryDirectory(prefix="faro-dolphin-", dir="/tmp") as tmp:
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "QT_QPA_PLATFORM": "xcb",
               "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local", "OMP_THREAD_LIMIT": "1"}
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
            path = Path(tmp) / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24",
            "dbus-run-session", "--", sys.executable, "-B", str(Path(__file__).resolve()),
            "--isolated", "--rondas", str(args.rondas), faro, "--dolphin", dolphin,
        ], cwd=tmp, env=env)


if __name__ == "__main__":
    sys.exit(main())
