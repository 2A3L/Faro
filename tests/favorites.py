#!/usr/bin/env python3
"""Ctrl+D, reapertura y conservación de favoritos dañados en un perfil aislado."""
from contextlib import contextmanager
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from urllib.parse import unquote_to_bytes

from ui import Faro, check


@contextmanager
def launch(binary, folder):
    with subprocess.Popen([binary, folder]) as process:
        try:
            app = Faro(process, folder)
            image = Path(f"/proc/{process.pid}/exe")
            check(hashlib.sha256(image.read_bytes()).digest() == binary_digest,
                  "El ejecutable de la prueba cambió")
            yield app
            app.key("ctrl+q")
            check(process.wait(timeout=5) == 0, "Faro no salió limpiamente")
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=4)


def favorites(path):
    if not path.exists():
        return []
    lines = path.read_bytes().splitlines()
    check(lines and lines[0] == b"# Faro favorites v1", "Cabecera inesperada")
    check(all(line.startswith(b"file:///") for line in lines[1:]), "URI local inválida")
    return [unquote_to_bytes(line[7:]) for line in lines[1:]]


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-favorites-") and root / "home" == Path.home()
          and Path(os.environ["XDG_CONFIG_HOME"]) == root / "config"
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere la pantalla y el perfil de prueba")
    dest = root / "config" / "faro" / "favorites.v1"
    folder = root / "Música & 100% #?" / "Notas"
    folder.mkdir(parents=True)
    with launch(binary, folder) as app:
        check(not dest.exists(), "Abrir Faro creó un archivo de favoritos innecesario")
        app.key("ctrl+d")
        app.until(lambda: favorites(dest) == [bytes(folder)], "Guardar el favorito")
        check(dest.stat().st_mode & 0o777 == 0o600, "Permisos inesperados")

    # Otra ventana añadió una carpeta con LF y un byte no UTF-8.
    extra = b"file:///tmp/prueba%0A%FF\n"
    with launch(binary, folder) as app:
        with dest.open("ab") as stream:
            stream.write(extra)
        app.key("ctrl+d")
        app.until(lambda: favorites(dest) == [b"/tmp/prueba\n\xff"],
                  "Quitar el favorito sin perder el de otra ventana")

    bad = b"# Faro favorites v1\nfile:///tmp/falta-fin"
    dest.write_bytes(bad)
    with launch(binary, folder) as app:
        app.key("ctrl+d")
    check(dest.read_bytes() == bad, "Se reemplazó un archivo incompleto")
    print("OK  Favoritos persistentes, combinación entre ventanas y archivo incompleto")


def isolated(binary):
    with tempfile.TemporaryDirectory(prefix="faro-favorites-") as tmp:
        root = Path(tmp)
        env = {
            "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "GDK_BACKEND": "x11",
            "GTK_A11Y": "none", "GSK_RENDERER": "cairo", "GSETTINGS_BACKEND": "memory",
            "GIO_USE_VFS": "local", "G_DEBUG": "fatal-criticals",
            "GDK_DISABLE": "gl:egl:glx:vulkan",
        }
        for key, name in [
            ("HOME", "home"), ("XDG_CONFIG_HOME", "config"), ("XDG_DATA_HOME", "data"),
            ("XDG_CACHE_HOME", "cache"), ("XDG_RUNTIME_DIR", "runtime"), ("TMPDIR", "temp"),
        ]:
            (root / name).mkdir(mode=0o700)
            env[key] = str(root / name)
        return subprocess.run([
            "xvfb-run", "-a", "-s", "-screen 0 1440x960x24", "dbus-run-session", "--",
            sys.executable, "-B", str(Path(__file__).resolve()), str(binary), "--isolated",
        ], env=env, cwd=root, timeout=40).returncode


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True)))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        exe = Path(sys.argv[1])
        binary_digest = hashlib.sha256(exe.read_bytes()).digest()
        print("SHA-256", binary_digest.hex(), flush=True)
        run(exe)
    else:
        sys.exit("Uso: python3 tests/favorites.py build/faro")
