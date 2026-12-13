"""Control de Deshacer con GTask y disco real, sin abrir una ventana.

Ejecutar con python3 -B tests/undo.py [build/light/undo.o build/fs.o].
El pequeño doble NASM solo registra las notificaciones y los repintados.
Se ejecuta el módulo de archivos completo sobre una papelera XDG aislada.
"""
import ctypes as c
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
MKDIR, NEW, RENAME, COPY, MOVE, TRASH = range(1, 7)
STUB = """
bits 64
default rel
extern g_strlcpy
global action_busy, fm_path, notify_user, queue_update, refresh_view
global note, error, updates, refreshes
section .bss
fm_path: resq 1
action_busy: resd 1
error: resd 1
updates: resd 1
refreshes: resd 1
note: resb 4096
section .text
notify_user:
    mov [error], esi
    mov rsi, rdi
    lea rdi, [note]
    mov edx, 4096
    jmp g_strlcpy wrt ..plt
queue_update:
    inc dword [updates]
    ret
refresh_view:
    inc dword [refreshes]
    ret
section .note.GNU-stack noalloc noexec nowrite progbits
"""


def load(base, objects):
    def assemble(src):
        obj = base / (src.stem + ".o")
        subprocess.run(["nasm", "-f", "elf64", "-g", "-F", "dwarf", "-Werror",
                        "-I", str(ROOT / "src") + "/", "-o", obj, src], check=True)
        return obj

    if not objects:
        objects = [assemble(ROOT / "src/light/undo.asm"), assemble(ROOT / "src/fs.asm")]
    stub = base / "stub.asm"
    stub.write_text(STUB)
    so = base / "undo.so"
    libs = subprocess.check_output(["pkg-config", "--libs", "gio-2.0"], text=True)
    subprocess.run(["cc", "-shared", "-Wl,-z,now,-z,defs,-Bsymbolic", "-o", so,
                    *objects, assemble(stub), *shlex.split(libs)], check=True)
    api = c.CDLL(str(so))
    paths = [c.c_int, c.c_char_p, c.c_char_p]
    api.receipt = (c.c_uint64 * 2).in_dll(api, "undo_receipt")
    api.faro_fs_action_record.argtypes = [*paths, c.c_void_p, c.c_void_p]
    api.faro_fs_action_record.restype = c.c_void_p
    api.faro_fs_action_at.argtypes = [*paths, c.c_void_p, c.c_void_p, c.c_int]
    api.faro_fs_action_at.restype = c.c_void_p
    api.g_free.argtypes = [c.c_void_p]
    api.g_free.restype = None
    api.g_main_context_iteration.argtypes = [c.c_void_p, c.c_int]
    api.g_main_context_iteration.restype = c.c_int
    for name in ("undo_before", "undo_after"):
        func = getattr(api, name)
        func.argtypes = paths
        func.restype = None
    for name in ("undo_begin", "undo_clear", "undo_request", "undo_cancel", "undo_available"):
        func = getattr(api, name)
        func.argtypes = []
        func.restype = c.c_int if name in ("undo_available", "undo_cancel") else None
    return api


def job(op, src=None, dst=None, begin=True):
    args = op, None if src is None else os.fsencode(src), None if dst is None else os.fsencode(dst)
    if BUSY.value:
        raise AssertionError("La operación anterior no ha terminado")
    BUSY.value = 1
    try:
        if begin:
            API.undo_begin()
        API.undo_before(*args)
        error = API.faro_fs_action_record(*args, None, API.receipt)
        if error:
            try:
                return c.string_at(error).decode()
            finally:
                API.g_free(error)
        API.undo_after(*args)
        return None
    finally:
        BUSY.value = 0


class Undo(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(dir=Path.home()))
        self.folder = c.c_char_p(os.fsencode(self.root))
        c.c_void_p.in_dll(API, "fm_path").value = c.cast(self.folder, c.c_void_p).value
        self.a = self.root / f"área {self._testMethodName} +#.txt"
        self.b = self.root / "segundo"
        self.c = self.root / "tercero"

    def tearDown(self):
        self.assertFalse(BUSY.value)
        API.undo_clear()
        self.assertFalse(API.undo_available())

    def undo(self, *, fail=False, cancel=False):
        self.assertTrue(API.undo_available())
        API.undo_request()
        self.assertTrue(BUSY.value)
        self.assertFalse(API.undo_available())
        if cancel:
            self.assertTrue(API.undo_cancel())
        deadline = time.monotonic() + 8
        while BUSY.value:
            if time.monotonic() > deadline:
                self.fail("GTask no respondió")
            API.g_main_context_iteration(None, False)
            time.sleep(0.0005)
        note = (c.c_char * 4096).in_dll(API, "note").value.decode()
        self.assertEqual(bool(c.c_int.in_dll(API, "error").value), fail, note)
        return note

    def test_create_and_batch(self):
        before = c.c_int.in_dll(API, "refreshes").value
        self.assertIsNone(job(NEW, dst=self.a))
        self.assertIsNone(job(MKDIR, dst=self.b, begin=False))
        self.undo()
        self.assertTrue(self.a.exists())
        self.assertFalse(self.b.exists())
        self.undo()
        self.assertFalse(self.a.exists())
        self.assertTrue((FILES / self.a.name).is_file())
        self.assertGreaterEqual(c.c_int.in_dll(API, "refreshes").value, before + 2)

    def test_rename_chain_and_retry(self):
        self.assertIsNone(job(NEW, dst=self.a))
        self.assertIsNone(job(RENAME, self.a, self.b))
        self.assertIsNone(job(RENAME, self.b, self.c))
        self.b.symlink_to("no-existe")
        self.assertIn("ocupado", self.undo(fail=True))
        self.assertTrue(self.b.is_symlink())
        self.assertTrue(self.c.exists())
        self.b.unlink()
        self.undo()
        self.assertTrue(self.b.exists())
        self.undo()
        self.assertTrue(self.a.exists())
        self.undo()
        self.assertFalse(self.a.exists())

    def test_move_tree_then_rename_then_restore(self):
        first = self.root / "origen"
        second = self.root / "destino"
        first.mkdir()
        second.mkdir()
        original = first / "carpeta"
        moved, renamed = second / "carpeta", second / "renombrada"
        (original / "sub").mkdir(parents=True)
        (original / "sub/hijo").write_bytes(b"conservar")
        identity = original.stat().st_ino
        self.assertIsNone(job(MOVE, original, moved))
        self.assertIsNone(job(RENAME, moved, renamed))
        self.undo()
        self.assertTrue(moved.is_dir())
        self.assertFalse(renamed.exists())
        self.undo()
        self.assertFalse(moved.exists())
        self.assertEqual(original.stat().st_ino, identity)
        self.assertEqual((original / "sub/hijo").read_bytes(), b"conservar")

    def test_move_and_failed_job(self):
        self.a.write_bytes(b"contenido")
        self.c.mkdir()
        dest = self.c / "destino"
        self.assertIsNone(job(MOVE, self.a, dest))
        self.assertTrue(job(NEW, dst=dest))
        self.undo()
        self.assertEqual(self.a.read_bytes(), b"contenido")
        self.assertFalse(dest.exists())

    def test_recursive_copy_with_link(self):
        self.a.mkdir()
        (self.a / "sub").mkdir()
        (self.a / "sub/dato").write_bytes(b"original")
        (self.a / "bucle").symlink_to(".")
        self.assertIsNone(job(COPY, self.a, self.b))
        self.undo()
        self.assertEqual((self.a / "sub/dato").read_bytes(), b"original")
        self.assertFalse(self.b.exists())

    def test_child_modified_between_publish_and_capture(self):
        # Reproducir sin temporizadores el intervalo del Ctrl+V que publica
        # una carpeta antes de terminar de registrar sus descendientes.
        self.a.mkdir()
        (self.a / "primero").touch()
        (self.a / "último").touch()
        for op in (COPY, MOVE, RENAME, TRASH):
            with self.subTest(op=op):
                dst = self.root / f"salida-{op}"
                if op == TRASH:
                    dst = FILES / self.a.name
                args = (op, os.fsencode(self.a), None if op == TRASH else os.fsencode(dst))
                API.undo_begin()
                API.undo_before(*args)
                self.assertIsNone(API.faro_fs_action_record(*args, None, API.receipt))
                before = dst.stat().st_mtime_ns
                child = dst / "último"
                child.write_bytes(b"edicion posterior")
                self.assertEqual(dst.stat().st_mtime_ns, before)
                API.undo_after(*args)
                self.undo(fail=True)
                self.assertEqual(child.read_bytes(), b"edicion posterior")
                if op == COPY:
                    self.assertEqual((self.a / "último").read_bytes(), b"")
                elif op != TRASH:
                    self.assertFalse(self.a.exists())
                    dst.rename(self.a)
                    (self.a / "último").write_bytes(b"")

    def test_modified_child_unchanged_directory_mtime(self):
        self.a.mkdir()
        (self.a / "dato").write_bytes(b"antes")
        self.assertIsNone(job(COPY, self.a, self.b))
        stamp = self.b.stat().st_mtime_ns
        changed = self.b / "dato"
        stat = changed.stat()
        time.sleep(0.005)
        changed.write_bytes(b"nuevo")
        os.utime(changed, ns=(stat.st_atime_ns, stat.st_mtime_ns))
        self.assertEqual(stamp, self.b.stat().st_mtime_ns)
        self.undo(fail=True)
        self.assertEqual(changed.read_bytes(), b"nuevo")

    def test_publication_identity_before_capture(self):
        args = (NEW, None, os.fsencode(self.a))
        API.undo_begin()
        API.undo_before(*args)
        self.assertEqual(tuple(API.receipt), (0, 0))
        self.assertIsNone(API.faro_fs_action_record(*args, None, API.receipt))
        stamp = self.a.lstat()
        self.assertEqual(tuple(API.receipt), (stamp.st_dev, stamp.st_ino))
        self.a.rename(self.b)
        self.a.touch()   # mismo tipo, mismo tamaño, otro inodo
        API.undo_after(*args)
        self.undo(fail=True)
        self.assertTrue(self.a.exists())
        self.assertTrue(self.b.exists())

    def test_fd_relative_identity(self):
        fd = os.open(self.root, os.O_PATH | os.O_DIRECTORY)
        try:
            for op, src, dst in ((NEW, None, self.a), (MKDIR, None, self.b), (COPY, self.a, self.c)):
                logical = (op, os.fsencode(src) if src else None, os.fsencode(dst))
                physical = dst if op == COPY else Path(f"/proc/self/fd/{fd}") / dst.name
                API.undo_begin()
                API.undo_before(*logical)
                self.assertIsNone(API.faro_fs_action_at(
                    op, logical[1], os.fsencode(physical), None, API.receipt, fd))
                stamp = dst.lstat()
                self.assertEqual(tuple(API.receipt), (stamp.st_dev, stamp.st_ino))
                API.undo_after(*logical)
        finally:
            os.close(fd)
        for dst in (self.c, self.b, self.a):
            self.undo()
            self.assertFalse(dst.exists())

    def test_replaced_leaf_and_parent(self):
        self.assertIsNone(job(NEW, dst=self.a))
        self.a.unlink()
        self.a.write_bytes(b"")
        self.undo(fail=True)
        self.assertTrue(self.a.is_file())
        self.b.mkdir()
        self.c.mkdir()
        alias = self.root / "alias"
        alias.symlink_to(self.b)
        self.assertIsNone(job(NEW, dst=alias / "foo"))
        alias.unlink()
        alias.symlink_to(self.c)
        (self.c / "foo").write_bytes(b"otro")
        self.undo(fail=True)
        self.assertTrue((self.b / "foo").exists())
        self.assertEqual((self.c / "foo").read_bytes(), b"otro")

    def test_originally_edited_then_renamed(self):
        self.assertIsNone(job(NEW, dst=self.a))
        self.a.write_bytes(b"importante")
        self.assertIsNone(job(RENAME, self.a, self.b))
        self.undo()
        self.undo(fail=True)
        self.assertEqual(self.a.read_bytes(), b"importante")

    def test_trash_collision_restore(self):
        self.a.write_bytes(b"primero")
        self.assertIsNone(job(TRASH, self.a))
        self.a.write_bytes(b"segundo")
        self.assertIsNone(job(TRASH, self.a))
        self.undo()
        self.assertEqual(self.a.read_bytes(), b"segundo")
        self.assertEqual((FILES / self.a.name).read_bytes(), b"primero")
        self.undo(fail=True)
        self.a.rename(self.b)
        self.undo()
        self.assertEqual(self.a.read_bytes(), b"primero")
        self.assertFalse((INFO / (self.a.name + ".trashinfo")).exists())

    def test_recursive_refresh_and_raw_name(self):
        self.a.mkdir()
        nested = self.a / os.fsdecode(b"hola-\xff +%#")
        nested.write_bytes(b"contenido")
        self.assertIsNone(job(TRASH, nested))
        refreshes = c.c_int.in_dll(API, "refreshes")
        before = refreshes.value
        self.undo()
        self.assertEqual(refreshes.value, before + 1)
        self.assertEqual(nested.read_bytes(), b"contenido")

    def test_trash_folder_and_contents(self):
        self.a.mkdir()
        (self.a / "sección").mkdir()
        (self.a / "sección/registro").write_bytes(b"archivo de prueba")
        self.assertIsNone(job(TRASH, self.a))
        self.undo()
        self.assertEqual((self.a / "sección/registro").read_bytes(), b"archivo de prueba")

    def test_trash_hardlinks_barrier(self):
        self.assertIsNone(job(NEW, dst=self.c))
        self.a.write_bytes(b"compartido")
        os.link(self.a, self.b)
        self.assertIsNone(job(TRASH, self.a))
        self.undo(fail=True)  # la entrada no comprobable protege también a la anterior
        self.assertFalse(self.a.exists())
        self.assertEqual(self.b.read_bytes(), b"compartido")
        self.assertTrue(self.c.exists())
        self.assertTrue((FILES / self.a.name).exists())

    def test_trash_item_replaced(self):
        self.a.write_bytes(b"original")
        self.assertIsNone(job(TRASH, self.a))
        trashed = FILES / self.a.name
        trashed.rename(self.b)
        trashed.write_bytes(b"ajeno")
        self.undo(fail=True)
        self.assertFalse(self.a.exists())
        self.assertEqual(self.b.read_bytes(), b"original")
        self.assertEqual(trashed.read_bytes(), b"ajeno")

    def test_receipt_swapped_for_symlink(self):
        self.a.write_bytes(b"preservar")
        self.assertIsNone(job(TRASH, self.a))
        receipt = INFO / (self.a.name + ".trashinfo")
        receipt.rename(self.b)
        receipt.symlink_to(self.b)
        self.undo(fail=True)
        self.assertTrue(receipt.is_symlink())
        self.assertTrue(self.b.exists())
        self.assertEqual((FILES / self.a.name).read_bytes(), b"preservar")

    def test_stale_original_parent_blocks_move(self):
        first, second = self.root / "primero", self.root / "segundo"
        first.mkdir()
        self.a.write_bytes(b"mover")
        self.a.rename(first / "dato")
        self.assertIsNone(job(MOVE, first / "dato", self.c))
        first.rename(second)
        first.mkdir()
        self.undo(fail=True)
        self.assertFalse((first / "dato").exists())
        self.assertFalse((second / "dato").exists())
        self.assertEqual(self.c.read_bytes(), b"mover")

    def test_trash_link(self):
        self.b.write_bytes(b"destino")
        self.a.symlink_to(self.b)
        self.assertIsNone(job(TRASH, self.a))
        self.undo()
        self.assertTrue(self.a.is_symlink())
        self.assertEqual(self.b.read_bytes(), b"destino")

    def test_altered_receipt(self):
        self.a.write_bytes(b"conservar")
        self.assertIsNone(job(TRASH, self.a))
        receipt = INFO / (self.a.name + ".trashinfo")
        receipt.write_text("[Trash Info]\nPath=/ajeno\nDeletionDate=2026-12-12T00:00:00\n")
        self.undo(fail=True)
        self.assertFalse(self.a.exists())
        self.assertEqual((FILES / self.a.name).read_bytes(), b"conservar")
        self.assertTrue(receipt.exists())

    def test_undo_cancellation_and_retry(self):
        self.a.mkdir()
        for i in range(2048):
            (self.a / str(i)).touch()
        self.assertIsNone(job(RENAME, self.a, self.b))
        self.undo(fail=True, cancel=True)
        self.assertTrue(self.b.exists())
        self.undo()
        self.assertEqual(len(list(self.a.iterdir())), 2048)

    def test_limit_and_cleanup(self):
        count = lambda: len(list(Path("/proc/self/fd").iterdir()))
        baseline = count()
        for i in range(30):
            self.assertIsNone(job(NEW, dst=self.root / str(i)))
        self.assertLessEqual(count(), baseline + 50)
        API.undo_clear()
        self.assertEqual(count(), baseline)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="faro-undo-", dir="/tmp") as tmp:
        base = Path(tmp)
        home = base / "hogar"
        home.mkdir()
        data = home / "datos"
        FILES = data / "Trash/files"
        INFO = data / "Trash/info"
        os.environ.update(HOME=str(home), XDG_DATA_HOME=str(data), GIO_USE_VFS="local",
                          XDG_CACHE_HOME=str(home / "cache"), XDG_CONFIG_HOME=str(home / "config"),
                          G_DEBUG="fatal-criticals")
        API = load(base, sys.argv[1:3] if len(sys.argv) >= 3 else [])
        BUSY = c.c_int.in_dll(API, "action_busy")
        unittest.main(argv=[sys.argv[0]], verbosity=2)
