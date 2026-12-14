#!/usr/bin/env python3
"""Visitas de Faro desde la ventana real en Xvfb y un perfil privado."""
from contextlib import closing
from hashlib import sha256
import os
from pathlib import Path
import sqlite3
import sys
import time

from PIL import ImageGrab

from light_ui import check, isolated, launch, xdo


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and root / "state" == Path(os.environ["XDG_STATE_HOME"])
          and root / "config" == Path(os.environ["XDG_CONFIG_HOME"])
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root),
          "La prueba requiere Xvfb y un perfil temporal")
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    db = root / "state/faro/visits.sqlite3"
    base = root / "Carpetas"
    a, b = base / "Album 100%", base / "Bocetos"
    a.mkdir(parents=True)
    b.mkdir()

    def query(sql):
        if not db.exists():
            return []
        with closing(sqlite3.connect(db.as_uri() + "?mode=ro", uri=True)) as conn:
            return conn.execute(sql).fetchall()

    def log():
        return [path for path, in query("SELECT path FROM visits ORDER BY id")]

    def expect(*paths):
        expected = list(map(bytes, paths))
        app.wait(lambda: log() == expected, f"Visitas esperadas {expected}, había {log()}")
        time.sleep(.08)
        check(log() == expected, f"El registro cambió sin navegar: {log()}")

    def prefs(paused, cap):
        app.wait(lambda: query("SELECT paused,cap FROM prefs") == [(paused, cap)],
                 f"Guardar pausa={paused}, límite={cap}")

    def frame():
        x, y, w, h = app.geometry()
        check((w, h) == (1170, 744) and 0 <= x <= 1440 - w and 0 <= y <= 960 - h
              and xdo("getwindowpid", app.wid) == str(app.process.pid), "Geometría de Faro")
        return ImageGrab.grab((x+360, y+100, x+800, y+620),
                              xdisplay=os.environ["DISPLAY"]).tobytes()

    with launch(binary, base, digest) as app:
        app.focus()
        app.wait(lambda: db.is_file() and db.stat().st_size, "Crear registro local de visitas")
        expect(base)
        prefs(0, 50000)
        app.key("F5", "ctrl+f", "b", "Escape")
        (base / "externo.txt").write_text("control")
        time.sleep(.4)
        app.go(base)
        app.key("ctrl+t", "ctrl+Tab", "ctrl+w", "F3", "F6", "F3")
        expect(base)
        app.open_first_tile()
        app.at(a)
        expect(base, a)
        app.key("alt+Left")
        app.at(base)
        expect(base, a, base)
        app.key("alt+Right")
        app.at(a)
        expect(base, a, base, a)
        app.key("alt+Up")
        app.at(base)
        x, y = app.origin()
        xdo("mousemove", x+290, y+194, "click", 2)
        app.at(a)
        app.key("ctrl+w")
        app.at(base)
        expect(base, a, base, a, base, a)
        app.go(a)
        app.go(b)
        expect(base, a, base, a, base, a, a, b)
        print("OK  Entradas, historial y pestaña nueva sin contar recargas ni clones", flush=True)

        before = frame()
        xdo("mousemove", x+107, y+244, "click", 1)
        app.wait(lambda: frame() != before, "Mostrar Visitas al pulsar la fila lateral")
        app.key("Down", "Up", "Return")
        app.at(a)
        expect(base, a, base, a, base, a, a, b, a)
        app.go(b)
        expect(base, a, base, a, base, a, a, b, a, b)
        app.key("ctrl+j", "p", "Escape")
        prefs(1, 50000)
        app.go(a)
        expect(base, a, base, a, base, a, a, b, a, b)
        print("OK  El recuento más alto abre la carpeta correcta y Pausar detiene el registro",
              flush=True)

    # Trasladar al pasado las visitas a A. Deben permanecer en Todo, fuera de Semana.
    with closing(sqlite3.connect(db)) as conn:
        conn.execute("UPDATE visits SET at=at-9*86400 WHERE path=?", (bytes(a),))
        conn.commit()
    with launch(binary, b, digest) as app:
        app.focus()
        time.sleep(.15)
        expect(base, a, base, a, base, a, a, b, a, b)
        x, y = app.origin()
        xdo("mousemove", x+107, y+204, "click", 1)
        app.key("Down", "Down", "Return")
        app.at(base)
        app.go(b)
        print("OK  Recientes abre la tercera carpeta distinta con el registro pausado", flush=True)
        app.key("ctrl+j", "Return")
        app.at(base)
        app.key("ctrl+j", "Right", "Return")
        app.at(a)
        app.go(base)
        app.key("ctrl+j", "Right", "Right", "Return")
        app.at(b)
        expect(base, a, base, a, base, a, a, b, a, b)
        print("OK  Pausa persistente, semana, total sin caducidad y último evento", flush=True)
        app.key("ctrl+j", "p")
        prefs(0, 50000)
        # Guardar y Confirmar pueden compartir ubicación. Un doble clic
        # sobre Guardar no debe aceptar también la eliminación del historial.
        frame()
        x, y = app.origin()
        xdo("mousemove", x+300, y+650, "click", 1)
        app.key("2")
        xdo("mousemove", x+860, y+442, "click", "--repeat", 2, "--delay", 85, 1)
        time.sleep(.12)
        check(query("SELECT paused,cap FROM prefs") == [(0, 50000)] and len(log()) == 10,
              "Un doble clic en Guardar confirmó la eliminación de visitas")
        app.key("Escape")
        app.key("ctrl+l", "3", "Return")
        prefs(0, 50000)
        expect(base, a, base, a, base, a, a, b, a, b)
        app.key("Return")
        prefs(0, 3)
        expect(b, a, b)
        app.key("Escape")
        app.go(base)
        expect(a, b, base)

    with launch(binary, b, digest) as app:
        app.focus()
        expect(b, base, b)
        app.key("ctrl+j", "Delete", "Escape")
        expect(b, base, b)
        app.key("Delete", "Return")
        expect()
        prefs(0, 3)
        app.key("Escape")
        app.go(a)
        expect(a)
        check((base / "externo.txt").read_text() == "control", "Se modificó el archivo de control")
        print("OK  Límite persistente, rotación, cancelación y borrado con confirmación", flush=True)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/activity.py build/faro")
