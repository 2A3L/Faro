#!/usr/bin/env python3
"""Visor de imágenes integrado: abrir, recorrer, ampliar y actuar sobre la imagen.

Uso: python3 -B tests/viewer.py build/faro
Comprueba píxeles reales de la ventana en Xvfb con imágenes generadas aquí.
"""
from hashlib import sha256
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

from PIL import Image, ImageChops, ImageGrab, ImageStat, features

from light_ui import check, isolated, launch, xdo

RED, BLUE, GREEN = (220, 30, 30), (30, 60, 220), (40, 200, 80)
YELLOW, MAGENTA, CYAN, ORANGE = (230, 210, 40), (200, 40, 200), (40, 200, 210), (230, 140, 40)
PURPLE, TEAL, SKY = (120, 60, 200), (20, 140, 120), (90, 160, 255)


def near(color, target, tolerance=42):
    return all(abs(a - b) <= tolerance for a, b in zip(color, target))


def frame(app):
    x, y, w, h = app.geometry()
    return ImageGrab.grab((x, y, x + w, y + h), xdisplay=os.environ["DISPLAY"]).convert("RGB")


def shows(app, *points):
    """points: (x, y, color) relativos a la ventana."""
    def test():
        image = frame(app)
        return all(near(image.getpixel((x, y)), color) for x, y, color in points)
    return test


def center(app):
    _, _, w, h = app.geometry()
    return w // 2, 57 + (h - 57 - 36) // 2


def sandbox_works():
    if not (shutil.which("bwrap") and Path("/usr/bin/ffmpeg").exists()):
        return False
    probe = subprocess.run(["bwrap", "--unshare-all", "--ro-bind", "/usr", "/usr",
                            "--symlink", "usr/lib", "/lib64", "--", "/usr/bin/true"],
                           capture_output=True, timeout=5)
    return probe.returncode == 0


def fixtures(folder):
    folder.mkdir()
    photo = Image.new("RGB", (1600, 1200), RED)
    photo.paste(BLUE, (800, 0, 1600, 1200))
    exif = Image.Exif()
    exif[0x0112] = 6                      # girar 90° a la derecha al mostrar
    photo.save(folder / "a rojo.jpg", quality=92, exif=exif)
    Image.new("RGB", (800, 600), GREEN).save(folder / "b verde.png")
    frames = [Image.new("RGB", (400, 300), c) for c in (YELLOW, MAGENTA)]
    frames[0].save(folder / "c anim.gif", save_all=True, append_images=frames[1:],
                   duration=250, loop=0)
    (folder / "d nota.txt").write_text("no es una imagen\n")
    (folder / "e rota.jpg").write_bytes(b"\xff\xd8\xff\xe0 esto no es un JPEG completo")
    # Un enlace a una imagen no entra en el visor: las flechas lo saltan. Si
    # se mostrara, aparecería el verde donde la prueba espera error o cian.
    (folder / "e enlace.png").symlink_to("b verde.png")
    Image.new("RGB", (640, 480), CYAN).save(folder / "f cian.webp", quality=90)
    # Pillow guarda cada tamaño de un ICO RGB como PNG RGB, que también es válido.
    Image.new("RGB", (256, 256), SKY).save(folder / "fz icono.ico", sizes=[(256, 256), (32, 32)])
    external = []
    if features.check("avif"):
        Image.new("RGB", (640, 480), ORANGE).save(folder / "g ocre.avif", quality=90)
        external.append(("g ocre.avif", ORANGE))
    source = folder.parent / "fuente.png"
    Image.new("RGB", (640, 480), PURPLE).save(source)
    if shutil.which("heif-enc") and subprocess.run(
            ["heif-enc", "-q", "90", "-o", str(folder / "h morado.heic"), str(source)],
            capture_output=True).returncode == 0:
        external.append(("h morado.heic", PURPLE))
    Image.new("RGB", (640, 480), TEAL).save(source)
    if shutil.which("cjxl") and subprocess.run(
            ["cjxl", str(source), str(folder / "i verdoso.jxl"), "-d", "1"],
            capture_output=True).returncode == 0:
        external.append(("i verdoso.jxl", TEAL))
    return external


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home(),
          "Se requiere Xvfb aislado")
    folder = root / "fotos"
    external = fixtures(folder)
    digest = sha256(binary.read_bytes()).digest()
    with launch(binary, folder, digest) as app:
        app.focus()
        time.sleep(0.5)
        # La barra lateral solo se ve con la carpeta: sirve de referencia.
        side = (0, 70, 210, 560)
        reference = frame(app).crop(side)

        def folder_visible():
            diff = ImageChops.difference(frame(app).crop(side), reference)
            return max(ImageStat.Stat(diff).mean) < 4

        app.key("Home", "Return")
        cx, cy = center(app)
        # 1600×1200 con orientación EXIF 6 se muestra vertical: rojo arriba, azul abajo.
        app.wait(shows(app, (cx, cy - 150, RED), (cx, cy + 150, BLUE)),
                 "Abrir la foto con Intro y aplicar la orientación EXIF")
        image = frame(app)
        check(not near(image.getpixel((cx - 330, cy)), RED) and not near(image.getpixel((cx - 330, cy)), BLUE),
              "La foto vertical ocupa más ancho del esperado")
        check(xdo("getwindowname", app.wid) == "fotos — Faro", "El visor cambió el título")
        print("OK  Intro abre la foto dentro de Faro con su orientación EXIF", flush=True)

        app.key("1")
        app.wait(shows(app, (cx, 80, RED), (cx, cy + 280, BLUE), (60, cy - 200, RED)),
                 "Tamaño real con la tecla 1")
        app.key("0")
        app.wait(shows(app, (cx, cy - 150, RED)), "Ajustar con la tecla 0")
        check(not near(frame(app).getpixel((60, cy - 200)), RED), "0 no volvió a ajustar la foto")
        x, y = app.origin()
        xdo("mousemove", x + cx, y + cy - 150)
        for _ in range(4):
            xdo("click", 4)
            time.sleep(0.05)
        app.wait(shows(app, (cx - 330, cy - 150, RED)), "Ampliar con la rueda hacia el puntero")
        app.key("0")
        print("OK  Tamaño real, ajuste y rueda hacia el puntero", flush=True)

        app.key("Right")
        app.wait(shows(app, (cx, cy, GREEN)), "Pasar a la imagen siguiente")
        app.key("Right")
        app.wait(shows(app, (cx, cy, YELLOW)), "Animación: primer fotograma")
        app.wait(shows(app, (cx, cy, MAGENTA)), "Animación: segundo fotograma")
        app.key("Right")                   # salta la nota de texto
        time.sleep(0.6)
        image = frame(app)
        for color in (YELLOW, MAGENTA, CYAN, GREEN):
            check(not near(image.getpixel((cx, cy)), color), "Se mostró una imagen dañada")
        check(app.process.poll() is None, "Una imagen dañada cerró Faro")
        app.key("Right")
        app.wait(shows(app, (cx, cy, CYAN)), "WebP tras saltar texto y error")
        app.key("Right")
        app.wait(shows(app, (cx, cy, SKY)), "ICO con PNG RGB")
        print("OK  Recorre con flechas, salta texto y enlaces, avisa del error y anima GIF", flush=True)

        if sandbox_works():
            for name, color in external:
                app.key("Right")
                app.wait(shows(app, (cx, cy, color)), f"Lector aislado: {name}")
            print(f"OK  Lector aislado para {', '.join(n for n, _ in external) or 'ningún formato'}",
                  flush=True)
        else:
            print("--  bubblewrap no puede crear espacios aislados aquí: se omiten AVIF/HEIC/JXL",
                  flush=True)

        # Papelera desde el visor: se pide confirmación y se pasa a la siguiente.
        app.key("Home")
        app.wait(shows(app, (cx, cy - 150, RED)), "Inicio vuelve a la primera imagen")
        app.key("Right")
        app.wait(shows(app, (cx, cy, GREEN)), "Volver a la imagen verde")
        app.key("Delete")
        app.wait(app.dialog_visible, "Confirmar la papelera desde el visor")
        app.key("Tab", "Return")
        trash = root / "data" / "Trash" / "files" / "b verde.png"
        app.wait(lambda: trash.exists() and not (folder / "b verde.png").exists(),
                 "Enviar la imagen visible a la papelera")
        app.wait(shows(app, (cx, cy, YELLOW)), "Mostrar la siguiente tras borrar")
        check((folder / "a rojo.jpg").exists() and (folder / "c anim.gif").exists(),
              "La papelera afectó a otra imagen")
        app.key("ctrl+z")
        app.wait(lambda: (folder / "b verde.png").exists(), "Deshacer la papelera")
        time.sleep(0.4)
        check(near(frame(app).getpixel((cx, cy)), YELLOW) or near(frame(app).getpixel((cx, cy)), MAGENTA),
              "Deshacer cambió la imagen visible")
        print("OK  Supr con confirmación, siguiente imagen y Ctrl+Z", flush=True)

        # Cambiar el nombre desde el visor conserva la imagen aunque cambie su
        # posición en la carpeta: pasa del tercer lugar al último.
        app.rename("zz anim.gif")
        app.wait(lambda: (folder / "zz anim.gif").exists(), "Cambiar el nombre con F2")
        time.sleep(0.4)
        image = frame(app)
        check(near(image.getpixel((cx, cy)), YELLOW) or near(image.getpixel((cx, cy)), MAGENTA),
              "El visor perdió la imagen al cambiarle el nombre")
        app.key("ctrl+z")
        app.wait(lambda: (folder / "c anim.gif").exists(), "Deshacer el cambio de nombre")
        time.sleep(0.4)
        image = frame(app)
        check(near(image.getpixel((cx, cy)), YELLOW) or near(image.getpixel((cx, cy)), MAGENTA),
              "El visor perdió la imagen al deshacer el cambio de nombre")
        print("OK  F2 y Ctrl+Z cambian el nombre de la imagen visible sin perderla", flush=True)

        # Pantalla completa: Esc primero la quita y después cierra, aunque el
        # gestor de ventanas no la conceda (Xvfb no tiene gestor).
        app.key("f", "Escape")
        time.sleep(0.3)
        check(not folder_visible(), "El primer Esc cerró el visor a pantalla completa")
        app.key("Escape")
        app.wait(folder_visible, "Esc vuelve a la carpeta tras la pantalla completa")
        app.key("Return")
        app.wait(lambda: not folder_visible(), "Intro reabre el visor")
        app.key("f", "f", "Escape")
        app.wait(folder_visible, "Esc vuelve a la carpeta")
        # La vista previa con Espacio sobre la imagen seleccionada.
        app.key("space")
        app.wait(lambda: not folder_visible()
                 and frame(app).crop((0, 0, 200, 40)).convert("L").getextrema()[1] < 110,
                 "Espacio abre la vista previa sobre la carpeta atenuada")
        _, _, w, h = app.geometry()
        image = frame(app)
        check(any(near(image.getpixel((w // 2, h // 2 + dy)), c) for dy in (-20, 0, 20)
                  for c in (YELLOW, MAGENTA)), "La vista previa no muestra la imagen seleccionada")
        app.key("space")
        app.wait(folder_visible, "Espacio cierra la vista previa")
        app.key("ctrl+space")
        time.sleep(0.4)
        check(folder_visible(), "Ctrl+Espacio abrió la vista previa en vez de marcar")
        app.key("ctrl+space")
        print("OK  Espacio abre y cierra la vista previa; Ctrl+Espacio no la abre", flush=True)

        # Abrir y cerrar la vista previa conserva una selección de varias.
        app.key("Home", "ctrl+Right", "ctrl+space", "space")
        app.wait(lambda: not folder_visible(), "Vista previa con dos seleccionadas")
        app.key("Escape")
        app.wait(folder_visible, "Cerrar la vista previa con Esc")
        app.key("Delete")
        app.wait(app.dialog_visible, "Confirmar la papelera de la selección")
        app.key("Tab", "Return")
        app.wait(lambda: not (folder / "a rojo.jpg").exists() and not (folder / "b verde.png").exists(),
                 "La vista previa deshizo la selección múltiple")
        check((folder / "c anim.gif").exists(), "La papelera alcanzó otra imagen")
        print("OK  La vista previa conserva la selección múltiple", flush=True)
        app.key("End", "Return")
        app.wait(lambda: not folder_visible(), "Abrir el visor antes de salir")
        # launch() sale con Ctrl+Q y exige código 0 con el visor abierto.


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/viewer.py build/faro")
