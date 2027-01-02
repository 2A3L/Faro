#!/usr/bin/env python3
"""Copia y papelera de Faro frente a cp y gio, en el disco de la carpeta personal.

Uso: python3 -B tests/bench_copia.py build/fs.o [--rondas 3] [--solo pequeños]

Mide la función que usa la interfaz (faro_fs_action), sin ventana. Cada copia
empieza tras un sync. «cp+sync» añade sync -f, que es lo comparable: Faro no
publica hasta que los datos están en disco. Las cachés no se vacían.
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

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fs  # noqa: E402


def tree(folder, count, size):
    folder.mkdir()
    block = os.urandom(size)
    for i in range(count):
        (folder / f"f{i:05d}").write_bytes(block)
    return folder


def large(path):
    with path.open("wb") as out:
        for _ in range(1024):
            out.write(os.urandom(4 << 20))
    return path


def faro(op, src, dst=None):
    error = fs.run(op, src, dst)
    if error:
        raise RuntimeError(error)


def cp(src, dst):
    subprocess.run(["cp", "-a", "--reflink=never", src, dst], check=True)


def cp_sync(src, dst):
    cp(src, dst)
    subprocess.run(["sync", "-f", dst], check=True)


def timed(action):
    os.sync()
    time.sleep(2)
    start = time.perf_counter()
    action()
    return time.perf_counter() - start


def report(name, results):
    for tool, times in results.items():
        print(f"{name:10} {tool:8} {median(times):7.2f} s  [{min(times):.2f}–{max(times):.2f}]",
              flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("objeto", type=Path)
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--solo", choices=("pequeños", "fotos", "grande", "papelera"))
    args = parser.parse_args()
    cache = Path.home() / ".cache"
    cache.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="faro-copia-", dir=cache) as tmp:
        base = Path(tmp)
        os.environ.update(XDG_DATA_HOME=str(base / "datos"), GIO_USE_VFS="local")
        with tempfile.TemporaryDirectory() as build:
            fs.API = fs.load(Path(build), args.objeto.resolve(strict=True))
        cases = {"pequeños": lambda: tree(base / "pequeños", 10000, 4096),
                 "fotos": lambda: tree(base / "fotos", 150, 22 << 20),
                 "grande": lambda: large(base / "grande.bin")}
        for name, make in cases.items():
            if args.solo not in (None, name):
                continue
            src, dst = make(), base / "destino"
            tools = {"Faro": lambda: faro(fs.COPY, src, dst),
                     "cp": lambda: cp(src, dst), "cp+sync": lambda: cp_sync(src, dst)}
            results = {tool: [] for tool in tools}
            for i in range(args.rondas):
                for tool in list(tools)[::-1 if i % 2 else 1]:
                    results[tool].append(timed(tools[tool]))
                    shutil.rmtree(dst) if dst.is_dir() else dst.unlink()
            report(name, results)
            shutil.rmtree(src) if src.is_dir() else src.unlink()
        if args.solo in (None, "papelera"):
            # 20 carpetas de 1.000 archivos, como en la prueba de Arke.
            results = {"Faro": [], "gio": []}
            for i in range(args.rondas):
                for tool in list(results)[::-1 if i % 2 else 1]:
                    folders = [tree(base / f"{tool}-{i}-{n}", 1000, 128) for n in range(20)]
                    if tool == "Faro":
                        action = lambda: [faro(fs.TRASH, folder) for folder in folders]
                    else:
                        action = lambda: subprocess.run(["gio", "trash", *folders], check=True)
                    results[tool].append(timed(action))
            report("papelera", results)


if __name__ == "__main__":
    main()
