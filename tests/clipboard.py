#!/usr/bin/env python3
"""Dos clientes SDL3 y portapapeles de archivos en un Xvfb privado.

Uso: python3 -B tests/clipboard.py [build/light/clipboard.o]
El emisor sigue bombeando eventos mientras otro proceso solicita los datos.
"""
import ctypes as C
import hashlib
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote_to_bytes

HERE = Path(__file__).resolve()
ROOT = HERE.parent.parent
URI = b"text/uri-list"
GNOME = b"x-special/gnome-copied-files"
KDE = b"application/x-kde-cutselection"
FILES = ["/tmp/Música & 100% #1?.mp3".encode(), b"/tmp/lf\n%2F+\xff"]
LARGE = [b"/tmp/item-%d" % n for n in range(9000)]
ONE = b"file:///tmp/dato%25%20%23.txt"
SOURCE = [b"/tmp/dato% #.txt"]
OFFERS = {
    "kde": {URI: ONE + b"\r\n", KDE: b"1"},
    "gnome": {GNOME: b"copy\n" + ONE},
    "uri": {URI: ONE},
    "bad_order": {URI: ONE, KDE: b"2"},
    "bad_header": {GNOME: b"move\n" + ONE},
    "bad_cut": {GNOME: b"cut\n" + ONE, KDE: b"0"},
    "bad_paths": {GNOME: b"cut\n" + ONE, URI: b"file:///tmp/otro"},
    "bad_remote": {URI: ONE + b"\nfile://remote/tmp/dato"},
    "bad_text": {b"text/plain": ONE},
}
P, S, I, B, Z = C.c_void_p, C.c_char_p, C.c_int, C.c_bool, C.c_size_t
OFFER = C.CFUNCTYPE(P, P, S, C.POINTER(Z))


class Array(C.Structure):
    _fields_ = [("paths", C.POINTER(S)), ("count", C.c_uint)]


def check(value, message):
    if not value:
        raise AssertionError(message)


class Client:
    def __init__(self):
        lib = C.CDLL("./fixture.so")

        def proto(name, result, *args):
            fn = getattr(lib, name)
            fn.argtypes, fn.restype = args, result
            return fn

        self.lib = lib
        self.make = proto("g_ptr_array_new_with_free_func", P, P)
        self.add = proto("g_ptr_array_add", None, P, P)
        self.release = proto("g_ptr_array_unref", None, P)
        self.dup = proto("g_strdup", P, S)
        self.parse = proto("clipboard_parse_uris", P, S, Z)
        self.publish = proto("clipboard_publish", I, P, I)
        self.read = proto("clipboard_read", P, C.POINTER(I))
        self.clear = proto("clipboard_clear_own", None)
        self.close = proto("clipboard_close", None)
        self.pump = proto("SDL_PumpEvents", None)
        self.quit = proto("SDL_Quit", None)
        self.set_data = proto("SDL_SetClipboardData", B, OFFER, P, P, C.POINTER(S), Z)
        self.get = proto("SDL_GetClipboardData", P, S, C.POINTER(Z))
        self.text = proto("SDL_SetClipboardText", B, S)
        self.free = proto("SDL_free", None, P)
        self.callback = OFFER(self.provide)
        check(proto("SDL_Init", B, I)(0x20), "SDL_Init")
        check(proto("SDL_GetCurrentVideoDriver", S)() == b"x11", "Se requiere X11 aislado")
        check(proto("SDL_CreateWindow", P, S, I, I, C.c_uint64)(b"Faro QA", 160, 90, 0),
              "SDL_CreateWindow")

    def unpack(self, ptr):
        if not ptr:
            return None
        if ptr == P(-1).value:
            return -1
        arr = Array.from_address(ptr)
        result = arr.paths[:arr.count]
        self.release(ptr)
        return result

    def send(self, paths, op):
        arr = self.make(self.lib.g_free)
        try:
            for path in paths:
                self.add(arr, self.dup(path))
            return self.publish(arr, op)
        finally:
            self.release(arr)

    def received(self):
        op = I()
        result = self.unpack(self.read(C.byref(op)))
        return op.value, result

    def raw(self, mime):
        size = Z()
        ptr = self.get(mime, C.byref(size))
        try:
            return C.string_at(ptr, size.value) if ptr else None
        finally:
            self.free(ptr)

    def offer(self, values):
        self.buffers = {mime: C.create_string_buffer(data) for mime, data in values.items()}
        types = (S * len(values))(*values.keys())
        check(self.set_data(self.callback, None, None, types, len(values)), "Oferta SDL")

    def provide(self, _userdata, mime, size):
        if mime in self.buffers:
            buf = self.buffers[mime]
            size[0] = len(buf) - 1
            return C.addressof(buf)
        return None


def parser_test(client):
    def parse(data):
        return client.unpack(client.parse(data, len(data)))

    check(parse(b"# ejemplo\r\n" + ONE + b"\r\nfile://localhost/tmp/Carpeta/\n")
          == SOURCE + [b"/tmp/Carpeta"], "Comentarios, localhost y CRLF")
    check(parse(b"file:///tmp/a%0A%23%252F%FF") == [b"/tmp/a\n#%2F\xff"],
          "El escape se decodifica una sola vez")
    check(parse("file:///tmp/Guía".encode()) == ["/tmp/Guía".encode()], "Nombre UTF-8")
    failures = [
        b"", b"\0", b"file:///", b"file:////server/archivo", b"/tmp/archivo",
        b"file://usuario@localhost/tmp/archivo", b"file://server/tmp/archivo",
        b"https://example.com/a", b"file:///tmp/%00", b"file:///tmp/%2f",
        b"file:///tmp/..", b"file:///tmp/%2E%2e/archivo", b"file:///tmp/x//y",
        b"file:///tmp/?x", b"file:///tmp/x#extra", b"file:///tmp/x%YZ",
        b"file:///tmp/x\rfile:///tmp/y", b"file:///tmp/" + b"x" * 256,
        b"file:///tmp/x\nfile:///tmp/%78", b"file:///tmp/a\0archivo", b"file:///tmp/\xff",
    ]
    for bad in failures:
        check(parse(bad) is None, f"Lista dudosa aceptada: {bad!r}")
        if bad:
            check(parse(ONE + b"\n" + bad) is None, f"Se aceptó un lote parcial: {bad!r}")
    check(parse(b"file:///" + (b"x/" * 2047) + b"x") is None, "Ruta de 4096 bytes")
    check(parse(b"".join(b"file:///f%d\n" % i for i in range(65537))) is None,
          "Límite de elementos")
    check(not parse(b"#" * (4 * 1024 * 1024 + 1)), "Límite de bytes")
    check(not client.send([], 4) and not client.send(SOURCE * 2, 4)
          and not client.send(SOURCE, 6), "Publicación inválida")
    print("OK  URI locales, rutas crudas, duplicados, mezcla de destinos y límites")


def wait_for(client, predicate, timeout=4):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        client.pump()
        if predicate():
            return True
        time.sleep(0.003)
    return False


def peer(client):
    print("ready", flush=True)
    while wait_for(client, lambda: select.select([sys.stdin], [], [], 0)[0], 12):
        request = sys.stdin.readline().strip()
        if request in {"", "stop"}:
            return
        if request in OFFERS:
            client.offer(OFFERS[request])
        else:
            check(request in {"copy", "cut", "large"}, request)
            paths = LARGE if request == "large" else FILES
            op = 5 if request == "cut" else 4
            check(wait_for(client, lambda: client.received() == (op, paths)), request)
            lines = client.raw(URI).splitlines()
            check([unquote_to_bytes(x[7:]) for x in lines] == paths, "URI públicas")
            check(client.raw(KDE) == (b"1" if op == 5 else b"0"), "Corte de KDE")
            check(client.raw(GNOME).splitlines() ==
                  [b"cut" if op == 5 else b"copy", *lines], "Lista de GNOME")
        print("ok", flush=True)
    raise TimeoutError("Sin respuesta del otro proceso")


def exchange(client):
    cmd = [sys.executable, "-B", str(HERE), "--peer"]
    with subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as proc:
        def reply(message):
            if message:
                proc.stdin.write(message + "\n")
                proc.stdin.flush()
            check(wait_for(client, lambda: select.select([proc.stdout], [], [], 0)[0], 8),
                  f"Timeout en {message}")
            check(proc.stdout.readline().strip() == ("ok" if message else "ready"), message)

        try:
            reply("")
            for request, op, paths in [("copy", 4, FILES), ("large", 4, LARGE), ("cut", 5, FILES)]:
                check(client.send(paths, op), "Publicación propia")
                check(client.received() == (op, -1), "Se perdió la instantánea original")
                reply(request)
            print("OK  Dos procesos. Copia, corte y 9000 rutas con los tres formatos")
            for request, op in [("kde", 5), ("gnome", 4), ("uri", 4)]:
                reply(request)
                check(wait_for(client, lambda: client.received() == (op, SOURCE)), request)
                client.clear()
                # Una lectura X11 suelta puede volver vacía y la siguiente acierta.
                # Un borrado real no se recupera: el otro proceso no vuelve a ofrecer.
                check(wait_for(client, lambda: client.received() == (op, SOURCE), 1),
                      "Se borró un portapapeles ajeno")
            for name in OFFERS:
                if name.startswith("bad_"):
                    reply(name)
                    check(wait_for(client, lambda: all(client.raw(mime) == value
                                                       for mime, value in OFFERS[name].items())),
                          f"No llegó la oferta de prueba: {name}")
                    check(wait_for(client, lambda: client.received() == (0, None)), name)
            check(client.send(FILES, 5), "Corte local")
            client.clear()
            check(client.received() == (0, None), "Persistió el corte local")
            check(client.send(FILES, 4), "Segunda publicación")
            check(client.text(b"otra seleccion"), "Portapapeles de texto")
            client.clear()
            check(client.raw(b"text/plain;charset=utf-8") == b"otra seleccion",
                  "La limpieza de archivos borró el texto")
            print("OK  Cambio de propietario, protección de texto y formatos contradictorios")
            proc.stdin.write("stop\n")
            proc.stdin.flush()
            check(proc.wait(timeout=4) == 0, "Salida del receptor")
        finally:
            if proc.poll() is None:
                proc.kill()


def isolated(obj):
    with tempfile.TemporaryDirectory(prefix="faro-clipboard-") as tmp:
        root = Path(tmp)
        if obj is None:
            obj = root / "clipboard.o"
            subprocess.run(["nasm", "-f", "elf64", "-Werror", "-I", str(ROOT / "src") + "/",
                            "-o", obj, ROOT / "src/light/clipboard.asm"], check=True)
        print("SHA-256", hashlib.sha256(obj.read_bytes()).hexdigest(), flush=True)
        libs = subprocess.check_output(["pkg-config", "--libs", "sdl3", "glib-2.0"], text=True)
        subprocess.run(["cc", "-shared", "-Wl,-z,defs,-z,now,-z,noexecstack", "-o",
                        root / "fixture.so", obj, *libs.split()], check=True)
        env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "SDL_VIDEO_DRIVER": "x11",
               "G_DEBUG": "fatal-criticals", "MALLOC_PERTURB_": "129"}
        for key in ["HOME", "TMPDIR", "XDG_RUNTIME_DIR", "XDG_CACHE_HOME",
                    "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME"]:
            folder = root / key
            folder.mkdir(mode=0o700)
            env[key] = str(folder)
        return subprocess.run(["xvfb-run", "-a", "-s", "-noreset -screen 0 800x600x24",
                               sys.executable, "-B", str(HERE), "--isolated"],
                              env=env, cwd=root, timeout=35).returncode


if __name__ == "__main__":
    if sys.argv[1:] not in (["--isolated"], ["--peer"]):
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True) if len(sys.argv) > 1 else None))
    root = Path.cwd()
    check(root.name.startswith("faro-clipboard-") and Path.home() == root / "HOME"
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Se requiere Xvfb aislado")
    client = Client()
    try:
        if sys.argv[1] == "--peer":
            peer(client)
        else:
            parser_test(client)
            exchange(client)
    finally:
        client.close()
        client.quit()
