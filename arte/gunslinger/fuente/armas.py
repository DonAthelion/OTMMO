"""Íconos de las 39 armas del Gunslinger: elige candidatos de PixelLab (create_image_pro, 32x32, 64 candidatos
por llamada, con un sprite de Tibia o el ícono base como imagen de estilo) y, para los tramos sin llamada propia,
los retiñe por script a partir de otro candidato (mismo contorno y sombreado; solo cambia el material).
Al final binariza el alfa (0/255).

uso: python3 armas.py <carpeta de candidatos gen/>   (escribe arte/gunslinger/armas/<id>.png)
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[1]

# id: (carpeta de candidatos, índice, retinte o None)
ELECCION = json.loads((Path(__file__).parent / 'armas_eleccion.json').read_text(encoding='utf-8'))


def hsv(c):
    return colorsys.rgb_to_hsv(*(v / 255 for v in c[:3]))


def rgb(h, s, v):
    return tuple(max(0, min(255, round(x * 255))) for x in colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v))))


def es_madera(h, s, v):
    return 0.0 <= h <= 0.12 and s > 0.25


def es_metal(h, s, v):
    return s < 0.22


def es_oro(h, s, v):
    return 0.08 <= h <= 0.19 and s > 0.35 and v > 0.3


RETINTES = {
    # fango/juncos: la madera se vuelve oliva cenagosa y el metal, un hierro verdoso apagado
    'fango': {'madera': (0.17, 0.85, 0.95), 'metal': (0.20, 0.10, 0.92), 'oro': (0.13, 0.55, 0.85)},
    # niebla/campanas: acero azul-gris; la madera, pizarra oscura; los latones, bronce de campana
    'niebla': {'madera': (0.60, 0.35, 0.85), 'metal': (0.58, 0.16, 1.05), 'oro': (0.09, 0.75, 0.9)},
    # viento roto: plata pálida y madera blanqueada con un azul de cielo
    'viento': {'madera': (0.55, 0.25, 1.35), 'metal': (0.56, 0.10, 1.22), 'oro': (0.56, 0.30, 1.05)},
    # Ardamar: bronce antiguo con pátina verde (verdín); la madera, oscura
    'ardamar': {'madera': (0.05, 0.75, 0.75), 'metal': (0.45, 0.35, 0.95), 'oro': (0.42, 0.55, 0.9)},
    # Tierras Altas / pino: madera clara de pino
    'pino': {'madera': (0.08, 0.7, 1.25), 'metal': None, 'oro': None},
    # bandido: madera ennegrecida y hierro sucio
    'bandido': {'madera': (0.04, 0.8, 0.72), 'metal': (0.08, 0.12, 0.85), 'oro': None},
    # hojalata: metal claro, casi blanco
    'hojalata': {'madera': None, 'metal': (0.6, 0.04, 1.25), 'oro': None},
}


def retenir(im, nombre):
    R = RETINTES[nombre]
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if not p[3]:
                continue
            h, s, v = hsv(p)
            if v < 0.16:
                continue  # contorno
            if es_oro(h, s, v):
                k = 'oro'
            elif es_metal(h, s, v):
                k = 'metal'
            elif es_madera(h, s, v):
                k = 'madera'
            else:
                continue
            r = R[k]
            if r is None:
                continue
            hh, sm, vm = r
            px[x, y] = rgb(hh, sm if k == 'metal' else s * sm, v * vm) + (255,)  # el metal toma saturación fija
    return out


def binarizar(im):
    im = im.convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            px[x, y] = p[:3] + (255,) if p[3] >= 128 else (0, 0, 0, 0)
    return im


def main():
    gen = Path(sys.argv[1])
    sal = RAIZ / 'armas'
    sal.mkdir(parents=True, exist_ok=True)
    for aid, v in ELECCION.items():
        if aid.startswith('_'):
            continue
        carpeta, idx, ret = v
        im = Image.open(gen / carpeta / f'{idx}.png').convert('RGBA')
        if im.size != (32, 32):
            sys.exit(f'{carpeta}/{idx}: no mide 32x32')
        if ret:
            im = retenir(im, ret)
        binarizar(im).save(sal / f'{aid}.png')
    print(f'{len([k for k in ELECCION if not k.startswith("_")])} íconos -> {sal}')


if __name__ == '__main__':
    main()
