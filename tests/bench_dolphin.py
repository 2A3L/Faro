#!/usr/bin/env python3
"""Apertura de carpetas en Xvfb: Faro frente a otros exploradores. Límites en docs/rendimiento/comparativa.md.

Uso: python3 -B tests/bench_dolphin.py build/faro [--app Dolphin=/usr/bin/dolphin] [--rondas 4]
"""
import argparse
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
from bench_apps import moved, pss, session, window
from bench_light import check, matches


def words(screen, box, invert):
    """OCR de un recorte: cada palabra con su rectángulo en la pantalla."""
    image = Image.frombytes("RGB", box[2:], screen.read(*box), "raw", "BGRX").convert("L")
    image = ImageOps.autocontrast(ImageOps.invert(image) if invert else image)
    stream = io.BytesIO()
    image.resize((image.width * 3, image.height * 3)).save(stream, format="PPM")
    output = subprocess.check_output(
        ["tesseract", "stdin", "stdout", "-l", "spa", "--psm", "11", "tsv"],
        input=stream.getvalue(), stderr=subprocess.DEVNULL, timeout=30).decode()
    found = []
    for fields in (line.split("\t") for line in output.splitlines()):
        if fields[0] == "5":
            left, top, width, height = map(int, fields[6:10])
            found.append((fields[-1], (box[0] + left // 3 - 2, box[1] + top // 3 - 2,
                                       width // 3 + 5, height // 3 + 5)))
    return found


def locate(screen, rect, count):
    """Los dos primeros nombres y, abajo, el total; sin posiciones fijas por aplicación."""
    x, y, w, h = rect
    names, total = None, None
    for invert in (False, True):
        if not names:
            seen = words(screen, rect, invert)
            hits = [[r for t, r in seen if t.upper().startswith(n)] for n in ("ALFA", "BETA")]
            if all(len(found) == 1 for found in hits):
                (first,), (second,) = hits
                if first[0] < second[0] and abs(first[1] - second[1]) < 6:
                    names = [first, second]
        if not total:
            total = next((r for t, r in words(screen, (x, y + h - 70, w, 70), invert)
                          if re.sub(r"[.,]", "", t) == str(count)), None)
    if names and total:
        return [(box, screen.read(*box)) for box in (*names, total)]
    return None


def calibrate(screen, proc, name, rect, count):
    last, end = None, time.monotonic() + 60
    while time.monotonic() < end:
        time.sleep(1)
        check(proc.alive(), f"{name} terminó durante la calibración")
        frame = screen.read(*rect)
        if last and not moved(last, frame, rect[2:]):
            marks = locate(screen, rect, count)
            if marks:
                return marks
        last = frame
    raise RuntimeError(f"{name}: no se leyeron ALFA.txt, BETA.txt y el total {count}")


def trial(screen, name, exe, digest, folder, reference=None, shot=None):
    if reference:
        rect, marks = reference
        check(not matches(screen, marks[:1]), "Quedó visible la ventana anterior")
    with tempfile.TemporaryDirectory(dir=Path.cwd()) as tmp, session(exe, folder, Path(tmp)) as proc:
        if reference:
            while not matches(screen, marks):
                check(time.monotonic() - proc.start < 30 and proc.alive(),
                      f"No apareció {name} con dos nombres y el total")
                time.sleep(0.002)
            elapsed = round(1000 * (time.monotonic() - proc.start), 2)
            startup_cpu = proc.cpu()
        current, resized = window(proc, name)
        main = proc.main()
        process = Path(f"/proc/{main}")
        binary = (process / "exe").read_bytes()
        # Un lanzador de guion deja el intérprete como exe: solo se comprueban los ELF.
        if Path(exe).read_bytes()[:4] == b"\x7fELF":
            check(sha256(binary).hexdigest() == digest, "ELF incorrecto")
        time.sleep(0.8)
        if reference is None:
            marks = calibrate(screen, proc, name, current, int(folder.name))
            Image.frombytes("RGB", current[2:], screen.read(*current), "raw", "BGRX").save(shot)
            print("Calibrado", name, folder.name, current, "redimensionada" if resized else "", flush=True)
            return current, marks
        check(rect == current, "Posición distinta a la calibración")
        before = proc.cpu()
        t0 = time.monotonic()
        samples = []
        for _ in range(3):
            own = memory(proc.main())
            _, group, names = pss(proc.cgroup, proc.main(), proc.shared)
            samples.append({**own, "pss_grupo_MiB": group})
            time.sleep(0.5)
        idle = proc.cpu() - before
        seconds = time.monotonic() - t0
        check(matches(screen, marks), "El contenido dejó de coincidir")
        return {"visible_ms": elapsed, "cpu_inicio_ms": startup_cpu,
                "cpu_reposo_ms": idle, "reposo_s": round(seconds, 4),
                "cpu_reposo_pct": round(idle / (10 * seconds), 3),
                **{k: median(s[k] for s in samples) for k in samples[0]}, "comm": names,
                "servicios_sesion": proc.services}


def run(apps, rounds, out, sizes):
    root = Path.cwd()
    check(root.parent == Path("/tmp") and root.name.startswith("faro-dolphin-")
          and root / "home" == Path.home() and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere Xvfb aislado")
    hashes = {k: sha256(v.read_bytes()).hexdigest() for k, v in apps.items()}
    print("SHA-256", json.dumps(hashes), flush=True)
    screen = Screen()
    xdo("mousemove", "1430", "950")
    refs, results = {}, {}
    for n in sizes:
        folder = root / str(n)
        folder.mkdir()
        for i in reversed(range(n-2)):
            (folder / f"lote{i:05d}.txt").touch()
        (folder / "BETA.txt").touch()
        (folder / "ALFA.txt").touch()
        for app, exe in apps.items():
            refs[app, n] = trial(screen, app, exe, hashes[app], folder, shot=out / f"{app}-{n}.png")
            results[app, n] = []
    for i in range(rounds):
        for n in sizes[::(-1 if i % 2 else 1)]:
            for app in list(apps)[::(-1 if (i % 2) == (n == sizes[0]) else 1)]:
                row = trial(screen, app, apps[app], hashes[app], root / str(n), refs[app, n])
                results[app, n].append(row)
                print("Ronda", i+1, app, n, json.dumps(row), flush=True)
    for (app, n), rows in results.items():
        print("Mediana", app, n, json.dumps({
            k: round(median(row[k] for row in rows), 2) for k in rows[0] if k not in ("comm", "servicios_sesion")}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("--app", action="append", default=[], help="Nombre=ruta")
    parser.add_argument("--rondas", type=int, default=4)
    parser.add_argument("--tamanos", default="100,10000", help="Archivos por carpeta, al menos 2")
    # Fuera del repositorio: las capturas muestran los discos del equipo.
    parser.add_argument("--capturas", type=Path, default=Path(tempfile.gettempdir()) / "faro-bench-listado")
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.rondas < 1:
        parser.error("Se requiere al menos una ronda")
    sizes = [int(n) for n in args.tamanos.split(",")]
    if min(sizes) < 2:
        parser.error("Cada carpeta necesita al menos dos archivos")
    apps = {"Faro": args.faro.resolve(strict=True)}
    for spec in args.app or ["Dolphin=/usr/bin/dolphin"]:
        name, path = spec.split("=", 1)
        apps[name] = Path(path).resolve(strict=True)
    if args.isolated:
        return run(apps, args.rondas, args.capturas, sizes)
    args.capturas.mkdir(parents=True, exist_ok=True)
    print("Capturas en", args.capturas.resolve(), flush=True)
    with tempfile.TemporaryDirectory(prefix="faro-dolphin-", dir="/tmp") as tmp:
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "QT_QPA_PLATFORM": "xcb",
               "GDK_BACKEND": "x11", "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local",
               "OMP_THREAD_LIMIT": "1",
               "FARO_BENCH_RUNTIME": os.environ["XDG_RUNTIME_DIR"],
               "FARO_BENCH_BUS": os.environ["DBUS_SESSION_BUS_ADDRESS"]}
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
            path = Path(tmp) / key.lower()
            path.mkdir(mode=0o700)
            env[key] = str(path)
        extra = [a for spec in args.app for a in ("--app", spec)]
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24", sys.executable,
            "-B", str(Path(__file__).resolve()), "--isolated", "--rondas", str(args.rondas),
            "--tamanos", args.tamanos,
            "--capturas", str(args.capturas.resolve()), *extra, str(apps["Faro"])], cwd=tmp, env=env)


if __name__ == "__main__":
    sys.exit(main())
