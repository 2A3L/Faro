#!/usr/bin/env python3
"""Copia desde la ventana en Xvfb: Faro frente a otros exploradores, con el atajo de cada uno.

Uso: python3 -B tests/bench_copia_ventana.py build/faro [--app Dolphin=/usr/bin/dolphin] [--rondas 3]

Copia una carpeta con Ctrl+A, Ctrl+C, Ctrl+L al destino y Ctrl+V. «Visible» es
hasta que están todos los archivos con su nombre y tamaño finales; «en disco»,
hasta que además vuelve un sync. Solo se comprueban nombres, tamaños y el
contenido de tres archivos. Escribe en ~/.cache y necesita unos 10 GiB libres.
"""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import shutil
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image

from bench import Screen, xdo
from bench_apps import session, window
from bench_light import check

AREA = (0, 0, 1440, 960)
CASES = (("10.000 archivos de 4 KiB", 10000, 4096), ("150 archivos de 22 MiB", 150, 22 << 20))
LIMIT = 600


def capture(screen, path):
    Image.frombytes("RGB", AREA[2:], screen.read(*AREA), "raw", "BGRX").save(path)


def keys(*names):
    for name in names:
        xdo("key", "--clearmodifiers", name)
        time.sleep(0.7)


def complete(copy, names, size):
    try:
        if len(os.listdir(copy)) != len(names):
            return False
        with os.scandir(copy) as entries:
            return all(e.name in names and e.stat().st_size == size for e in entries)
    except OSError:
        return False


def trial(screen, app, exe, source, target, profile, names, block, shot):
    target.mkdir()
    os.sync()
    time.sleep(2)
    with session(exe, source, profile) as proc:
        window(proc, app)
        time.sleep(4)
        xdo("mousemove", "700", "600")
        if proc.sandboxed:
            xdo("click", "1")
        time.sleep(0.5)
        keys("ctrl+a", "ctrl+c", "ctrl+l")
        xdo("type", "--delay", "5", str(target))
        keys("Return")
        time.sleep(2)
        capture(screen, f"{shot}-antes.png")
        os.sync()
        time.sleep(2)
        copy = target / "datos"
        check(not copy.exists(), f"{app}: el destino no estaba vacío")
        start = time.monotonic()
        xdo("key", "--clearmodifiers", "ctrl+v")
        while not complete(copy, names, len(block)):
            if time.monotonic() - start > LIMIT or not proc.alive() or (
                    not copy.exists() and time.monotonic() - start > 60):
                capture(screen, f"{shot}-fallo.png")
                raise RuntimeError(f"{app} no terminó la copia")
            time.sleep(0.02)
        visible = time.monotonic() - start
        os.sync()
        durable = time.monotonic() - start
        time.sleep(1)
        capture(screen, f"{shot}-despues.png")
        for name in (min(names), sorted(names)[len(names) // 2], max(names)):
            check((copy / name).read_bytes() == block, f"{app}: contenido distinto en {name}")
    shutil.rmtree(target)
    shutil.rmtree(profile, ignore_errors=True)
    return round(visible, 2), round(durable, 2)


def run(apps, rounds, out, counts):
    root = Path.cwd()
    check(root.name.startswith("faro-ventana-"), "Se requiere Xvfb aislado")
    print("SHA-256", json.dumps({k: sha256(Path(v).read_bytes()).hexdigest() for k, v in apps.items()}), flush=True)
    screen = Screen()
    failed = 0
    for label, count, size in CASES:
        if count not in counts:
            continue
        source = root / "origen"
        (source / "datos").mkdir(parents=True)
        block = os.urandom(size)
        names = {f"f{i:05d}" for i in range(count)}
        for name in names:
            (source / "datos" / name).write_bytes(block)
        results = {app: [] for app in apps}
        for turn in range(rounds):
            for app in list(apps)[::-1 if turn % 2 else 1]:
                try:
                    row = trial(screen, app, apps[app], source, root / "destino",
                                root / f"perfil-{app}-{count}-{turn}", names, block, out / f"{app}-{count}-{turn}")
                except (RuntimeError, subprocess.SubprocessError) as error:
                    failed += 1
                    print("FALLO", label, app, turn + 1, error, flush=True)
                    shutil.rmtree(root / "destino", ignore_errors=True)
                    continue
                results[app].append(row)
                print("Ronda", turn + 1, label, app, "visible", row[0], "en disco", row[1],
                      "carga", os.getloadavg()[0], flush=True)
        for app, rows in results.items():
            for i, kind in enumerate(("visible", "en disco")):
                times = [r[i] for r in rows]
                if times:
                    print(f"Mediana {label} {app:10} {kind:8} {median(times):7.2f} s  "
                          f"[{min(times):.2f}–{max(times):.2f}] n={len(times)}", flush=True)
        shutil.rmtree(source)
    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--app", action="append", default=[], help="Nombre=ruta")
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--casos", default="10000,150", help="Número de archivos de cada caso")
    # Fuera del repositorio: las capturas muestran los discos del equipo.
    parser.add_argument("--capturas", type=Path, default=Path(tempfile.gettempdir()) / "faro-bench-ventana")
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    apps = {"Faro": str(args.faro.resolve(strict=True))}
    for spec in args.app or ["Dolphin=/usr/bin/dolphin"]:
        name, path = spec.split("=", 1)
        apps[name] = str(Path(path).resolve(strict=True))
    if args.isolated:
        return run(apps, args.rondas, args.capturas, [int(n) for n in args.casos.split(",")])
    args.capturas.mkdir(parents=True, exist_ok=True)
    cache = Path.home() / ".cache"               # en disco, no en tmpfs
    cache.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="faro-ventana-", dir=cache, ignore_cleanup_errors=True) as tmp:
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "QT_QPA_PLATFORM": "xcb",
               "GDK_BACKEND": "x11", "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local",
               "FARO_BENCH_RUNTIME": os.environ["XDG_RUNTIME_DIR"],
               "FARO_BENCH_BUS": os.environ["DBUS_SESSION_BUS_ADDRESS"]}
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
            path = Path(tmp) / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        extra = [a for spec in args.app for a in ("--app", spec)]
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24", sys.executable, "-B", str(Path(__file__).resolve()),
            "--isolated", "--rondas", str(args.rondas), "--casos", args.casos,
            "--capturas", str(args.capturas.resolve()), *extra, str(apps["Faro"])], cwd=tmp, env=env)


if __name__ == "__main__":
    sys.exit(main())
