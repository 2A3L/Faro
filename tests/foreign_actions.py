#!/usr/bin/env python3
"""Prueba el portapapeles de archivos entre dos procesos SDL en Xvfb.

Uso: python3 -B tests/foreign_actions.py build/faro
Comparte con light_ui.py la pantalla, el perfil y la sesión D-Bus temporales.
"""
from hashlib import sha256
import os
from pathlib import Path
import sys
import time
from unittest.mock import patch

from light_ui import Window, check, isolated, launch, xdo


def find_by_pid(window):
    # Ambas ventanas tienen Faro en el título. Elegir por PID evita que
    # la prueba acabe copiando y pegando en el mismo proceso por accidente.
    ids = xdo("search", "--onlyvisible", "--pid", window.process.pid, search=True)
    for wid in ids.splitlines():
        if "Faro" in xdo("getwindowname", wid):
            return wid


def activate(window, *, initial=False):
    xdo("windowraise", window.wid)
    if initial:
        window.focus()
    else:
        # La comprobación de arranque espera una cabecera iluminada. Cuando
        # se vuelve al diálogo de conflicto la cabecera debe seguir atenuada.
        xdo("windowfocus", "--sync", window.wid)
    check(xdo("getwindowfocus") == window.wid, "El teclado quedó en otra ventana")


def exchange(sender, receiver, root, first, second):
    extra = root / "nueva-oferta"
    empty = root / "vacia"
    extra.mkdir()
    empty.mkdir()
    original = first / "canción 100% # &.txt"
    pending = second / "pendiente.txt"
    newer = extra / "otro documento.txt"
    newer.write_text("nuevo")
    copied = second / original.name
    moved = second / (original.stem + " (copia).txt")
    latest = second / newer.name

    activate(receiver, initial=True)
    receiver.key("Home", "ctrl+x")
    activate(sender)
    sender.key("Home", "ctrl+c")
    activate(receiver)
    receiver.key("ctrl+v")
    receiver.wait(copied.exists, "Copiar desde la otra ventana")
    check(copied.read_text() == original.read_text() == "origen"
          and pending.read_text() == "no mover", "Se ejecutó el corte desplazado")
    print("OK  Copiar entre procesos y sustituir un corte pendiente", flush=True)

    activate(sender)
    sender.key("Home", "ctrl+x")
    activate(receiver)
    receiver.key("ctrl+v")
    receiver.wait(receiver.dialog_visible, "Resolver la colisión de un corte externo")
    # El receptor conserva la operación en curso, pero al terminar debe
    # respetar que otro proceso ya cambió el contenido del portapapeles.
    activate(sender)
    sender.go(extra)
    sender.key("Home", "ctrl+c")
    activate(receiver)
    receiver.answer_conflict("Tab", "Tab", "Return")
    receiver.wait(lambda: moved.exists() and not original.exists(), "Conservar ambos")
    time.sleep(0.15)  # La publicación en disco precede al final de la tarea.
    receiver.key("ctrl+v")
    receiver.wait(latest.exists, "Pegar la nueva oferta del otro proceso")
    check(copied.read_text() == moved.read_text() == "origen"
          and latest.read_text() == newer.read_text() == "nuevo",
          "Se confundieron los datos de dos ofertas consecutivas")
    print("OK  Conservar ambos y respetar el nuevo portapapeles durante la decisión", flush=True)

    time.sleep(0.15)
    receiver.key("ctrl+z")
    receiver.wait(lambda: not latest.exists(), "Deshacer la copia externa")
    time.sleep(0.15)
    receiver.key("ctrl+z")
    receiver.wait(lambda: original.exists() and not moved.exists(), "Deshacer el corte externo")
    check(copied.read_text() == original.read_text() == "origen"
          and newer.read_text() == "nuevo", "Deshacer alteró el contenido de origen")
    print("OK  Deshacer dos transferencias consecutivas entre procesos", flush=True)

    time.sleep(0.15)
    receiver.key("Home", "ctrl+x")
    activate(sender)
    sender.key("Home", "ctrl+shift+c")
    activate(receiver)
    receiver.go(empty)
    receiver.key("ctrl+v")
    time.sleep(0.25)
    check(not os.listdir(empty) and pending.exists() and copied.exists() and newer.exists(),
          "Se interpretó texto como archivo o se ejecutó un corte antiguo")
    print("OK  El texto de otra aplicación invalida un corte anterior", flush=True)


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and root / "share" == Path(os.environ["XDG_DATA_DIRS"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Esta prueba requiere su propio perfil y pantalla")
    first, second = root / "fuente", root / "destino"
    first.mkdir()
    second.mkdir()
    (first / "canción 100% # &.txt").write_text("origen")
    (second / "pendiente.txt").write_text("no mover")
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    with patch.object(Window, "find_window", find_by_pid):
        with launch(binary, first, digest) as sender:
            activate(sender, initial=True)
            with launch(binary, second, digest) as receiver:
                check(sender.wid != receiver.wid, "Se reutilizó la misma ventana")
                exchange(sender, receiver, root, first, second)
            activate(sender)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/foreign_actions.py build/faro")
