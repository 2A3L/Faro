#!/usr/bin/env python3
"""Faro frente a rustyfiles para Linux en Xvfb: abrir carpetas y copiar con Ctrl+C y Ctrl+V.

Uso: python3 -B tests/bench_rustyfiles.py build/faro CARPETA_APPIMAGE [--rondas 3]

CARPETA_APPIMAGE es el squashfs-root que deja «--appimage-extract», ejecutado dentro de bubblewrap
(ver docs/rendimiento/comparativa.md). rustyfiles
corre dentro de bubblewrap, sin red y con una carpeta personal desechable.
Sin GPU dibuja con llvmpipe, que le cuesta tiempo y memoria.
"""
import argparse
import os
from pathlib import Path
import shutil
import signal
from statistics import median
import subprocess
import sys
import tempfile
import time

from bench import Screen, xdo

AREA = (0, 0, 1440, 960)


def sandbox(appdir, work, folder):
    links = [a for name, target in (("/lib", "usr/lib"), ("/lib64", "usr/lib"), ("/bin", "usr/bin"))
             for a in ("--symlink", target, name)]
    socket = "/tmp/.X11-unix/X" + os.environ["DISPLAY"].rpartition(":")[2].split(".")[0]
    return ["bwrap", "--ro-bind", "/usr", "/usr", *links, "--ro-bind", "/etc", "/etc",
            "--ro-bind", str(appdir), "/app", "--proc", "/proc", "--dev", "/dev",
            "--tmpfs", "/tmp", "--bind", str(work), str(work),
            "--ro-bind", socket, socket,
            "--ro-bind", os.environ["XAUTHORITY"], "/tmp/xauth",
            "--setenv", "XAUTHORITY", "/tmp/xauth", "--unshare-all", "--die-with-parent",
            "/app/usr/bin/rustyfiles", str(folder)]


def launch(apps, name, work, folder):
    command = [apps["Faro"], folder] if name == "Faro" else sandbox(apps[name], work, folder)
    with open(work / "log", "ab") as log:
        return subprocess.Popen(command, stdout=log, stderr=log, start_new_session=True)


def stop(proc):
    os.killpg(proc.pid, signal.SIGKILL)
    proc.wait()
    time.sleep(1)


def settle(screen, start, quiet=1.5):
    """Milisegundos hasta el último cambio antes de un rato quieto."""
    last, when = screen.read(*AREA), None
    while time.monotonic() - start < 60:
        frame, now = screen.read(*AREA), time.monotonic()
        if frame != last and sum(a != b for a, b in zip(frame[::401], last[::401])) > 2:
            when = now
        last = frame
        if when and now - when > quiet:
            return 1000 * (when - start)
        time.sleep(0.005)
    raise RuntimeError("La ventana no llegó a quedarse quieta")


def pss(group):
    total = 0
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if os.getpgid(int(proc.name)) == group:
                rows = (proc / "smaps_rollup").read_text().splitlines()
                total += sum(int(r.split()[1]) for r in rows if r.startswith("Pss:"))
        except OSError:
            pass
    return total / 1024


def opening(apps, work, rounds, screen):
    sizes = (1000, 10000, 100000)
    for n in sizes:
        (work / str(n)).mkdir()
        for i in range(n):
            (work / str(n) / f"lote{i:06d}.txt").touch()
    results = {}
    for turn in range(rounds + 1):               # la primera ronda calienta
        for n in sizes:
            for name in list(apps)[::-1 if turn % 2 else 1]:
                xdo("mousemove", "1435", "955")
                time.sleep(0.5)
                start = time.monotonic()
                proc = launch(apps, name, work, work / str(n))
                visible = settle(screen, start)
                time.sleep(1)
                memory = pss(proc.pid)
                stop(proc)
                if turn:
                    results.setdefault((n, name), []).append((visible, memory))
    for (n, name), rows in results.items():
        times = [row[0] for row in rows]
        print(f"Abrir {n:6} {name:10} {median(times):6.0f} ms  [{min(times):.0f}–{max(times):.0f}]  "
              f"{median(row[1] for row in rows):6.1f} MiB", flush=True)


def keys(*names):
    for name in names:
        xdo("key", "--clearmodifiers", name)
        time.sleep(0.7)


def copying(apps, work, rounds, label, count, size):
    source = work / "origen"
    data = source / "datos"
    data.mkdir(parents=True)
    block = os.urandom(size)
    for i in range(count):
        (data / f"f{i:05d}").write_bytes(block)
    results = {name: [] for name in apps}
    for turn in range(rounds):
        for name in list(apps)[::-1 if turn % 2 else 1]:
            target = work / "destino"
            target.mkdir()
            (work / "log").write_bytes(b"")
            proc = launch(apps, name, work, source)
            deadline, found = time.monotonic() + 60, []
            # xdotool omite por nombre las ventanas SDL; rustyfiles, en su caja,
            # solo se encuentra por nombre.
            query = ["--pid", str(proc.pid)] if name == "Faro" else ["--name", "."]
            while not found and time.monotonic() < deadline:
                time.sleep(1)
                found = subprocess.run(["xdotool", "search", "--onlyvisible", *query],
                                       capture_output=True, text=True).stdout.split()
            if not found:
                raise RuntimeError(f"{name} no abrió su ventana (código {proc.poll()}):\n"
                                   + (work / "log").read_text(errors="replace")[-1500:])
            time.sleep(6)                        # listado completo antes de teclear
            window = found[-1]
            subprocess.run(["xdotool", "windowfocus", window], capture_output=True)
            xdo("mousemove", "700", "600")
            if name == "rustyfiles":
                xdo("click", "1")
            time.sleep(0.5)
            keys("ctrl+a", "ctrl+c", "ctrl+l")
            xdo("type", "--delay", "5", str(target))
            keys("Return")
            os.sync()
            time.sleep(3)
            start = time.monotonic()
            xdo("key", "--clearmodifiers", "ctrl+v")
            copy = target / "datos"
            while True:                          # publicada y sin temporales
                if copy.is_dir():
                    names = os.listdir(copy)
                    if len(names) == count and not any(n.endswith(".rf-part") for n in names):
                        break
                if time.monotonic() - start > 300:
                    raise RuntimeError(f"{name} no terminó la copia")
                time.sleep(0.02)
            results[name].append(time.monotonic() - start)
            stop(proc)
            shutil.rmtree(target)
    for name, times in results.items():
        print(f"Copiar {label:24} {name:10} {median(times):6.2f} s  "
              f"[{min(times):.2f}–{max(times):.2f}]", flush=True)
    shutil.rmtree(source)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("faro", type=Path)
    parser.add_argument("appdir", type=Path)
    parser.add_argument("--rondas", type=int, default=3)
    parser.add_argument("--solo-copia", action="store_true")
    parser.add_argument("--isolated", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    apps = {"Faro": str(args.faro.resolve(strict=True)),
            "rustyfiles": str(args.appdir.resolve(strict=True))}
    if args.isolated:
        work, screen = Path.cwd(), Screen()
        if not args.solo_copia:
            opening(apps, work, args.rondas, screen)
        copying(apps, work, args.rondas, "10.000 archivos de 4 KB", 10000, 4096)
        copying(apps, work, args.rondas, "150 archivos de 22 MB", 150, 22 << 20)
        return 0
    cache = Path.home() / ".cache"               # en disco, no en tmpfs
    cache.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="faro-vs-", dir=cache) as tmp:
        work = Path(tmp)
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8",
               "SDL_VIDEO_DRIVER": "x11", "GIO_USE_VFS": "local"}
        for name in ("HOME", "XDG_RUNTIME_DIR"):
            (work / name.lower()).mkdir(mode=0o700)
            env[name] = str(work / name.lower())
        return subprocess.call([
            "xvfb-run", "-a", "-s", "-noreset -screen 0 1440x960x24", "dbus-run-session", "--",
            sys.executable, "-B", str(Path(__file__).resolve()), "--isolated",
            "--rondas", str(args.rondas), *(["--solo-copia"] if args.solo_copia else []),
            apps["Faro"], apps["rustyfiles"]], cwd=work, env=env)


if __name__ == "__main__":
    sys.exit(main())
