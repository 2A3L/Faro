#!/usr/bin/env python3
"""Prueba de Faro desde su ELF. Requiere Xvfb, xauth, xdotool y dbus-run-session.

Uso: python3 tests/ui.py build/faro
La pantalla, la sesión, las carpetas de usuario y la papelera son desechables.
"""
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote


def check(value, error):
    if not value:
        raise AssertionError(error)


def xdo(*args, search=False):
    result = subprocess.run(
        ["xdotool", *map(str, args)], text=True, capture_output=True, timeout=4
    )
    if result.returncode and not (search and result.returncode == 1):
        raise RuntimeError(f"xdotool {args}: {result.stderr.strip()}")
    return result.stdout.strip()


class Faro:
    def __init__(self, process, start):
        self.process = process
        self.main = self.until(
            lambda: next(iter(self.windows()), None), "Aparición de la ventana"
        )
        self.at(start)

    def until(self, test, goal):
        end = time.monotonic() + 5
        while time.monotonic() < end:
            code = self.process.poll()
            if code is not None:
                raise RuntimeError(f"{goal}. Faro terminó con código {code}")
            value = test()
            if value:
                return value
            time.sleep(0.05)
        titles = [xdo("getwindowname", wid) for wid in self.windows()]
        raise AssertionError(f"{goal}. Tiempo agotado. Ventanas: {titles}")

    def windows(self):
        return xdo(
            "search", "--all", "--onlyvisible", "--pid", self.process.pid,
            "--name", ".", search=True,
        ).splitlines()

    def at(self, folder):
        title = f"{folder.name} — Faro"
        self.until(lambda: xdo("getwindowname", self.main) == title, f"Navegar a {title}")
        xdo("windowfocus", "--sync", self.main)
        # La enumeración del directorio en GTK es asíncrona, posterior al título.
        time.sleep(0.22)

    def key(self, *keys):
        for key in keys:
            xdo("key", "--delay", "22", key)
            time.sleep(0.07)

    def write(self, text):
        xdo("type", "--delay", "5", "--", str(text))
        time.sleep(0.08)

    def go(self, folder):
        self.key("ctrl+l", "ctrl+a")
        self.write(folder)
        self.key("Return")
        self.at(folder)

    def dialog(self, shortcut, name=None, *, confirm="Return"):
        self.key(shortcut)
        wid = self.until(
            lambda: next((w for w in self.windows() if w != self.main), None),
            f"Diálogo de {shortcut}",
        )
        xdo("windowfocus", "--sync", wid)
        time.sleep(0.1)
        if name is not None:
            self.key("ctrl+a")
            self.write(name)
        self.key(confirm)
        self.until(lambda: wid not in self.windows(), f"Cerrar diálogo de {shortcut}")
        xdo("windowfocus", "--sync", self.main)
        time.sleep(0.18)


def exercise(app, start, trash):
    first, renamed = start / "borrador uno", start / "edicion dos"
    app.dialog("ctrl+shift+n", first.name)
    app.until(first.is_dir, "Crear una carpeta con espacios")
    app.key("ctrl+a")
    app.dialog("F2", renamed.name)
    app.until(lambda: renamed.is_dir() and not first.exists(), "Cambiar nombre")
    app.key("ctrl+a", "Return")
    app.at(renamed)
    for key, target in [("alt+Up", start), ("alt+Left", renamed), ("alt+Right", start)]:
        app.key(key)
        app.at(target)
    print("OK  Crear, renombrar, abrir, subir y recorrer el historial", flush=True)

    src, dest, full, move, conflict, discard = [
        start.parent / name for name in
        ("origen", "copia", "completa", "mover", "conflicto", "papelera")
    ]
    for directory in (src, dest, full, move, conflict, discard):
        directory.mkdir()
    name = "música & 100%.bin"
    data = bytes(range(256)) * 4096
    (src / name).write_bytes(data)
    (src / ".oculto").write_bytes(b"privado")
    (src / "album" / "nivel").mkdir(parents=True)
    (src / "album" / "nivel" / "foto").write_bytes(b"prueba")
    (src / "album" / "enlace").symlink_to("../" + name)
    app.go(src)
    app.key("ctrl+f")
    app.write("lbu")
    time.sleep(0.35)
    app.key("Return")
    app.at(src / "album")
    app.key("alt+Up")
    app.at(src)
    print("OK  Ruta y filtro por subcadena sobre una carpeta real", flush=True)

    for target, keys, hidden in [(dest, ["ctrl+2"], False), (full, ["ctrl+1", "ctrl+h"], True)]:
        app.key("F5")
        time.sleep(0.25)
        app.key(*keys, "ctrl+a", "ctrl+c")
        app.go(target)
        app.key("ctrl+v")
        app.until(
            lambda: (target / name).exists() and (target / "album" / "nivel" / "foto").exists(),
            f"Copia de varias entradas en {target.name}",
        )
        check((target / name).read_bytes() == data, "Cambió el contenido binario")
        check((target / "album" / "nivel" / "foto").read_bytes() == b"prueba", "Copia anidada")
        check(os.readlink(target / "album" / "enlace") == "../" + name, "Se siguió el enlace")
        check((target / ".oculto").exists() == hidden, "No se respetó el filtro de ocultos")
        if hidden:
            check((target / ".oculto").read_bytes() == b"privado", "Copia de archivo oculto")
        check((src / name).read_bytes() == data, "La copia modificó el original")
        app.go(src)
    print("OK  Lista e iconos, recarga, ocultos, Unicode, copia recursiva y enlace", flush=True)

    # El primer movimiento acredita que se ejecutó el lote que debe rechazar el segundo.
    (move / "a.txt").write_bytes(b"control")
    (move / "z.txt").write_bytes(b"origen")
    (conflict / "z.txt").write_bytes(b"destino")
    app.go(move)
    app.key("ctrl+a", "ctrl+x")
    app.go(conflict)
    app.key("ctrl+v")
    app.until(lambda: (conflict / "a.txt").exists(), "Mover el control del lote")
    time.sleep(0.3)
    check((conflict / "a.txt").read_bytes() == b"control" and not (move / "a.txt").exists(),
          "El movimiento de control quedó incompleto")
    check((move / "z.txt").read_bytes() == b"origen", "Se perdió el origen de la colisión")
    check((conflict / "z.txt").read_bytes() == b"destino", "Se reemplazó el destino")
    print("OK  Cortar y pegar con colisión conserva los dos archivos en conflicto", flush=True)

    # Un cambio externo no debe transferir la selección al siguiente elemento.
    old, item = discard / "anterior", discard / "mi nota.txt"
    old.touch()
    app.go(discard)
    app.key("ctrl+a")
    item.write_bytes(b"recuperable")
    old.unlink()
    time.sleep(0.55)
    app.key("Delete")
    time.sleep(0.25)
    check(app.windows() == [app.main] and item.exists(), "Selección obsoleta tras cambio externo")
    app.key("ctrl+a")
    app.dialog("Delete")
    check(item.read_bytes() == b"recuperable", "La opción predeterminada no canceló")
    app.key("ctrl+a")
    app.dialog("Delete", confirm="alt+m")
    info = trash / "info" / (item.name + ".trashinfo")
    app.until(lambda: not item.exists() and info.exists(), "Mover a la papelera")
    check((trash / "files" / item.name).read_bytes() == b"recuperable", "Contenido perdido")
    check(f"Path={item}" in unquote(info.read_text()).splitlines(), "Origen de papelera incorrecto")
    print("OK  Cambios externos, cancelación y papelera con datos para recuperar", flush=True)


def run(binary, root):
    check(root.name.startswith("faro-ui-") and root == Path.cwd()
          and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "La prueba solo puede operar en su entorno temporal")
    start = root / "inicio"
    start.mkdir()
    log = root / "faro.log"
    try:
        with log.open("wb") as stream:
            process = subprocess.Popen([binary, start], cwd=root, stdout=stream, stderr=stream)
            try:
                app = Faro(process, start)
                elf = Path(f"/proc/{process.pid}/exe")
                print("SHA-256", hashlib.sha256(elf.read_bytes()).hexdigest(), flush=True)
                exercise(app, start, root / "data" / "Trash")
                app.key("ctrl+q")
                check(process.wait(timeout=5) == 0, "Faro no salió limpiamente")
            finally:
                if process.poll() is None:
                    process.terminate()
                    process.wait(timeout=4)
        check(b"CRITICAL" not in log.read_bytes(), "Errores críticos de GTK o GLib")
    finally:
        if log.stat().st_size:
            print(log.read_text(errors="replace"), file=sys.stderr)


def isolated(binary):
    with tempfile.TemporaryDirectory(prefix="faro-ui-") as tmp:
        root = Path(tmp)
        env = {
            "PATH": os.environ["PATH"], "LANG": "C.UTF-8", "GDK_BACKEND": "x11",
            "GTK_A11Y": "none", "GSK_RENDERER": "cairo", "GSETTINGS_BACKEND": "memory",
            "GIO_USE_VFS": "local", "LIBGL_ALWAYS_SOFTWARE": "1",
        }
        for key, name in [
            ("HOME", "home"), ("XDG_DATA_HOME", "data"), ("XDG_CACHE_HOME", "cache"),
            ("XDG_CONFIG_HOME", "config"), ("XDG_RUNTIME_DIR", "runtime"),
            ("XDG_STATE_HOME", "state"), ("TMPDIR", "temp"),
        ]:
            (root / name).mkdir(mode=0o700)
            env[key] = str(root / name)
        return subprocess.run([
            "xvfb-run", "-a", "-s", "-screen 0 1440x960x24", "dbus-run-session", "--",
            sys.executable, "-B", str(Path(__file__).resolve()), str(binary), "--isolated",
        ], cwd=root, env=env, timeout=90).returncode


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True)))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]), Path(os.environ["HOME"]).parent)
    else:
        sys.exit("Uso: python3 tests/ui.py build/faro")
