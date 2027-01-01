"""Comprueba el menú contextual y la Papelera sin abrir aplicaciones personales."""
from hashlib import sha256
import json
import os
from pathlib import Path
import sys

from light_ui import check, isolated, launch
from shortcuts import click


def run(binary):
    root = Path.cwd()
    check(root.name.startswith("faro-light-") and root / "home" == Path.home()
          and Path(os.environ["XAUTHORITY"]).is_relative_to(root), "Se requiere Xvfb aislado")
    receipt = Path.home() / "recibos"
    receipt.touch()
    for name in ("code", "konsole", "dolphin"):
        receiver = root / name
        receiver.write_text(f"""#!{sys.executable}
import json, sys
from pathlib import Path
with (Path.home() / 'recibos').open('a') as log:
    print(json.dumps([Path(sys.argv[0]).name, *sys.argv[1:]]), file=log)
""")
        receiver.chmod(0o700)
    os.environ["PATH"] = f"{root}:{os.environ['PATH']}"
    folder = root / "inicio" / "Mi proyecto"
    folder.mkdir(parents=True)
    first, second = folder / "a $(touch fallo).txt", folder / "b & café.txt"
    first.touch()
    second.touch()
    expected = []

    def choose(row, *args, y=194):
        click(app, 290, y, 3)
        click(app, 390, y + 7 + 36 * (row - 1) + 18)
        expected.append(list(map(str, args)))
        app.wait(lambda: receipt.read_text().count("\n") >= len(expected), str(args))
        actual = [json.loads(line) for line in receipt.read_text().splitlines()]
        check(actual == expected, f"Argumentos incorrectos: {actual} != {expected}")

    with launch(binary, folder.parent, sha256(binary.read_bytes()).digest()) as app:
        app.focus()
        # Menú de un elemento: Abrir, Otra pestaña, Abrir ubicación, Accesos,
        # Code y Terminal. Abrir ubicación sigue visible aunque esté inactiva.
        choose(5, "code", folder)
        choose(6, "konsole", "--workdir", folder)
        app.open_first_tile()
        app.at(folder)
        choose(5, "code", first)
        app.key("ctrl+a")
        choose(5, "code", first, second)
        choose(5, "code", folder, y=350)
        choose(6, "konsole", "--workdir", folder, y=350)
        trash = root / "data/Trash/files"
        check(not trash.exists(), "La Papelera debe empezar sin crear")
        click(app, 107, 284)
        app.at(trash)
        child = trash / "Carpeta descartada"
        child.mkdir()
        app.key("F5", "Home", "Return")
        app.at(child)
    check([json.loads(line) for line in receipt.read_text().splitlines()] == expected,
          "La Papelera lanzó una aplicación externa")
    check(not (root / "fallo").exists(), "Se interpretó el nombre como orden")
    print("OK  Code y Konsole desde selección y fondo, rutas literales y selección múltiple")
    print("OK  Faro crea la Papelera local y navega por su contenido sin lanzar Dolphin")


if __name__ == "__main__":
    if len(sys.argv) == 2:
        sys.exit(isolated(Path(sys.argv[1]).resolve(strict=True), __file__))
    elif len(sys.argv) == 3 and sys.argv[2] == "--isolated":
        run(Path(sys.argv[1]))
    else:
        sys.exit("Uso: python3 -B tests/context.py build/faro")
