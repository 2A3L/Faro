#!/usr/bin/env python3
"""Plantilla i18n/faro.pot con los textos visibles del ejecutable.

Uso: extraer.py build/faro i18n/faro.pot

Lee la sección tr_strings, donde msg reúne los textos de la interfaz, en el
orden en que quedaron enlazados. Para dar contexto a quien traduce, anota en
qué archivo de src/ o visor/src aparece cada texto.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import po  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
HEADER = """# Textos de la interfaz de Faro. Generado por tools/i18n/extraer.py; no editar.
msgid ""
msgstr ""
"Project-Id-Version: Faro 1.0\\n"
"MIME-Version: 1.0\\n"
"Content-Type: text/plain; charset=UTF-8\\n"
"Content-Transfer-Encoding: 8bit\\n"
"""


def texts(binary):
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / "tr_strings"
        subprocess.run(["objcopy", "-O", "binary", "--only-section=tr_strings", str(binary), str(raw)],
                       check=True)
        data = raw.read_bytes()
    parts, seen, i = [part.decode("utf-8") for part in data.split(b"\0")], [], 0
    while i < len(parts):
        text, i = parts[i], i + 1
        if not text or text.startswith("\x04"):
            continue
        if i < len(parts) and parts[i].startswith("\x04"):
            # Contexto del texto anterior: «Inicio»,0,4,«tecla»,0.
            text, i = text + parts[i], i + 1
        if text not in seen:
            seen.append(text)
    return seen


def references(messages):
    sources = sorted(ROOT.glob("src/light/*.asm")) + sorted(ROOT.glob("src/light/*.inc")) + \
        sorted(ROOT.glob("src/light/*.c")) + \
        [ROOT / "src/fs.asm"] + sorted(ROOT.glob("visor/src/*.rs"))
    found = {message: [] for message in messages}
    for source in sources:
        for number, line in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
            for message in messages:
                text, context = po.split(message)
                if f'"{text}"' in line and (context is None or f'"{context}"' in line) \
                        and len(found[message]) < 3:
                    found[message].append(f"{source.relative_to(ROOT)}:{number}")
    # Una línea con contexto no cuenta como uso del mismo texto sin contexto.
    for message in messages:
        text, context = po.split(message)
        if context is None:
            taken = {ref for other in messages if po.split(other) == (text, po.split(other)[1])
                     and po.split(other)[1] is not None for ref in found[other]}
            found[message] = [ref for ref in found[message] if ref not in taken]
    return found


def main(binary, output):
    messages = texts(binary)
    refs = references(messages)
    blocks = [HEADER]
    for message in messages:
        lines = []
        if refs[message]:
            lines.append("#: " + " ".join(refs[message]))
        if "%" in message:
            lines.append("#, c-format" if po.is_format(message) else "#, no-c-format")
        text, context = po.split(message)
        if context is not None:
            lines.append(f"msgctxt {po.quote(context)}")
        lines += [f"msgid {po.quote(text)}", 'msgstr ""']
        blocks.append("\n".join(lines) + "\n")
    Path(output).write_text("\n".join(blocks), encoding="utf-8")
    print(f"{len(messages)} textos en {output}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
