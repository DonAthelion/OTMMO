#!/usr/bin/env python3
"""Criaturas del OpenTibia Sprite Pack (OTSP, CC-BY 4.0) convertidas en criaturas propias de VALDREN.

  python3 -I scripts/criaturas-otsp.py        # escribe sprites.png + preview.png de cada arte/criaturas/*/ con «otsp»
  python3 -I scripts/anadir-criaturas.py      # después: las instala en los appearances (como cualquier criatura propia)

Cada criatura es una carpeta arte/criaturas/<nombre>/ con un criatura.json que, además de lo de siempre, lleva
  "otsp": {"id": <outfit del pack>, "color": null | "ceniza" | "barro" | "barro_suave", "uso": "...", "modificado": "..."}
Los créditos (arte/otsp/importados.json, CREDITOS.md, creditos.json de la portada) los escribe scripts/importar-otsp.py
leyendo esas mismas carpetas: no se editan a mano.

Conversión:
  - Lee el pack solo con los parsers de tools/sprites/otsp_catalogo.py (vía importar-otsp.py). El pack es dato no
    confiable: correr siempre con -I y desde fuera de él.
  - Cuadros: el .dat 10.41 trae 3 por dirección (0 = de pie, 1 y 2 = las dos zancadas). El cliente moderno usa
    reposo + 8 pasos. Reposo = cuadro 0; los 8 pasos = 1, 1, 0, 0, 2, 2, 0, 0: una zancada, paso por el centro, la otra
    zancada y otra vez el centro (un ciclo completo por casilla, como lo mostraba el cliente viejo con 1-2).
  - Colocación en el lienzo de 64×64: la imagen del pack (32×32 o 64×64) va abajo a la derecha, igual que en el pack;
    el desplazamiento del pack (flag 25) lo da el outfit base elegido (57 = 8,8 como el Wraith; 21 = sin desplazamiento).
  - Color: retoque por luminancia hacia una rampa (el contorno negro queda negro). Alfa 0/255 como en el pack.
"""
import importlib.util
import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
ARTE = RAIZ / "arte/criaturas"
PASOS = (1, 1, 0, 0, 2, 2, 0, 0)

# rampas (oscuro → claro) para el recoloreado por luminancia
RAMPAS = {
    "ceniza": [(16, 18, 22), (46, 50, 56), (80, 84, 92), (112, 116, 124), (146, 150, 158), (180, 184, 190)],
    "barro": [(22, 16, 12), (52, 38, 26), (84, 62, 42), (116, 90, 62), (150, 124, 92), (182, 162, 130)],
}
MEZCLA = {"ceniza": ("ceniza", 1.0, 3.6), "barro": ("barro", 0.8, 1.1), "barro_suave": ("barro", 0.45, 1.1)}  # rampa, peso, gamma


def _modulo(nombre, ruta):
    spec = importlib.util.spec_from_file_location(nombre, ruta)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def rampa(r, t):
    t = max(0.0, min(1.0, t)) * (len(r) - 1)
    i = min(int(t), len(r) - 2)
    f = t - i
    return tuple(round(r[i][k] + (r[i + 1][k] - r[i][k]) * f) for k in range(3))


def recolorear(im, color):
    if not color:
        return im
    nombre, peso, gamma = MEZCLA[color]
    r = RAMPAS[nombre]
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0:
                continue
            lum = (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255
            n = rampa(r, lum ** gamma)  # gamma > 1: el cuerpo baja a gris medio y solo lo más claro queda pálido
            px[x, y] = tuple(round(c[k] * (1 - peso) + n[k] * peso) for k in range(3)) + (255,)
    return out


def convertir(carpeta, cfg, io_otsp):
    o = cfg["otsp"]
    cosas, _, _ = io_otsp.pack()
    c = cosas.get(("criatura", o["id"]))
    if c is None:
        sys.exit(f"{carpeta.name}: el pack no tiene la criatura {o['id']}")
    g = c["g"]
    if (g["px"], g["py"], g["pz"], g["layers"], g["frames"]) != (4, 1, 1, 1, 3) or (g["w"], g["h"]) not in ((1, 1), (2, 2)):
        sys.exit(f"{carpeta.name}: forma {g['w']}×{g['h']}, {g['frames']} cuadros, patrón {g['px']}×{g['py']}: no cabe en 36 imágenes 64×64")
    ims = io_otsp.imagenes(g)                     # orden: cuadro, dirección (N, E, S, O)
    cuadro = lambda a, d: recolorear(ims[a * 4 + d], o.get("color"))
    tira = Image.new("RGBA", (64 * 36, 64), (0, 0, 0, 0))
    orden = [(0, d) for d in range(4)] + [(a, d) for a in PASOS for d in range(4)]
    for k, (a, d) in enumerate(orden):
        im = cuadro(a, d)
        tira.paste(im, (k * 64 + 64 - im.width, 64 - im.height))
    tira.save(carpeta / "sprites.png")
    vista = Image.new("RGBA", (64 * 12, 64), (70, 66, 62, 255))
    vista.alpha_composite(tira.crop((0, 0, 64 * 12, 64)))
    vista.resize((64 * 12 * 3, 64 * 3), Image.NEAREST).save(carpeta / "preview.png")
    print(f"{carpeta.name}: OTSP {o['id']} → outfit {cfg['id']} (base {cfg['base']}, {g['w']}×{g['h']} casillas, color {o.get('color')})")


def main():
    sys.argv = [sys.argv[0]]
    io_otsp = _modulo("importar_otsp", RAIZ / "scripts/importar-otsp.py")
    for f in sorted(ARTE.glob("*/criatura.json")):
        cfg = json.loads(f.read_text(encoding="utf-8"))
        if cfg.get("otsp"):
            convertir(f.parent, cfg, io_otsp)


if __name__ == "__main__":
    main()
