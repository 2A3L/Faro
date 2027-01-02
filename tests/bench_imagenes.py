#!/usr/bin/env python3
"""Miniaturas de fotos en Xvfb: Faro frente a otros exploradores. Ver docs/rendimiento/comparativa.md.

Uso: python3 -B tests/bench_imagenes.py build/faro [--app Dolphin=/usr/bin/dolphin] [--rondas 3]

Cada proceso abre un perfil nuevo, sin caché de miniaturas, sobre una carpeta
con 48 fotos JPEG de 12 megapíxeles. «Completo» es el último cambio de la
ventana antes de dos segundos quietos con las miniaturas a la vista. Cada
aplicación corre en su propio grupo de control, con su bus D-Bus dentro (ver
bench_apps.py): la CPU es la del grupo entero, también la de los servicios que
activa, los ayudantes que se separan del árbol o ya terminaron. La PSS suma
los procesos vivos del grupo.
"""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageDraw

from bench import Screen, xdo
from bench_apps import moved, pss, session, window
from bench_light import check

PHOTOS = 48
SIZE = (4000, 3000)
QUIET = 2.0
LIMIT = 40.0
LATE = 15.0
MAGENTA = (230, 40, 200)


def photos(folder):
    folder.mkdir()
    noise = Image.effect_noise(SIZE, 24).convert("RGB")
    for i in range(PHOTOS):
        tint = Image.new("RGB", SIZE, (20 + i * 4, 90, 160 - i * 2))
        image = Image.blend(tint, noise, 0.18)
        draw = ImageDraw.Draw(image)
        r = SIZE[1] * 0.3
        draw.ellipse([SIZE[0] / 2 - r, SIZE[1] / 2 - r, SIZE[0] / 2 + r, SIZE[1] / 2 + r], fill=MAGENTA)
        image.save(folder / f"foto {i:02d}.jpg", quality=90)


def blobs(frame, size):
    """Miniaturas visibles: manchas magenta en la captura a un cuarto."""
    w, h = size
    image = Image.frombytes("RGB", size, frame, "raw", "BGRX").resize((w // 4, h // 4), Image.NEAREST)
    data, (qw, qh) = image.load(), image.size
    mask = {(x, y) for y in range(qh) for x in range(qw)
            if data[x, y][0] > 170 and data[x, y][1] < 110 and data[x, y][2] > 140}
    count = 0
    while mask:
        stack = [mask.pop()]
        size_px = 0
        while stack:
            x, y = stack.pop()
            size_px += 1
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n in mask:
                    mask.remove(n)
                    stack.append(n)
        count += size_px >= 6
    return count


def trial(screen, app, exe, folder, profile, shots):
    with session(exe, folder, profile) as proc:
        start = proc.start
        (x, y, w, h), resized = window(proc, app)
        last, changed, count = None, time.monotonic(), 0
        while True:
            now = time.monotonic()
            check(now - start < LIMIT, f"{app} no terminó de pintar las miniaturas")
            check(proc.alive(), f"{app} terminó antes de tiempo")
            frame = screen.read(x, y, w, h)
            if last is None or (frame != last and moved(last, frame, (w, h))):
                last, changed = frame, now
            elif now - changed >= QUIET:
                count = blobs(frame, (w, h))
                if count >= 4:
                    break
                changed = now                     # aún sin miniaturas: seguir esperando
            time.sleep(0.02)
        done = round((changed - start) * 1000)
        main = proc.main()
        cpu_done, (own, total, _) = proc.cpu(), pss(proc.cgroup, main, proc.shared)
        Image.frombytes("RGB", (w, h), frame, "raw", "BGRX").save(shots / f"{app}-{profile.name}.png")
        time.sleep(max(0.0, start + LATE - time.monotonic()))
        late_own, late_total, names = pss(proc.cgroup, main, proc.shared)
        status = Path(f"/proc/{main}/status").read_text()
        threads = int(next(l.split()[1] for l in status.splitlines() if l.startswith("Threads:")))
        libs = {l.split()[-1] for l in Path(f"/proc/{main}/maps").read_text().splitlines()
                if ".so" in l.split()[-1]}
        return {"geometria": f"{w}x{h}", "redimensionada": str(resized), "miniaturas": count,
                "completo_ms": done, "cpu_completo_ms": cpu_done, "pss_MiB": own,
                "pss_arbol_MiB": total, "cpu_15s_ms": proc.cpu(), "pss_15s_MiB": late_own,
                "pss_arbol_15s_MiB": late_total, "procesos": len(names), "comm": names,
                "hilos": threads, "bibliotecas": len(libs), "servicios_sesion": proc.services}


def run(apps, rounds, out):
    root = Path.cwd()
    check(root.parent == Path("/tmp") and root.name.startswith("faro-imagenes-"), "Se requiere Xvfb aislado")
    print("SHA-256", json.dumps({k: sha256(Path(v).read_bytes()).hexdigest() for k, v in apps.items()}), flush=True)
    folder = root / "fotos"
    photos(folder)
    print("Fotos", PHOTOS, "de", SIZE, sum(f.stat().st_size for f in folder.iterdir()) // 2**20, "MiB", flush=True)
    screen = Screen()
    xdo("mousemove", "1430", "950")
    results = {app: [] for app in apps}
    names = list(apps)
    for app in names:
        row = trial(screen, app, apps[app], folder, root / f"calentamiento-{app}", out)
        print("Calentamiento", app, json.dumps(row), flush=True)
    for i in range(rounds):
        for app in names[::-1 if i % 2 else 1]:
            row = trial(screen, app, apps[app], folder, root / f"perfil-{app}-{i}", out)
            results[app].append(row)
            print("Ronda", i + 1, app, json.dumps(row), flush=True)
    # Segunda visita de cada perfil: Dolphin reutiliza su caché en disco.
    for app in names:
        row = trial(screen, app, apps[app], folder, root / f"perfil-{app}-0", out)
        print("Segunda visita", app, json.dumps(row), flush=True)
    for app, rows in results.items():
        numeric = {k: median(r[k] for r in rows) for k in rows[0] if isinstance(rows[0][k], (int, float))}
        print("Mediana", app, json.dumps(numeric), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--app", action="append", default=[], help="Nombre=ruta")
    parser.add_argument("--rondas", type=int, default=5)
    # Fuera del repositorio: las capturas muestran los discos del equipo.
    parser.add_argument("--capturas", type=Path, default=Path(tempfile.gettempdir()) / "faro-bench-imagenes")
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    apps = {"Faro": str(args.faro.resolve(strict=True))}
    for spec in args.app or ["Dolphin=/usr/bin/dolphin"]:
        name, path = spec.split("=", 1)
        apps[name] = str(Path(path).resolve(strict=True))
    if args.isolated:
        return run(apps, args.rondas, args.capturas)
    args.capturas.mkdir(parents=True, exist_ok=True)
    print("Capturas en", args.capturas.resolve(), flush=True)
    with tempfile.TemporaryDirectory(prefix="faro-imagenes-", dir="/tmp") as tmp:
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
            "--isolated", "--rondas", str(args.rondas), "--capturas", str(args.capturas.resolve()),
            *extra, args.faro.resolve()], cwd=tmp, env=env)


if __name__ == "__main__":
    sys.exit(main())
