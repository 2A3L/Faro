#!/usr/bin/env python3
"""Prueba el objeto NASM real en un lienzo Cairo en memoria, sin GTK ni pantalla."""

import gzip
import io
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

# Sustituye el lienzo y el aviso de repintado del bucle SDL. Los modos de
# fallo pertenecen exclusivamente al .so temporal, nunca al explorador.
SUPPORT = """
bits 64
default rel
global fm_path, cr, updates, queue_update, view_w, view_h, win_w
global helper_mode, launches, test_access, test_spawn
extern access, g_spawn_async_with_fds
section .bss
fm_path: resq 1
cr:      resq 1
updates: resq 1
view_w:  resd 1
view_h:  resd 1
win_w:   resd 1
helper_mode: resd 1
launches: resd 1
section .rodata
slow_path: db "/usr/bin/sleep",0
delay: db "30",0
section .data.rel.ro
slow_args: dq slow_path,delay,0
section .text
queue_update:
    inc qword [updates]
    ret
test_access:
    cmp dword [helper_mode],0
    je access wrt ..plt
    xor eax,eax
    cmp dword [helper_mode],1
    jne .done
    dec eax
.done:
    ret
test_spawn:
    lock inc dword [launches]
    cmp dword [helper_mode],2
    jne .run
    lea rsi,[slow_args]
.run:
    jmp g_spawn_async_with_fds wrt ..plt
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
    subprocess.run(["objcopy", *["--globalize-symbol=" + s for s in counters],
                    "--redefine-sym", "access=test_access",
                    "--redefine-sym", "g_spawn_async_with_fds=test_spawn",
                    obj, observed], check=True)
    stub, lib = tmp / "support.asm", tmp / "preview.so"
    stub.write_text(SUPPORT, encoding="ascii")
    subprocess.run(["nasm", "-f", "elf64", "-o", tmp / "support.o", stub], check=True)
    flags = subprocess.check_output(["pkg-config", "--libs", "gdk-pixbuf-2.0", "gio-2.0",
                                     "cairo", "sdl3"], text=True)
    # RAW, Targa y PNM pasan por la biblioteca del visor, como en Faro.
    visor = ROOT / "build/light/libfaro_visor.a"
    if len(sys.argv) > 2:
        visor = Path(sys.argv[2]).resolve()
    elif not visor.exists():
        subprocess.run(["make", "build/light/libfaro_visor.a"], cwd=ROOT, check=True)
    rust = ["-lgcc_s", "-lutil", "-lrt", "-lpthread", "-lm", "-ldl"]
    subprocess.run(["cc", "-shared", "-Wl,-Bsymbolic,-z,defs,-z,noexecstack", "-o", lib,
                    tmp / "support.o", observed, visor, *shlex.split(flags), *rust], check=True)
    assert "libgtk" not in subprocess.check_output(["ldd", lib], text=True)
    return c.CDLL(str(lib))


def media_cases(folder):
    """Los lectores son opcionales. Los casos negativos siempre se ejecutan."""
    def executable(name):
        return os.access("/usr/bin/" + name, os.X_OK)

    first = Image.new("RGB", (320, 180), (245, 60, 25))
    second = Image.new("RGB", first.size, (15, 45, 232))
    pdf = folder / "dos páginas.PDF"
    first.save(pdf, save_all=True, append_images=[second])
    if not executable("bwrap"):
        return []
    # Un contenedor puede tener instalado Bubblewrap pero impedirle crear
    # espacios de nombres. No recurrir al lector sin aislamiento en ese caso.
    probe = subprocess.run(["/usr/bin/bwrap", "--unshare-all", "--die-with-parent",
                            "--ro-bind", "/usr/bin/true", "/check",
                            "--ro-bind", "/usr/lib", "/usr/lib",
                            "--symlink", "usr/lib", "/lib64", "--symlink", "usr/lib", "/lib",
                            "--", "/check"], timeout=5, capture_output=True)
    if probe.returncode:
        print("No se pueden aislar los lectores. Se comprueba el icono de reserva.")
        return []
    cases = [pdf] if executable("pdftoppm") else []
    if executable("ffmpeg"):
        anim = folder / "animada.gif"
        first.save(anim, save_all=True, append_images=[second], duration=100, loop=0)
        cases.append(anim)
        for ext in ("tiff", "bmp", "avif"):
            if ext == "avif" and ".avif" not in Image.registered_extensions():
                continue
            f = folder / ("foto." + ext)
            first.save(f)
            cases.append(f)
        # Imágenes que el visor lee y cuya miniatura también hace FFmpeg.
        png = folder / ".origen.png"
        first.save(png)
        for name, codec in [("foto.qoi", "qoi"), ("foto.ppm", "ppm"), ("foto.pam", "pam"),
                            ("foto.exr", "exr"), ("foto.hdr", "hdr"), ("foto.jp2", "jpeg2000")]:
            subprocess.run(["/usr/bin/ffmpeg", "-nostdin", "-loglevel", "error", "-i", png,
                            "-c:v", codec, folder / name], check=True, timeout=10)
            cases.append(folder / name)
        png.unlink()
        svg = folder / "dibujo.svg"
        svg.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="320" height="180">'
                       '<rect width="320" height="180" fill="rgb(245,60,25)"/></svg>')
        cases.append(svg)
        svgz = folder / "dibujo.svgz"
        svgz.write_bytes(gzip.compress(svg.read_bytes()))
        cases.append(svgz)
        w, h = first.size
        psd = folder / "capas.psd"
        psd.write_bytes(b"8BPS" + struct.pack(">H6xHIIHH", 1, 3, h, w, 8, 3)
                        + bytes(14) + b"".join(bytes([ch]) * (w * h) for ch in (245, 60, 25)))
        cases.append(psd)
        dds = folder / "textura.dds"
        head = [124, 0x81007, h, w, w * h // 2] + [0] * 13 + [32, 4, 0x31545844] + [0] * 5 + [0x1000] + [0] * 4
        red = (245 >> 3) << 11 | (60 >> 2) << 5 | 25 >> 3
        dds.write_bytes(b"DDS " + struct.pack("<31I", *head) + struct.pack("<HHI", red, red, 0) * (w * h // 16))
        cases.append(dds)
        movie = folder / "- colores ; $ [1].MP4"
        subprocess.run(["/usr/bin/ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
                        "-i", "color=c=0xf53c19:size=320x180:rate=10", "-t", "0.3",
                        "-pix_fmt", "yuv420p", "-threads", "1", "-c:v", "mpeg4", movie],
                       check=True, timeout=10)
        cases.append(movie)
        mkv = folder / "vídeo.mkv"
        subprocess.run(["/usr/bin/ffmpeg", "-nostdin", "-loglevel", "error",
                        "-i", movie, "-c", "copy", mkv], check=True, timeout=10)
        cases.append(mkv)
    return cases


def library_cases(folder):
    """RAW, Targa y PNM los lee la biblioteca del visor: no requieren lectores."""
    def jpeg(size, color):
        out = io.BytesIO()
        Image.new("RGB", size, color).save(out, "JPEG", quality=95)
        return out.getvalue()

    red = (245, 60, 25)
    # TIFF con orientación 6 y tres vistas previas: azul menor que la celda,
    # roja suficiente y verde enorme. Debe verse la roja, en vertical.
    turned = folder / "cámara.NEF"
    turned.write_bytes(b"II*\x00\x08\x00\x00\x00\x01\x00\x12\x01\x03\x00\x01\x00\x00\x00"
                       b"\x06\x00\x00\x00\x00\x00\x00\x00" + jpeg((64, 48), (15, 45, 232))
                       + jpeg((480, 270), red) + jpeg((3000, 2000), (20, 200, 40)))
    # Más de 24 MiB, como los RAW reales: solo se leen los primeros.
    level = folder / "sin girar.cr2"
    level.write_bytes(b"II*\x00\x08\x00\x00\x00\x00\x00\x00\x00\x00\x00" + jpeg((480, 270), red)
                      + bytes(30 << 20))
    tga = folder / "textura.tga"
    Image.new("RGB", (320, 180), red).save(tga)
    pnm = folder / "foto.pnm"
    Image.new("RGB", (320, 180), red).save(pnm)
    # La biblioteca no lee los progresivos: siguen con gdk-pixbuf.
    progressive = folder / "progresiva.jpg"
    Image.new("RGB", (320, 180), red).save(progressive, quality=95, progressive=True)
    return [(turned, True), (level, False), (tga, False), (pnm, False), (progressive, False)]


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

    # El píxel central debe pertenecer al primer fotograma o a la primera
    # página roja. La segunda página del PDF y la segunda imagen GIF son azules.
    reset()
    mode = I.in_dll(m, "helper_mode")
    launches = I.in_dll(m, "launches")
    cases = media_cases(folder)
    for file in cases:
        clear()
        item = Item.local(file)
        before = launches.value
        assert not draw(item, 0, 0, 128)
        settle()
        assert draw(item, 0, 0, 128), file.name
        rgb = pixel(64, 64)
        assert rgb >> 24 == 255 and (rgb >> 16) & 255 > 185, (file.name, hex(rgb))
        assert (rgb >> 8) & 255 < 90 and rgb & 255 < 65 and not pixel(64, 1)
        assert launches.value == before + 1, file.name
    print("Miniaturas con lectores del sistema:", ", ".join(f.suffix for f in cases) or "omitidas")

    # Sin lanzar ningún lector. Apaisada: margen arriba; girada: a los lados.
    library = library_cases(folder)
    for file, portrait in library:
        clear()
        item = Item.local(file)
        before, cost = launches.value, resident.value
        assert not draw(item, 0, 0, 128)
        settle()
        assert draw(item, 0, 0, 128), file.name
        assert resident.value - cost >= 128 * 72 * 4, (file.name, "coste sin contar")
        rgb = pixel(64, 64)
        assert rgb >> 24 == 255 and (rgb >> 16) & 255 > 185, (file.name, hex(rgb))
        assert (rgb >> 8) & 255 < 90 and rgb & 255 < 65, (file.name, hex(rgb))
        assert bool(pixel(64, 1)) == portrait and bool(pixel(1, 64)) != portrait, file.name
        assert launches.value == before, file.name
    print("Miniaturas de la biblioteca del visor:", ", ".join(f.suffix for f, _ in library))

    # Resultados de la búsqueda recursiva. Ambas entradas tienen igual
    # basename, tamaño y mtime, pero deben conservar extractos distintos.
    def nested(name):
        result = Item.local(folder / name)
        result.name = os.fsencode(name)
        return result

    for sub, value in (("a/b", "primera"), ("c/d", "segunda")):
        parent = folder / sub
        parent.mkdir(parents=True)
        file = parent / "nota.txt"
        file.write_text(value, encoding="utf-8")
        os.utime(file, (1700000000, 1700000000))
        assert not text(nested(sub + "/nota.txt"))
    settle()
    assert text(nested("a/b/nota.txt")) == b"primera"
    assert text(nested("c/d/nota.txt")) == b"segunda"
    for source in [folder / "alfa.PNG", *cases, *(f for f, _ in library)]:
        name = "a/b/" + source.name
        (folder / name).write_bytes(source.read_bytes())
        clear()
        assert not draw(nested(name), 0, 0, 128)
        settle()
        assert draw(nested(name), 0, 0, 128) and pixel(64, 64), name

    # No aceptar un árbol sustituido por un enlace, aunque el destino
    # conserve exactamente los bytes y metadatos válidos del resultado.
    reset()
    original = nested("a/b/nota.txt")
    old_image = nested("a/b/alfa.PNG")
    (folder / "a/b").rename(folder / "a/antes")
    (folder / "a/b").symlink_to("antes", target_is_directory=True)
    assert not text(original) and not draw(old_image, 0, 0, 128)
    settle()
    assert not text(original) and not draw(old_image, 0, 0, 128)
    reset()
    (folder / "a/b").unlink()
    (folder / "a/antes").rename(folder / "a/b")
    assert not text(original)
    settle()
    assert text(original) == b"primera"
    reset()
    for raw in ("a/../a/b/nota.txt", "a//b/nota.txt", "a/./b/nota.txt",
                "../" + folder.name + "/a/b/nota.txt", str(folder / "a/b/nota.txt")):
        bad = nested("a/b/nota.txt")
        bad.name = os.fsencode(raw)
        assert not text(bad) and active.value == 0
    file = folder / "a/b/nota.txt"
    file.unlink()
    file.symlink_to("../../c/d/nota.txt")
    assert not text(original)
    settle()
    assert not text(original)
    reset()
    file.unlink()
    os.mkfifo(file)
    assert not text(original)
    settle()
    assert not text(original)
    reset()
    file.unlink()
    file.write_bytes(b"sustituto distinto")
    assert not text(original)
    settle()
    assert not text(original)
    assert not text(nested("a/b/nota.txt"))
    settle()
    assert text(nested("a/b/nota.txt")) == b"sustituto distinto"

    # Un sufijo de vídeo no convierte una lista de reproducción en vídeo. Ni
    # los datos falsos ni un enlace colocado justo antes de abrir llegan al lector.
    before = launches.value
    for ext in ("mp4", "webm", "avi", "gif", "bmp", "tif", "avif", "jxl", "ico", "pdf"):
        fake = folder / ("falso." + ext)
        fake.write_bytes(b"#EXTM3U\n#EXTINF:2,prueba\nfile:///archivo-inexistente\n")
        assert not draw(Item.local(fake), 0, 0, 128)
    control = folder / "byte de control.mp\x14"
    control.write_bytes(b"\0\0\0\x18ftypisom" + bytes(32))
    assert not draw(Item.local(control), 0, 0, 128)
    pdf = folder / "dos páginas.PDF"
    changed = folder / "enlace.pdf"
    changed.write_bytes(pdf.read_bytes())
    old = Item.local(changed)
    changed.unlink()
    changed.symlink_to(pdf.name)
    assert not draw(old, 0, 0, 128)
    invalid = Item.local(pdf)
    invalid.size = 64 * MiB + 1
    assert not draw(invalid, 0, 0, 128)
    settle()
    assert launches.value == before

    reset()
    item = Item.local(pdf)
    mode.value = 1                  # Los ejecutables opcionales faltan.
    assert not draw(item, 0, 0, 128)
    settle()
    assert not draw(item, 0, 0, 128) and launches.value == before
    reset()
    mode.value = 2                  # Lector lento de prueba, sin dato de usuario.
    assert not draw(item, 0, 0, 128)
    deadline = time.monotonic() + 3
    while launches.value == before:
        assert time.monotonic() < deadline
        time.sleep(0.002)
    start = time.monotonic()
    reset()
    settle()
    assert time.monotonic() - start < 2 and not resident.value and not ready.length
    mode.value = 0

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
    I.in_dll(m, "win_w").value = 3840
    I.in_dll(m, "view_w").value = 1920  # Cada panel ocupa media ventana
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
    I.in_dll(m, "win_w").value = 0

    # Dos paneles alternan bases en cada repintado. Dos PNG de colores
    # opuestos con el mismo nombre, tamaño y mtime deben coexistir en la LRU.
    reset()
    panes = []
    before = updates.value
    for sub, rgb in (("izquierda", 0xFF0000), ("derecha", 0x0000FF)):
        pane = folder / sub
        pane.mkdir()
        file = pane / "mismo.png"
        Image.new("RGB", (80, 80), (rgb >> 16, 0, rgb & 255)).save(file, compress_level=0)
        os.utime(file, (1700000000, 1700000000))
        item = Item.local(file)
        panes.append((os.fsencode(pane), item, rgb | 0xff000000))
        path.value = os.fsencode(pane)
        assert not draw(item, 0, 0, 76)
    assert panes[0][1].size == panes[1][1].size
    settle()
    assert ready.length == 2 and updates.value == before + 2
    cost = resident.value
    for _ in range(100):
        for root, item, expected in panes:
            path.value = root
            assert draw(item, 0, 0, 76) and pixel(38, 38) == expected
    assert not active.value and not grid.length and not inspector.length
    assert updates.value == before + 2 and resident.value == cost <= 8 * MiB
    path.value = os.fsencode(folder)
    print("Dos paneles · 2 cargas, 200 aciertos, 0 trabajos nuevos")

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
