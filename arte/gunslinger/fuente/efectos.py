"""Efectos 423-426 y misiles 122-123 del Gunslinger, dibujados a mano en Python (32x32, alfa 0/255).

  423 Fogonazo          destello de boca de cañón, naranja-blanco (5 cuadros)
  424 Impacto de bala   chispas grises + polvo de ceniza (6 cuadros)
  425 Recarga dorada    destello dorado #C7A86B sobre el personaje (8 cuadros)
  426 Encasquillado     bocanada de humo gris (7 cuadros)
  misil 122 Bala, 123 Bala dorada: trazo corto con estela; rejilla 3x3 de direcciones, índice = y*3 + x
  (0 = noroeste, 4 = centro, 8 = sureste), el mismo orden que los misiles de Tibia (flecha 3) y el Bardo.
Las bocanadas siguen la forma de las nubes de Tibia (efecto 3): bolas con contorno, luz arriba-izquierda.
"""
import math
import random
import sys
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parents[1]

FUEGO = {'b': (255, 255, 240), '1': (255, 243, 150), '2': (255, 196, 60), '3': (236, 118, 24), '4': (170, 56, 10), 'o': (70, 20, 4)}
HUMO = {'b': (236, 236, 240), '1': (196, 196, 204), '2': (150, 150, 160), '3': (108, 108, 118), 'o': (52, 52, 60)}
CENIZA = {'1': (170, 160, 150), '2': (124, 116, 108), '3': (86, 80, 74), 'o': (40, 36, 32)}
ORO = {'b': (255, 250, 220), '1': (240, 220, 160), '2': (199, 168, 107), '3': (150, 118, 60), 'o': (70, 50, 20)}  # 2 = #C7A86B


def lienzo():
    return Image.new('RGBA', (32, 32), (0, 0, 0, 0))


def pon(im, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < 32 and 0 <= y < 32:
        im.putpixel((x, y), tuple(c[:3]) + (255,))


def hay(im, x, y):
    return 0 <= x < 32 and 0 <= y < 32 and im.getpixel((x, y))[3] > 0


def bolas(im, lista, R=HUMO, contorno=True):
    """lista de (cx, cy, r): nube de bolas sombreadas con un contorno común."""
    pix = {}
    for cx, cy, r in lista:
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                d = math.hypot(dx, dy)
                if d <= r:
                    luz = (-dx - dy) / (r * 1.414 + 1e-6)
                    t = '1' if luz > 0.35 else '2' if luz > -0.3 else '3'
                    if r >= 2 and abs(dx + r * 0.4) < 0.8 and abs(dy + r * 0.4) < 0.8:
                        t = 'b'
                    pix[(x, y)] = t
    if contorno:
        for (x, y) in list(pix):
            for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + ddx, y + ddy)
                if q not in pix:
                    pon(im, q[0], q[1], R['o'])
    for (x, y), t in pix.items():
        pon(im, x, y, R.get(t, R['1']))


def estrella(im, cx, cy, largo, R, diag=True, nucleo=1):
    """rayos en cruz (y en aspa más cortos) con el centro blanco."""
    for k in range(8):
        if k % 2 and not diag:
            continue
        a = k * math.pi / 4
        L = largo if k % 2 == 0 else max(1, largo * 0.6)
        for s in range(1, int(L) + 1):
            c = R['b'] if s <= L * 0.35 else R['1'] if s <= L * 0.7 else R['2']
            pon(im, cx + round(math.cos(a) * s), cy + round(math.sin(a) * s), c)
    for y in range(-nucleo, nucleo + 1):
        for x in range(-nucleo, nucleo + 1):
            if abs(x) + abs(y) <= nucleo:
                pon(im, cx + x, cy + y, R['b'])


# ---------- 423 Fogonazo ----------
def fogonazo():
    cx, cy = 16, 16
    out = []
    for f in range(5):
        im = lienzo()
        if f == 0:
            bolas(im, [(cx, cy, 2.6)], FUEGO)
            estrella(im, cx, cy, 5, FUEGO, nucleo=1)
        elif f == 1:
            bolas(im, [(cx, cy, 3.8), (cx + 2, cy - 2, 2.5), (cx - 2, cy + 2, 2.4)], {**FUEGO, '1': FUEGO['1'], '2': FUEGO['2'], '3': FUEGO['3']})
            estrella(im, cx, cy, 8, FUEGO, nucleo=2)
        elif f == 2:
            bolas(im, [(cx - 2, cy - 1, 3.0), (cx + 2, cy + 1, 3.2), (cx + 1, cy - 3, 2.4)],
                  {'b': FUEGO['1'], '1': FUEGO['2'], '2': FUEGO['3'], '3': FUEGO['4'], 'o': FUEGO['o']})
            for k in range(6):  # chispas sueltas
                a = k * math.pi / 3 + 0.4
                pon(im, cx + math.cos(a) * 8, cy + math.sin(a) * 7, FUEGO['2'])
        elif f == 3:
            bolas(im, [(cx - 3, cy - 2, 2.6), (cx + 2, cy + 1, 2.8), (cx + 1, cy - 4, 2.0)], HUMO)
            pon(im, cx, cy, FUEGO['3'])
            pon(im, cx + 1, cy, FUEGO['4'])
            for k in range(5):
                a = k * 1.25 + 0.2
                pon(im, cx + math.cos(a) * 10, cy + math.sin(a) * 9, FUEGO['3'])
        else:
            for (x, y) in ((cx - 4, cy - 4), (cx + 3, cy - 1), (cx, cy - 6), (cx - 1, cy + 2), (cx + 5, cy - 5)):
                pon(im, x, y, HUMO['2'])
                pon(im, x + 1, y, HUMO['3'])
        out.append(im)
    return out


# ---------- 424 Impacto de bala ----------
def impacto():
    random.seed(424)
    cx, cy = 16, 17
    chispas = [(random.uniform(0, 2 * math.pi), random.uniform(0.8, 1.3)) for _ in range(9)]
    out = []
    for f in range(6):
        im = lienzo()
        # polvo de ceniza que se abre y cae
        if f >= 1:
            r = 1.6 + min(f, 3) * 0.5 - (0.6 if f == 4 else 0)
            sep = 1.5 + f * 1.5
            lista = [(cx + math.cos(a) * sep, cy + 1 + math.sin(a) * sep * 0.7 + f * 0.3, r * (0.9 if i % 2 else 1.0))
                     for i, a in enumerate((0.3, 2.2, 3.9, 5.3))]
            if f <= 4:
                bolas(im, lista, {'b': CENIZA['1'], **CENIZA})
            else:
                for (x, y, rr) in lista:  # se deshace en motas
                    for k in range(4):
                        pon(im, x + math.cos(k * 1.6) * rr, y + math.sin(k * 1.6) * rr, CENIZA['2'])
        # chispas grises: trazos que salen y se apagan
        if f <= 3:
            for a, v in chispas:
                d0, d1 = 1 + f * 3 * v, 3 + f * 3.5 * v
                for s in range(int(d0), int(d1) + 1):
                    c = (240, 240, 240) if f == 0 else (200, 200, 205) if s > d1 - 1.5 else (140, 140, 150)
                    pon(im, cx + math.cos(a) * s, cy + math.sin(a) * s * 0.8, c)
        if f == 0:
            estrella(im, cx, cy, 4, {'b': (255, 255, 255), '1': (230, 230, 230), '2': (170, 170, 180)}, nucleo=1)
        if f == 1:
            pon(im, cx, cy, (255, 255, 255))
        out.append(im)
    return out


# ---------- 425 Recarga dorada ----------
def recarga():
    cx, cy = 17, 15
    out = []
    random.seed(425)
    motas = [(random.randint(6, 26), random.randint(18, 30), random.randint(0, 3)) for _ in range(9)]
    for f in range(8):
        im = lienzo()
        # anillo dorado que se cierra en el suelo y sube
        if f <= 4:
            r = 11 - f * 1.6
            yy = cy + 9 - f * 2
            n = 28
            for k in range(n):
                t = 2 * math.pi * k / n + f * 0.4
                if (k + f) % 3 == 0:
                    continue
                pon(im, cx + r * math.cos(t), yy + r * 0.42 * math.sin(t), ORO['2'] if math.sin(t) > 0 else ORO['1'])
        # destello en estrella de cuatro puntas, en el centro, que gira y se apaga
        if 2 <= f <= 6:
            L = [0, 0, 4, 7, 9, 6, 3][f]
            diag = f in (3, 5)
            estrella(im, cx, cy - 2, L, ORO, diag=diag, nucleo=1 if f in (3, 4) else 0)
        # motas doradas que suben
        for (x, y, fase) in motas:
            t = f - fase
            if t < 0 or t > 5:
                continue
            Y = y - t * 2.5
            c = ORO['b'] if t <= 1 else ORO['1'] if t <= 3 else ORO['3']
            pon(im, x, Y, c)
            if t <= 3:
                pon(im, x, Y + 1, ORO['3'])
        out.append(im)
    return out


# ---------- 426 Encasquillado ----------
def encasquillado():
    cx, cy = 16, 18
    out = []
    plan = [
        [(cx, cy, 1.8)],
        [(cx - 1, cy, 2.4), (cx + 2, cy - 1, 2.0)],
        [(cx - 2, cy, 2.8), (cx + 2, cy - 2, 2.6), (cx + 1, cy + 2, 2.2)],
        [(cx - 3, cy - 1, 3.0), (cx + 2, cy - 3, 3.0), (cx + 2, cy + 2, 2.6), (cx - 1, cy - 5, 2.2)],
        [(cx - 4, cy - 3, 3.0), (cx + 3, cy - 5, 3.0), (cx + 3, cy + 0, 2.6), (cx - 1, cy - 8, 2.4)],
        [(cx - 5, cy - 6, 2.4), (cx + 4, cy - 8, 2.4), (cx + 4, cy - 3, 2.0), (cx - 1, cy - 11, 2.0)],
        [(cx - 6, cy - 9, 1.4), (cx + 5, cy - 11, 1.4), (cx + 5, cy - 6, 1.2), (cx - 1, cy - 14, 1.2)],
    ]
    for f, lista in enumerate(plan):
        im = lienzo()
        if f <= 5:
            bolas(im, lista, HUMO)
        else:
            for (x, y, r) in lista:
                pon(im, x, y, HUMO['2'])
                pon(im, x + 1, y, HUMO['3'])
                pon(im, x, y - 1, HUMO['1'])
        if f <= 1:  # chispa del cebo que no prende
            pon(im, cx + 4, cy - 3, FUEGO['1'])
            pon(im, cx + 5, cy - 4, FUEGO['3'])
            pon(im, cx + 3, cy - 4, FUEGO['3'])
        out.append(im)
    return out


# ---------- misiles: bala con estela ----------
# 28-oct: la bala dorada no se distinguía de la normal (las dos eran amarillo pálido). Ahora la normal es plomo y
# blanco (neutra) y la dorada es oro saturado, más gruesa (2 px también en diagonal), con contorno oscuro en la cabeza
# (se lee sobre suelo claro) y dos chispas.
def misil(R):
    imgs = []
    for k in range(9):
        dy, dx = k // 3 - 1, k % 3 - 1
        im = lienzo()
        cx, cy = 16, 16
        if (dx, dy) == (0, 0):
            pon(im, cx, cy, R['b'])
            for q in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                pon(im, cx + q[0], cy + q[1], R['2'])
            imgs.append(im)
            continue
        n = math.hypot(dx, dy)
        ux, uy = dx / n, dy / n
        cabeza = set()
        # cabeza (2 px de grosor) y estela que se adelgaza y se rompe hacia atrás
        for s in range(0, 13):
            x, y = cx + 3 * ux - ux * s, cy + 3 * uy - uy * s
            if s <= 1:
                c = R['b']
            elif s <= 4:
                c = R['1']
            elif s <= 8:
                c = R['2']
            else:
                if s % 2:
                    continue
                c = R['3']
            pon(im, x, y, c)
            if s <= 4:
                cabeza.add((int(round(x)), int(round(y))))
            if s <= 3 and not (dx and dy):  # grosor: un píxel al lado (perpendicular), solo en recto
                pon(im, x - uy, y + ux, R['2'] if s else R['1'])
                cabeza.add((int(round(x - uy)), int(round(y + ux))))
            elif dx and dy and s <= (4 if R.get('grueso') else 1):
                pon(im, x + dx, y, R['1'] if s <= 1 else R['2'])
                cabeza.add((int(round(x + dx)), int(round(y))))
        if R.get('o'):
            for (x, y) in list(cabeza):
                for q in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if not hay(im, x + q[0], y + q[1]):
                        pon(im, x + q[0], y + q[1], R['o'])
        if R.get('chispa'):
            pon(im, cx + 3 * ux - uy * 3, cy + 3 * uy + ux * 3, R['chispa'])
            pon(im, cx - 3 * ux + uy * 3, cy - 3 * uy - ux * 3, R['chispa'])
        imgs.append(im)
    return imgs


BALA = {'b': (255, 255, 255), '1': (222, 226, 232), '2': (164, 170, 180), '3': (112, 116, 126)}
BALA_ORO = {'b': (255, 248, 196), '1': (255, 206, 48), '2': (232, 160, 24), '3': (166, 104, 12), 'o': (84, 48, 4),
            'chispa': (255, 236, 120), 'grueso': True}


def guardar(cuadros, carpeta):
    carpeta.mkdir(parents=True, exist_ok=True)
    for p in carpeta.glob('*.png'):
        p.unlink()
    for i, im in enumerate(cuadros):
        im.save(carpeta / f'{i:02d}.png')


def guardar_misil(imgs, carpeta):
    carpeta.mkdir(parents=True, exist_ok=True)
    for i, im in enumerate(imgs):
        im.save(carpeta / f'{i}.png')


if __name__ == '__main__' and 'misiles' in sys.argv:
    guardar_misil(misil(BALA), RAIZ / 'misiles/122')
    guardar_misil(misil(BALA_ORO), RAIZ / 'misiles/123')
elif __name__ == '__main__':
    guardar(fogonazo(), RAIZ / 'efectos/423')
    guardar(impacto(), RAIZ / 'efectos/424')
    guardar(recarga(), RAIZ / 'efectos/425')
    guardar(encasquillado(), RAIZ / 'efectos/426')
    guardar_misil(misil(BALA), RAIZ / 'misiles/122')
    guardar_misil(misil(BALA_ORO), RAIZ / 'misiles/123')
