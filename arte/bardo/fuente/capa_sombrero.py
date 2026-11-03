"""Pega un sombrero hecho con PixelLab (inpaint_image_pro_flash sobre el reposo real del Ciudadano/Ciudadana, 28-oct)
en todos los cuadros de un atuendo: 4 direcciones × (reposo + 8 pasos), a pie y montado.

  python3 -I capa_sombrero.py ORIGEN SALIDA CAPA.json FILA [AJUSTES.json]
    ORIGEN   carpeta con base/mascara/montado/montado_mascara (exportar_atuendo.py, o el Pistolero sin sombrero)
    CAPA     sombreros/<variante>.json: por «<fila><dir>» (fila 0 = hombre, 1 = mujer; dir N E S O) una lista de
             [dx, dy, r, g, b] relativa al ancla de la cabeza; r = -1 = píxel que se borra
    FILA     0 (Ciudadano 128) o 1 (Ciudadana 136)
    AJUSTES  arte/anclas/<grupo>-<variante>.json (editor de anclas de /ot-admin/atuendos/anclas): {"ajustes":
             {"<fila>-z<z>-<dir>-<cuadro>": [dx, dy]}} que se SUMA al ancla de la máscara; sin archivo, como antes.

Ancla = (x más a la izquierda de las 6 filas de arriba del amarillo de la máscara, fila de arriba): sigue el vaivén
diagonal de los pasos y no se mueve con la melena. El sombrero va sin teñir (máscara vacía): su color es el suyo; el
pelo que asoma por debajo conserva su máscara amarilla y se tiñe con el color de cabeza.
Guía: vault OT-MMO/arte/guia-sprites-personajes.md (enfoque B).
"""
import json
import sys
from pathlib import Path

from PIL import Image

AMA = (255, 255, 0, 255)
VACIO = (0, 0, 0, 0)


def ancla(masc, ox, oy):
    pts = [(x, y) for y in range(64) for x in range(64) if masc.getpixel((ox + x, oy + y)) == AMA]
    if not pts:
        return None
    y0 = min(y for _, y in pts)
    return min(x for x, y in pts if y < y0 + 6), y0


def pegar(base, masc, ox, oy, capa, ajuste=(0, 0)):
    a = ancla(masc, ox, oy)
    if a is None:
        return
    a = (a[0] + ajuste[0], a[1] + ajuste[1])
    for dx, dy, r, g, b in capa:
        X, Y = ox + a[0] + dx, oy + a[1] + dy
        if not (ox <= X < ox + 64 and oy <= Y < oy + 64):
            continue
        if r < 0:
            base.putpixel((X, Y), VACIO)
        else:
            base.putpixel((X, Y), (r, g, b, 255))
        masc.putpixel((X, Y), VACIO)


def componer(origen, salida, capas, fila, ajustes=None):
    ajustes = ajustes or {}
    salida.mkdir(parents=True, exist_ok=True)
    for z, (nb, nm) in enumerate((('base', 'mascara'), ('montado', 'montado_mascara'))):
        base = Image.open(origen / f'{nb}.png').convert('RGBA')
        masc = Image.open(origen / f'{nm}.png').convert('RGBA')
        for r, d in enumerate('NESO'):
            for c in range(9):
                pegar(base, masc, c * 64, r * 64, capas[f'{fila}{d}'], ajustes.get(f'{fila}-z{z}-{d}-{c}', (0, 0)))
        base.save(salida / f'{nb}.png')
        masc.save(salida / f'{nm}.png')


if __name__ == '__main__':
    aj = json.load(open(sys.argv[5]))['ajustes'] if len(sys.argv) > 5 else None
    componer(Path(sys.argv[1]), Path(sys.argv[2]), json.load(open(sys.argv[3])), int(sys.argv[4]), aj)
