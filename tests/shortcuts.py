#!/usr/bin/env python3
"""Prueba del menú y el lugar Accesos directos con un perfil XDG desechable.

Uso: python3 -B tests/shortcuts.py build/faro
Requiere las herramientas de light_ui.py y open.py.
"""
from hashlib import sha256
import json
import os
from pathlib import Path
import sys
import time

from light_ui import check, isolated, launch, xdo
from open import associate


def click(app, x, y, button=1):
    left, top, width, height = app.geometry()
    check(0 <= x < width and 0 <= y < height, "Clic fuera de la ventana")
    xdo("mousemove", left + x, top + y, "click", button)


def add(app):
    # Primera celda. La tercera fila del menú empieza tras 7 px y dos filas de 36.
    click(app, 290, 194, 3)
    click(app, 390, 291)


def visit(app, store):
    click(app, 107, 164)
    app.at(store)


def links(store):
    return {p: p.readlink() for p in store.iterdir() if p.is_symlink()} if store.is_dir() else {}


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and root / "data" == Path(os.environ["XDG_DATA_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and root / "share" == Path(os.environ["XDG_DATA_DIRS"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "Se requiere el perfil y la pantalla temporales de light_ui.py")
    associate(root)
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    store = root / "data" / "faro" / "Accesos directos"
    src, other = root / "primero", root / "segundo"
    folder = src / "Álbum"
    folder.mkdir(parents=True)
    other.mkdir()
    original = src / "reunión 100% & %20.txt"
    twin = other / original.name
    marker = folder / "dentro.txt"
    data = {original: b"original", twin: b"homonimo", marker: b"dentro"}
    for path, content in data.items():
        path.write_bytes(content)
    identities = {p: p.stat().st_ino for p in data}
    receipt = Path.home() / "recibos"
    receipt.touch()
    with launch(binary, src, digest) as app:
        app.focus()
        visit(app, store)
        check(store.is_dir() and not list(store.iterdir()), "La colección nueva debe estar vacía")
        app.go(src)
        app.key("ctrl+a")
        add(app)
        expected = {store / p.name: p for p in (original, folder)}
        app.wait(lambda: links(store) == expected, "Crear accesos de toda la selección")
        add(app)
        app.go(other)
        check(links(store) == expected, "Se duplicó un acceso a la misma ruta")
    print("OK  Lugar vacío, clic derecho múltiple y repetición", flush=True)

    with launch(binary, other, digest) as app:
        app.focus()
        visit(app, store)
        check(links(store) == expected, "Accesos distintos tras reiniciar Faro")
        app.key("Home")
        renamed = store / "viaje"
        app.rename(renamed.name)
        app.wait(lambda: renamed.is_symlink() and renamed.readlink() == folder,
                 "F2 cambia el nombre del enlace a la carpeta")
        app.open_first_tile()
        app.at(folder)
        app.key("alt+Up")
        app.at(src)
        visit(app, store)
        # La pestaña también debe usar el destino, aun cuando el acceso
        # tenga otro nombre. Subir debe llegar al padre del original.
        click(app, 290, 194, 2)
        app.at(folder)
        app.key("alt+Up")
        app.at(src)
        app.key("ctrl+w")
        app.at(store)
        app.key("Home", "Delete", "Tab", "Return")
        app.wait(lambda: not renamed.is_symlink(), "Enviar solo el enlace a la papelera")
        check((root / "data/Trash/files" / renamed.name).is_symlink(),
              "No se recuperó el enlace de la papelera")
        check(marker.read_bytes() == data[marker], "Se movió la carpeta de destino")
        app.key("End", "Return")
        app.wait(lambda: receipt.read_text().endswith("\n"), "Entrega al receptor de texto")
        args, hashes = json.loads(receipt.read_text())
        check(args == [str(original)] and hashes == [sha256(data[original]).hexdigest()],
              f"GIO recibió una ruta o contenido incorrecto: {args}")
        app.go(other)
        add(app)
        app.wait(lambda: set(links(store).values()) == {original, twin},
                 "Conservar dos archivos homónimos de distintas carpetas")
        check(len(links(store)) == 2 and links(store)[store / original.name] == original,
              "Una colisión reemplazó un enlace anterior")
    print("OK  Reinicio, abrir carpeta y archivo, renombrar y quitar sin modificar destinos", flush=True)

    outside = root / "externo"
    outside.mkdir()
    extra = root / "nuevo"
    extra.mkdir()
    control = extra / "prueba.txt"
    control.write_bytes(b"control")
    existing = store / control.name
    existing.write_bytes(b"respetar")
    with launch(binary, extra, digest) as app:
        app.focus()
        for directory in (store, store.parent):
            backup = directory.with_name(directory.name + "-anterior")
            directory.rename(backup)
            directory.symlink_to(outside, target_is_directory=True)
            add(app)
            click(app, 107, 164)
            time.sleep(.2)
            app.at(extra)
            check(not list(outside.iterdir()), f"Se escribió a través de {directory}")
            check(directory.is_symlink(), "Se reemplazó el enlace ajeno")
            directory.unlink()
            backup.rename(directory)
        add(app)
        app.wait(lambda: control in links(store).values(),
                 "Tras restaurar el almacén, el mismo clic debe volver a funcionar")
        check(not existing.is_symlink() and existing.read_bytes() == b"respetar",
              "Se reemplazó un archivo normal para crear un acceso")
    for path, content in data.items():
        check(path.stat().st_ino == identities[path] and path.read_bytes() == content,
              f"Cambió el original {path}")
    print("OK  Sustitución del almacén y su padre por enlaces externos y recuperación", flush=True)

    unusual = root / "especiales"
    unusual.mkdir()
    hidden, raw, long = (unusual / n for n in (".privado", os.fsdecode(b"ni\xffo"), "z" * 255))
    for path in (hidden, raw, long):
        path.write_text("conservar")
    broken = store / long.name
    broken.symlink_to(root / "ausente")
    with launch(binary, unusual, digest) as app:
        app.focus()
        app.key("ctrl+h", "ctrl+a")
        add(app)
        app.wait(lambda: {hidden, raw, long}.issubset(links(store).values()),
                 "Conservar nombres no UTF-8 y ocultos y resolver la colisión de 255 bytes")
        check(broken.readlink() == root / "ausente", "Se reemplazó un enlace roto")
        check(all(not p.name.startswith(".") for p in links(store)),
              "El nuevo acceso a un archivo oculto quedó invisible")
    print("OK  Ocultos, nombres no UTF-8, 255 bytes y enlace roto", flush=True)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/shortcuts.py build/faro")
