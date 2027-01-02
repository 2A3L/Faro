#!/usr/bin/env python3
"""Aceptación de pestañas, paneles, transferencias y búsqueda recursiva.

Uso: python3 -B tests/workspaces.py build/faro
Comparte Xvfb y el perfil temporal de light_ui.py. Para recibir archivos
de texto se necesitan también gio y update-desktop-database.
"""
from contextlib import contextmanager
import ctypes
from hashlib import sha256
import json
import os
from pathlib import Path
import select
import struct
import sys
import time

from light_ui import check, isolated, launch, xdo
from open import associate


def tabs(app, base):
    first, second = base / "uno", base / "dos"
    first.mkdir()
    second.mkdir()
    app.go(first)
    app.key("ctrl+t")
    app.at(first)
    app.key("ctrl+n")
    app.enter("duplicada")
    app.wait((first / "duplicada").is_file, "La pestaña nueva conserva la ubicación")
    app.go(second)
    app.key("ctrl+Tab")
    app.at(first)
    app.key("ctrl+Tab")
    app.at(second)
    app.key("ctrl+n")
    app.enter("otra")
    app.wait((second / "otra").is_file, "Crear en la segunda pestaña")
    app.key("ctrl+w")
    app.at(first)
    app.key("ctrl+Tab")
    app.at(first)
    check(os.listdir(first) == ["duplicada"] and os.listdir(second) == ["otra"],
          "Se mezclaron los destinos entre pestañas")


def tab_button(app, base):
    other = base / "otra"
    other.mkdir()
    # Centro del botón en cada tamaño, a la izquierda de Nuevo, del orden y de las vistas.
    for width, height, x, details in [(1170, 744, 671, False), (640, 420, 201, False),
                                       (640, 420, 91, True)]:
        xdo("windowsize", app.wid, width, height, "windowmove", app.wid, 0, 0)
        app.wait(lambda: app.geometry() == (0, 0, width, height), "Ajustar ventana")
        if details:
            app.key("F4")
        time.sleep(.12)
        xdo("mousemove", x, 100, "click", 1)
        app.go(other)
        app.key("ctrl+Tab")
        app.at(base)
        app.key("ctrl+Tab")
        app.at(other)
        app.key("ctrl+w")
        app.at(base)


def tab_strip(app, base):
    first, second = base / "uno", base / "dos"
    first.mkdir()
    second.mkdir()
    app.go(first)
    app.key("ctrl+t")
    app.go(second)
    x, y, w, h = app.geometry()
    check((w, h) == (1170, 744), "Tamaño inicial inesperado")
    # Con dos pestañas, la tira ocupa la franja superior y la barra de ruta baja.
    xdo("mousemove", x + 300, y + 21, "click", 1)
    app.at(first)
    xdo("mousemove", x + 520, y + 21, "click", 1)
    app.at(second)
    xdo("mousemove", x + 322, y + 73, "click", 1)    # Subir, bajo la tira
    app.at(base)
    xdo("mousemove", x + 642, y + 21, "click", 1)    # cerrar la segunda pestaña
    app.at(first)
    xdo("mousemove", x + 322, y + 31, "click", 1)    # sin tira, Subir vuelve arriba
    app.at(base)
    # Ventana estrecha con Lugares visible: la barra empieza a la derecha del panel.
    app.go(first)
    app.key("ctrl+t")
    xdo("windowsize", app.wid, 800, 600, "windowmove", app.wid, 0, 0)
    app.wait(lambda: app.geometry() == (0, 0, 800, 600), "Ajustar ventana")
    time.sleep(.15)
    title = xdo("getwindowname", app.wid)
    # Bajo el botón de Lugares no hay nada: antes de este arreglo aquí caía Subir.
    xdo("mousemove", 142, 73, "click", 1)
    time.sleep(.4)
    check(xdo("getwindowname", app.wid) == title, "La barra de ruta tapa la cabecera de Lugares")
    xdo("mousemove", 322, 73, "click", 1)
    app.at(base)


def split(app, src, dst):
    app.go(src)
    app.key("F3")
    app.go(dst)
    app.key("F6")
    app.at(src)


def panels(app, base):
    src, dst = base / "origen", base / "destino"
    src.mkdir()
    dst.mkdir()
    original = src / "lección 100%.txt"
    original.write_text("original")
    copy = dst / original.name
    split(app, src, dst)
    app.key("Home", "ctrl+c", "F6")
    app.at(dst)
    app.key("ctrl+v")
    app.wait(copy.is_file, "Pegar en el otro panel")
    check(copy.read_text() == original.read_text() == "original", "La copia cambió el contenido")
    # El worker publica el archivo antes de notificar al hilo principal.
    time.sleep(0.15)
    app.key("ctrl+z")
    app.wait(lambda: not copy.exists(), "Deshacer la copia sin diálogo")
    check(original.read_text() == "original", "Deshacer alteró el origen")

    app.key("F6")
    app.at(src)
    app.key("Home", "ctrl+c", "F6")
    app.at(dst)
    app.key("ctrl+v")
    app.wait(copy.is_file, "Repetir la copia")
    time.sleep(0.15)
    backup = base / "respaldo"
    copy.rename(backup)
    copy.write_text("sustituto")
    app.key("ctrl+z")
    time.sleep(0.25)
    check(copy.read_text() == "sustituto" and backup.read_text() == "original",
          "Deshacer afectó al sustituto de una copia")
    app.key("F3", "F6")
    app.at(dst)
    app.key("ctrl+n")
    app.enter("activo")
    app.wait((dst / "activo").is_file, "El panel activo conserva el destino al cerrar la división")
    check(not (src / "activo").exists(), "Se escribió en el panel cerrado")


@contextmanager
def drag(app, start, end):
    x, y = app.origin()
    sx, sy = start
    dx, dy = end
    xdo("mousemove", x + sx, y + sy, "mousedown", 1)
    try:
        # Dos eventos separados del clic evitan que SDL fusione el gesto.
        xdo("sleep", 0.08, "mousemove", x + (sx + dx) // 2, y + (sy + dy) // 2,
            "sleep", 0.08, "mousemove", x + dx, y + dy, "sleep", 0.08)
        yield
    finally:
        xdo("mouseup", 1)


def drag_and_drop(app, base):
    src, dst = base / "izquierda", base / "derecha"
    src.mkdir()
    dst.mkdir()
    receipt = Path.home() / "recibos"
    receipt.write_text("")
    data = bytes(range(256)) * 128
    document = src / "canción 100% & notas.txt"
    document.write_bytes(data)

    def copy_then_undo(source, folder, start, end):
        target = folder / source.name
        with drag(app, start, end):
            check(not target.exists(), "Se copió antes de soltar el ratón")
        app.wait(lambda: (target.is_file() and target.stat().st_size == len(data))
                 or receipt.stat().st_size, f"Arrastrar hasta {folder.name}")
        check(not receipt.stat().st_size, "El arrastre abrió un archivo")
        check(target.read_bytes() == source.read_bytes() == data, "El arrastre alteró el archivo")
        time.sleep(0.15)
        app.key("ctrl+z")
        app.wait(lambda: not os.listdir(folder), f"Deshacer el arrastre hasta {folder.name}")
        check(source.read_bytes() == data, "Deshacer el arrastre cambió el origen")

    split(app, src, dst)
    # Primera celda de la izquierda y espacio libre del otro panel.
    copy_then_undo(document, dst, (306, 224), (886, 304))
    app.key("F3")
    view = base / "una vista"
    child = view / "carpeta"
    child.mkdir(parents=True)
    document = view / document.name
    document.write_bytes(data)
    app.go(view)
    # En una sola vista la subcarpeta va primero y el archivo segundo.
    # Soltar en espacio libre y repetir de inmediato desde el mismo icono.
    # Dos arrastres consecutivos no deben activar un doble clic. No hace
    # falta que termine una operación de disco entre los dos gestos.
    with drag(app, (463, 189), (588, 355)):
        pass
    copy_then_undo(document, child, (463, 189), (308, 189))
    previous = base / "original"
    # Probar la sustitución por separado, fuera del intervalo de doble clic.
    time.sleep(0.55)
    with drag(app, (463, 189), (308, 189)):
        document.rename(previous)
        document.write_bytes(b"sustituto")
    time.sleep(0.3)
    check(not os.listdir(child) and document.read_bytes() == b"sustituto"
          and previous.read_bytes() == data, "Se aceptó una sustitución durante el arrastre")
    check(not receipt.stat().st_size, "El arrastre abrió un archivo")


def collision(app, base):
    src = base / "entrada"
    src.mkdir()
    name = "coinciden.txt"
    original = src / name
    original.write_bytes(b"nuevo")
    following = src / "siguiente.txt"
    following.write_bytes(b"segundo")
    app.go(src)
    app.key("ctrl+a", "ctrl+c")
    for action, answer in [("cancelar", ("Return",)), ("omitir", ("Tab", "Return")),
                           ("conservar", ("Tab", "Tab", "Return"))]:
        dst = base / action
        dst.mkdir()
        previous, after = dst / name, dst / following.name
        previous.write_bytes(b"previo")
        app.go(dst)
        app.key("ctrl+v")
        app.answer_conflict(*answer)
        time.sleep(0.15)
        check(original.read_bytes() == b"nuevo" and previous.read_bytes() == b"previo"
              and following.read_bytes() == b"segundo",
              "Se reemplazó el destino o se modificó el origen")
        if action == "cancelar":
            check(os.listdir(dst) == [name], "Cancelar continuó con el siguiente archivo")
            continue
        app.wait(after.is_file, f"Continuar el lote tras {action}")
        check(after.read_bytes() == b"segundo", "Se alteró el segundo archivo")
        others = set(dst.iterdir()) - {previous, after}
        if action == "omitir":
            check(not others, "Omitir creó otra copia del archivo en conflicto")
        else:
            check(len(others) == 1 and others.pop().read_bytes() == b"nuevo",
                  "La segunda versión no contiene los bytes esperados")


def retry_undo(app, base):
    folder = base / "cambios"
    folder.mkdir()
    old, new = folder / "antes.txt", folder / "despues.txt"
    old.write_text("archivo original")
    app.go(folder)
    app.key("Home")
    app.rename(new.name)
    app.wait(lambda: new.exists() and not old.exists(), "Completar el renombrado")
    old.write_text("nombre ocupado")
    time.sleep(0.2)
    app.key("ctrl+z")
    time.sleep(0.2)
    check(old.read_text() == "nombre ocupado" and new.read_text() == "archivo original",
          "Deshacer reemplazó un archivo que ocupaba el nombre anterior")
    occupied = base / "ocupante"
    old.rename(occupied)
    app.key("ctrl+z")
    app.wait(lambda: old.exists() and not new.exists(), "Reintentar tras liberar el nombre")
    check(old.read_text() == "archivo original" and occupied.read_text() == "nombre ocupado",
          "Se confundieron los archivos al reintentar")

    trash = base.parent / "data" / "Trash"
    deleted = trash / "files" / old.name
    info = trash / "info" / (old.name + ".trashinfo")
    app.key("Home", "Delete")
    app.wait(app.dialog_visible, "Confirmar el envío a la papelera")
    app.key("Tab", "Return")
    app.wait(lambda: deleted.is_file() and info.is_file() and not old.exists(),
             "Completar el traslado a la papelera")
    time.sleep(0.15)
    app.key("ctrl+z")
    app.wait(lambda: old.exists() and not deleted.exists() and not info.exists(),
             "Restaurar el archivo y retirar su recibo de papelera")
    check(old.read_text() == "archivo original", "Deshacer restauró contenido inesperado")


def search(app, query):
    app.key("ctrl+shift+f")
    xdo("type", "--delay", 4, "--", query)
    time.sleep(0.4)


def recursive(app, base):
    tree = base / "documentos"
    child = tree / "rama" / "nivel"
    child.mkdir(parents=True)
    single = child / "CANCIÓN íntima.txt"
    inner, outer = child / "homónimo.txt", tree / "homónimo.txt"
    for file, contents in [(single, "prueba"), (inner, "profundo"), (outer, "raíz")]:
        file.write_text(contents)
    receipt = Path.home() / "recibos"
    receipt.write_text("")

    def received():
        return [json.loads(line) for line in receipt.read_text().splitlines()]

    def record(file):
        return [[str(file)], [sha256(file.read_bytes()).hexdigest()]]

    expected = [record(file) for file in (single, inner, outer)]
    app.go(tree)
    search(app, "cancion intima")
    app.key("Return")
    app.wait(lambda: len(received()) >= 1, "Abrir un resultado a dos niveles sin teclear tildes")
    check(received() == expected[:1], f"Ruta o contenido incorrecto en el receptor: {received()}")
    for number, key in enumerate(("Home", "End"), 2):
        app.key("Escape")
        app.go(tree)
        search(app, "homonimo")
        app.key("Tab", key, "Return")
        app.wait(lambda: len(received()) >= number, f"Abrir el resultado de {key}")
    time.sleep(0.15)
    check(sorted(received()) == sorted(expected),
          f"Se confundieron homónimos o se abrieron de más: {received()}")
    check([record(file) for file in (single, inner, outer)] == expected, "La búsqueda alteró archivos")
    app.key("Escape")
    app.go(tree)
    search(app, "nivel/homonimo")
    app.key("Tab", "Home")
    app.rename("elegido.txt")
    renamed = child / "elegido.txt"
    app.wait(renamed.exists, "Aplicar F2 al resultado dentro de la subcarpeta")
    check(not inner.exists() and renamed.read_text() == "profundo" and outer.read_text() == "raíz",
          "F2 modificó al homónimo equivocado")


@contextmanager
def watch_directory(folder):
    # La entrada en una subcarpeta marca el comienzo real del recorrido.
    # Evita enviar F6 durante la espera inicial del campo de búsqueda.
    libc = ctypes.CDLL(None, use_errno=True)
    fd = libc.inotify_init1(os.O_CLOEXEC | os.O_NONBLOCK)
    if fd < 0:
        raise OSError(ctypes.get_errno(), "inotify_init1")
    try:
        if libc.inotify_add_watch(fd, bytes(folder), 0x20 | 0x10) < 0:  # OPEN, CLOSE_NOWRITE
            raise OSError(ctypes.get_errno(), "inotify_add_watch")
        yield fd
    finally:
        os.close(fd)


def switch_during_search(app, base):
    src, dst = base / "indice", base / "independiente"
    deep = src / "carpeta"
    deep.mkdir(parents=True)
    dst.mkdir()
    sentinel = dst / "activo.txt"
    sentinel.write_text("derecha")
    target = deep / "objetivo.txt"
    target.write_text("izquierda")
    for n in range(24000):
        (deep / f"entrada{n}").touch()
    split(app, src, dst)
    with watch_directory(deep) as fd:
        # El índice empieza a construirse al abrir el buscador, antes de
        # teclear. La demora normal de key() podría ocultar el recorrido.
        xdo("key", "--delay", 0, "ctrl+shift+f")
        check(select.select([fd], [], [], 4)[0], "La búsqueda no recorrió la subcarpeta")
        events = os.read(fd, 4096)
        xdo("key", "--delay", 0, "F6")
        # OPEN | ISDIR y sin CLOSE todavía. Los eventos de la propia carpeta
        # no llevan nombre, únicamente la cabecera de inotify_event.
        mask = struct.unpack_from("=I", events, 4)[0]
        check(mask == 0x40000020 and len(events) == 16,
              "No se consiguió interrumpir el recorrido antes de su cierre")
        app.at(dst)
        check(select.select([fd], [], [], 5)[0], "La carpeta del recorrido quedó abierta")
        closed = struct.unpack_from("=I", os.read(fd, 4096), 4)[0]
        check(closed == 0x40000010, "No se observó el cierre del directorio")
    app.at(dst)
    time.sleep(0.55)
    app.at(dst)
    app.key("Home")
    app.rename("vigente.txt")
    renamed = dst / "vigente.txt"
    app.wait(renamed.exists, "Aplicar F2 al panel activo tras el cambio")
    check(renamed.read_text() == "derecha" and not sentinel.exists()
          and target.read_text() == "izquierda" and not (deep / renamed.name).exists(),
          "Un resultado tardío actuó sobre el panel equivocado")


def undo_focus(app, base):
    """Editar texto nunca debe retirar un archivo que sigue en disco."""
    first, second = base / "primero", base / "segundo"
    for p in (first, second):
        app.key("ctrl+n")
        app.enter(p.name)
        app.wait(p.is_file, "Crear un archivo para el historial")
        time.sleep(.1)
    for shortcut in ("ctrl+l", "ctrl+f", "ctrl+shift+f"):
        app.key(shortcut)
        xdo("type", "--delay", 4, "texto")
        app.key("ctrl+z")
        time.sleep(.15)
        check(first.is_file() and second.is_file(), f"Ctrl+Z de {shortcut} tocó archivos")
        app.key("Escape")
    app.key("ctrl+z")
    app.wait(lambda: not second.exists(), "Deshacer fuera del campo de edición")
    time.sleep(.12)
    app.key("ctrl+shift+z")
    time.sleep(.18)
    check(first.is_file(), "Ctrl+Mayús+Z se interpretó como otro Deshacer")


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and root / "share" == Path(os.environ["XDG_DATA_DIRS"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Las pruebas requieren su propio perfil y pantalla")
    associate(root)
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    failures = []
    for test, label in [
        (tabs, "Duplicar, alternar y cerrar pestañas"),
        (tab_button, "Botón Nueva pestaña normal, compacto y con detalles"),
        (tab_strip, "Tira de pestañas sobre la barra de ruta"),
        (panels, "Paneles, copiar y deshacer con validación de identidad"),
        (drag_and_drop, "Arrastrar entre paneles y a una subcarpeta, deshacer y detectar sustituciones"),
        (collision, "Cancelar, omitir y conservar ambas versiones"),
        (retry_undo, "Reintentar Ctrl+Z tras una colisión y restaurar desde la papelera"),
        (undo_focus, "Respetar el foco de edición y distinguir Ctrl+Z de Ctrl+Mayús+Z"),
        (recursive, "Búsqueda sin tildes y rutas de archivos homónimos"),
        (switch_during_search, "Cambiar de panel durante un recorrido recursivo"),
    ]:
        base = root / test.__name__
        base.mkdir()
        try:
            with launch(binary, base, digest) as app:
                app.focus()
                test(app, base)
        except (AssertionError, RuntimeError, OSError) as exc:
            failures.append(label)
            print(f"FALLO  {label}. {exc}", flush=True)
        else:
            print("OK ", label, flush=True)
    if failures:
        raise SystemExit(f"{len(failures)} escenarios fallidos")


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/workspaces.py build/faro")
