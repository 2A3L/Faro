#!/usr/bin/env python3
"""Apertura real por GIO en Faro (SDL3 o GTK).

Uso: python3 -B tests/open.py build/faro
     python3 -B tests/open.py build/faro-gtk
Requiere las herramientas de tests/ui.py, gio y update-desktop-database.
La aplicación receptora y sus asociaciones sólo existen durante la prueba.
"""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def associate(root):
    apps = root / "data/applications"
    apps.mkdir()
    receiver = root / "recibir.py"
    receiver.write_text("""import hashlib, json, sys
from pathlib import Path
args = sys.argv[1:]
hashes = [hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None
          for path in map(Path, args)]
with (Path.home() / 'recibos').open('a') as stream:
    print(json.dumps([args, hashes]), file=stream)
""")
    (apps / "faro-prueba.desktop").write_text(
        "[Desktop Entry]\nType=Application\nName=Receptor de prueba\n"
        f'Exec="{sys.executable}" "{receiver}" %F\n'
        "MimeType=text/plain;\nTerminal=false\nNoDisplay=true\n"
    )
    (root / "config/mimeapps.list").write_text(
        "[Default Applications]\ntext/plain=faro-prueba.desktop;\n"
    )
    subprocess.run(["update-desktop-database", apps], check=True)
    default = subprocess.check_output(["gio", "mime", "text/plain"], text=True)
    if not default.splitlines()[0].endswith("faro-prueba.desktop"):
        raise RuntimeError(default)


def exercise(binary):
    from ui import Faro, check, xdo

    class Window(Faro):
        def windows(self):
            # SDL puede publicar WM_NAME en UTF-8 sin que xdotool lo encuentre por nombre.
            return xdo("search", "--onlyvisible", "--pid", self.process.pid,
                       search=True).splitlines()

    root = Path.cwd()
    check(root.name.startswith("faro-open-") and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere un perfil y una pantalla temporales")
    associate(root)
    start = root / "inicio"
    folder = start / "Árbol hijo"
    folder.mkdir(parents=True)
    name = folder / "canción & 100% %20 漢字.txt"
    content = "Al abrir, comprueba mi contenido. ¿Sí?\n".encode()
    name.write_bytes(content)
    digest = hashlib.sha256(content).hexdigest()
    receipt = Path.home() / "recibos"
    receipt.touch()

    def received():
        return [json.loads(line) for line in receipt.read_text().splitlines()]

    def click(count, row=0):
        # Punto común al primer icono y a la primera fila en escala 1. SDL centra la ventana.
        geometry = xdo("getwindowgeometry", "--shell", app.main)
        origin = dict(line.split("=", 1) for line in geometry.splitlines())
        xdo("mousemove", int(origin["X"]) + 307, int(origin["Y"]) + 194 + 48 * row)
        time.sleep(0.12)
        xdo("click", "--repeat", count, "--delay", 85, 1)

    def verify(count):
        app.until(lambda: len(received()) >= count, "Entrega al manejador de text/plain")
        check(received() == [[[str(name)], [digest]]] * count, f"Entrega incorrecta: {received()}")
        check(name.read_bytes() == content, "La apertura modificó el original")

    process = subprocess.Popen([binary, start])
    try:
        app = Window(process, start)
        elf = Path(f"/proc/{process.pid}/exe")
        print("SHA-256", hashlib.sha256(elf.read_bytes()).hexdigest(), elf, flush=True)
        click(2)
        app.at(folder)
        check(not received(), "La carpeta se envió al receptor")
        app.key("ctrl+a", "Return")
        verify(1)
        app.key("Escape")
        click(2)
        verify(2)
        print("OK  Doble clic en carpeta y archivo, Ctrl+A y Enter, ruta y SHA-256", digest)

        multiple = root / "varios & 100%"
        multiple.mkdir()
        expected = []
        for filename in ("uno dos.txt", "uno%20dos.txt"):
            path = multiple / filename
            path.write_text(filename)
            expected.append([[str(path)], [hashlib.sha256(filename.encode()).hexdigest()]])
        app.go(multiple)
        # Sin foco en el primer elemento, GTK no intenta activarlo al recibir Enter.
        click(1)
        app.key("ctrl+a", "Return")
        time.sleep(0.5)
        verify(2)
        print("OK  Sin entregas duplicadas ni apertura de una selección múltiple")
        # Si se decodifica dos veces la URI, ambos nombres apuntan al mismo archivo.
        app.key("Escape", "ctrl+2")
        for row in (0, 1):
            click(2, row)
            app.until(lambda: len(received()) >= 3 + row, "Abrir la fila de control")
        time.sleep(0.2)
        check(sorted(received()[2:]) == sorted(expected), f"Recibos de control: {received()}")
        print("OK  Ctrl+L y doble clic en lista distinguen un espacio de un %20 literal")
        app.key("ctrl+q")
        check(process.wait(timeout=5) == 0, "Faro no salió limpiamente")
    finally:
        if process.poll() is None:
            process.terminate()
            process.wait(timeout=4)


def isolated(binary):
    with tempfile.TemporaryDirectory(prefix="faro-open-", dir="/tmp") as tmp:
        root = Path(tmp)
        env = {
            "PATH": os.environ["PATH"], "LANG": "C.UTF-8",
            "SDL_VIDEO_DRIVER": "x11", "GDK_BACKEND": "x11",
            "GDK_SCALE": "1", "GSK_RENDERER": "cairo", "GTK_A11Y": "none",
            "GSETTINGS_BACKEND": "memory", "GIO_USE_VFS": "local", "G_DEBUG": "fatal-criticals",
            "LIBGL_ALWAYS_SOFTWARE": "1", "GDK_DEBUG": "no-portals",
        }
        for key, name in [
            ("HOME", "home"), ("TMPDIR", "tmp"), ("XDG_CONFIG_HOME", "config"),
            ("XDG_DATA_HOME", "data"), ("XDG_CACHE_HOME", "cache"), ("XDG_STATE_HOME", "state"),
            ("XDG_RUNTIME_DIR", "runtime"), ("XDG_DATA_DIRS", "share"), ("XDG_CONFIG_DIRS", "etc"),
        ]:
            (root / name).mkdir(mode=0o700)
            env[key] = str(root / name)
        # Compartir fuentes, iconos y tipos MIME sin exponer aplicaciones del equipo.
        for item in ("mime", "icons", "glib-2.0", "fonts"):
            (root / "share" / item).symlink_to(Path("/usr/share") / item)
        # Bus privado sin servicios activables del escritorio, incluido el portal de GTK.
        bus = root / "session.conf"
        bus.write_text(
            f"<busconfig><type>session</type><listen>unix:tmpdir={root}/runtime</listen>"
            '<auth>EXTERNAL</auth><policy context="default">'
            '<allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/>'
            '</policy></busconfig>'
        )
        return subprocess.run([
            "xvfb-run", "-a", "-s", "-screen 0 1440x960x24",
            "dbus-run-session", f"--config-file={bus}", "--",
            sys.executable, "-B", Path(__file__).resolve(), binary, "--isolated",
        ], cwd=root, env=env, timeout=45).returncode


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True)))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        exercise(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 tests/open.py build/faro")
