#!/usr/bin/env python3
"""Tablas de traducción de Faro a partir de los archivos PO de i18n/.

Uso: catalogo.py salida.asm [i18n/xx.po ...]

El nombre de cada archivo es el código del idioma. Las claves son los textos
en español, ordenados por bytes para que tr (src/light/i18n.asm) los busque
por bisección. Cada idioma es una tabla de desplazamientos de 32 bits desde
i18n_base, con 0 donde falta la traducción. Así no hay reubicaciones.
"""
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import po  # noqa: E402

# Orden del menú Idioma. El español es el original y no tiene tabla.
CODES = ["en", "zh", "hi", "es", "ar", "fr", "bn", "pt", "ru", "id"]
# Idiomas que se escriben de derecha a izquierda.
RTL = {"ar"}
RLM = "\u200f"
# Sufijos que acaban en nombres de archivo: nunca llevan marcas invisibles.
FILE_NAMES = {" (copia)", " (copia %u)"}


def directed(text):
    """Pango da a cada línea la dirección de su primer carácter fuerte. Una
    traducción RTL que empieza por texto latino («Ctrl+F …», «%s …») se
    colocaría de izquierda a derecha; una marca RLM inicial lo evita."""
    kinds = [unicodedata.bidirectional(c) for c in text]
    if not {"R", "AL"} & set(kinds):
        return text
    first = next(kind for kind in kinds if kind in ("L", "R", "AL"))
    return RLM + text if first == "L" else text


def signature(text, where):
    """Tipos de los marcadores printf en el orden de sus argumentos. Una
    traducción puede reordenarlos con %n$, pero no cambiar ninguno: un %s
    donde va un %u haría caer a Faro."""
    found = [m for m in po.FORMAT.finditer(text) if m.group(0) != "%%"]
    kinds = [(m.group(5) or "") + m.group(0)[-1] for m in found]
    places = [m.group(1) for m in found]
    if not any(places):
        return kinds
    if not all(places):
        raise SystemExit(f"{where}: mezcla marcadores con y sin posición")
    by = {}
    for place, kind in zip(places, kinds):
        if by.setdefault(int(place[:-1]), kind) != kind:
            raise SystemExit(f"{where}: una posición con dos tipos")
    if sorted(by) != list(range(1, len(by) + 1)):
        raise SystemExit(f"{where}: faltan posiciones")
    return [by[n] for n in sorted(by)]


def data(raw):
    """db con tramos ASCII legibles entre comillas y el resto en decimal."""
    parts, run = [], []
    for byte in raw:
        if 0x20 <= byte < 0x7f and byte != 0x22:
            run.append(chr(byte))
            continue
        if run:
            parts.append('"' + "".join(run) + '"')
            run = []
        parts.append(str(byte))
    if run:
        parts.append('"' + "".join(run) + '"')
    parts.append("0")
    return "    db " + ",".join(parts)


def main(output, sources):
    tables = {}
    for source in map(Path, sources):
        code = source.stem
        if code not in CODES or code == "es":
            raise SystemExit(f"{source}: idioma desconocido; se esperaba uno de {CODES}")
        _, entries = po.read(source)
        table = {}
        for key, text, flags in entries:
            if not text or "fuzzy" in flags:
                continue
            where = f"{source}: {key!r}"
            if signature(text, where) != signature(key.split("\x04")[0], where):
                raise SystemExit(f"{where}: los marcadores no coinciden con el original")
            table[key] = directed(text) if code in RTL and key not in FILE_NAMES else text
        tables[code] = table
    keys = sorted({key for table in tables.values() for key in table}, key=lambda k: k.encode())
    lines = [
        "; Generado por tools/i18n/catalogo.py desde i18n/*.po. No editar.",
        "global i18n_base, i18n_count, i18n_keys, i18n_tables",
        "section .rodata",
        "align 4",
        "i18n_base:",
        f"i18n_count: dd {len(keys)}",
        "i18n_tables:",
    ]
    for code in CODES:
        lines.append(f"    dd t_{code} - i18n_base" if code in tables else "    dd 0")
    lines.append("i18n_keys:")
    lines += [f"    dd key_{i} - i18n_base" for i in range(len(keys))]
    for code in CODES:
        if code not in tables:
            continue
        lines.append(f"t_{code}:")
        for i, key in enumerate(keys):
            lines.append(f"    dd s_{code}_{i} - i18n_base" if key in tables[code] else "    dd 0")
    for i, key in enumerate(keys):
        lines += [f"key_{i}:", data(key.encode())]
    for code in CODES:
        for i, key in enumerate(keys):
            if key in tables.get(code, {}):
                lines += [f"s_{code}_{i}:", data(tables[code][key].encode())]
    lines.append("section .note.GNU-stack noalloc noexec nowrite progbits")
    Path(output).write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2:])
