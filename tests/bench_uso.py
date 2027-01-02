#!/usr/bin/env python3
"""Uso diario de Faro en Xvfb: desplazamiento, pestañas, vista previa, búsqueda y carpeta cambiante.

Uso: python3 -B tests/bench_uso.py build/faro [--rondas 3]

Los tiempos van desde la tecla hasta un cambio en la pantalla, muestreando cada
pocos milisegundos. No miden fotogramas, Wayland ni GPU.
"""
import argparse
import os
from pathlib import Path
import shutil
from statistics import median
import subprocess
import sys
import tempfile
import time

from PIL import Image

from bench import Screen, memory, xdo

AREA = (0, 0, 1440, 960)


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


def cpu_ms(pid):
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(") ", 1)[1].split()
    return 1000 * (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK")


def key(*keys):
    xdo("key", "--clearmodifiers", *keys)


def start(faro, folder, screen):
    proc = subprocess.Popen([faro, folder])
    time.sleep(2)
    wid = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--pid",
                                   str(proc.pid)], text=True).split()[-1]
    xdo("windowfocus", wid)
    xdo("mousemove", "700", "600")
    time.sleep(0.5)
    return proc


def stop(proc):
    proc.terminate()
    proc.wait()
    time.sleep(0.5)


def show(name, values, unit="ms"):
    ordered = sorted(values)
    p95 = ordered[min(len(ordered) - 1, round(0.95 * (len(ordered) - 1)))]
    print(f"{name:38} {median(values):8.1f} {unit}  p95 {p95:8.1f}  "
          f"[{ordered[0]:.1f}–{ordered[-1]:.1f}]", flush=True)


def capture(screen, name):
    """Deja la última pantalla para comprobar qué se midió."""
    folder = os.environ.get("FARO_CAPTURAS")
    if folder:
        image = Image.frombytes("RGB", AREA[2:], screen.read(*AREA), "raw", "BGRX")
        image.save(Path(folder) / f"{name}.png")


def run(faro, rounds):
    root = Path.cwd()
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
    screen = Screen()
    scroll, tab, pss, preview, search, cpu, after = [], [], {1: [], 6: []}, [], [], [], []
    for turn in range(rounds):
        proc = start(faro, big, screen)
        for _ in range(30):
            scroll.append(first_change(screen, lambda: key("Next")))
            time.sleep(0.15)
        # Con más pestañas iguales la barra se desplaza y la imagen no cambia.
        pss[1].append(memory(proc.pid)["pss_MiB"])
        for _ in range(5):
            tab.append(settled(screen, lambda: key("ctrl+t")))
        pss[6].append(memory(proc.pid)["pss_MiB"])
        stop(proc)

        proc = start(faro, photos, screen)
        key("Home")
        time.sleep(1)
        preview.append(settled(screen, lambda: key("space")))
        capture(screen, "vista-previa")
        stop(proc)

        proc = start(faro, tree, screen)
        # Ctrl+Mayús+F inicia el recorrido: el cronómetro arranca antes.
        search.append(settled(screen, lambda: (key("ctrl+shift+f"),
                                               xdo("type", "--delay", "0", "aguja")), quiet=3.0))
        capture(screen, "busqueda")
        stop(proc)

        # Unos 1.000 renombrados por segundo durante 5 segundos.
        proc = start(faro, big, screen)
        before, begin, done = cpu_ms(proc.pid), time.monotonic(), 0
        while time.monotonic() - begin < 5:
            index = done % 10000
            old, new = big / f"lote{index:05d}.txt", big / f"lote{index:05d}.log"
            if not old.exists():
                old, new = new, old
            os.rename(old, new)
            done += 1
            time.sleep(max(0.0, begin + done / 1000 - time.monotonic()))
        cpu.append(cpu_ms(proc.pid) - before)
        time.sleep(1)
        after.append(settled(screen, lambda: (big / "0-nuevo.txt").touch()))
        (big / "0-nuevo.txt").unlink()
        stop(proc)
        print("Ronda", turn + 1, "lista,", done, "renombrados", flush=True)
    show("Av Pág en 10.000 archivos", scroll)
    show("Pestaña nueva en 10.000 archivos", tab)
    show("Memoria con 1 pestaña", pss[1], "MiB")
    show("Memoria con 6 pestañas", pss[6], "MiB")
    show("Vista previa de un JPEG de 12 MP", preview)
    show("Buscar entre 100.000 archivos", search)
    show("Carpeta cambiante: CPU total", cpu)
    show("Carpeta cambiante: ver un archivo nuevo", after)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    faro = args.faro.resolve(strict=True)
    if args.isolated:
        return run(str(faro), args.rondas)
    cache = Path.home() / ".cache"
    cache.mkdir(exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="faro-uso-", dir=cache))
    try:
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8",
               "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local"}
        if "FARO_CAPTURAS" in os.environ:
            env["FARO_CAPTURAS"] = str(Path(os.environ["FARO_CAPTURAS"]).resolve())
        for name in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                     "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
            path = tmp / name.lower()
            path.mkdir(mode=0o700)
            env[name] = str(path)
        data = tmp / "datos"
        data.mkdir()
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24", "dbus-run-session", "--",
            sys.executable, "-B", str(Path(__file__).resolve()), "--isolated",
            "--rondas", str(args.rondas), str(faro)], cwd=data, env=env)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
