"""Lectura y escritura mínimas de archivos PO para los textos de Faro.

Solo admite lo que usa el proyecto: una forma por mensaje, sin plurales, y un
contexto opcional. Internamente la clave de un texto con contexto es
msgid + "\\x04" + msgctxt, el mismo orden que usa el ejecutable (ver tr).
Cualquier otra construcción es un error explícito.
"""
import re

ESCAPES = {"\\": "\\", '"': '"', "n": "\n", "t": "\t", "r": "\r"}
FORMAT = re.compile(r"%(\d+\$)?[-+ #0']*(\*|\d+)?(\.(\*|\d+))?(hh|h|ll|l|L|j|z|t)?[diouxXeEfFgGaAcsp%]")


def unquote(text, where):
    if len(text) < 2 or text[0] != '"' or text[-1] != '"':
        raise ValueError(f"{where}: se esperaba una cadena entre comillas")
    out, i, body = [], 0, text[1:-1]
    while i < len(body):
        c = body[i]
        if c == '"':
            raise ValueError(f"{where}: comilla sin escapar")
        if c == "\\":
            i += 1
            if i == len(body) or body[i] not in ESCAPES:
                raise ValueError(f"{where}: secuencia de escape no admitida")
            out.append(ESCAPES[body[i]])
        else:
            out.append(c)
        i += 1
    return "".join(out)


def quote(text):
    text = text.replace("\\", "\\\\").replace('"', '\\"')
    return '"' + text.replace("\n", "\\n").replace("\t", "\\t").replace("\r", "\\r") + '"'


def read(path):
    """Devuelve (cabecera, [(msgid, msgstr, banderas)]) sin las entradas obsoletas."""
    entries, flags, key, current, field, context = [], set(), None, None, None, None
    header = None

    def close():
        nonlocal key, current, flags, field, header, context
        if key is None:
            return
        if key == "" and context is None:
            header = current
        else:
            entries.append((join(key, context), current, frozenset(flags)))
        key, current, flags, field, context = None, None, set(), None, None

    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        where = f"{path}:{number}"
        line = raw.strip()
        if not line:
            close()
            continue
        if line.startswith("#") and field == "msgstr":
            close()                  # un comentario abre la entrada siguiente
        if line.startswith("#~"):
            continue
        if line.startswith("#,"):
            flags.update(part.strip() for part in line[2:].split(","))
            continue
        if line.startswith("#"):
            continue
        if line.startswith(("msgid_plural", "msgstr[")):
            raise ValueError(f"{where}: Faro no usa plurales")
        if line.startswith("msgctxt "):
            if field == "msgstr":
                close()
            context, field = unquote(line[8:].strip(), where), "msgctxt"
            continue
        if line.startswith("msgid "):
            if field == "msgstr":
                close()
            key, field = unquote(line[6:].strip(), where), "msgid"
            continue
        if line.startswith("msgstr "):
            if field != "msgid":
                raise ValueError(f"{where}: msgstr sin msgid")
            current, field = unquote(line[7:].strip(), where), "msgstr"
            continue
        if line.startswith('"'):
            part = unquote(line, where)
            if field == "msgid":
                key += part
            elif field == "msgctxt":
                context += part
            elif field == "msgstr":
                current += part
            else:
                raise ValueError(f"{where}: continuación sin campo")
            continue
        raise ValueError(f"{where}: línea no reconocida")
    close()
    return header, entries


def join(message, context):
    return message if context is None else f"{message}\x04{context}"


def split(key):
    """(msgid, msgctxt o None) de una clave interna."""
    message, _, context = key.partition("\x04")
    return message, (context if "\x04" in key else None)


def is_format(text):
    return bool(FORMAT.search(text))
