#!/usr/bin/env python3
"""Anima un SVG con atributos data-anim y lo convierte en GIF.

data-anim="grow-x" | "grow-y" (rect), "count" (text), "fade" (g).
data-start y data-dur en segundos. El último fotograma es el SVG tal cual y
se mantiene --pausa segundos.
Uso: animar.py entrada.svg salida.gif [--fps 20] [--pausa 3] [--png final.png]
"""
import argparse
import copy
from concurrent.futures import ThreadPoolExecutor
import math
import os
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")


def ease(p):
    return 1 - (1 - p) ** 3


def progress(el, t):
    start, dur = float(el.get("data-start", 0)), float(el.get("data-dur", 0.6))
    if dur <= 0:
        return 1.0 if t >= start else 0.0
    return ease(min(1.0, max(0.0, (t - start) / dur)))


def spanish(value, decimals, grouped):
    text = f"{value:,.{decimals}f}" if grouped else f"{value:.{decimals}f}"
    return text.replace(",", "\0").replace(".", ",").replace("\0", ".")


def number_slot(el):
    """Nodo de texto que contiene el valor final y cómo está escrito."""
    value, decimals = float(el.get("data-value")), int(el.get("data-decimals", 0))
    nodes = [(el, "text")] + [(c, a) for c in el.iter() if c is not el for a in ("text", "tail")]
    for grouped in (True, False):
        final = spanish(value, decimals, grouped)
        for node, attr in nodes:
            content = getattr(node, attr) or ""
            if re.search(rf"(?<![\d,.]){re.escape(final)}(?![\d,])", content):
                return node, attr, final, grouped
    raise SystemExit(f"count sin su valor final en el texto: {ET.tostring(el, encoding='unicode')[:160]}")


def frame(tree, t):
    root = copy.deepcopy(tree.getroot())
    for el in root.iter():
        kind = el.get("data-anim")
        if not kind:
            continue
        p = progress(el, t)
        if p >= 1:
            continue
        if kind == "grow-x":
            el.set("width", f"{float(el.get('width')) * p:.3f}")
        elif kind == "grow-y":
            h, y = float(el.get("height")), float(el.get("y", 0))
            el.set("height", f"{h * p:.3f}")
            el.set("y", f"{y + h * (1 - p):.3f}")
        elif kind == "count":
            if t < float(el.get("data-start", 0)):
                el.set("opacity", "0")      # sin «0 ms» sueltos antes de su fila
                continue
            node, attr, final, grouped = number_slot(el)
            now = spanish(float(el.get("data-value")) * p, int(el.get("data-decimals", 0)), grouped)
            setattr(node, attr, getattr(node, attr).replace(final, now, 1))
        elif kind == "fade":
            el.set("opacity", f"{float(el.get('opacity', 1)) * p:.3f}")
            el.set("transform", f"translate(0 {8 * (1 - p):.2f})")
        else:
            raise SystemExit(f"data-anim desconocido: {kind}")
    return ET.tostring(root, encoding="utf-8")


def check(tree):
    seen, end = {}, 0.0
    for el in tree.getroot().iter():
        kind = el.get("data-anim")
        if not kind:
            continue
        seen[kind] = seen.get(kind, 0) + 1
        end = max(end, float(el.get("data-start", 0)) + float(el.get("data-dur", 0.6)))
        tag = el.tag.split("}")[-1]
        expected = {"grow-x": "rect", "grow-y": "rect", "count": "text", "fade": "g"}.get(kind)
        if tag != expected:
            raise SystemExit(f"{kind} en <{tag}>, se esperaba <{expected}>")
        if kind == "fade" and el.get("transform"):
            raise SystemExit("fade sobre un <g> con transform propio")
        if kind == "count":
            number_slot(el)
    return seen, end


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("svg")
    ap.add_argument("gif")
    ap.add_argument("--fps", type=int, default=20)
    ap.add_argument("--pausa", type=float, default=3.0)
    ap.add_argument("--png")
    a = ap.parse_args()
    tree = ET.parse(a.svg)
    seen, end = check(tree)
    vb = tree.getroot().get("viewBox").split()
    w, h = int(float(vb[2])), int(float(vb[3]))
    total = math.ceil((end + a.pausa) * a.fps)
    moving = min(total - 1, math.ceil(end * a.fps))   # primer fotograma ya completo
    with tempfile.TemporaryDirectory() as tmp:
        def render(i):
            data = frame(tree, i / a.fps) if i < moving else ET.tostring(tree.getroot(), encoding="utf-8")
            out = os.path.join(tmp, f"f{i:04d}.png")
            subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), "-o", out], input=data, check=True)
        with ThreadPoolExecutor(os.cpu_count()) as pool:
            list(pool.map(render, range(moving + 1)))
        # La pausa repite el fotograma final: se dibuja una vez y se enlaza.
        final = os.path.join(tmp, f"f{moving:04d}.png")
        for i in range(moving + 1, total):
            os.link(final, os.path.join(tmp, f"f{i:04d}.png"))
        if a.png:
            subprocess.run(["cp", os.path.join(tmp, f"f{total - 1:04d}.png"), a.png], check=True)
        graph = ("split[a][b];[a]palettegen=max_colors=256:stats_mode=full:reserve_transparent=0[p];"
                 "[b][p]paletteuse=dither=none:diff_mode=rectangle")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(a.fps), "-i", os.path.join(tmp, "f%04d.png"),
                        "-filter_complex", graph, "-loop", "0", a.gif], check=True)
    print(f"{a.gif}: {w} × {h}, {total} fotogramas, {end:.2f} s de animación + {a.pausa} s, "
          f"{os.path.getsize(a.gif) / 1024:.0f} KiB, {seen}")


if __name__ == "__main__":
    main()
