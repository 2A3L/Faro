#!/usr/bin/env python3
"""Cambio de idioma en el cliente SDL real, en Xvfb y con un perfil desechable.

Uso: python3 -B tests/language.py build/faro
Compara capturas del menú Más: el idioma elegido se aplica al momento, se
conserva al reiniciar y vuelve exactamente al español. Con tesseract, además
lee el menú en inglés.
"""
from contextlib import contextmanager
import fcntl
from hashlib import sha256
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

from PIL import ImageGrab

from light_ui import check, isolated, launch, xdo

ENGLISH, SPANISH, RUSSIAN = 0, 3, 8


def shot(app):
    x, y, w, h = app.geometry()
    return ImageGrab.grab((x, y, x + w, y + h), xdisplay=os.environ["DISPLAY"])


def more(app):
    """Abre el menú Más y devuelve su recorte cuando ya no cambia."""
    x, y, w, h = app.geometry()
    xdo("mousemove", x + w - 32, y + 29, "click", 1)
    area = (w - 340, 48, w - 2, 560)
    previous = None

    def settled():
        nonlocal previous
        image = shot(app).crop(area)
        same = previous is not None and image.tobytes() == previous.tobytes()
        previous = image
        return image if same else None
    return app.wait(settled, "Mostrar el menú Más")


def choose(app, current, goal):
    """Idioma es la tercera fila desde el final del menú Más."""
    more(app)
    app.key("Up", "Up", "Up", "Return")
    time.sleep(0.2)
    steps = goal - current
    app.key(*(["Down"] * steps if steps > 0 else ["Up"] * -steps), "Return")
    time.sleep(0.3)


def reads(image, words):
    if not shutil.which("tesseract"):
        return True
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "menu.png"
        image.resize((image.width * 2, image.height * 2)).save(path)
        text = subprocess.run(["tesseract", str(path), "-", "-l", "eng"], capture_output=True,
                              text=True, timeout=30).stdout
    return all(word in text for word in words)


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and Path.home() == root / "home"
          and Path(os.environ["XDG_CONFIG_HOME"]) == root / "config"
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Se requiere aislamiento")
    digest = sha256(binary.read_bytes()).digest()
    folder = root / "carpeta"
    folder.mkdir()
    for index in range(4):
        (folder / f"Álbum {index}").mkdir()
    config = root / "config" / "faro"
    profile = config / "language.v1"
    english_file = b"# Faro language v1\nlanguage=en\n"

    with launch(binary, folder, digest) as app:
        app.focus()
        spanish = more(app)
        app.key("Escape")
        check(not profile.exists(), "Se creó el perfil de idioma sin elegir nada")
        choose(app, SPANISH, ENGLISH)
        app.wait(lambda: profile.exists() and profile.read_bytes() == english_file,
                 "Guardar el inglés en language.v1")
        english = more(app)
        app.key("Escape")
        check(english.tobytes() != spanish.tobytes(), "El menú no cambió de idioma")
        check(reads(english, ("Language", "Appearance", "Quit")), "El menú no se lee en inglés")
    print("OK  El idioma elegido se aplica en el acto y se guarda", flush=True)

    with launch(binary, folder, digest) as app:
        app.focus()
        check(more(app).tobytes() == english.tobytes(), "Se perdió el idioma al reiniciar")
        app.key("Escape")
        choose(app, ENGLISH, SPANISH)
        app.wait(lambda: profile.read_bytes() == english_file.replace(b"=en", b"=es"),
                 "Guardar el español")
        check(more(app).tobytes() == spanish.tobytes(), "El español no quedó como al principio")
        app.key("Escape")
    print("OK  Reinicio en inglés y vuelta exacta al español", flush=True)

    # Otra ventana con el bloqueo de la carpeta: el idioma se aplica sin
    # guardarse y la interfaz no se queda esperando.
    saved = profile.read_bytes()
    lock = os.open(config, os.O_RDONLY | os.O_DIRECTORY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        with launch(binary, folder, digest) as app:
            app.focus()
            choose(app, SPANISH, ENGLISH)
            check(more(app).tobytes() != spanish.tobytes(), "No se aplicó el idioma con el bloqueo tomado")
            app.key("Escape")
            check(profile.read_bytes() == saved, "Se escribió el perfil sin el bloqueo")
    finally:
        os.close(lock)
    print("OK  Con el bloqueo de otra ventana se aplica sin guardar ni congelarse", flush=True)

    # Un enlace o un contenido desconocido no se aceptan ni se modifican.
    target = root / "ajeno"
    target.write_bytes(english_file)
    profile.unlink()
    profile.symlink_to(target)
    with launch(binary, folder, digest) as app:
        app.focus()
        check(more(app).tobytes() == spanish.tobytes(), "Se siguió un enlace simbólico")
        app.key("Escape")
    check(profile.is_symlink() and target.read_bytes() == english_file, "Se modificó el enlace")
    profile.unlink()
    profile.write_bytes(b"# Faro language v1\nlanguage=xx\n")
    with launch(binary, folder, digest) as app:
        app.focus()
        check(more(app).tobytes() == spanish.tobytes(), "Se aceptó un idioma desconocido")
        app.key("Escape")
    check(profile.read_bytes() == b"# Faro language v1\nlanguage=xx\n", "Se reescribió el perfil")
    print("OK  Se rechazan enlaces y contenidos desconocidos sin tocarlos", flush=True)

    # Sin elección guardada manda el entorno, igual que elegir en el menú. Se
    # usan locales instalados: con otro, setlocale deja la aplicación en C, donde
    # tampoco la versión 1.0 publica el título que esperan estas pruebas.
    installed = subprocess.run(["locale", "-a"], capture_output=True, text=True).stdout.split()
    profile.unlink()
    if "en_US.utf8" in installed:
        with environment(LANG="en_US.UTF-8"):
            with launch(binary, folder, digest) as app:
                app.focus()
                check(more(app).tobytes() == english.tobytes(), "LANG=en_US no eligió el inglés")
                app.key("Escape")
        check(not profile.exists(), "Seguir el entorno guardó un perfil")
        print("OK  LANG elige el idioma cuando no hay uno guardado", flush=True)
    else:
        print("--  Sin en_US.UTF-8 instalado: no se comprueba LANG", flush=True)
    base = next((name for name in installed if re.fullmatch(r"[a-z]{2}_[A-Z]{2}\.utf8", name)), None)
    if base:
        with environment(LANG=base, LANGUAGE="ru:en"):
            with launch(binary, folder, digest) as app:
                app.focus()
                russian = more(app)
                app.key("Escape")
        check(russian.tobytes() not in (spanish.tobytes(), english.tobytes()), "No se usó LANGUAGE")
        with launch(binary, folder, digest) as app:
            app.focus()
            choose(app, SPANISH, RUSSIAN)
            app.wait(profile.exists, "Guardar el ruso")
            check(more(app).tobytes() == russian.tobytes(), "LANGUAGE y el menú no coinciden")
            app.key("Escape")
        print(f"OK  LANGUAGE ordena las preferencias sobre {base}", flush=True)
    else:
        print("--  Sin locales UTF-8 instalados: no se comprueba LANGUAGE", flush=True)


@contextmanager
def environment(**values):
    saved = {key: os.environ.get(key) for key in values}
    os.environ.update(values)
    try:
        yield
    finally:
        for key, value in saved.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value

if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    if len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/language.py build/faro")
