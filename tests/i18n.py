#!/usr/bin/env python3
"""Traducciones de Faro: cobertura, marcadores y coherencia con el ejecutable.

Uso: python3 -B tests/i18n.py build/faro
La plantilla i18n/faro.pot debe contener exactamente los textos de la sección
tr_strings del ejecutable, y cada idioma debe traducirlos todos.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "i18n"))
import po  # noqa: E402
from catalogo import CODES  # noqa: E402
from extraer import texts  # noqa: E402

DESKTOP = {"en": "en", "zh": "zh_CN", "hi": "hi", "ar": "ar", "fr": "fr", "bn": "bn",
           "pt": "pt", "ru": "ru", "id": "id"}
KEYS = re.compile(r"\b(Ctrl|Alt|Esc|F\d{1,2})\b")


def check(condition, message):
    if not condition:
        raise AssertionError(message)


def conversions(text):
    return sorted(m.group(0)[-1] for m in po.FORMAT.finditer(text) if m.group(0) != "%%")


def main(binary):
    shown = texts(binary)
    _, template = po.read(ROOT / "i18n" / "faro.pot")
    keys = [key for key, _, _ in template]
    formats = {key for key, _, flags in template if "c-format" in flags}
    missing, stale = set(shown) - set(keys), set(keys) - set(shown)
    check(not missing and not stale and len(keys) == len(set(keys)),
          f"i18n/faro.pot no coincide con el ejecutable; ejecuta make pot. "
          f"Faltan {sorted(missing)[:5]}, sobran {sorted(stale)[:5]}")
    print(f"OK  La plantilla tiene los {len(keys)} textos del ejecutable")
    desktop = (ROOT / "assets" / "io.github.faroasm.Faro.desktop").read_text(encoding="utf-8")
    for code in CODES:
        if code == "es":
            continue
        path = ROOT / "i18n" / f"{code}.po"
        check(path.exists(), f"Falta {path.relative_to(ROOT)}")
        _, entries = po.read(path)
        table, flags_of = {}, {}
        for key, text, flags in entries:
            flags_of[key] = flags
            check(key not in table, f"{code}: texto repetido {key!r}")
            check("fuzzy" not in flags, f"{code}: traducción dudosa {key!r}")
            table[key] = text
        check(set(table) == set(keys), f"{code}: faltan {sorted(set(keys) - set(table))[:5]}, "
              f"sobran {sorted(set(table) - set(keys))[:5]}")
        for key, text in table.items():
            check(text.strip(), f"{code}: sin traducir {key!r}")
            # msgfmt comprueba el orden y las posiciones %n$; aquí, que no falte ninguno.
            check(conversions(key) == conversions(text), f"{code}: marcadores distintos en {key!r} -> {text!r}")
            check(key not in formats or "c-format" in flags_of[key], f"{code}: falta #, c-format en {key!r}")
            for token in KEYS.findall(key):
                check(token in text, f"{code}: se perdió la tecla {token} en {key!r} -> {text!r}")
            check(("Faro" in key) <= ("Faro" in text), f"{code}: se perdió el nombre Faro en {key!r}")
        reply = subprocess.run(["msgfmt", "--check-format", "--check-header", "-o", "/dev/null", str(path)],
                               capture_output=True, text=True)
        check(reply.returncode == 0, f"{code}: msgfmt rechaza el archivo\n{reply.stderr}")
        locale = DESKTOP[code]
        for field in ("GenericName", "Comment", "Keywords"):
            check(f"\n{field}[{locale}]=" in desktop, f"Falta {field}[{locale}] en el archivo .desktop")
        print(f"OK  {code}: {len(table)} traducciones con sus marcadores y teclas")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
