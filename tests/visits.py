#!/usr/bin/env python3
"""Registro semanal y continuo en NASM, con perfiles XDG temporales."""
from contextlib import closing
import ctypes as c
from hashlib import sha256
import os
from pathlib import Path
import shlex
import sqlite3
import stat
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]


class Visit(c.Structure):
    _fields_ = [("path", c.c_char_p), ("count", c.c_int64), ("last", c.c_int64)]


def load(so):
    mod = c.CDLL(str(so))
    for name, args in (("record", [c.c_char_p]), ("refresh", [c.c_int]),
                       ("set_paused", [c.c_int]), ("set_cap", [c.c_int]), ("clear", []),
                       ("discard", []), ("release", [])):
        fn = getattr(mod, "visits_" + name)
        fn.argtypes = args
        fn.restype = None if name in ("discard", "release") else c.c_int
        setattr(mod, name, fn)
    for name in ("count", "total", "stored", "paused", "cap"):
        setattr(mod, name, c.c_int.in_dll(mod, "visits_" + name))
    mod.rows = c.POINTER(Visit).in_dll(mod, "visits_rows")
    return mod


class Visits(unittest.TestCase):
    def setUp(self):
        self.assertEqual(api.refresh(1), 1)
        self.assertEqual(api.set_cap(50000), 1)
        self.assertEqual(api.set_paused(0), 1)
        self.assertEqual(api.clear(), 1)

    def tearDown(self):
        api.release()

    def snapshot(self, mode):
        self.assertEqual(api.refresh(mode), 1)
        rows = [(api.rows[i].path, api.rows[i].count, api.rows[i].last)
                for i in range(api.count.value)]
        self.assertEqual(api.total.value, sum(x[1] for x in rows))
        return rows

    def test_frequency_and_history(self):
        self.assertEqual(self.snapshot(0), [])
        now = int(time.time())
        # Fechas controladas para no depender de la zona horaria ni del orden
        # lexicográfico entre dos entradas del mismo segundo.
        with closing(sqlite3.connect(db)) as con, con:
            con.executemany("INSERT INTO visits(path,at) VALUES (?,?)", [
                (b"/old", now - 9*86400), (b"/edge", now - 604800),
                (b"/A", now - 604740), (b"/B", now - 10), (b"/A", now - 9),
                (b"/Z", now - 8), (b"/C", now - 8), (b"/A", now - 2)])
        self.assertEqual(self.snapshot(0), [
            (b"/A", 3, now - 2), (b"/C", 1, now - 8), (b"/Z", 1, now - 8),
            (b"/B", 1, now - 10)])
        self.assertEqual(api.stored.value, 8)
        self.assertEqual(len(self.snapshot(1)), 6)
        self.assertEqual(self.snapshot(2)[-1], (b"/old", 1, now - 9*86400))
        self.assertEqual(self.snapshot(3), [
            (b"/A", 3, now - 2), (b"/C", 1, now - 8), (b"/Z", 1, now - 8),
            (b"/B", 1, now - 10), (b"/edge", 1, now - 604800), (b"/old", 1, now - 9*86400)])
        self.assertEqual(api.refresh(4), 0)
        self.assertEqual(api.count.value, 0)
        self.assertFalse(api.rows)

    def test_limit_and_gaps(self):
        self.assertEqual(api.cap.value, 50000)
        self.assertEqual(api.record(b"/discard"), 1)
        with closing(sqlite3.connect(db)) as con, con:
            con.execute("INSERT INTO visits(path,at) VALUES(?,1)", (b"/old",))
            con.executemany("INSERT INTO visits(path,at) VALUES(?,unixepoch())",
                            [(b"/repeat",)] * 49998)
        self.assertEqual(api.record(b"/last"), 1)
        self.assertEqual(api.stored.value, 50000)
        self.assertEqual(self.snapshot(2)[-1], (b"/old", 1, 1))
        self.assertEqual(self.snapshot(1)[0][:2], (b"/repeat", 49998))
        self.assertEqual(api.total.value, 50000)
        with closing(sqlite3.connect(db)) as con, con:
            con.execute("DELETE FROM visits WHERE id IN (6,7,10000)")
        for name in (b"/X", b"/Y", b"/Z"):
            self.assertEqual(api.record(name), 1)
        self.assertEqual(self.snapshot(2)[-1], (b"/old", 1, 1))
        self.assertEqual(api.stored.value, 50000)
        self.assertEqual(api.record(b"/K"), 1)
        self.assertNotIn(b"/old", [r[0] for r in self.snapshot(1)])
        for wrong in (-1, 0, 1000001):
            self.assertEqual(api.set_cap(wrong), 0)
        self.assertEqual(api.set_cap(3), 1)
        api.release()
        self.assertEqual([r[0] for r in self.snapshot(2)], [b"/K", b"/Z", b"/Y"])
        self.assertEqual(api.cap.value, 3)
        self.assertEqual(api.set_cap(1000000), 1)
        self.assertEqual(api.record(b"/Q"), 1)
        self.assertEqual(api.stored.value, 4)
        self.assertEqual(api.set_cap(1), 1)
        self.assertEqual(api.record(b"/R"), 1)
        self.assertEqual(self.snapshot(1)[0][:2], (b"/R", 1))
        self.assertEqual(api.stored.value, 1)

    def test_raw_paths_pause_clear(self):
        raw = b"/\xff\n100% '); DROP TABLE visits;--"
        for bad in (None, b"", b"relative", b"/" * 4096):
            self.assertEqual(api.record(bad), 0)
        self.assertEqual(api.record(raw), 1)
        self.assertEqual(api.set_paused(1), 1)
        api.release()
        self.assertEqual(api.record(b"/ignored"), 1)
        self.assertEqual(self.snapshot(0)[0][:2], (raw, 1))
        self.assertEqual(api.paused.value, 1)
        self.assertEqual(api.stored.value, 1)
        self.assertEqual(api.clear(), 1)
        api.release()
        self.assertEqual(api.record(b"/still-paused"), 1)
        self.assertEqual(self.snapshot(2), [])
        self.assertEqual(api.set_paused(0), 1)
        self.assertEqual(api.record(b"/"), 1)
        self.assertEqual(self.snapshot(0)[0][:2], (b"/", 1))
        api.discard()
        self.assertFalse(api.rows)

    def test_processes_and_lock(self):
        # El primer cambio a WAL también compite. No inicializar el
        # archivo antes de arrancar los cuatro procesos simultáneos.
        api.release()
        db.unlink()
        workers = [subprocess.Popen([sys.executable, "-B", __file__, "--writer",
                                     str(so), str(k)]) for k in range(4)]
        self.assertEqual([p.wait(timeout=10) for p in workers], [0]*4)
        self.assertEqual([r[1] for r in self.snapshot(1)], [250]*4)
        with closing(sqlite3.connect(db)) as con:
            con.execute("BEGIN IMMEDIATE")
            self.assertEqual(api.record(b"/locked"), 0)
            con.rollback()
        self.assertEqual(api.record(b"/ok"), 1)
        self.assertEqual(api.stored.value, 1001)

    def test_private_and_corrupt(self):
        api.release()
        self.assertEqual(stat.S_IMODE(db.parent.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(db.stat().st_mode), 0o600)
        real = db.with_name("control")
        db.rename(real)
        try:
            old = real.read_bytes()
            for link in (db.symlink_to, db.hardlink_to):
                link(real)
                self.assertEqual(api.record(b"/forbidden"), 0)
                db.unlink()
                self.assertEqual(real.read_bytes(), old)
            db.write_bytes(b"corrupt")
            db.chmod(0o600)
            self.assertEqual(api.record(b"/bad"), 0)
            self.assertEqual(db.read_bytes(), b"corrupt")
            db.unlink()
            with closing(sqlite3.connect(db)) as con:
                con.execute("CREATE TABLE other(a)")
            db.chmod(0o600)
            foreign = db.read_bytes()
            self.assertEqual(api.record(b"/bad"), 0)
            self.assertEqual(db.read_bytes(), foreign)
        finally:
            api.release()
            db.unlink(missing_ok=True)
            real.rename(db)


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--writer":
        if not Path(os.environ["XDG_STATE_HOME"]).parent.name.startswith("faro-visits-"):
            raise SystemExit("Se requiere el perfil aislado")
        api = load(sys.argv[2])
        for _ in range(250):
            if api.record(b"/proc-" + sys.argv[3].encode()) != 1:
                raise SystemExit("No se registró una visita")
        api.release()
        sys.exit(0)

    with tempfile.TemporaryDirectory(prefix="faro-visits-") as tmp:
        base = Path(tmp)
        os.environ["XDG_STATE_HOME"] = str(base / "state")
        db = base / "state/faro/visits.sqlite3"
        if len(sys.argv) == 2:
            obj = Path(sys.argv.pop()).resolve(strict=True)
        else:
            obj = base / "visits.o"
            subprocess.run(["nasm", "-f", "elf64", "-Werror", "-I", str(ROOT/"src")+"/",
                            "-I", str(ROOT/"src/light")+"/", "-o", obj,
                            ROOT/"src/light/visits.asm"], check=True)
        so = base / "visits.so"
        libs = subprocess.check_output(["pkg-config", "--libs", "glib-2.0", "sqlite3"], text=True)
        subprocess.run(["cc", "-shared", "-Wl,-z,now,-z,defs,-Bsymbolic", "-o", so,
                        obj, *shlex.split(libs)], check=True)
        print("visits.o SHA-256", sha256(obj.read_bytes()).hexdigest(), flush=True)
        api = load(so)
        unittest.main(verbosity=2)
