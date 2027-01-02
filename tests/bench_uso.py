#!/usr/bin/env python3
"""Uso diario en Xvfb: desplazamiento, pestañas, vista previa, búsqueda y carpeta cambiante.

Uso: python3 -B tests/bench_uso.py build/faro [--app Dolphin=/usr/bin/dolphin] [--rondas 3]

Cada prueba abre un perfil nuevo en su propio grupo de control (ver bench_apps.py).
Los tiempos van desde la tecla hasta un cambio en la pantalla, muestreando cada
pocos milisegundos. No miden fotogramas, Wayland ni GPU. La vista previa y la
búsqueda solo se cronometran donde el explorador las tiene: mira las capturas.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import io
import os
from pathlib import Path
import re
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageOps

from bench import Screen, xdo
from bench_apps import pss, session, window
from bench_light import check

AREA = (0, 0, 1440, 960)
PREVIEW = ("faro", "rustyfiles")                 # los que previsualizan con Espacio
TESTS = ("lista", "previa", "busqueda", "cambios")


def changed(a, b):
    """Más de unos pocos píxeles distintos: un cursor que parpadea no cuenta."""
    return a != b and sum(x != y for x, y in zip(a[::401], b[::401])) > 2


def first_change(screen, action):
    before = screen.read(*AREA)
    start = time.monotonic()
    action()
    while time.monotonic() - start < 5:
        if changed(before, screen.read(*AREA)):
            return 1000 * (time.monotonic() - start)
    raise RuntimeError("La pantalla no cambió")


def settled(screen, action, quiet=1.0):
    """Milisegundos hasta el último cambio antes de un rato quieto."""
    last = screen.read(*AREA)
    start, when = time.monotonic(), None
    action()
    while time.monotonic() - start < 60:
        frame, now = screen.read(*AREA), time.monotonic()
        if changed(last, frame):
            when = now
        last = frame
        if when and now - when > quiet:
            return 1000 * (when - start)
        time.sleep(0.005)
    capture(screen, "fallo")
    raise RuntimeError("La pantalla no llegó a quedarse quieta"
                       if when else "La pantalla no cambió")


def reads(frame, pattern):
    """Si el OCR lee el patrón en la pantalla, en tema claro u oscuro."""
    image = Image.frombytes("RGB", AREA[2:], frame, "raw", "BGRX").convert("L")
    for invert in (False, True):
        stream = io.BytesIO()
        ImageOps.autocontrast(ImageOps.invert(image) if invert else image).resize((2880, 1920)).save(stream, "PPM")
        text = subprocess.check_output(["tesseract", "stdin", "stdout", "-l", "spa", "--psm", "11"],
                                       input=stream.getvalue(), stderr=subprocess.DEVNULL, timeout=60).decode()
        if re.search(pattern, text, re.IGNORECASE):
            return True
    return False


def appears(screen, action, pattern, limit=120):
    """Milisegundos hasta el primer fotograma en el que se lee el patrón.

    El OCR corre aparte mientras se sigue muestreando; después se busca por
    bisección el primer fotograma guardado que ya lo tiene.
    """
    check(not reads(screen.read(*AREA), pattern), f"«{pattern}» ya estaba en pantalla")
    frames = [(0.0, screen.read(*AREA))]
    seen = []                                    # copia que lee el OCR: frames se sigue aclarando
    with ThreadPoolExecutor(1) as pool:
        start = time.monotonic()
        action()
        pending = None
        while time.monotonic() - start < limit:
            frame, now = screen.read(*AREA), time.monotonic()
            if changed(frames[-1][1], frame):
                frames.append((now - start, frame))
                if len(frames) > 300:            # memoria acotada en esperas largas
                    del frames[1:150:2]
            if pending is None and now - start > 0.5:
                seen = frames[:]
                pending = pool.submit(reads, seen[-1][1], pattern)
            elif pending is not None and pending.done():
                if pending.result():
                    low, high = 0, len(seen) - 1
                    while low < high:
                        mid = (low + high) // 2
                        low, high = (low, mid) if reads(seen[mid][1], pattern) else (mid + 1, high)
                    return 1000 * seen[low][0]
                pending = None
            time.sleep(0.005)
    capture(screen, "fallo")
    raise RuntimeError(f"No apareció «{pattern}» en {limit} s")


def key(*keys):
    # Sin la espera de 12 ms que xdotool añade por omisión: entra en el tiempo medido.
    xdo("key", "--delay", "0", "--clearmodifiers", *keys)


def show(app, name, values, unit="ms"):
    ordered = sorted(values)
    if ordered:
        print(f"{app:10} {name:38} {median(values):8.1f} {unit}  "
              f"[{ordered[0]:.1f}–{ordered[-1]:.1f}] n={len(values)}", flush=True)


def capture(screen, name):
    """Deja la última pantalla para comprobar qué se midió."""
    folder = os.environ.get("FARO_CAPTURAS")
    if folder:
        image = Image.frombytes("RGB", AREA[2:], screen.read(*AREA), "raw", "BGRX")
        image.save(Path(folder) / f"{name}.png")


def ready(proc, app, wait):
    window(proc, app)
    time.sleep(wait)
    xdo("mousemove", "700", "600")
    if proc.sandboxed:
        xdo("click", "1")
    time.sleep(0.5)


def memory_of(proc):
    return pss(proc.cgroup, proc.main(), proc.shared)[1]


def search_for(app, exe, tree):
    """Las teclas de cada uno para buscar «aguja» también en las subcarpetas.

    Todos esperan lo mismo entre el atajo y el texto, dentro del cronómetro.
    """
    name = Path(exe).name.lower()
    shortcut = {"faro": "ctrl+shift+f", "pcmanfm": "ctrl+l"}.get(name, "ctrl+f")
    # PCManFM no tiene barra de búsqueda: dirección search:// de libfm.
    text = f"search://{tree}?recursive=1&name=*aguja*" if name == "pcmanfm" else "aguja"
    # En rustyfiles, Intro extiende la búsqueda a las subcarpetas.
    enter = name in ("pcmanfm", "rustyfiles")

    def search():
        key(shortcut)
        time.sleep(0.2)
        xdo("type", "--delay", "0", text)
        if enter:
            key("Return")
    return search


def list_trial(screen, app, exe, big, profile, turn):
    row = {}
    with session(exe, big, profile) as proc:
        ready(proc, app, 4)
        scroll = []
        try:
            for _ in range(30):
                scroll.append(first_change(screen, lambda: key("Next")))
                time.sleep(0.15)
        except RuntimeError as error:
            print("FALLO", app, "Av Pág", error, flush=True)
        row["Av Pág en 10.000 archivos"] = scroll
        time.sleep(1)
        capture(screen, f"{app}-avpag-{turn}")
        row["Memoria con 1 pestaña (MiB)"] = [memory_of(proc)]
        tabs = []
        try:
            for _ in range(5):
                tabs.append(settled(screen, lambda: key("ctrl+t")))
        except RuntimeError as error:
            print("FALLO", app, "pestaña", error, flush=True)
        row["Pestaña nueva en 10.000 archivos"] = tabs
        time.sleep(2)
        capture(screen, f"{app}-pestanas-{turn}")
        row["Memoria con 6 pestañas (MiB)"] = [memory_of(proc)]
    return row


def preview_trial(screen, app, exe, photos, profile, turn):
    with session(exe, photos, profile) as proc:
        ready(proc, app, 5)
        key("Home")
        time.sleep(1)
        capture(screen, f"{app}-antes-previa-{turn}")
        value = settled(screen, lambda: key("space"))
        capture(screen, f"{app}-vista-previa-{turn}")
    return {"Vista previa de un JPEG de 12 MP": [value]}


def search_trial(screen, app, exe, tree, profile, turn):
    with session(exe, tree, profile) as proc:
        ready(proc, app, 5)
        try:
            value = appears(screen, search_for(app, exe, tree), r"aguja\.txt")
        finally:
            capture(screen, f"{app}-busqueda-{turn}")
        return {"Buscar entre 100.000 archivos": [value]}


def change_trial(screen, app, exe, big, profile, turn):
    """Unos 1.000 renombrados por segundo durante 5 segundos."""
    new_file = big / "0-nuevo.txt"
    new_file.unlink(missing_ok=True)
    with session(exe, big, profile) as proc:
        ready(proc, app, 5)
        before, begin, done = proc.cpu(), time.monotonic(), 0
        while time.monotonic() - begin < 5:
            index = done % 10000
            old, new = big / f"lote{index:05d}.txt", big / f"lote{index:05d}.log"
            if not old.exists():
                old, new = new, old
            os.rename(old, new)
            done += 1
            time.sleep(max(0.0, begin + done / 1000 - time.monotonic()))
        row = {"Carpeta cambiante: CPU total (ms)": [proc.cpu() - before], "renombrados": [done]}
        time.sleep(1)
        capture(screen, f"{app}-antes-nuevo-{turn}")
        try:
            row["Carpeta cambiante: ver un archivo nuevo"] = [appears(screen, new_file.touch, r"[0o]-?nuevo")]
        except RuntimeError as error:
            print("FALLO", app, "archivo nuevo", error, flush=True)
        capture(screen, f"{app}-nuevo-{turn}")
    new_file.unlink(missing_ok=True)
    return row


def run(apps, rounds, tests):
    root = Path.cwd()
    check(root.name.startswith("faro-uso-"), "Se requiere Xvfb aislado")
    big, tree, photos = root / "lista", root / "arbol", root / "fotos"
    big.mkdir()
    for i in range(10000):
        (big / f"lote{i:05d}.txt").touch()
    for d in range(100):
        sub = tree / f"carpeta{d:03d}"
        sub.mkdir(parents=True)
        for i in range(1000):
            (sub / f"dato{i:04d}.txt").touch()
    (tree / "carpeta099" / "aguja.txt").touch()
    photos.mkdir()
    noise = Image.effect_noise((4000, 3000), 40).convert("RGB")
    noise.save(photos / "foto.jpg", quality=90)
    os.sync()
    screen = Screen()
    cases = {"lista": (list_trial, big), "previa": (preview_trial, photos),
             "busqueda": (search_trial, tree), "cambios": (change_trial, big)}
    results, failed = {app: {} for app in apps}, 0
    for turn in range(rounds):
        for test in tests:
            trial, folder = cases[test]
            for app in list(apps)[::-1 if turn % 2 else 1]:
                if test == "previa" and Path(apps[app]).name.lower() not in PREVIEW:
                    continue
                try:
                    row = trial(screen, app, apps[app], folder, root / f"perfil-{app}-{test}-{turn}", turn)
                except (RuntimeError, subprocess.SubprocessError) as error:
                    failed += 1
                    print("FALLO", app, test, turn + 1, error, flush=True)
                    continue
                for name, values in row.items():
                    results[app].setdefault(name, []).extend(values)
                print("Ronda", turn + 1, app, test, {n: [round(v, 1) for v in x] for n, x in row.items()},
                      "carga", os.getloadavg()[0], flush=True)
    for app, rows in results.items():
        for name, values in rows.items():
            show(app, name, values, "" if name.endswith(")") or name == "renombrados" else "ms")
    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--app", action="append", default=[], help="Nombre=ruta")
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--pruebas", default=",".join(TESTS))
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    apps = {"Faro": str(args.faro.resolve(strict=True))}
    for spec in args.app or ["Dolphin=/usr/bin/dolphin"]:
        name, path = spec.split("=", 1)
        apps[name] = str(Path(path).resolve(strict=True))
    if args.isolated:
        return run(apps, args.rondas, args.pruebas.split(","))
    cache = Path.home() / ".cache"               # en disco, no en tmpfs
    cache.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="faro-uso-", dir=cache, ignore_cleanup_errors=True) as tmp:
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "QT_QPA_PLATFORM": "xcb",
               "GDK_BACKEND": "x11", "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local",
               "FARO_BENCH_RUNTIME": os.environ["XDG_RUNTIME_DIR"],
               "FARO_BENCH_BUS": os.environ["DBUS_SESSION_BUS_ADDRESS"]}
        if "FARO_CAPTURAS" in os.environ:
            env["FARO_CAPTURAS"] = str(Path(os.environ["FARO_CAPTURAS"]).resolve())
        for name in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                     "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
            path = Path(tmp) / name.lower()
            path.mkdir(mode=0o700)
            env[name] = str(path)
        extra = [a for spec in args.app for a in ("--app", spec)]
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24", sys.executable, "-B", str(Path(__file__).resolve()),
            "--isolated", "--rondas", str(args.rondas), "--pruebas", args.pruebas, *extra, apps["Faro"]], cwd=tmp, env=env)


if __name__ == "__main__":
    sys.exit(main())
