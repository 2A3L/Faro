"""Pruebas de la ABI publicada por fs.asm con objetos y archivos reales.

Uso: python3 tests/fs.py [build/fs.o]. Sin argumento, ensambla en /tmp.
Cada ejecución usa HOME, XDG_DATA_HOME y papelera desechables.
"""
import ctypes as c
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import hashlib
import os
from pathlib import Path
import resource
import shlex
import subprocess
import sys
import tempfile
import time
import unittest
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
MKDIR, NEW, RENAME, COPY, MOVE, TRASH = range(1, 7)


def load(base, obj):
    if not obj:
        obj = base / "fs.o"
        subprocess.run(["nasm", "-f", "elf64", "-g", "-F", "dwarf", "-Werror",
                        "-I", f"{ROOT / 'src'}/", "-o", obj, ROOT / "src/fs.asm"], check=True)
    lib = base / "operaciones.so"
    libs = subprocess.check_output(["pkg-config", "--libs", "gio-2.0"], text=True)
    subprocess.run(["cc", "-shared", "-Wl,-z,now,-z,defs", "-o", lib,
                    obj, *shlex.split(libs)], check=True)
    print("Objeto de operaciones", hashlib.sha256(Path(obj).read_bytes()).hexdigest(),
          flush=True)
    api = c.CDLL(str(lib))
    api.faro_fs_action.argtypes = [c.c_int, c.c_char_p, c.c_char_p, c.c_void_p]
    api.faro_fs_action.restype = c.c_void_p
    api.g_cancellable_new.argtypes = []
    api.g_cancellable_new.restype = c.c_void_p
    for fn in (api.g_free, api.g_object_unref, api.g_cancellable_cancel):
        fn.argtypes = [c.c_void_p]
        fn.restype = None
    return api


@contextmanager
def cancellable():
    token = API.g_cancellable_new()
    try:
        yield token
    finally:
        API.g_object_unref(token)


def run(op, src=None, dst=None, token=None):
    src = None if src is None else os.fsencode(src)
    dst = None if dst is None else os.fsencode(dst)
    error = API.faro_fs_action(op, src, dst, token)
    if error:
        try:
            return c.string_at(error).decode("utf-8")
        finally:
            API.g_free(error)
    return None


class Files(unittest.TestCase):
    def setUp(self):
        self.base = Path(tempfile.mkdtemp(dir=Path.home()))
        self.src = self.base / "Árbol mañanero"
        self.dst = self.base / "Copia"

    def tearDown(self):
        self.assertEqual(list(self.base.glob(".faro-*")), [])

    def test_create_rename_move(self):
        self.assertIsNone(run(MKDIR, dst=self.src))
        original = self.src / "¡Hola! ' ; $HOME.txt"
        renamed = self.src / "🌱"
        self.assertIsNone(run(NEW, dst=original))
        self.assertEqual(original.read_bytes(), b"")
        original.write_bytes(b"prueba")
        inode = original.stat().st_ino
        self.assertIsNone(run(RENAME, original, renamed))
        self.assertFalse(original.exists())
        self.assertIsNone(run(MOVE, renamed, self.dst))
        self.assertFalse(renamed.exists())
        self.assertEqual(self.dst.read_bytes(), b"prueba")
        self.assertEqual(self.dst.stat().st_ino, inode)

    def test_no_replace(self):
        self.src.write_bytes(b"original")
        for kind in ("normal", "directorio", "enlace roto"):
            with self.subTest(kind=kind):
                dst = self.base / kind
                if kind == "normal":
                    dst.write_bytes(b"intacto")
                elif kind == "directorio":
                    dst.mkdir()
                else:
                    dst.symlink_to("no-existe")
                inode = dst.lstat().st_ino
                for op in (NEW, MKDIR, RENAME, MOVE, COPY):
                    self.assertTrue(run(op, self.src if op > NEW else None, dst))
                    self.assertEqual(self.src.read_bytes(), b"original")
                    self.assertEqual(dst.lstat().st_ino, inode)
                if kind == "normal":
                    self.assertEqual(dst.read_bytes(), b"intacto")
                if kind == "enlace roto":
                    self.assertEqual(os.readlink(dst), "no-existe")
                    self.assertFalse(dst.exists())

    def test_bytes_tree_metadata_and_links(self):
        self.src.mkdir()
        sub = self.src / "archivo largo"
        sub.mkdir()
        content = bytes(range(256)) * 1500 + b"fin"
        src = sub / os.fsdecode(b".nombre-\xff")
        src.write_bytes(content)
        src.chmod(0o751)
        os.utime(src, (1700000001, 1700000002))
        (self.src / "ciclo").symlink_to(".")
        (self.src / "roto").symlink_to("../ausente")
        (self.src / "vacío").touch()
        self.assertIsNone(run(COPY, self.src, self.dst))
        dst = self.dst / src.relative_to(self.src)
        self.assertEqual(dst.read_bytes(), content)
        self.assertNotEqual(src.stat().st_ino, dst.stat().st_ino)
        self.assertEqual(dst.stat().st_mode & 0o777, 0o751)
        self.assertEqual(dst.stat().st_mtime_ns, src.stat().st_mtime_ns)
        self.assertEqual(os.readlink(self.dst / "ciclo"), ".")
        self.assertEqual(os.readlink(self.dst / "roto"), "../ausente")
        self.assertEqual((self.dst / "vacío").read_bytes(), b"")
        self.assertIsNone(run(COPY, self.src / "ciclo", self.base / "enlace"))
        self.assertEqual(os.readlink(self.base / "enlace"), ".")

    def test_no_descendants_or_aliases(self):
        folder = self.src / "a" / "b"
        folder.mkdir(parents=True)
        self.dst.symlink_to(folder)
        for parent in (self.src, folder, self.dst):
            before = folder.stat().st_mtime_ns
            for op in (COPY, MOVE):
                self.assertIn("dentro", run(op, self.src, parent / "copia"))
                self.assertEqual(folder.stat().st_mtime_ns, before)
                self.assertTrue(self.src.is_dir())
                self.assertEqual(list(folder.iterdir()), [])
        sibling = self.base / (self.src.name + "-más")
        self.assertIsNone(run(COPY, self.src, sibling))
        self.assertTrue((sibling / "a/b").is_dir())

    def test_sparse_data_and_trailing_hole(self):
        with self.src.open("wb") as sparse:
            sparse.write(b"cabecera")
            sparse.seek(3 * 1024 * 1024 + 9)
            sparse.write(b"contenido")
            sparse.truncate(8 * 1024 * 1024)
        self.assertIsNone(run(COPY, self.src, self.dst))
        self.assertEqual(self.src.read_bytes(), self.dst.read_bytes())
        with self.src.open("rb") as sparse:
            try:
                has_holes = os.lseek(sparse.fileno(), 131072, os.SEEK_DATA) > 131072
            except OSError:
                has_holes = False
        if has_holes:
            self.assertLess(self.dst.stat().st_blocks * 512, self.dst.stat().st_size // 2)

    def test_descriptors_and_working_directory(self):
        self.src.write_bytes(b"dato")
        cwd = Path.cwd()
        before = len(list(Path("/proc/self/fd").iterdir()))
        for _ in range(48):
            self.assertIsNone(run(COPY, self.src, self.dst))
            self.assertTrue(run(COPY, self.src, self.dst))
            self.dst.unlink()
            self.assertTrue(run(COPY, self.src, self.base / "ausente" / "x"))
        self.assertEqual(len(list(Path("/proc/self/fd").iterdir())), before)
        self.assertEqual(Path.cwd(), cwd)

    def test_recover_after_descriptor_limit(self):
        sub = self.src / "/".join(["d"] * 32)
        sub.mkdir(parents=True)
        (sub / "datos").write_bytes(b"disponible")
        limits = resource.getrlimit(resource.RLIMIT_NOFILE)
        if limits[0] < 100:
            self.skipTest("El límite del proceso ya está reducido")
        try:
            resource.setrlimit(resource.RLIMIT_NOFILE, (48, limits[1]))
            self.assertIn("límite", run(COPY, self.src, self.dst))
        finally:
            resource.setrlimit(resource.RLIMIT_NOFILE, limits)
        self.assertFalse(self.dst.exists())
        self.assertEqual(list(self.base.glob(".faro-*")), [])
        self.assertIsNone(run(COPY, self.src, self.dst))
        self.assertEqual((self.dst / sub.relative_to(self.src) / "datos").read_bytes(),
                         b"disponible")

    def test_special_files_and_excess_depth_rollback(self):
        self.src.mkdir()
        fifo = self.src / "tubería"
        os.mkfifo(fifo)
        self.assertIn("especial", run(COPY, self.src, self.dst))
        self.assertFalse(self.dst.exists())
        self.assertTrue(fifo.is_fifo())
        fifo.unlink()
        (self.src / "/".join(["a"] * 128)).mkdir(parents=True)
        self.assertIn("128", run(COPY, self.src, self.dst))
        self.assertFalse(self.dst.exists())

    def test_pre_cancel_and_invalid(self):
        self.src.write_bytes(b"dato")
        with cancellable() as token:
            API.g_cancellable_cancel(token)
            for op in (MKDIR, NEW, RENAME, COPY, MOVE, TRASH):
                self.assertIn("cancelada", run(op, self.src, self.dst, token))
        for name in (None, "", f"{self.dst}/", f"{self.base}/../x",
                     f"{self.base}/.", f"{self.base}//x"):
            self.assertTrue(run(NEW, dst=name))
        self.assertTrue(run(23, self.src, self.dst))
        self.assertEqual(self.src.read_bytes(), b"dato")
        self.assertFalse(self.dst.exists())

    def test_trash_and_recover(self):
        self.src.write_bytes(b"recuperable")
        self.assertIsNone(run(TRASH, self.src))
        self.assertFalse(self.src.exists())
        trash = Path(os.environ["XDG_DATA_HOME"]) / "Trash"
        meta = trash / "info" / (self.src.name + ".trashinfo")
        path = next(s[5:] for s in meta.read_text().splitlines() if s.startswith("Path="))
        self.assertEqual(unquote(path), str(self.src))
        payload = trash / "files" / self.src.name
        self.assertEqual(payload.read_bytes(), b"recuperable")
        self.assertIsNone(run(MOVE, payload, self.src))
        self.assertEqual(self.src.read_bytes(), b"recuperable")
        self.dst.symlink_to(self.src)
        self.assertIsNone(run(TRASH, self.dst))
        self.assertTrue((trash / "files" / self.dst.name).is_symlink())
        self.assertEqual(self.src.read_bytes(), b"recuperable")
        self.assertTrue(run(TRASH, self.dst))

    @unittest.skipIf(os.geteuid() == 0, "root elude el permiso del directorio")
    def test_trash_denied_keeps_writable_original(self):
        self.src.write_bytes(b"sin permiso en la papelera")
        files = Path(os.environ["XDG_DATA_HOME"]) / "Trash" / "files"
        files.mkdir(parents=True, exist_ok=True)
        mode = files.stat().st_mode & 0o777
        files.chmod(0o500)
        try:
            self.assertIn("papelera", run(TRASH, self.src))
            self.assertEqual(self.src.read_bytes(), b"sin permiso en la papelera")
        finally:
            files.chmod(mode)

    def test_concurrent_nonreplacement(self):
        contenders = [self.base / str(i) for i in range(10)]
        for f in contenders:
            f.write_bytes((f.name.encode() * 250000) + b"final")
        with ThreadPoolExecutor(max_workers=len(contenders)) as pool:
            results = list(pool.map(lambda f: run(COPY, f, self.dst), contenders))
        self.assertEqual(results.count(None), 1)
        winner = contenders[results.index(None)]
        self.assertEqual(self.dst.read_bytes(), winner.read_bytes())
        self.assertTrue(all(f.is_file() for f in contenders))

    def test_changes_during_copy(self):
        # Esperar a datos realmente escritos evita dar por probada la
        # cancelación intermedia cuando solo se canceló antes de empezar.
        self.src.mkdir()
        for i in range(2048):
            (self.src / str(i)).write_bytes(b"prueba")
        parent = self.base / "destino"
        parent.mkdir()
        self.dst = parent / "fichero"
        for event in ("cancelar", "colisión", "origen", "destino", "auxiliar", "sustitución"):
            with self.subTest(event=event), cancellable() as token, ThreadPoolExecutor(1) as pool:
                task = pool.submit(run, COPY, self.src, self.dst, token)
                deadline = time.monotonic() + 5
                while not task.done() and time.monotonic() < deadline:
                    partial = next(parent.glob(".faro-*/copia/*"), None)
                    if partial:
                        break
                    time.sleep(0.0001)
                else:
                    self.fail("La copia terminó sin observar la preparación")
                self.assertFalse(self.dst.exists())
                if event == "cancelar":
                    API.g_cancellable_cancel(token)
                    expected = "cancelada"
                elif event == "colisión":
                    self.dst.write_bytes(b"conservar")
                    expected = "existe"
                elif event == "origen":
                    os.utime(self.src, (1600000000, 1600000000))
                    expected = "cambió"
                elif event == "destino":
                    moved = parent.rename(self.base / "antes")
                    parent.mkdir()
                    expected = "destino"
                elif event == "auxiliar":
                    stage = partial.parent.parent
                    moved = stage.rename(self.base / "antes-auxiliar")
                    stage.mkdir()
                    expected = "destino"
                else:
                    payload = partial.parent
                    payload.rename(self.base / "contenido-anterior")
                    payload.mkdir()
                    other = payload / "ajeno"
                    other.write_bytes(b"conservar")
                    expected = "temporal"
                self.assertIn(expected, task.result(timeout=10))
                if event == "colisión":
                    self.assertEqual(self.dst.read_bytes(), b"conservar")
                    self.dst.unlink()
                else:
                    self.assertFalse(self.dst.exists())
                if event in ("destino", "auxiliar"):
                    self.assertEqual(list(moved.iterdir()), [])
                if event == "auxiliar":
                    self.assertTrue(stage.is_dir())
                    stage.rmdir()
                if event == "sustitución":
                    self.assertEqual(other.read_bytes(), b"conservar")
                    other.unlink()
                    payload.rmdir()
                    payload.parent.rmdir()
                self.assertEqual(len(list(self.src.iterdir())), 2048)
                self.assertEqual(list(parent.glob(".faro-*")), [])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="faro-fs-", dir="/tmp") as tmp:
        base = Path(tmp)
        home = base / "hogar"
        home.mkdir()
        os.environ.update(HOME=str(home), XDG_DATA_HOME=str(home / "datos"),
                          XDG_CACHE_HOME=str(home / "cache"), GIO_USE_VFS="local",
                          XDG_CONFIG_HOME=str(home / "config"), G_DEBUG="fatal-criticals")
        API = load(base, sys.argv.pop(1) if len(sys.argv) > 1 else None)
        unittest.main(verbosity=2)
