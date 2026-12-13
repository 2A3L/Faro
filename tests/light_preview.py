#!/usr/bin/env python3
"""Prueba el objeto NASM real en un lienzo Cairo en memoria, sin GTK ni pantalla."""

import ctypes as c
import gc
import os
from pathlib import Path
import shlex
import struct
import subprocess
import sys
import tempfile
import time

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MiB = 1024 * 1024
P, I = c.c_void_p, c.c_int
os.environ.setdefault("G_DEBUG", "fatal-criticals")

# Sustituye solo el lienzo y el aviso de repintado del bucle SDL.
SUPPORT = """
bits 64
default rel
global fm_path, cr, updates, queue_update, view_w, view_h
section .bss
fm_path: resq 1
cr:      resq 1
updates: resq 1
view_w:  resd 1
view_h:  resd 1
section .text
queue_update:
    inc qword [updates]
    ret
section .note.GNU-stack noalloc noexec nowrite progbits
"""


class Item(c.Structure):
    _fields_ = [("name", c.c_char_p), ("label", c.c_char_p),
                ("size", c.c_longlong), ("mtime", c.c_longlong),
                ("mode", c.c_uint), ("selected", I), ("dir", I), ("padding", I)]

    @classmethod
    def local(cls, file):
        st = file.lstat()
        return cls(os.fsencode(file.name), None, st.st_size, int(st.st_mtime), st.st_mode)


class Queue(c.Structure):
    _fields_ = [("head", P), ("tail", P), ("length", c.c_uint)]


def build(tmp):
    obj = tmp / "preview.o"
    if len(sys.argv) > 1:
        obj = Path(sys.argv[1]).resolve()
    else:
        subprocess.run(["nasm", "-f", "elf64", "-I", "src/", "-I", "src/light/",
                        "-o", obj, "src/light/preview.asm"], cwd=ROOT, check=True)
    # Únicamente la copia de prueba expone contadores y colas privadas.
    observed = tmp / "observed.o"
    counters = ["resident", "inflight", "regular", "priority", "ready"]
    subprocess.run(["objcopy", *["--globalize-symbol=" + s for s in counters], obj, observed],
                   check=True)
    stub, lib = tmp / "support.asm", tmp / "preview.so"
    stub.write_text(SUPPORT, encoding="ascii")
    subprocess.run(["nasm", "-f", "elf64", "-o", tmp / "support.o", stub], check=True)
    flags = subprocess.check_output(["pkg-config", "--libs", "gdk-pixbuf-2.0", "gio-2.0",
                                     "cairo"], text=True)
    subprocess.run(["cc", "-shared", "-Wl,-Bsymbolic,-z,defs,-z,noexecstack", "-o", lib,
                    tmp / "support.o", observed, *shlex.split(flags)], check=True)
    assert "libgtk" not in subprocess.check_output(["ldd", lib], text=True)
    return c.CDLL(str(lib))


def exercise(m, folder):
    def fn(name, result, *args):
        f = getattr(m, name)
        f.restype, f.argtypes = result, list(args)
        return f

    draw = fn("preview_draw", I, c.POINTER(Item), I, I, I)
    text = fn("preview_text", c.c_char_p, c.POINTER(Item))
    reset = fn("preview_reset", None)
    shutdown = fn("preview_shutdown", None)
    iterate = fn("g_main_context_iteration", I, P, I)
    active = c.c_uint.in_dll(m, "inflight")
    resident = c.c_size_t.in_dll(m, "resident")
    updates = c.c_size_t.in_dll(m, "updates")
    grid, inspector, ready = (Queue.in_dll(m, n) for n in ("regular", "priority", "ready"))
    path = c.c_char_p.in_dll(m, "fm_path")
    path.value = os.fsencode(folder)
    canvas = fn("cairo_image_surface_create", P, I, I, I)(0, 240, 240)
    context = fn("cairo_create", P, P)(canvas)
    P.in_dll(m, "cr").value = context
    pixels = fn("cairo_image_surface_get_data", P, P)(canvas)
    stride = fn("cairo_image_surface_get_stride", I, P)(canvas)
    flush = fn("cairo_surface_flush", None, P)
    operator = fn("cairo_set_operator", None, P, I)
    paint = fn("cairo_paint", None, P)

    def clear():
        operator(context, 0)  # CAIRO_OPERATOR_CLEAR
        paint(context)
        operator(context, 2)

    def pixel(x, y):
        flush(canvas)
        return c.c_uint32.from_address(pixels + y * stride + x * 4).value

    def settle():
        deadline = time.monotonic() + 12
        while active.value or grid.length or inspector.length:
            assert 0 <= active.value <= 2
            assert grid.length + inspector.length <= 512
            assert time.monotonic() < deadline, "La solicitud no terminó"
            if not iterate(None, 0):
                time.sleep(0.001)
            assert resident.value <= 8 * MiB

    wide = Image.new("RGB", (500, 200), (245, 60, 25))
    for ext in ("png", "JPG", "webp"):
        file = folder / f"foto con espacios.{ext}"
        wide.save(file)
        item = Item.local(file)
        before = updates.value
        for _ in range(100):
            assert draw(item, 25, 35, 100) == 0
        # Ni la cadena ni el registro prestado sobrevivirán al callback.
        item.name = b"cambiado.png"
        del item
        gc.collect()
        settle()
        assert updates.value == before + 1
        assert draw(Item.local(file), 25, 35, 100) == 1
        assert pixel(25, 65) and pixel(124, 104)
        assert not any((pixel(24, 65), pixel(125, 66), pixel(25, 64), pixel(25, 105)))
        if ext == "png":
            assert pixel(25, 65) == 0xFFF53C19
        clear()
    exif = wide.getexif()
    exif[274] = 6
    wide.save(folder / "girada.jpg", exif=exif, progressive=True)
    item = Item.local(folder / "girada.jpg")
    assert draw(item, 0, 0, 210) == 0
    settle()
    assert draw(item, 0, 0, 210) == 1
    assert pixel(63, 0) and pixel(146, 209) and not pixel(62, 0) and not pixel(147, 0)
    clear()
    alpha = Image.new("RGBA", (128, 128), (211, 33, 76, 153))
    alpha.save(folder / "alfa.PNG")
    item = Item.local(folder / "alfa.PNG")
    assert draw(item, 0, 0, 128) == 0
    settle()
    assert draw(item, 0, 0, 128) == 1
    assert pixel(60, 60) == 0x997F142E  # premultiplicado, sin intercambiar R y B
    clear()

    for name, data, expected in (
        ("<texto>.txt", "<i>Árbol</i>\nHola 😀\n".encode(), "<i>Árbol</i>\nHola 😀".encode()),
        ("corte.txt", ("a" * 1023 + "ñ final").encode(), b"a" * 1023),
        ("líneas.txt", b"hola\n" * 40, b"\n".join([b"hola"] * 12)),
        ("binario", b"hola\0mundo", None),
        ("invalido.txt", b"hola\xffmundo", None),
    ):
        file = folder / name
        file.write_bytes(data)
        item = Item.local(file)
        assert text(item) is None
        settle()
        assert text(item) == expected

    # El tipo de archivo cambia después de enumerar. El worker debe volver a
    # comprobar el descriptor abierto y rechazar enlaces y tuberías sin esperar.
    for name in ("cambio.png", "cambio.txt"):
        file = folder / name
        file.write_bytes(b"x" * 40)
        old = Item.local(file)
        file.unlink()
        if name.endswith(".png"):
            file.symlink_to("alfa.PNG")
        else:
            os.mkfifo(file)
        assert not draw(old, 0, 0, 80) and not text(old)
        settle()
        assert not draw(old, 0, 0, 80) and not text(old)
    huge = folder / "enorme.png"
    huge.write_bytes(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + struct.pack(">II", 20000, 14000))
    assert not draw(Item.local(huge), 0, 0, 72)
    settle()
    assert not draw(Item.local(huge), 0, 0, 72)

    reset()
    before = updates.value
    for n in range(48):
        file = folder / f"lote{n}.png"
        file.write_bytes((folder / "alfa.PNG").read_bytes())
        assert not draw(Item.local(file), 0, 0, 256)
    settle()
    assert updates.value == before + 48
    assert 0 < ready.length < 48 and 0 < resident.value <= 8 * MiB

    # En una ventana 4K las 400 celdas visibles han de caber en la caché
    # para que el segundo dibujo no desencadene una cadena de repintados.
    reset()
    I.in_dll(m, "view_w").value = 3840
    I.in_dll(m, "view_h").value = 2160
    visible = []
    for n in range(400):
        file = folder / f"vista-{n}.png"
        file.hardlink_to(folder / "alfa.PNG")
        visible.append(Item.local(file))
    assert not any(draw(i, 0, 0, 76) for i in visible)
    settle()
    before = updates.value
    clear()
    assert all(draw(i, 10, 10, 76) for i in visible)
    assert pixel(10, 10) and pixel(85, 85) and not pixel(9, 30) and not pixel(86, 30)
    settle()
    assert updates.value == before and 0 < resident.value <= 8 * MiB
    I.in_dll(m, "view_w").value = I.in_dll(m, "view_h").value = 0

    # Un cambio de directorio descarta incluso las respuestas que ya esperan
    # en el contexto principal. El mismo nombre en otra ruta tiene otros datos.
    reset()
    before = updates.value
    for n in range(48):
        assert not draw(Item.local(folder / f"lote{n}.png"), 0, 0, 76)
    assert not text(Item.local(folder / "líneas.txt"))
    another = folder / "otra"
    another.mkdir()
    other_file = another / "líneas.txt"
    other_file.write_text("contenido nuevo", encoding="utf-8")
    path.value = os.fsencode(another)
    reset()
    other = Item.local(other_file)
    assert text(other) is None
    settle()
    assert text(other) == b"contenido nuevo" and updates.value == before + 1
    reset()
    assert text(other) is None
    shutdown()
    settle()
    assert not resident.value and not ready.length and updates.value == before + 1
    fn("cairo_destroy", None, P)(context)
    fn("cairo_surface_destroy", None, P)(canvas)


with tempfile.TemporaryDirectory(prefix="faro-preview-") as tmp:
    root = Path(tmp)
    data = root / "pruebas de imágenes"
    data.mkdir()
    exercise(build(root), data)
    print("OK · Cairo | ARGB, proporción, EXIF, UTF-8, cancelación, caché y archivos especiales")
