#!/usr/bin/env python3
"""Pruebas GTK reales del módulo NASM con datos locales y una pantalla aislada."""

import ctypes
import gc
import os
from pathlib import Path
import shlex
import struct
import subprocess
import sys
import tempfile
import time

if not os.environ.get("FARO_PREVIEW_XVFB"):
    os.environ.update(FARO_PREVIEW_XVFB="1", GSK_RENDERER="cairo", GDK_BACKEND="x11",
                      GTK_A11Y="none", G_DEBUG="fatal-criticals")
    os.execvp("xvfb-run", ["xvfb-run", "-a", sys.executable, *sys.argv])

import gi
from PIL import Image

gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk

Gtk.init()
ROOT = Path(__file__).resolve().parents[1]
ATTRS = ("standard::name,standard::type,standard::is-symlink,standard::size,"
         "standard::content-type,standard::fast-content-type")
Ptr = ctypes.c_void_p


def link(directory):
    obj = directory / "preview.o"
    if len(sys.argv) > 1:
        obj = Path(sys.argv[1]).resolve()
    else:
        subprocess.run(["nasm", "-f", "elf64", "-o", obj, ROOT / "src/preview.asm"], check=True)
    flags = subprocess.check_output(["pkg-config", "--libs", "gtk4"], text=True)
    lib = directory / "preview.so"
    subprocess.run(["cc", "-shared", "-Wl,-z,defs", "-o", lib, obj, *shlex.split(flags)], check=True)
    module = ctypes.CDLL(str(lib))
    module.faro_preview_bind.argtypes = [Ptr, Ptr, ctypes.c_int, Ptr]
    module.faro_preview_bind.restype = None
    module.faro_preview_clear.argtypes = [Ptr]
    module.faro_preview_clear.restype = None
    module.g_object_get_data.argtypes = [Ptr, ctypes.c_char_p]
    module.g_object_get_data.restype = Ptr
    return module


def until(predicate, timeout=8):
    ctx = GLib.MainContext.default()
    end = time.monotonic() + timeout
    while not predicate():
        if time.monotonic() >= end:
            raise AssertionError("El contexto de GTK no completó la operación")
        if not ctx.iteration(False):
            time.sleep(0.002)


def fixtures(folder):
    first = Image.new("RGB", (500, 200), (235, 128, 13))
    second = Image.new("RGB", (150, 300), (11, 74, 182))
    for ext in ("png", "jpg", "webp"):
        first.save(folder / f"ancha.{ext}")
    first.save(folder / "progresiva.jpg", progressive=True)
    exif = first.getexif()
    exif[274] = 6
    first.save(folder / "rotada.jpg", exif=exif)
    second.save(folder / "alta.webp", lossless=True)
    second.save(folder / "alta.png")
    (folder / "notas.txt").write_text("<i>Árbol</i>\n¿Dónde está la brújula?\n", encoding="utf-8")
    (folder / "corte.txt").write_text("a" * 1023 + "ñ final", encoding="utf-8")
    (folder / "muchas.txt").write_text("línea\n" * 400, encoding="utf-8")
    (folder / "nulo.txt").write_bytes(b"\x07\x00\x00\x02")
    (folder / "no_utf8.txt").write_bytes(b"Hola\xffmundo")
    (folder / "falsa.png").write_bytes(b"xxx" * 240)
    (folder / "enorme.png").write_bytes(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" +
                                         struct.pack(">II", 20000, 14000))
    (folder / "atajo.png").symlink_to("ancha.png")
    (folder / "carpeta").mkdir()
    (folder / "cambio.txt").write_bytes(b"inicial")
    (folder / "suplantada.png").write_bytes(b"inicial")
    (folder / "variable.png").write_bytes((folder / "ancha.png").read_bytes().ljust(4096, b"\0"))
    for index in range(140):
        (folder / f"lote{index}.png").write_bytes((folder / "ancha.png").read_bytes())
    os.mkfifo(folder / "tuberia.txt")


def exercise(folder, mod):
    model = Gtk.DirectoryList.new(ATTRS, Gio.File.new_for_path(str(folder)))
    model.set_monitored(False)
    until(lambda: not model.is_loading())
    assert not model.get_error()
    infos = {info.get_name(): info for info in model}
    # Sustituciones después de la enumeración, antes de solicitar la vista previa.
    (folder / "cambio.txt").unlink()
    os.mkfifo(folder / "cambio.txt")
    (folder / "suplantada.png").unlink()
    (folder / "suplantada.png").symlink_to("alta.png")

    def idle(image):
        return not mod.g_object_get_data(hash(image), b"faro-preview-request")

    def bind(image, name, label=None, px=100):
        image.set_from_icon_name("folder")
        image.set_visible(True)
        image.set_pixel_size(px)
        if label is not None:
            label.set_text("reserva")
            label.set_visible(False)
        mod.faro_preview_bind(hash(image), hash(infos[name]), px, hash(label) if label else None)

    image, label = Gtk.Image(), Gtk.Label()
    for name in ("ancha.png", "ancha.jpg", "ancha.webp", "progresiva.jpg", "alta.webp", "rotada.jpg"):
        bind(image, name)
        until(lambda: idle(image))
        texture = image.get_paintable()
        size = {"alta.webp": (50, 100), "rotada.jpg": (40, 100)}.get(name, (100, 40))
        assert texture and (texture.get_width(), texture.get_height()) == size, name
    # El mismo GFileInfo ahora resuelve a contenido distinto, del mismo número
    # de bytes. La caché debe seguir al descriptor, no al nombre de archivo.
    variable = folder / "variable.png"
    for _ in range(2):
        bind(image, "variable.png", px=72)
        until(lambda: idle(image))
        assert image.get_paintable().get_width() == 72
    old = variable.stat()
    variable.write_bytes((folder / "alta.png").read_bytes().ljust(4096, b"\0"))
    os.utime(variable, ns=(old.st_atime_ns, old.st_mtime_ns + 5_000_000_000))
    bind(image, "variable.png", px=72)
    until(lambda: idle(image))
    assert image.get_paintable().get_width() == 36
    cells = [Gtk.Image() for _ in range(140)]
    for index, cell in enumerate(cells):
        bind(cell, f"lote{index}.png", px=72)
    until(lambda: all(idle(c) for c in cells))
    assert all(c.get_paintable().get_width() == 72 for c in cells)
    del cells
    for name, expected in (("notas.txt", "<i>Árbol</i>\n¿Dónde está la brújula?"),
                           ("corte.txt", "a" * 1023), ("muchas.txt", "\n".join(["línea"] * 12))):
        bind(image, name, label)
        until(lambda: idle(image))
        assert label.get_visible() and not image.get_visible(), name
        assert label.get_text() == expected, name
    for name in ("nulo.txt", "no_utf8.txt", "falsa.png", "enorme.png", "atajo.png", "carpeta",
                 "cambio.txt", "suplantada.png", "tuberia.txt"):
        bind(image, name, label)
        until(lambda: idle(image))
        assert image.get_icon_name() == "folder" and image.get_visible(), name
        assert not label.get_visible() and label.get_text() == "reserva", name

    # Los trabajos iniciales ya pueden haber acabado en el worker pero todavía
    # no han ejecutado su devolución al bucle GTK. Solo debe quedar la alta.
    bind(image, "notas.txt", label)
    bind(image, "ancha.png", label)
    for _ in range(500):
        bind(image, "ancha.jpg", label)
    bind(image, "alta.png", label, 210)
    # Reciclar y destruir también celdas que siguen en la cola.
    cells = [Gtk.Image() for _ in range(250)]
    for cell in cells:
        bind(cell, "ancha.png")
    for cell in cells[::2]:
        mod.faro_preview_clear(hash(cell))
        assert idle(cell)
    del cell, cells
    gc.collect()
    until(lambda: idle(image))
    assert not label.get_visible() and image.get_visible()
    texture = image.get_paintable()
    assert texture and (texture.get_width(), texture.get_height()) == (105, 210)
    bind(image, "notas.txt", label)
    mod.faro_preview_clear(hash(image))
    # La celda centinela queda después de los trabajos invalidados.
    sentinel = Gtk.Image()
    bind(sentinel, "ancha.jpg")
    until(lambda: idle(sentinel))
    assert sentinel.get_paintable() and idle(image)
    assert image.get_icon_name() == "folder" and not label.get_visible()


with tempfile.TemporaryDirectory(prefix="faro-preview-") as temp:
    directory = Path(temp)
    folder = directory / "datos de prueba"
    folder.mkdir()
    fixtures(folder)
    exercise(folder, link(directory))
    print("OK · GTK 4 | miniaturas, proporción, UTF-8, cambios rápidos, enlaces y tipos especiales")
