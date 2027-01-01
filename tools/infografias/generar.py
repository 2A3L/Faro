"""Genera las tres infografías de Faro en SVG con la biblioteca estándar de Python 3.

Lee las cifras de datos.json y escribe apertura.svg, miniaturas.svg y resumen.svg,
listos para animar.py. Uso: generar.py [--datos datos.json] [--salida carpeta].
`make infografias` hace ambos pasos y deja los GIF en docs/infografias.
"""

import argparse
import json
import xml.etree.ElementTree as ET
from decimal import Decimal
from pathlib import Path


BASE = Path(__file__).resolve().parent
LOGO = BASE.parents[1] / "assets/icons/logo.svg"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)

MAR, TINTA, FARO = "#0c3546", "#102235", "#007568"
GRIS, BARRA, LINEA = "#3e4e5a", "#73818d", "#e3e9eb"
PAPEL = "#ffffff"

# Las tres viñetas comparten el mismo horizonte.
HORIZONTE = """
<g>
  <path fill="#0b4558" d="M560 112Q668 101 763 61T960 12V112Z"/>
  <path fill="#185767" d="M624 112Q703 76 788 85T960 45V112Z"/>
  <path fill="#147579" d="M710 112Q761 83 847 93T960 74V112Z"/>
  <path fill="#48e1be" d="M824 112Q868 96 908 99T960 94V112Z"/>
  <path fill="#ffdb80" d="M766 34l2 6 6 2-6 2-2 6-2-6-6-2 6-2ZM925 49l1.5 5 5 1.5-5 1.5-1.5 5-1.5-5-5-1.5 5-1.5Z"/>
  <circle cx="913" cy="16" r="2" fill="#a1ffe3"/>
</g>"""

VINETAS = {
    "apertura": """
    <g transform="translate(850 56) rotate(-6)">
      <path fill="#ffbc49" d="M-55 25V-30Q-55-36-49-36H-21L-12-27H39Q46-27 46-20V29Q46 34 40 34H-46Q-55 34-55 25Z"/>
      <rect x="-44" y="-23" width="81" height="45" rx="3" fill="#fff9d8" transform="rotate(-4)"/>
      <rect x="-35" y="-33" width="73" height="54" rx="3" fill="#ffffff" transform="rotate(10)"/>
      <path stroke="#9ad8de" stroke-width="3" stroke-linecap="round" d="M-21-23h34m-34 8h46" transform="rotate(10)"/>
      <path fill="#ffdb80" d="M-54 30l8-34q1-6 8-6H52q6 0 4 7l-9 32q-1 5-8 5H-48q-7 0-6-4Z"/>
      <path fill="#fff9d8" d="M-46-4q1-6 8-6H52q5 0 4 5H-39q-5 0-7 3Z"/>
      <path stroke="#0c3546" stroke-width="3" stroke-linecap="round" d="M17 22h14"/>
    </g>""",
    "miniaturas": """
    <g transform="translate(847 56)">
      <rect x="-56" y="-31" width="87" height="62" rx="5" fill="#48e1be" transform="rotate(-14)"/>
      <rect x="-48" y="-37" width="90" height="67" rx="5" fill="#ffcb60" transform="rotate(-3)"/>
      <g transform="rotate(9)">
        <rect x="-37" y="-32" width="92" height="67" rx="5" fill="#ffffff"/>
        <path fill="#9ad8de" d="M-31-26H49V26H-31Z"/>
        <circle cx="29" cy="-11" r="9" fill="#ffcb60"/>
        <path fill="#147579" d="M-31 12L-6-13 33 26H-31Z"/>
        <path fill="#f7fff9" d="M-16-3l10-10L5-2-4-5-8-2-11-5Z"/>
        <path fill="#0b4558" d="M-8 26L19 1 29 10 49-5V26Z"/>
      </g>
    </g>""",
    "resumen": """
    <g transform="translate(850 56) rotate(-6)">
      <rect x="-51" y="-36" width="102" height="72" rx="7" fill="#ffffff"/>
      <path fill="#a1ffe3" d="M-51-19V-29Q-51-36-44-36H44Q51-36 51-29V-19Z"/>
      <path stroke="#0c3546" stroke-width="5" stroke-linecap="round" d="M-40-28h.1m9 0h.1m9 0h.1"/>
      <path fill="#ffbc49" d="M-38-8h12l5 5h16v26h-33Z"/>
      <path fill="#ffdb80" d="M-38 2h33v21h-33Z"/>
      <path stroke="#147579" stroke-width="4" stroke-linecap="round" d="M6-4h31M6 7h18M6 18h12"/>
      <path fill="#0c3546" stroke="#ffffff" stroke-width="2" stroke-linejoin="round" d="M27 8L59 22 46 26 54 38 47 42 39 30 32 40Z"/>
    </g>""",
}

ICONOS = {
    "tiempo": "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 7v5l4 2",
    "cpu": "M5 5h14v14H5ZM9 9h6v6H9ZM9 2v3m6-3v3M9 19v3m6-3v3M2 9h3m-3 6h3M19 9h3m-3 6h3",
    "memoria": "M2 6h20v11H2ZM6 10v3m4-3v3m4-3v3m4-3v3M5 17v2m5-2v2m4-2v2m5-2v2",
    "procesos": "M9 3h6v5H9ZM3 16h6v5H3ZM15 16h6v5h-6ZM12 8v4M6 16v-4h12v4",
    "archivo": "M5 2h9l5 5v15H5ZM14 2v6h5M9 12l-2 2 2 2m6-4 2 2-2 2",
    "foto": "M3 4h18v16H3ZM3 16l6-6 6 6 3-3 3 3M17 8a1 1 0 1 1-2 0 1 1 0 1 1 2 0",
    "escudo": "M12 2Q8 5 3 5Q3 18 12 22Q21 18 21 5Q16 5 12 2ZM8 12l3 3 5-6",
    "red": "M2 3l20 18M3 9l2-1M9 6q7-2 13 3M5 13q2-2 5-2m5 0q2 0 4 2M9 17q3-2 6 0M12 20h.1",
    "seguro": "M5 10h14v11H5ZM8 10V7a4 4 0 0 1 8 0v3M12 14v3",
    "nota": "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v6M12 7h.1",
    "fecha": "M3 5h18v16H3ZM3 10h18M8 3v4m8-4v4",
    "equipo": "M2 4h20v13H2ZM12 17v4m-5 0h10",
}


def poner(padre, etiqueta, **atributos):
    return ET.SubElement(padre, etiqueta, {
        k.replace("_", "-"): str(v) for k, v in atributos.items()
    })


def texto(g, x, y, cadena, tam, color=TINTA, peso=400, **attrs):
    t = poner(g, "text", x=x, y=y, fill=color, font_size=tam, font_weight=peso, **attrs)
    t.text = cadena
    return t


def icono(g, nombre, x, y, tam=22, color=MAR):
    poner(g, "path", d=ICONOS[nombre], fill="none", stroke=color, stroke_width=2,
          stroke_linecap="round", stroke_linejoin="round",
          transform=f"translate({x} {y}) scale({tam / 24:.4f})")


def aparece(g, inicio, duracion=0.3, **attrs):
    return poner(g, "g", data_anim="fade", data_start=round(inicio, 3), data_dur=duracion, **attrs)


def es(valor):
    return f"{valor:,}".translate(str.maketrans(".,", ",."))


def contador(g, x, y, valor, unidad, tam, color, inicio, duracion, **attrs):
    texto(g, x, y, es(valor) + unidad, tam, color, 700, data_anim="count",
          data_start=inicio, data_dur=duracion, data_value=valor,
          data_decimals=len(str(valor).partition(".")[2]), data_prefix="", data_suffix=unidad, **attrs)


def barra(g, fondo, x, y, ancho, alto, valor, maximo, color, inicio, duracion):
    base = dict(x=x, y=y, height=alto, rx=min(4, alto / 2))
    poner(fondo, "rect", width=ancho, fill=LINEA, **base)
    largo = round(ancho * valor / maximo, 4) if maximo else 0
    poner(g, "rect", width=largo, fill=color, data_anim="grow-x",
          data_start=inicio, data_dur=duracion, **base)


def cabecera(svg, clave, titulo):
    poner(svg, "rect", width=960, height=540, fill=PAPEL)
    poner(svg, "rect", width=960, height=112, fill=MAR)
    svg.append(ET.fromstring(HORIZONTE))
    g = aparece(svg, 0, 0.4, id="cabecera")
    logo = poner(g, "g", id="logotipo", transform="translate(33 8) scale(.328125)")
    logo.extend(ET.parse(LOGO).getroot())
    texto(g, 84, 37, "Faro", 23, PAPEL, 700)
    poner(g, "path", d="M151 19v20", stroke="#9ad8de")
    texto(g, 168, 34, "EXPLORADOR DE ARCHIVOS PARA LINUX", 13, "#a1ffe3", 700, letter_spacing=1.5)
    texto(g, 34, 89, titulo, 32 if clave == "miniaturas" else 35, PAPEL, 700, letter_spacing=-0.65)
    g.append(ET.fromstring(VINETAS[clave]))


def pie(svg, datos, frase):
    g = aparece(svg, 3.78, 0.44, id="conclusion")
    poner(g, "rect", x=0, y=428, width=960, height=64, fill="#e0f6ee")
    poner(g, "circle", cx=55, cy=460, r=19, fill=FARO)
    poner(g, "path", d="M44 460h21m-8-8 8 8-8 8", stroke=PAPEL,
          stroke_width=3, fill="none", stroke_linecap="round", stroke_linejoin="round")
    texto(g, 91, 467, frase, min(21, 1350 // len(frase)), MAR, 700)
    g = poner(svg, "g", id="medicion")
    icono(g, "fecha", 36, 506, 20, GRIS)
    texto(g, 65, 522, datos["fecha"], 14, GRIS, 600)
    poner(g, "path", d="M274 506v20", stroke=LINEA, stroke_width=2)
    icono(g, "equipo", 289, 506, 20, GRIS)
    texto(g, 318, 522, datos["equipo"], 14.5, GRIS)


METRICAS = {
    "apertura": [
        ("visible_ms", "Hasta ver el contenido", " ms", "tiempo"),
        ("cpu_ms", "CPU al abrir", " ms", "cpu"),
        ("pss_mib", "Memoria (PSS)", " MiB", "memoria"),
    ],
    "miniaturas": [
        ("cpu_por_miniatura_ms", "CPU por miniatura", " ms", "cpu"),
        ("pss_mib", "Memoria del conjunto", " MiB", "memoria"),
        ("procesos", "Procesos", "", "procesos"),
    ],
}


def comparativa(svg, clave, datos):
    mini = clave == "miniaturas"
    filas = datos["apps"]
    n = len(filas)
    columnas = METRICAS[clave]
    maximos = [max(app[k] for app in filas) for k, *_ in columnas]
    tope = 164 if n <= 3 else 152
    paso = ((368 if mini else 416) - tope) / n
    intervalo = 2.75 / n
    duracion = round(min(0.75, intervalo * 0.66), 3)
    tam_nombre = min(29, round(paso * 0.39))
    tam_version = 14 if n <= 3 else 13
    if mini:
        # shortcut: anchos medios de las dos fuentes, revisar si se añaden nombres más largos.
        for app in filas:
            espacio = 220 - 0.56 * tam_version * len(app["detalle"])
            tam_nombre = min(tam_nombre, int(espacio / (0.74 * len(app["nombre"]))))
    encabezado = aparece(svg, 0.4, 0.28, id="columnas")
    texto(encabezado, 36, tope-17, "Explorador", 16, MAR, 700)
    for j, (_, titulo, _, simbolo) in enumerate(columnas):
        x = 274 + 226 * j
        icono(encabezado, simbolo, x, tope-34)
        texto(encabezado, x+26, tope-17, titulo, 15.5, MAR, 700, letter_spacing=-0.25)
    poner(encabezado, "path", d=f"M36 {tope}H924", stroke=LINEA, stroke_width=2)

    descripcion = []
    for i, app in enumerate(filas):
        destacado = app["nombre"] == "Faro"
        color = FARO if destacado else GRIS
        fila = poner(svg, "g", id=f"fila-{i+1}")
        inicio = 0.65 + i * intervalo
        fondo = aparece(fila, inicio, 0.23)
        y = round(tope + paso * (i + 0.5))
        if i:
            poner(fondo, "path", d=f"M36 {round(tope + paso*i)}H924", stroke=LINEA)
        nombre = texto(fondo, 36, y-3, app["nombre"], tam_nombre, color, 700)
        detalle = app["detalle"]
        contenido = [app["nombre"] + " " + detalle]
        if mini:
            poner(nombre, "tspan", dx=9, font_size=tam_version,
                  fill=GRIS, font_weight=400).text = detalle
            detalle = f'{es(app["visibles"])} visibles · CPU total {es(app["cpu_total_ms"])} ms'
            contenido.append(detalle)
        tam_detalle = tam_version if mini or n > 3 else 17
        texto(fondo, 36, y + min(26, round(paso * 0.34)), detalle, tam_detalle, GRIS)
        for j, (k, titulo, unidad, _) in enumerate(columnas):
            x = 274 + 226 * j
            momento = round(inicio + (j+1)*intervalo*0.13, 3)
            valor = app[k]
            celda = poner(fila, "g", id=f"{k}-{i+1}")
            contador(celda, x, y-3, valor, unidad, min(34, round(paso*0.44)), color, momento, duracion)
            barra(celda, fondo, x, y+min(11, round(paso*0.11)), 198, min(16, round(paso*0.15)),
                  valor, maximos[j], FARO if destacado else BARRA, momento, duracion)
            etiqueta = "Memoria del conjunto (PSS)" if mini and k == "pss_mib" else titulo
            contenido.append(f"{etiqueta} {es(valor)}{unidad}")
        descripcion.append(", ".join(contenido) + ".")

    if mini:
        nota = aparece(svg, 3.46, 0.28, id="nota")
        poner(nota, "path", d="M36 368H924", stroke=LINEA)
        icono(nota, "nota", 36, 386, 24, FARO)
        primera, _, razon = datos["nota"].partition("; ")
        texto(nota, 71, 393, primera + ".", 15, GRIS)
        texto(nota, 71, 414, razon[:1].upper() + razon[1:], 15, GRIS, 600)
        descripcion.append(datos["nota"])
    return descripcion


def resumen(svg, datos):
    cifras = [
        ("binario_mb", "Tamaño del ejecutable", " MB"),
        ("apertura_ms", "Abrir 10.000 archivos", " ms"),
        ("formatos_imagen", "Formatos de imagen", "+"),
    ]
    descripcion = []
    for i, (k, etiqueta, unidad) in enumerate(cifras):
        x = 184 + 296*i
        inicio = round(0.48 + 0.32*i, 2)
        bloque = poner(svg, "g", id=k)
        rotulo = aparece(bloque, inicio)
        if i:
            poner(rotulo, "path", d=f"M{x-148} 134v62", stroke=LINEA, stroke_width=2)
        texto(rotulo, x, 197, etiqueta, 17, GRIS, 600, text_anchor="middle")
        contador(bloque, x, 170, datos[k], unidad, 45, FARO, inicio, 0.58, text_anchor="middle")
        descripcion.append(f"{etiqueta} {es(datos[k])}{unidad}.")

    biblioteca = aparece(svg, 1.42)
    poner(biblioteca, "path", d="M36 217H924M383 237V407", stroke=LINEA, stroke_width=2)
    texto(biblioteca, 36, 253, "Bibliotecas cargadas", 20, MAR, 700)
    filas = datos["bibliotecas"]
    maximo = max(app["valor"] for app in filas)
    paso = 154 / len(filas)
    for i, app in enumerate(filas):
        destacado = app["nombre"] == "Faro"
        color = FARO if destacado else GRIS
        inicio = round(1.6 + 1.06 * i / len(filas), 3)
        y = round(261 + paso * (i+0.5))
        fila = poner(svg, "g", id=f"bibliotecas-{i+1}")
        fondo = aparece(fila, inicio, 0.24)
        texto(fondo, 36, y-1, app["nombre"], min(20, round(paso*0.49)), color, 700)
        contador(fila, 349, y-1, app["valor"], "", min(24, round(paso*0.54)), color, inicio, 0.45, text_anchor="end")
        barra(fila, fondo, 36, y+min(10, round(paso*0.13)), 313, min(14, round(paso*0.2)),
              app["valor"], maximo, FARO if destacado else BARRA, inicio, 0.45)
    descripcion.append("Bibliotecas cargadas, " + ", ".join(a["nombre"] + " " + es(a["valor"]) for a in filas) + ".")
    for i, punto in enumerate(datos["puntos"]):
        g = aparece(svg, 2.86 + i*0.15, 0.28, id=f"punto-{i+1}")
        y = 251 + i*37
        icono(g, ("archivo", "foto", "escudo", "red", "seguro")[i], 414, y-17, 23, FARO)
        texto(g, 450, y, punto, 17)
        descripcion.append(punto + ".")
    return descripcion


def conclusion(clave, filas):
    a = next((f for f in filas if f["nombre"] == "Faro"), filas[0])
    otros = [f for f in filas if f is not a]
    b = next((f for f in otros if f["nombre"] == "Dolphin"), otros[0])
    campo, mensaje, unidad = {
        "apertura": ("visible_ms", "mostró el contenido en {} ms", " ms"),
        "miniaturas": ("cpu_por_miniatura_ms", "usó {} ms de CPU por miniatura", " ms"),
        "resumen": ("valor", "cargó {} bibliotecas", ""),
    }[clave]
    frase = a["nombre"] + " " + mensaje.format(es(a[campo]))
    diferencia = a[campo] - b[campo]
    if not diferencia:
        return f'{frase}, igual que {b["nombre"]}.'
    sentido = "más" if diferencia > 0 else "menos"
    return f'{frase}, {es(abs(diferencia))}{unidad} {sentido} que {b["nombre"]}.'


def generar(origen, destino):
    datos = json.loads(origen.read_text(encoding="utf-8"), parse_float=Decimal)
    piezas = {}
    for clave in ("apertura", "miniaturas", "resumen"):
        seccion = datos[clave]
        filas = seccion["bibliotecas" if clave == "resumen" else "apps"]
        if not 2 <= len(filas) <= 5:
            raise ValueError(f"Se necesitan de 2 a 5 exploradores en {clave}")
        svg = ET.Element(f"{{{NS}}}svg", {
            "viewBox": "0 0 960 540", "width": "960", "height": "540",
            "font-family": '"Noto Sans", "DejaVu Sans", sans-serif',
            "lang": "es", "role": "img", "aria-labelledby": "titulo descripcion",
        })
        poner(svg, "title", id="titulo").text = seccion["titulo"]
        desc = poner(svg, "desc", id="descripcion")
        cabecera(svg, clave, seccion["titulo"])
        contenido = resumen(svg, seccion) if clave == "resumen" else comparativa(svg, clave, seccion)
        # Una conclusión escrita en los datos manda sobre la calculada.
        frase = seccion.get("conclusion") or conclusion(clave, filas)
        pie(svg, datos, frase)
        desc.text = " ".join([*contenido, frase, datos["fecha"] + ".", datos["equipo"] + "."])
        assert all(float(e.get("data-start")) + float(e.get("data-dur")) <= 4.5
                   for e in svg.iter() if "data-anim" in e.attrib)
        ET.indent(svg)
        piezas[clave] = svg

    destino.mkdir(parents=True, exist_ok=True)
    for clave, svg in piezas.items():
        ET.ElementTree(svg).write(destino / f"{clave}.svg", encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    opciones = argparse.ArgumentParser(description=__doc__)
    opciones.add_argument("--datos", type=Path, default=BASE / "datos.json")
    opciones.add_argument("--salida", type=Path, default=Path("build/infografias"))
    args = opciones.parse_args()
    generar(args.datos, args.salida)
