#!/usr/bin/env python3
"""Prueba del cliente SDL en su propia pantalla X11 y con datos desechables.

Uso: python3 -B tests/light_ui.py build/faro
Requiere Xvfb, xvfb-run, xauth, xdotool, dbus-run-session y Pillow.
"""
from contextlib import contextmanager
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, unquote_to_bytes
from PIL import ImageGrab


def check(condition, message):
    if not condition:
        raise AssertionError(message)


def xdo(*args, search=False):
    reply = subprocess.run(["xdotool", *map(str, args)], capture_output=True,
                           text=True, timeout=4)
    if reply.returncode and not (search and reply.returncode == 1):
        raise RuntimeError(f"xdotool {args}: {reply.stderr.strip()}")
    return reply.stdout.strip()


class Window:
    def __init__(self, process, folder):
        self.process = process
        self.wid = self.wait(self.find_window, "Abrir la ventana")
        self.at(folder)

    def focus(self):
        # Antes del primer dibujo SDL ya expone la ventana, pero aún puede
        # descartar eventos de texto que se adelanten al diálogo de entrada.
        x, y = self.origin()
        header = (x, y, x + 200, y + 64)
        self.wait(lambda: ImageGrab.grab(header, xdisplay=os.environ["DISPLAY"])
                  .convert("L").getextrema()[1] > 145, "Dibujar la cabecera de Faro")
        xdo("windowfocus", "--sync", self.wid)

    def find_window(self):
        # Hay versiones de SDL que publican WM_NAME con tipo UTF-8. En ellas
        # xdotool lee el título pero omite la ventana al buscar por nombre.
        for option, value in [("--name", "Faro"), ("--pid", self.process.pid)]:
            ids = xdo("search", "--onlyvisible", option, value, search=True)
            for wid in ids.splitlines():
                if "Faro" in xdo("getwindowname", wid):
                    return wid

    def wait(self, test, goal):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            code = self.process.poll()
            if code is not None:
                raise RuntimeError(f"{goal}. Faro salió con código {code}")
            value = test()
            if value:
                return value
            time.sleep(0.025)
        title = xdo("getwindowname", self.wid) if hasattr(self, "wid") else "sin ventana"
        raise AssertionError(f"{goal}. Tiempo agotado en «{title}»")

    def at(self, folder):
        expected = f"{folder.name} — Faro"
        self.wait(lambda: xdo("getwindowname", self.wid) == expected, f"Navegar a {folder.name}")

    def key(self, *keys):
        for key in keys:
            xdo("key", "--delay", 16, key)
            time.sleep(0.035)

    def enter(self, value):
        self.key("ctrl+a")
        xdo("type", "--delay", 3, "--", value)
        self.key("Return")

    def go(self, path):
        self.key("ctrl+l")
        self.enter(path)
        self.at(path)

    def rename(self, name):
        self.key("F2")
        self.enter(name)

    def geometry(self):
        geom = dict(line.split("=", 1) for line in
                    xdo("getwindowgeometry", "--shell", self.wid).splitlines())
        return tuple(int(geom[k]) for k in ("X", "Y", "WIDTH", "HEIGHT"))

    def origin(self):
        return self.geometry()[:2]

    def dialog_visible(self):
        # El diálogo SDL atenúa la cabecera y muestra sus botones en el centro.
        # Comprobar ambos evita confundirlo con el mensaje de carpeta vacía.
        x, y, w, h = self.geometry()
        cx, cy = w // 2, h // 2
        frame = ImageGrab.grab((x, y, x + w, y + h), xdisplay=os.environ["DISPLAY"]).convert("L")
        header = frame.crop((0, 0, 200, 64))
        center = frame.crop((cx - 220, cy - 120, cx + 220, cy + 120))
        return header.getextrema()[1] < 145 and sum(center.histogram()[135:]) > 100

    def answer_conflict(self, *keys):
        self.wait(self.dialog_visible, "Mostrar el diálogo de conflicto")
        self.key(*keys)
        self.wait(lambda: not self.dialog_visible(), "Cerrar el diálogo de conflicto")

    def open_first_tile(self):
        # El gestor puede centrar la ventana. La vista nace en (220, 136).
        x, y = self.origin()
        xdo("mousemove", x + 290, y + 194, "click", "--repeat", 2, "--delay", 85, 1)


@contextmanager
def launch(binary, folder, digest):
    with tempfile.TemporaryFile() as log:
        process = subprocess.Popen([binary, folder], stdout=log, stderr=log)
        try:
            # Popen puede volver mientras el hijo aún es el intérprete de Python.
            exe, launcher = Path(f"/proc/{process.pid}/exe"), os.path.realpath(sys.executable)
            for _ in range(200):
                if os.readlink(exe) != launcher:
                    break
                time.sleep(0.01)
            check(sha256(exe.read_bytes()).digest() == digest,
                  "Se sustituyó el ejecutable durante la prueba")
            app = Window(process, folder)
            yield app
            app.key("ctrl+q")
            check(process.wait(timeout=4) == 0, "Cierre incorrecto")
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
            log.seek(0)
            output = log.read().decode(errors="replace")
            if output:
                print(output, file=sys.stderr)
        check("CRITICAL" not in output, "Diagnóstico crítico en la aplicación")


def navigation(app, folder):
    draft, album = folder / "borrador uno", folder / "album dos"
    app.focus()
    app.key("ctrl+shift+n")
    app.wait(app.dialog_visible, "Mostrar Nueva carpeta")
    app.enter(draft.name)
    app.wait(draft.is_dir, "Crear la carpeta")
    app.key("Home")
    app.rename(album.name)
    app.wait(lambda: album.is_dir() and not draft.exists(), "Cambiar el nombre de la carpeta")
    app.open_first_tile()
    app.at(album)
    for key, target in [("alt+Up", folder), ("alt+Left", album), ("alt+Right", folder)]:
        app.key(key)
        app.at(target)
    app.key("ctrl+n")
    app.enter("vacio.txt")
    app.wait((folder / "vacio.txt").is_file, "Crear un archivo")
    check((folder / "vacio.txt").stat().st_size == 0, "El archivo nuevo no está vacío")
    app.key("ctrl+f")
    xdo("type", "--delay", 8, "--", "lbu")
    app.key("Return")
    app.at(album)
    print("OK  Crear, renombrar, abrir con doble clic, historial y filtro", flush=True)
    return album


def transfer(app, root):
    src, copy, move, conflict = (root / n for n in ["origen", "copia", "mover", "conflicto"])
    for folder in (src, copy, move, conflict):
        folder.mkdir()
    name, data = "música & 100%.bin", bytes(range(256)) * 4096
    (src / name).write_bytes(data)
    (src / ".oculto").write_bytes(b"privado")
    (src / "album").mkdir()
    (src / "album" / "nota").write_bytes(b"prueba")
    (src / "album" / "enlace").symlink_to("../" + name)
    app.go(src)
    app.key("ctrl+2", "ctrl+a", "ctrl+c")
    app.go(copy)
    app.key("ctrl+v")
    app.wait(lambda: (copy / name).exists() and (copy / "album" / "nota").exists(),
             "Copiar la selección en lista")
    check((copy / name).read_bytes() == (src / name).read_bytes() == data, "Copia binaria")
    check((copy / "album" / "nota").read_bytes() == b"prueba", "Copia recursiva")
    check(os.readlink(copy / "album" / "enlace") == "../" + name, "Se siguió el enlace")
    check(not (copy / ".oculto").exists(), "Se copió una entrada no visible")
    app.go(src)
    app.key("ctrl+1", "ctrl+h", "ctrl+a", "ctrl+c")
    app.go(move)
    app.key("ctrl+v")
    app.wait(lambda: all((move / n).exists() for n in (name, ".oculto", "album")),
             "Copiar la selección con ocultos")
    check((move / ".oculto").read_bytes() == b"privado", "Copia de archivo oculto")

    # Un lote acredita tanto el traslado normal como el rechazo de la colisión.
    (conflict / name).write_bytes(b"destino")
    app.key("ctrl+h", "ctrl+a", "ctrl+x")
    app.go(conflict)
    app.key("ctrl+v")
    app.wait(lambda: (conflict / "album" / "nota").exists(), "Mover la carpeta de control")
    app.wait(app.dialog_visible, "Esperar confirmación antes de resolver el conflicto")
    check((conflict / name).read_bytes() == b"destino" and (move / name).read_bytes() == data,
          "Se modificó un archivo antes de pedir confirmación")
    app.answer_conflict("Escape")
    check(not (move / "album").exists(), "El traslado conservó la carpeta original")
    check((conflict / name).read_bytes() == b"destino" and (move / name).read_bytes() == data,
          "Se perdió una de las versiones del archivo en conflicto")
    check(set(os.listdir(conflict)) == {"album", name}, "Esc produjo una copia inesperada")
    print("OK  Copia de árbol, enlace, Unicode, ocultos y movimiento con colisión", flush=True)


def monitor_and_trash(app, root):
    folder = root / "vigilar"
    folder.mkdir()
    selected, backup = folder / "nota elegida.txt", root / "respaldo"
    selected.write_bytes(b"primero")
    app.go(folder)
    app.key("Home")
    # Conservar el inodo original fuera de la carpeta fuerza una identidad nueva.
    selected.rename(backup)
    selected.write_bytes(b"sustituto")
    time.sleep(0.5)
    app.key("Delete", "alt+m")
    time.sleep(0.12)
    check(backup.read_bytes() == b"primero" and selected.read_bytes() == b"sustituto",
          "Se transfirió una selección antigua a un sustituto del mismo nombre")
    app.key("Escape", "Home")
    neighbor = folder / "aaa.txt"
    neighbor.write_bytes(b"vecino")
    time.sleep(0.5)
    # La selección debe sobrevivir a un cambio de posición, sin F5 de rescate.
    renamed = folder / "nota nueva.txt"
    app.rename(renamed.name)
    app.wait(renamed.exists, "Conservar la selección al insertar otro elemento")
    check(renamed.read_bytes() == b"sustituto" and neighbor.read_bytes() == b"vecino",
          "Se renombró el vecino")
    app.key("End", "Delete", "Return")
    time.sleep(0.12)
    check(renamed.exists(), "Intro no canceló la papelera por defecto")
    app.key("End", "Delete", "Tab", "Return")
    trash = root / "data" / "Trash"
    info = trash / "info" / (renamed.name + ".trashinfo")
    app.wait(lambda: not renamed.exists() and info.exists(), "Confirmar la papelera")
    check((trash / "files" / renamed.name).read_bytes() == b"sustituto", "Bytes de papelera")
    check(f"Path={renamed}" in unquote(info.read_text()).splitlines(), "Ruta de recuperación")
    check(neighbor.read_bytes() == b"vecino", "La papelera afectó al vecino")
    print("OK  Identidad, cambios externos y papelera cancelada y confirmada", flush=True)


def stale_actions(app, root):
    folder, old = root / "pruebas", root / "pruebas anteriores"
    folder.mkdir()
    for name in ("dato uno", "dato dos"):
        (folder / name).mkdir()
    app.go(folder)
    app.key("Home", "Return")
    app.at(folder / "dato dos")
    app.key("alt+Up")
    app.at(folder)
    app.key("Home", "ctrl+f")
    xdo("type", "--delay", 8, "--", "dato")
    app.key("Return")
    time.sleep(0.12)
    app.at(folder)
    app.key("Escape", "ctrl+n")
    # Cambia el directorio, conservando la ruta del diálogo abierto.
    folder.rename(old)
    folder.mkdir()
    app.enter("rechazar.txt")
    time.sleep(0.25)
    check(not (old / "rechazar.txt").exists() and not list(folder.iterdir()),
          "Se aceptó un diálogo tras sustituir su carpeta")
    # El mismo gesto debe funcionar al entrar de nuevo con el destino vigente.
    app.key("Escape")
    app.go(old)
    app.go(folder)
    app.key("ctrl+n")
    app.enter("control.txt")
    app.wait((folder / "control.txt").is_file, "Crear tras volver a la carpeta vigente")
    check(os.listdir(folder) == ["control.txt"], "Se ejecutó una creación obsoleta")
    print("OK  Filtro ambiguo y sustitución de carpeta durante Ctrl+N", flush=True)


def large_folder(app, folder):
    # El título de SDL precede al primer dibujo. Esperar tinta en el nombre
    # de la primera celda, sin pedir que sea un nombre concreto ni usar F5.
    x, y = app.origin()
    label = (x + 252, y + 228, x + 360, y + 255)

    def letters():
        frame = ImageGrab.grab(label, xdisplay=os.environ["DISPLAY"]).convert("L")
        low, high = frame.getextrema()
        if high - low < 100:
            return set()
        # La selección cambia el fondo. Se conserva la forma del texto claro.
        return {i for i, p in enumerate(frame.tobytes()) if p > (low + high) // 2}

    def same(first, other):
        return len(first ^ other) <= 0.04 * len(first)

    first = app.wait(letters, "Mostrar la primera entrada de 10.000")
    app.focus()
    app.key("Home")
    check(same(first, letters()), "La primera celda visible cambió al pulsar Inicio")
    # Dos controles visuales. El vacío descarta un fotograma de la navegación
    # anterior. Una sola entrada proporciona la forma exacta de «n0000».
    empty, sample = folder.parent / "vacia", folder.parent / "referencia"
    empty.mkdir()
    sample.mkdir()
    (sample / "n0000").touch()
    for target in (sample, folder):
        app.go(empty)
        app.wait(lambda: not letters(), "Descartar el dibujo anterior")
        app.go(target)
        loaded = app.wait(letters, f"Primera entrada de {target.name}")
        check(same(first, loaded), f"La primera celda difiere de n0000 en {target.name}")
    for shortcut, number, new in [("Home", 0, "a-primero"), ("End", 9999, "z-ultimo")]:
        src, dst = folder / f"n{number:04d}", folder / new
        app.key(shortcut)
        app.rename(new)
        app.wait(dst.exists, f"Renombrar {shortcut} en la carpeta de 10.000")
        check(not src.exists() and dst.read_text() == str(number), f"Orden incorrecto en {shortcut}")
    check(len(os.listdir(folder)) == 10000, "Cambió el total de entradas")
    print("OK  Primer y último archivo correctos al abrir 10.000 entradas", flush=True)


def favorites(file):
    if not file.exists():
        return []
    lines = file.read_bytes().splitlines()
    check(lines[:1] == [b"# Faro favorites v1"] and
          all(line.startswith(b"file:///") for line in lines[1:]), "Formato de favoritos")
    return [unquote_to_bytes(line[7:]) for line in lines[1:]]


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere la pantalla y el perfil temporales")
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    start, big = root / "inicio", root / "diez-mil"
    start.mkdir()
    big.mkdir()
    prefs = root / "config" / "faro" / "favorites.v1"
    with launch(binary, start, digest) as app:
        favorite = navigation(app, start)
        app.key("ctrl+d")
        app.wait(lambda: favorites(prefs) == [bytes(favorite)], "Añadir favorito con Ctrl+D")
        transfer(app, root)
        monitor_and_trash(app, root)
        stale_actions(app, root)
    for n in reversed(range(10000)):
        (big / f"n{n:04d}").write_text(str(n))
    with launch(binary, big, digest) as app:
        large_folder(app, big)
        app.go(favorite)
        check(favorites(prefs) == [bytes(favorite)], "Se perdió el favorito al reiniciar")
        app.key("ctrl+d")
        app.wait(lambda: not favorites(prefs), "Quitar el favorito tras reabrir")
    print("OK  Ctrl+D y persistencia entre procesos", flush=True)


def isolated(binary, driver=__file__, lang="C.UTF-8"):
    with tempfile.TemporaryDirectory(prefix="faro-light-", dir="/tmp") as tmp:
        root = Path(tmp)
        env = {
            "PATH": os.environ["PATH"], "LANG": lang, "SDL_VIDEO_DRIVER": "x11",
            "SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR": "0", "GIO_USE_VFS": "local",
            "GSETTINGS_BACKEND": "memory", "LIBGL_ALWAYS_SOFTWARE": "1",
            "MESA_SHADER_CACHE_DISABLE": "true",
        }
        for key, name in [
            ("HOME", "home"), ("XDG_CONFIG_HOME", "config"), ("XDG_DATA_HOME", "data"),
            ("XDG_CACHE_HOME", "cache"), ("XDG_RUNTIME_DIR", "runtime"),
            ("XDG_STATE_HOME", "state"), ("TMPDIR", "temp"),
            ("XDG_DATA_DIRS", "share"), ("XDG_CONFIG_DIRS", "etc"),
        ]:
            (root / name).mkdir(mode=0o700)
            env[key] = str(root / name)
        # Exponer recursos del sistema pero ninguna aplicación ni portal del
        # escritorio real, incluso cuando se prueba un receptor de text/plain.
        for item in ("mime", "icons", "glib-2.0", "fonts"):
            (root / "share" / item).symlink_to(Path("/usr/share") / item)
        bus = root / "session.conf"
        bus.write_text(
            f"<busconfig><type>session</type><listen>unix:tmpdir={root}/runtime</listen>"
            '<auth>EXTERNAL</auth><policy context="default">'
            '<allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/>'
            '</policy></busconfig>'
        )
        help_text = subprocess.check_output(["xvfb-run", "--help"], text=True)
        display = "-d" if "--auto-display" in help_text else "-a"
        return subprocess.run([
            "xvfb-run", display, "-w", "1", "-s", "-screen 0 1440x960x24",
            "dbus-run-session", f"--config-file={bus}", "--",
            sys.executable, "-B", str(Path(driver).resolve()),
            str(binary), "--isolated",
        ], cwd=root, env=env, timeout=75).returncode


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True)))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/light_ui.py build/faro")
