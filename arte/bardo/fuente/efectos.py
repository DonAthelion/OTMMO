"""Efectos 420-422 y misiles 120-121 del Bardo, dibujados a mano en Python (32x32, alfa 0/255)."""
import math
import random
from pathlib import Path
from PIL import Image

RAIZ = Path('/root/proyectos/ot-mmo/arte/bardo')

# corchea de 8x11 al estilo de las notas de Tibia (efectos 19-25)
NOTA = [
    "...oo...",
    "...o1o..",
    "...o12o.",
    "...o1o2o",
    "...o1oo3o",
    "...o1o.oo",
    ".ooo1o...",
    "o11122o..",
    "o12223o..",
    ".o333o...",
    "..ooo....",
]
# nota pequeña (negra) de 5x7
NOTA_P = [
    "..oo.",
    "..o1o",
    "..o1o",
    ".oo1o",
    "o112o",
    "o233o",
    ".ooo.",
]

RAMPAS = {
    'oro': {'o': (66, 44, 4), '1': (255, 243, 121), '2': (236, 196, 40), '3': (170, 118, 12)},
    'violeta': {'o': (36, 6, 48), '1': (236, 170, 255), '2': (178, 72, 226), '3': (106, 30, 150)},
    'ambar': {'o': (60, 26, 2), '1': (255, 222, 120), '2': (238, 150, 30), '3': (170, 86, 10)},
    'verde': {'o': (8, 44, 10), '1': (196, 255, 150), '2': (88, 206, 70), '3': (30, 130, 40)},
}


def lienzo():
    return Image.new('RGBA', (32, 32), (0, 0, 0, 0))


def pon(im, x, y, c):
    if 0 <= x < 32 and 0 <= y < 32:
        im.putpixel((int(x), int(y)), tuple(c) + (255,))


def nota(im, x, y, rampa, peq=False, punteada=False):
    m = NOTA_P if peq else NOTA
    r = RAMPAS[rampa]
    for j, fila in enumerate(m):
        for i, ch in enumerate(fila):
            if ch == '.':
                continue
            if punteada:
                # la nota se deshace: sólo queda el contorno a puntos, como en Tibia
                if ch == 'o' and (i + j) % 2 == 0:
                    pon(im, x + i, y + j, r['2'])
                continue
            pon(im, x + i, y + j, r[ch])


def chispa(im, x, y, c1, c2, tam=1):
    pon(im, x, y, c1)
    for k in range(1, tam + 1):
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
            pon(im, x + dx, y + dy, c2 if k == tam else c1)


def elipse(im, cx, cy, rx, ry, c, grosor=1, salto=0, fase=0.0, cdark=None):
    """anillo elíptico; salto>0 deja huecos (anillo que se deshace)"""
    n = max(12, int(2 * math.pi * max(rx, ry) * 1.6))
    vistos = set()
    for k in range(n):
        t = 2 * math.pi * k / n + fase
        if salto and (k // salto) % 2:
            continue
        for g in range(grosor):
            x = round(cx + (rx - g) * math.cos(t))
            y = round(cy + (ry - g * ry / max(rx, 1)) * math.sin(t))
            if (x, y) in vistos:
                continue
            vistos.add((x, y))
            col = c
            if cdark is not None and math.sin(t) > 0.3:
                col = cdark  # mitad de abajo más oscura
            pon(im, x, y, col)


def contorno(im, c=(20, 10, 2)):
    px = im.load()
    marcados = [(x, y) for y in range(32) for x in range(32) if px[x, y][3]]
    s = set(marcados)
    for (x, y) in marcados:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in s and 0 <= q[0] < 32 and 0 <= q[1] < 32 and not px[q][3]:
                px[q] = tuple(c) + (255,)


# ---------- 420 Destello afinado: estallido dorado + notas + chispas (10 cuadros) ----------
def destello():
    random.seed(420)
    O = RAMPAS['oro']
    cx, cy = 17, 18
    cuadros = []
    for f in range(10):
        im = lienzo()
        # rayos
        if f <= 5:
            L = [2, 4, 6, 7, 6, 4][f]
            for k in range(8):
                a = k * math.pi / 4
                largo = L if k % 2 == 0 else max(1, L - 2)
                for s in range(1, largo + 1):
                    c = O['1'] if s <= largo // 2 + 1 else O['2']
                    if f >= 4 and s < largo - 2:
                        continue  # el centro se apaga primero
                    pon(im, cx + round(math.cos(a) * s), cy + round(math.sin(a) * s * 0.85), c)
        if f <= 3:
            chispa(im, cx, cy, (255, 255, 230), O['1'], tam=[1, 2, 2, 1][f])
        # anillo de chispas que se abre
        if 3 <= f <= 9:
            r = 5 + (f - 3) * 1.8
            for k in range(10):
                a = k * 2 * math.pi / 10 + 0.3
                if f >= 7 and (k + f) % 2:
                    continue
                x, y = cx + r * math.cos(a), cy + r * 0.8 * math.sin(a)
                if f <= 6:
                    chispa(im, round(x), round(y), O['1'], O['3'], tam=1 if f < 6 else 0)
                else:
                    pon(im, round(x), round(y), O['2'] if f < 9 else O['3'])
        contorno_parcial = im.copy()
        im = contorno_parcial
        # notas que suben
        if 2 <= f <= 9:
            sube = (f - 2)
            nota(im, 4, 13 - sube, 'oro', punteada=f >= 8)
            if f >= 3:
                nota(im, 22, 15 - (f - 3), 'oro', peq=True, punteada=f >= 8)
        cuadros.append(im)
    return cuadros


# ---------- 421 Onda de sonido: anillos violeta/ámbar que se abren (8 cuadros) ----------
def onda():
    V, A = RAMPAS['violeta'], RAMPAS['ambar']
    cx, cy = 17, 18
    cuadros = []
    for f in range(8):
        im = lienzo()
        # anillo violeta exterior
        r1 = 3 + f * 1.9
        if r1 <= 15:
            sal = 0 if f < 5 else 2
            elipse(im, cx, cy, r1 + 0.6, r1 * 0.72, V['o'], 1, sal)
            elipse(im, cx, cy, r1, r1 * 0.72 - 0.4, V['2'] if f < 6 else V['3'], 1, sal, cdark=V['3'])
            if f < 5:
                elipse(im, cx, cy, r1 - 1, r1 * 0.72 - 1.1, V['1'], 1, 3, fase=0.4)
        # anillo ámbar interior, con retraso
        if f >= 1:
            r2 = 2 + (f - 1) * 1.7
            if r2 <= 13:
                sal = 0 if f < 6 else 2
                elipse(im, cx, cy, r2 + 0.6, r2 * 0.72, A['o'], 1, sal)
                elipse(im, cx, cy, r2, r2 * 0.72 - 0.4, A['2'] if f < 6 else A['3'], 1, sal, cdark=A['3'])
        # núcleo
        if f <= 2:
            chispa(im, cx, cy, (255, 240, 255), V['1'], tam=[1, 2, 1][f])
        # notitas que salen despedidas
        if 2 <= f <= 6:
            d = (f - 2) * 2
            nota(im, cx + 6 + d, cy - 9 - d // 2, 'violeta', peq=True, punteada=f >= 6)
            nota(im, cx - 11 - d, cy - 6 - d // 2, 'ambar', peq=True, punteada=f >= 6)
        cuadros.append(im)
    return cuadros


# ---------- 422 Himno: notas verdes y doradas que suben y se deshacen (10 cuadros) ----------
def himno():
    G, O = RAMPAS['verde'], RAMPAS['oro']
    cuadros = []
    notas = [(5, 22, 'verde', False, 0), (14, 24, 'oro', True, 1), (21, 20, 'verde', False, 2), (11, 16, 'oro', True, 4)]
    for f in range(10):
        im = lienzo()
        # chispitas verdes de cura que suben
        for k, (sx, sy) in enumerate([(4, 28), (12, 27), (19, 29), (26, 26), (8, 24), (23, 23)]):
            y = sy - (f * 2 + k * 3) % 18
            if (f + k) % 3 != 0:
                pon(im, sx, y, G['1'] if k % 2 else O['1'])
                if f < 7:
                    pon(im, sx, y + 1, G['3'] if k % 2 else O['3'])
        for (x, y, ramp, peq, inicio) in notas:
            t = f - inicio
            if t < 0:
                continue
            yy = y - t * 2
            if yy < -4:
                continue
            vaiv = round(math.sin(t * 0.9) * 1.2)
            nota(im, x + vaiv, yy - (11 if not peq else 7) + 4, ramp, peq=peq, punteada=t >= 5)
        cuadros.append(im)
    return cuadros


# ---------- misiles: nota con estela, 9 direcciones (y*3+x) ----------
def misil(rampa, estela):
    imgs = []
    for k in range(9):
        dy, dx = k // 3 - 1, k % 3 - 1
        im = lienzo()
        cx, cy = 16, 16
        # estela detrás de la nota (opuesta a la dirección de vuelo)
        if (dx, dy) != (0, 0):
            n = math.hypot(dx, dy)
            ux, uy = -dx / n, -dy / n
            for s in range(3, 15):
                x, y = cx + ux * s, cy + 1 + uy * s
                c = estela[0] if s < 7 else estela[1] if s < 11 else estela[2]
                if s >= 11 and s % 2:
                    continue
                pon(im, round(x), round(y), c)
                if s < 9:
                    pon(im, round(x - uy), round(y + ux), estela[1])
                    pon(im, round(x + uy), round(y - ux), estela[2] if s > 5 else estela[1])
        else:
            # centro: la nota con un halo
            elipse(im, cx, cy + 1, 7, 6, estela[1], 1, 2)
        nota(im, cx - 4, cy - 5, rampa)
        # destello en la cabeza de la nota
        pon(im, cx - 3, cy + 2, (255, 255, 255))
        imgs.append(im)
    return imgs


def guardar(cuadros, carpeta):
    carpeta.mkdir(parents=True, exist_ok=True)
    for i, im in enumerate(cuadros):
        im.save(carpeta / f'{i:02d}.png')


def guardar_misil(imgs, carpeta):
    carpeta.mkdir(parents=True, exist_ok=True)
    for i, im in enumerate(imgs):
        im.save(carpeta / f'{i}.png')


if __name__ == '__main__':
    guardar(destello(), RAIZ / 'efectos/420')
    guardar(onda(), RAIZ / 'efectos/421')
    guardar(himno(), RAIZ / 'efectos/422')
    guardar_misil(misil('violeta', [(178, 72, 226), (106, 30, 150), (60, 14, 90)]), RAIZ / 'misiles/120')
    guardar_misil(misil('oro', [(255, 243, 121), (236, 196, 40), (170, 118, 12)]), RAIZ / 'misiles/121')
