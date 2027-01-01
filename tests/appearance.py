#!/usr/bin/env python3
"""Apariencia real del cliente SDL en Xvfb y un perfil privado desechable."""
from hashlib import sha256
import os
from pathlib import Path
import sys

from PIL import ImageGrab

from light_ui import check, isolated, launch, xdo


def frame(app):
    x, y, w, h = app.geometry()
    return ImageGrab.grab((x, y, x + w, y + h), xdisplay=os.environ["DISPLAY"])


def color(app, rgb):
    # Un bloque de relleno del tema, no el color aislado de un pictograma.
    return sum(n for n, value in frame(app).getcolors(1 << 20) if value == rgb) > 500


def metrics(app):
    """Altura visible del primer icono de carpeta y paso entre dos filas."""
    image = frame(app)
    # El recorte descarta la barra lateral, los controles y el pie. Los datos
    # de prueba son exclusivamente carpetas comunes de color turquesa.
    area = image.crop((240, 144, 580, image.height - 60))
    pixels = area.load()
    bands = []
    for y in range(area.height):
        for x in range(area.width):
            r, g, b = pixels[x, y]
            if g > 152 and g - r > 50 and g - b > 12:
                if not bands or bands[-1][-1] + 1 != y:
                    bands.append([])
                bands[-1].append(y)
                break
    bands = [band for band in bands if len(band) > 18]
    if len(bands) >= 2:
        return len(bands[0]), bands[1][0] - bands[0][0]


def choose(app, *points):
    x, y, w, h = app.geometry()
    for dx, dy in points:
        xdo("mousemove", x + (w - 568) // 2 + dx, y + (h - 394) // 2 + dy, "click", 1)


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and Path.home() == root / "home"
          and Path(os.environ["XDG_CONFIG_HOME"]) == root / "config"
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Se requiere aislamiento")
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)
    folder = root / "muestras"
    folder.mkdir()
    for index in range(22):
        (folder / f"Álbum {index:02}").mkdir()
    config = root / "config" / "faro"
    config.mkdir(mode=0o700)
    favorite = config / "favorites.v1"
    original = f"# Faro favorites v1\n{folder.as_uri()}\n".encode()
    favorite.write_bytes(original)
    profile = config / "appearance.v1"
    initial = b"# Faro appearance v1\ntheme=0\naccent=0\ndensity=1\nzoom=2\n"
    requested = b"# Faro appearance v1\ntheme=1\naccent=1\ndensity=0\nzoom=3\n"
    dark, light, blue = (20, 26, 34), (250, 252, 253), (22, 91, 158)
    with launch(binary, folder, digest) as app:
        app.focus()
        start = app.wait(lambda: metrics(app), "Ver los iconos del perfil anterior")
        check(color(app, dark) and not profile.exists(), "Cambió el tema al arrancar")
        options = ("ctrl+comma", "Right", "Down", "Right", "Down", "Left", "Down", "Right")
        app.key(*options)
        app.wait(lambda: color(app, blue), "Mostrar la vista previa azul")
        app.key("Escape")
        app.wait(lambda: color(app, dark), "Cancelar y recuperar el tema")
        check(not profile.exists() and metrics(app) == start, "Se guardó una prueba cancelada")
        app.key(*options, "Return")
        app.wait(lambda: profile.exists() and profile.read_bytes() == requested, "Guardar el tema")
        app.wait(lambda: color(app, light), "Aplicar la paleta clara")
        check(profile.stat().st_mode & 0o777 == 0o600, "Permisos de preferencias")
        large = metrics(app)
        check(large and large[0] > start[0], "El zoom no agrandó los iconos")
        app.key("ctrl+0")
        app.wait(lambda: profile.read_bytes().endswith(b"zoom=2\n"), "Restaurar el zoom")
        compact = metrics(app)
        # Un píxel suavizado puede cruzar el umbral al cambiar el fondo.
        # El paso se mide dentro de un único fotograma, sin esa ambigüedad.
        check(compact and abs(compact[0] - start[0]) <= 1 and compact[0] < large[0],
              f"No volvió el tamaño inicial de iconos. {start}, {large}, {compact}")
        check(compact[1] < start[1], f"La densidad no redujo el paso. {start}, {compact}")
        app.key("ctrl+equal")
        app.wait(lambda: profile.read_bytes() == requested, "Aumentar el zoom con Ctrl + más")
        x, y, w, h = app.geometry()
        xdo("mousemove", x + w // 2, y + h // 2, "keydown", "ctrl", "click", 5, "keyup", "ctrl")
        app.wait(lambda: profile.read_bytes().endswith(b"zoom=2\n"), "Reducir con Ctrl + rueda")
        xdo("keydown", "ctrl", "click", 4, "keyup", "ctrl")
        app.wait(lambda: profile.read_bytes() == requested, "Ampliar con Ctrl + rueda")
    with launch(binary, folder, digest) as app:
        app.focus()
        app.wait(lambda: color(app, light) and color(app, blue), "Recuperar colores y acento")
        check(metrics(app) == large, "Se perdió la geometría al reiniciar")
        # Abrir el menú de opciones y seleccionar Apariencia, justo antes
        # de Idioma, la ayuda y Salir. El botón no se activa por Ctrl+coma aquí.
        x, y, w, _ = app.geometry()
        xdo("mousemove", x + w - 28, y + 27, "click", 1)
        app.key("End", "Up", "Up", "Up", "Return")
        choose(app, (80, 360))
        app.wait(lambda: color(app, (102, 226, 196)), "Previsualizar el acento inicial desde el menú")
        choose(app, (362, 360))
        app.wait(lambda: color(app, blue), "Cancelar la vista previa con el ratón")
        check(profile.read_bytes() == requested, "Cancelar escribió el perfil")
        app.key("ctrl+comma")
        choose(app, (80, 360), (481, 360))  # Restablecer y guardar
        app.wait(lambda: profile.read_bytes() == initial, "Guardar con el ratón")
        app.wait(lambda: color(app, dark) and metrics(app) == start, "Volver al estado original")
        # Mientras esta ventana prueba el tema claro, otra cambia el acento.
        app.key("ctrl+comma", "Right")
        other = initial.replace(b"accent=0", b"accent=1")
        profile.write_bytes(other)
        app.key("Return")
        merged = other.replace(b"theme=0", b"theme=1")
        app.wait(lambda: profile.read_bytes() == merged, "Conservar la preferencia externa")
        app.wait(lambda: color(app, blue), "Pintar el acento de la otra ventana")
    check(favorite.read_bytes() == original, "Se alteró el perfil anterior de favoritos")
    # Un enlace no debe convertir una preferencia en escritura ajena. Tampoco
    # se reemplaza el enlace, incluso si el destino tiene un perfil válido.
    target = root / "perfil-ajeno"
    profile.rename(target)
    profile.symlink_to(target)
    with launch(binary, folder, digest) as app:
        app.focus()
        app.key("ctrl+comma", "Right", "Return")
        check(profile.is_symlink() and target.read_bytes() == merged, "Se sustituyó un enlace")
        profile.unlink()
        future = b"# Faro appearance v2\nother=1\n"
        profile.write_bytes(future)
        app.key("ctrl+equal")
        check(profile.read_bytes() == future, "Se sobrescribió una versión desconocida")
        profile.unlink()
        os.mkfifo(profile)
        app.key("ctrl+minus")
        check(profile.is_fifo(), "Se sustituyó una tubería")
    print("OK  Apariencia, zoom, densidad, reinicio, cancelación y protección del perfil")


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    if len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/appearance.py build/faro")
