#!/usr/bin/env python3
"""Selección rectangular real en Xvfb, comprobada copiando el conjunto."""
from hashlib import sha256
import os
from pathlib import Path
import sys
import time

from PIL import ImageGrab

from light_ui import check, isolated, launch, xdo
from workspaces import drag


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Falta la sesión privada")
    folder = root / "archivos"
    folder.mkdir()
    for i in range(30):
        (folder / f"{i:02}.txt").write_bytes(bytes([i]))
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    with launch(binary, folder, digest) as app:
        app.focus()
        x, y, w, h = app.geometry()
        check((w, h) == (1170, 744) and xdo("getwindowpid", app.wid) == str(app.process.pid),
              "Ventana inesperada")
        time.sleep(0.2)

        def verify(label, ids):
            dst = root / label
            dst.mkdir()
            app.key("ctrl+c")
            app.go(dst)
            app.key("ctrl+v")
            expect = {f"{i:02}.txt": bytes([i]) for i in ids}
            app.wait(lambda: len(list(dst.iterdir())) >= len(expect), f"Copiar {label}")
            time.sleep(0.18)
            actual = {f.name: f.read_bytes() for f in dst.iterdir()}
            check(actual == expect, f"{label}. Se copiaron {sorted(actual)}, esperaba {sorted(expect)}")
            print("OK ", label, flush=True)
            app.go(folder)
            time.sleep(0.09)

        def border():
            img = ImageGrab.grab((x + 224, y + 301, x + 230, y + 330),
                                 xdisplay=os.environ["DISPLAY"]).convert("RGB")
            pixels = zip(*(c.tobytes() for c in img.split()))
            return sum(g > 135 and g - r > 50 for r, g, _ in pixels) >= 22

        # Seis columnas. Cruza dos filas y dos columnas, no un intervalo.
        check(not border(), "El fondo ya tiene una línea de selección")
        with drag(app, (227, 149), (485, 350)):
            app.wait(border, "Borde visible mientras se arrastra")
        app.wait(lambda: not border(), "El borde debe desaparecer al soltar")
        verify("Marcar en cuadrícula", [0, 1, 6, 7])

        # Empezar en el hueco de una celda ocupada, reducir y sumar con Ctrl.
        with drag(app, (536, 415), (269, 182)):
            xdo("mousemove", x + 425, y + 335)
        xdo("keydown", "Control_L")
        try:
            with drag(app, (307, 188), (462, 202)):
                pass
        finally:
            xdo("keyup", "Control_L")
        verify("Reducir en sentido inverso y sumar con Ctrl", [0, 1, 7])

        app.key("ctrl+2", "Home")
        with drag(app, (719, 218), (614, 385)):
            app.key("Escape")
        verify("Cancelar y recuperar la selección", [0])

        # En la lista se admite empezar en el hueco a la derecha del nombre.
        with drag(app, (694, 353), (531, 239)):
            pass
        verify("Marcar filas hacia arriba", [1, 2, 3])

        # La rueda desplaza el contenido bajo un marco con origen estable.
        with drag(app, (658, 188), (527, 277)):
            xdo("click", 5)
        verify("Rueda durante la selección", [0, 1, 2, 3])

        app.key("ctrl+1", "F3")
        time.sleep(0.18)
        with drag(app, (226, 199), (920, 235)):
            pass
        verify("Cruzar el divisor sin cambiar el panel", [0, 1, 2])


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/marquee.py build/faro")
