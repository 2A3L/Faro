#!/usr/bin/env python3
"""Galería: imágenes de una carpeta y sus subcarpetas, con tope de niveles.

También comprueba «Abrir ubicación» desde la galería, una búsqueda recursiva
y un enlace simbólico.

Uso: python3 -B tests/gallery.py build/faro
Comprueba píxeles reales de la ventana en Xvfb con imágenes generadas aquí.
"""
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys
import time

from PIL import Image, ImageChops, ImageGrab, ImageStat

from light_ui import check, isolated, launch, xdo

RED, GREEN, BLUE, YELLOW = (220, 30, 30), (40, 200, 80), (30, 60, 220), (230, 210, 40)
MAGENTA, CYAN, ORANGE = (200, 40, 200), (40, 200, 210), (230, 140, 40)


def near(color, target, tolerance=42):
    return all(abs(a - b) <= tolerance for a, b in zip(color, target))


def frame(app):
    x, y, w, h = app.geometry()
    return ImageGrab.grab((x, y, x + w, y + h), xdisplay=os.environ["DISPLAY"]).convert("RGB")


def fixtures(trip):
    """Una imagen por nivel. Los nombres ordenan rojo, verde, azul, amarillo."""
    deep = trip / "dia1" / "dia2" / "dia3"
    deep.mkdir(parents=True)
    (trip / "vacia").mkdir()
    Image.new("RGB", (640, 480), RED).save(trip / "a rojo.png")
    Image.new("RGB", (640, 480), GREEN).save(trip / "dia1" / "b verde.png")
    Image.new("RGB", (640, 480), BLUE).save(deep.parent / "c azul.jpg", quality=92)
    Image.new("RGB", (640, 480), YELLOW).save(deep / "d amarillo.png")
    # Si la galería los mostrara, Fin seleccionaría uno de ellos y Espacio no
    # abriría la vista previa amarilla.
    (trip / "zz nota.txt").write_text("no es una imagen\n")
    (trip / "zz enlace.png").symlink_to("a rojo.png")
    return deep.parent / "c azul.jpg"


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home(),
          "Se requiere Xvfb aislado")
    home = root / "inicio"
    trip = home / "viaje"
    blue = fixtures(trip)
    with launch(binary, home, sha256(binary.read_bytes()).digest()) as app:
        app.focus()
        time.sleep(0.5)
        _, _, w, h = app.geometry()
        middle = (w // 2, h // 2)
        viewer = (w // 2, 57 + (h - 57 - 36) // 2)

        def shows(point, color):
            return lambda: near(frame(app).getpixel(point), color)

        # La cabecera de columnas solo existe en la vista de lista.
        app.key("ctrl+2")
        time.sleep(0.3)
        band = (240, 140, w - 20, 166)
        reference = frame(app).crop(band)

        def listing():
            diff = ImageChops.difference(frame(app).crop(band), reference)
            return max(ImageStat.Stat(diff).mean) < 4

        check(listing(), "La referencia de la lista no es estable")

        def card(key, color, goal):
            app.key(key, "space")
            app.wait(shows(middle, color), goal)
            app.key("Escape")
            app.wait(lambda: not shows(middle, color)(), f"{goal}: cerrar la vista previa")

        # Menú contextual de la carpeta: Abrir, Otra pestaña, Accesos, Code,
        # Terminal y Ver imágenes.
        # Abrir ubicación está inactiva para una carpeta de la lista: el
        # teclado la salta y cinco ↓ siguen llegando a Ver imágenes.
        app.key("Home", "Menu")
        time.sleep(0.3)
        app.key("Down", "Down", "Down", "Down", "Down", "Return")
        app.at(trip)
        app.wait(lambda: not listing(), "La galería usa iconos")
        time.sleep(0.4)
        card("Home", RED, "Primera imagen de la galería")
        card("End", YELLOW, "Última imagen, tres subcarpetas más abajo")
        print("OK  Ver imágenes abre la galería sin carpetas, texto ni enlaces", flush=True)

        app.key("Return")
        app.wait(shows(viewer, YELLOW), "Abrir el visor desde la galería")
        for key, color in (("Home", RED), ("Right", GREEN), ("Right", BLUE), ("Right", YELLOW)):
            app.key(key)
            app.wait(shows(viewer, color), f"Recorrer la galería en el visor: {key}")
        app.key("Escape")
        app.wait(lambda: not shows(viewer, YELLOW)(), "Volver a la galería")
        print("OK  El visor recorre las imágenes de todas las subcarpetas", flush=True)

        # Desde «Todas», un nivel menos que la imagen más honda.
        for key, color in (("alt+minus", BLUE), ("alt+minus", GREEN), ("alt+minus", RED),
                           ("alt+minus", RED), ("alt+plus", GREEN), ("alt+plus", BLUE),
                           ("alt+plus", YELLOW), ("alt+plus", YELLOW)):
            app.key(key)
            time.sleep(0.5)
            card("End", color, f"Tope de subcarpetas tras {key}")
        card("Home", RED, "La raíz sigue en la galería")
        print("OK  Alt+− y Alt++ cambian los niveles de subcarpetas", flush=True)

        # Cada galería empieza con todas las subcarpetas, sea cual sea el tope anterior.
        app.key("alt+minus", "alt+minus", "alt+minus")
        time.sleep(0.5)
        card("End", RED, "Ninguna subcarpeta antes de salir")
        app.key("ctrl+g")
        app.wait(listing, "Salir con Ctrl+G")
        app.key("ctrl+g")
        app.wait(lambda: not listing(), "Volver a la galería con Ctrl+G")
        time.sleep(0.4)
        card("End", YELLOW, "La galería nueva empieza con todas las subcarpetas")

        # El filtro busca en la ruta relativa que muestra cada icono.
        app.key("ctrl+f")
        xdo("type", "--delay", 3, "--", "dia2")
        app.key("Tab")
        time.sleep(0.3)
        card("Home", BLUE, "Ctrl+F filtra por la ruta relativa")
        card("End", YELLOW, "El filtro conserva la imagen más honda")
        app.key("ctrl+f", "Escape")
        time.sleep(0.3)
        card("Home", RED, "Sin filtro vuelve la raíz")
        print("OK  Cada galería empieza con todas y Ctrl+F busca en la ruta", flush=True)

        # Los avisos del disco se filtran, pero imágenes y carpetas sí cuentan.
        deep = trip / "dia1" / "dia2" / "dia3"
        for _ in range(5):
            with (deep / "registro.log").open("a") as log:
                log.write("línea\n")
            time.sleep(0.05)
        Image.new("RGB", (640, 480), MAGENTA).save(deep / "e magenta.png")
        time.sleep(0.8)
        card("End", MAGENTA, "Una imagen nueva en una subcarpeta aparece")
        (deep / "e magenta.png").unlink()
        time.sleep(0.8)
        card("End", YELLOW, "Una imagen borrada en una subcarpeta desaparece")
        outside = root / "fuera"
        outside.mkdir()
        Image.new("RGB", (640, 480), CYAN).save(outside / "f cian.png")
        outside.rename(trip / "nueva")
        time.sleep(0.8)
        card("End", CYAN, "Una carpeta movida a la raíz entra en la galería")
        (trip / "nueva" / "f cian.png").unlink()
        (trip / "nueva").rmdir()
        time.sleep(0.8)
        card("End", YELLOW, "Al quitar la carpeta se va su imagen")
        # Una carpeta creada aún no está vigilada: solo la ve una relectura.
        fresh = trip / "otra"
        fresh.mkdir()
        Image.new("RGB", (640, 480), ORANGE).save(fresh / "g naranja.png")
        time.sleep(0.8)
        card("End", ORANGE, "Una carpeta creada en la raíz entra en la galería")
        (fresh / "g naranja.png").unlink()
        fresh.rmdir()
        time.sleep(0.8)
        card("End", YELLOW, "Al borrar la carpeta creada se va su imagen")
        print("OK  La galería sigue las imágenes y carpetas que cambian en el disco", flush=True)

        # Las acciones del visor alcanzan imágenes de subcarpetas.
        app.key("End", "Left", "Return")
        app.wait(shows(viewer, BLUE), "Abrir una imagen de una subcarpeta")
        app.key("Delete")
        app.wait(app.dialog_visible, "Confirmar la papelera desde la galería")
        app.key("Tab", "Return")
        app.wait(lambda: not blue.exists(), "Enviar a la papelera una imagen de una subcarpeta")
        app.wait(shows(viewer, YELLOW), "Pasar a la imagen siguiente tras borrar")
        app.key("ctrl+z")
        app.wait(blue.exists, "Ctrl+Z restaura la imagen en su subcarpeta")
        app.key("Escape")
        app.wait(lambda: not shows(viewer, YELLOW)(), "Cerrar el visor tras deshacer")
        print("OK  Supr y Ctrl+Z funcionan con imágenes de subcarpetas", flush=True)

        # Esc quita la selección y después sale a la lista anterior.
        app.key("Escape")
        time.sleep(0.3)
        check(not listing(), "Esc salió de la galería con una imagen seleccionada")
        app.key("Escape")
        app.wait(listing, "Salir de la galería con Esc y recuperar la lista")
        app.key("Home", "Return")
        app.at(trip / "dia1")
        print("OK  Esc sale de la galería y recupera la vista de lista", flush=True)

        # Ctrl+G alterna la galería y cambiar de carpeta la termina.
        app.key("ctrl+g")
        app.wait(lambda: not listing(), "Ctrl+G abre la galería de la carpeta actual")
        app.key("ctrl+g")
        app.wait(listing, "Ctrl+G sale de la galería")
        app.key("ctrl+g")
        app.wait(lambda: not listing(), "Volver a abrir la galería")
        app.key("alt+Up")
        app.at(trip)
        app.wait(listing, "Cambiar de carpeta termina la galería")
        print("OK  Ctrl+G alterna la galería y navegar la termina", flush=True)

        # Botones de vista de arriba a la derecha: Iconos, Lista e Imágenes.
        left, top = app.origin()

        def press(right):
            xdo("mousemove", left + w - right + 18, top + 100, "click", 1)
            time.sleep(0.2)
            xdo("mousemove", left + 100, top + h - 140)

        press(64)
        app.wait(lambda: not listing(), "El botón Imágenes abre la galería")
        time.sleep(0.4)
        card("End", YELLOW, "El botón Imágenes reúne también las subcarpetas")
        press(104)
        app.wait(listing, "El botón Lista sale de la galería")
        # Ctrl+3 elige la vista Imágenes como Ctrl+1 y Ctrl+2 eligen las suyas:
        # repetirlo no alterna, a diferencia de Ctrl+G.
        app.key("ctrl+3")
        app.wait(lambda: not listing(), "Ctrl+3 abre la galería")
        app.key("ctrl+3")
        time.sleep(0.5)
        check(not listing(), "Repetir Ctrl+3 cerró la galería")
        app.key("ctrl+2")
        app.wait(listing, "Ctrl+2 sale de la galería")
        print("OK  El botón Imágenes y Ctrl+3, junto a Iconos y Lista, abren la galería", flush=True)

        # Ordenar por nombre agrupa por carpeta: primero las imágenes de la
        # carpeta y después las de cada subcarpeta. Por nombre de archivo
        # «ab.png» no sería la primera; por ruta, «a/sub/m.png» iría en medio y
        # con la colación de un idioma real «ab.png» quedaría entre «a/a.png»
        # y «a/z.png».
        order = home / "orden"
        (order / "a" / "sub").mkdir(parents=True)
        for path, color in (("a/a.png", GREEN), ("a/z.png", BLUE), ("a/sub/m.png", YELLOW),
                            ("ab.png", RED)):
            Image.new("RGB", (640, 480), color).save(order / path)
        app.go(order)
        app.key("ctrl+g")
        app.wait(lambda: not listing(), "Abrir la galería de otra carpeta")
        time.sleep(0.4)
        card("Home", RED, "Las imágenes de la carpeta van antes que sus subcarpetas")
        card("End", YELLOW, "Las de una subcarpeta van después de las de su carpeta")
        app.key("Home", "Return")
        app.wait(shows(viewer, RED), "Abrir el visor en la galería ordenada")
        for color in (GREEN, BLUE, YELLOW):
            app.key("Right")
            app.wait(shows(viewer, color), "El visor recorre la galería carpeta a carpeta")
        app.key("Escape")
        app.wait(lambda: not shows(viewer, YELLOW)(), "Cerrar el visor de la galería ordenada")
        print(f"OK  La galería ordena por la ruta, carpeta a carpeta ({os.environ['LANG']})",
              flush=True)

        # «Abrir ubicación» va a la carpeta del elemento y lo deja seleccionado.
        # En «a», «a.png» (verde) va antes que «z.png» (azul): si no quedara
        # seleccionado el elemento pedido, Espacio no mostraría el azul.
        inner = order / "a"

        def locate(*keys):
            app.key(*keys, "Menu")
            time.sleep(0.3)
            # Abrir y Abrir ubicación; Otra pestaña solo admite carpetas.
            app.key("Down", "Return")

        def revealed(goal, folder=inner):
            app.at(folder)
            time.sleep(0.4)
            app.key("space")
            app.wait(shows(middle, BLUE), goal)
            app.key("Escape")
            app.wait(lambda: not shows(middle, BLUE)(), f"{goal}: cerrar la vista previa")

        locate("End", "Left")
        revealed("Abrir ubicación desde la galería selecciona la imagen")
        check(listing(), "Abrir ubicación no salió de la galería")
        app.go(order)
        app.key("ctrl+shift+f")
        xdo("type", "--delay", 4, "--", "z.png")
        time.sleep(0.4)
        locate("Tab", "Home")
        revealed("Abrir ubicación desde una búsqueda recursiva")
        # Si la búsqueda siguiera abierta solo se vería «z.png». Sin ella, la
        # subcarpeta va primero y después «a.png».
        app.key("Home", "Down", "space")
        app.wait(shows(middle, GREEN), "Abrir ubicación cierra la búsqueda")
        app.key("Escape")
        app.wait(lambda: not shows(middle, GREEN)(), "Cerrar la vista previa de a.png")
        (order / "enlace.png").symlink_to("a/z.png")
        app.go(order)
        time.sleep(0.4)
        locate("End")
        revealed("Abrir ubicación de un enlace abre la carpeta de su destino")
        # Un destino con «..» se resuelve desde la carpeta real del enlace,
        # no desde la ruta enlazada por la que se llegó. Como texto llevaría
        # al señuelo «inicio/compartido», cuyo «z.png» es verde.
        data = root / "datos"
        (data / "proyecto").mkdir(parents=True)
        (data / "compartido").mkdir()
        (home / "compartido").mkdir()
        for folder, color in ((data / "compartido", BLUE), (home / "compartido", GREEN)):
            Image.new("RGB", (640, 480), GREEN).save(folder / "a.png")
            Image.new("RGB", (640, 480), color).save(folder / "z.png")
        (data / "proyecto" / "foto.png").symlink_to("../compartido/z.png")
        (home / "atajo").symlink_to(data / "proyecto")
        app.go(home / "atajo")
        time.sleep(0.4)
        locate("Home")
        revealed("Abrir ubicación resuelve «..» desde la carpeta real", data / "compartido")
        print("OK  Abrir ubicación desde la galería, la búsqueda y enlaces", flush=True)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        # Un idioma real ignora «/» al comparar textos; C.UTF-8 no.
        found = subprocess.run(["locale", "-a"], capture_output=True, text=True).stdout.split()
        lang = next((f"{name}.UTF-8" for name in ("es_MX", "es_ES", "en_US")
                     if f"{name}.utf8" in found), "C.UTF-8")
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__, lang))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/gallery.py build/faro")
