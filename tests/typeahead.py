#!/usr/bin/env python3
"""Salto por inicial y prefijo en una sesión de Xvfb con carpetas temporales."""

from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys
import time

from light_ui import check, isolated, launch, xdo


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Falta la sesión privada")
    src = root / "datos"
    src.mkdir()
    folders = ["Alfa", "Arco", "Azul", "Bajo", "Casa", "Cima", "Niño", "Ópera", "Peña", "Zorro"]
    for name in folders:
        (src / name).mkdir()
    for i in range(100):
        (src / f"dato-{i:03}.txt").touch()
    (src / "zeta.txt").touch()
    digest = sha256(binary.read_bytes()).digest()
    print("SHA-256", digest.hex(), flush=True)

    with launch(binary, src, digest) as app:
        app.focus()
        time.sleep(.12)

        def enter_folder(name):
            app.key("Return")
            app.at(src / name)
            app.key("alt+Up")
            app.at(src)
            time.sleep(.10)

        x, y = app.origin()
        xdo("mousemove", x + 306, y + 193, "click", 1)
        app.key("a")
        enter_folder("Arco")
        app.key("Home", "a", "a", "a")
        enter_folder("Alfa")
        app.key("a", "z")
        enter_folder("Azul")
        app.key("shift+o")
        enter_folder("Ópera")
        app.key("ctrl+2", "Home", "a", "z")
        enter_folder("Azul")
        app.key("ctrl+a", "z", "z")
        app.rename("encontrado.txt")
        app.wait((src / "encontrado.txt").exists, "Renombrar el archivo fuera de la pantalla")
        check(not (src / "zeta.txt").exists(), "Se modificó un archivo incorrecto")
        app.key("Home")
        app.key("c")
        time.sleep(1.1)
        app.key("i")
        enter_folder("Casa")
        app.key("a", "Left", "z")
        enter_folder("Zorro")
        print("OK  Clic, ciclo circular, prefijo, mayúsculas, acentos, lista y espera", flush=True)

        app.key("ctrl+f")
        xdo("type", "--delay", 4, "ca")
        app.key("Return")
        app.at(src / "Casa")
        app.key("alt+Up")
        app.at(src)
        app.key("p", "Return")
        app.at(src / "Peña")
        app.go(src)
        app.key("ctrl+2", "Home", "a", "F3", "z")
        enter_folder("Zorro")
        app.key("F6")
        enter_folder("Arco")
        app.key("F3", "Home", "a", "ctrl+t", "b")
        enter_folder("Bajo")
        app.key("ctrl+w")
        enter_folder("Arco")
        app.key("Home", "a", "F2")
        app.enter("Archivo")
        app.wait((src / "Archivo").is_dir, "Editar el nombre sin mover la selección")
        app.key("b")
        enter_folder("Bajo")
        print("OK  Filtro, ruta, Intro, pestañas, paneles y cambio de nombre", flush=True)
        subprocess.run(["setxkbmap", "-layout", "es"], check=True)
        app.key("n", "i", "ntilde")
        enter_folder("Niño")
        app.key("dead_acute", "o")
        enter_folder("Ópera")
        print("OK  Distribución española con ñ y vocal compuesta", flush=True)



if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/typeahead.py build/faro")
