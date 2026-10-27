"""Compone el pistolero/pistolera sobre las láminas del Ciudadano/Ciudadana de Tibia (128/136).

uso: python3 pistolero.py <origen tibia 128|136> <salida dir> [hombre|mujer]

Encima del cuerpo, los pasos y la pose montada de Tibia se dibuja, anclado a la caja amarilla
de la cabeza de cada cuadro:
  - sombrero de forajido de ala ancha (grises, máscara amarilla: color de CABEZA);
  - guardapolvo largo: los muslos pasan a ser faldones del abrigo (máscara roja: color de CUERPO),
    con el hueco entre las piernas rellenado y una abertura central;
  - bandolera de cuero con cartuchos de latón (sin teñir);
  - rifle a la espalda (modelo 3D proyectado con la oblicua de Tibia; madera y hierro, sin teñir).
"""
import math
import sys
from pathlib import Path

from PIL import Image

AMA, ROJ, VER, AZU = (255, 255, 0, 255), (255, 0, 0, 255), (0, 255, 0, 255), (0, 0, 255, 255)
VACIO = (0, 0, 0, 0)
CONTORNO = (6, 2, 1)
GR = [242, 218, 189, 161, 128, 95, 68, 48]          # grises de Tibia (claro -> oscuro)
CUERO = [(28, 15, 8), (52, 30, 14), (74, 42, 23), (104, 60, 32), (134, 82, 46)]
LATON = [(96, 62, 18), (170, 118, 12), (236, 196, 40), (255, 240, 150)]
MADERA = [(46, 25, 2), (74, 42, 23), (115, 61, 36), (159, 93, 56), (194, 129, 85)]
HIERRO = [(30, 30, 34), (58, 58, 64), (92, 92, 100), (138, 138, 148), (190, 190, 200)]

# ---------------- proyección oblicua de Tibia (la de bardo3d.py) ----------------
EX = (1.0, 0.0)
EY = (0.35, 0.60)
EZ = (-0.65, -0.85)
D = (0.154, 1.417, 1.0)
_L = (-0.55, 0.15, 1.0)
_n = math.sqrt(sum(c * c for c in _L))
LUZ = tuple(c / _n for c in _L)
DIRS = {'N': ((0, -1, 0), (1, 0, 0)), 'E': ((1, 0, 0), (0, 1, 0)),
        'S': ((0, 1, 0), (-1, 0, 0)), 'O': ((-1, 0, 0), (0, -1, 0))}


def add(*v):
    return tuple(sum(c) for c in zip(*v))


def mul(v, k):
    return tuple(c * k for c in v)


def norm(v):
    n = math.sqrt(sum(c * c for c in v)) or 1
    return tuple(c / n for c in v)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def proy(p):
    return (p[0] * EX[0] + p[1] * EY[0] + p[2] * EZ[0], p[0] * EX[1] + p[1] * EY[1] + p[2] * EZ[1])


# ---------------- sombrero de forajido (2D, como sombrero2d.py del Bardo) ----------------
def en_elipse(x, y, cx, cy, a, b):
    return ((x - cx) / a) ** 2 + ((y - cy) / b) ** 2 <= 1.0


def sombrero(a_ala=8.9, b_ala=3.6, a_copa=4.0, b_copa=2.1, alto=(-2.6, -4.6), rizo=1.7):
    """dict (x, y) -> tono 1..8 (1 claro). Origen = centro de la base de la copa."""
    pix = {}
    tx, ty = alto
    for y in range(-14, 9):
        for x in range(-14, 14):
            px, py = x + 0.5, y + 0.5
            t_hit = None
            for k in range(41):
                t = k / 40
                esc = 1 - 0.16 * t
                if en_elipse(px, py, tx * t, ty * t, a_copa * esc, b_copa * esc):
                    t_hit = t if t_hit is None else max(t_hit, t)
            if t_hit is not None:
                ex = px - tx * t_hit
                lat = ex / a_copa
                tapa = en_elipse(px, py, tx, ty, a_copa * 0.84 * 0.8, b_copa * 0.84 * 0.8)
                if tapa:
                    # copa pellizcada: una hendidura que corre de delante a atrás
                    tono = 2 if lat < -0.25 else 3
                    if abs(lat + 0.05) < 0.2:
                        tono = 5
                else:
                    tono = 2 if lat < -0.5 else 3 if lat < 0.05 else 4 if lat < 0.55 else 6
                    if t_hit < 0.26:
                        tono = 7 if lat < 0.35 else 8   # cinta
                pix[(x, y)] = (tono, 'copa')
                continue
            nx = px / a_ala
            dy = 0.0
            if abs(nx) > 0.58:  # los dos lados del ala se rizan hacia arriba
                dy = -rizo * ((abs(nx) - 0.58) / 0.42) ** 1.4
            if en_elipse(px, py - dy, 0.0, 0.7, a_ala, b_ala):
                r = ((px / a_ala) ** 2 + ((py - dy - 0.7) / b_ala) ** 2) ** 0.5
                arriba = (py - dy - 0.7) < 0
                if r > 0.76:
                    tono = 2 if arriba and px < 2 else 6 if not arriba and px > -3 else 4
                    if abs(nx) > 0.8 and arriba:
                        tono = 3  # canto del rizo, a la luz
                else:
                    tono = 3 if px < -1 else 4
                pix[(x, y)] = (tono, 'ala')
    # sombra de la copa sobre el ala
    for (x, y), (t, p) in list(pix.items()):
        if p == 'ala':
            if pix.get((x, y - 1), (0, ''))[1] == 'copa' or pix.get((x - 1, y), (0, ''))[1] == 'copa':
                pix[(x, y)] = (6, 'ala')
            elif pix.get((x + 1, y), (0, ''))[1] == 'copa' or pix.get((x, y + 1), (0, ''))[1] == 'copa':
                pix[(x, y)] = (7, 'ala')
    return pix


def contorno(pix):
    c = set()
    for (x, y) in pix:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in pix:
                c.add(q)
    return c


def pieza_sombrero(prm):
    G = {i + 1: (g, g, g) for i, g in enumerate(GR)}
    pix = {q: G[t] for q, (t, _) in sombrero(**prm).items()}
    for q in contorno(pix):
        pix[q] = CONTORNO
    return pix


# ---------------- rifle a la espalda (3D) ----------------
def rifle(d, centro=(-3.0, 0.0, -9.0), incl=1.4, largo=21.0):
    """Lista de (sx, sy, prof, color) relativa al centro de la cabeza."""
    f, r = DIRS[d]
    o = mul(f, -1)
    a = norm(add((0, 0, 1), mul(r, -incl)))      # eje: la boca asoma sobre el hombro izquierdo
    b = norm(cross(o, a))
    c = add(mul(f, centro[0]), mul(r, centro[1]), (0, 0, centro[2]))
    out = []

    def seccion(u, rad, ramp, pasos=10):
        for j in range(pasos * 3):
            t = 2 * math.pi * j / (pasos * 3)
            n = add(mul(b, math.cos(t)), mul(o, math.sin(t)))
            p = add(c, mul(a, u), mul(n, rad))
            lz = dot(norm(n), LUZ)
            i = max(0, min(len(ramp) - 1, round((lz * 0.5 + 0.5) * (len(ramp) - 1) + 0.2)))
            sx, sy = proy(p)
            out.append((sx, sy, dot(p, D), ramp[i]))

    L0 = -largo * 0.42
    for k in range(int(largo * 6) + 1):
        u = L0 + k / 6
        s = u - L0
        if s < 5.5:        # culata, ancha abajo
            rad = 1.55 - 0.12 * s if s > 0.6 else 1.2
            seccion(u, rad, MADERA)
        elif s < 7.2:      # llave de chispa
            seccion(u, 0.95, HIERRO)
            if 6.0 < s < 6.6:
                seccion(u, 1.25, LATON)
        elif s < 11.5:     # caja de madera con el cañón encima
            seccion(u, 0.85, MADERA)
            if 9.0 < s < 9.4:
                seccion(u, 1.0, LATON)   # abrazadera
        else:              # cañón
            seccion(u, 0.55, HIERRO)
    return out


def rasterizar(puntos, ox, oy):
    zb = {}
    for sx, sy, prof, col in puntos:
        q = (int(round(sx + ox)), int(round(sy + oy)))
        if q not in zb or prof > zb[q][0]:
            zb[q] = (prof, col)
    return {q: v[1] for q, v in zb.items()}


# ---------------- análisis del cuadro ----------------
def caja(m, cx, cy, col):
    xs, ys = [], []
    for y in range(64):
        for x in range(64):
            if m.getpixel((cx + x, cy + y)) == col:
                xs.append(x)
                ys.append(y)
    return (min(xs), min(ys), max(xs), max(ys)) if xs else None


def centroide(m, cx, cy, col):
    sx = sy = n = 0
    for y in range(64):
        for x in range(64):
            if m.getpixel((cx + x, cy + y)) == col:
                sx += x
                sy += y
                n += 1
    return (sx / n, sy / n) if n else None


def gris_idx(v):
    return min(range(8), key=lambda i: abs(GR[i] - v))


# ---------------- guardapolvo ----------------
def guardapolvo(base, masc, cx, cy, d, largo):
    """Los muslos (verde) se vuelven faldón del abrigo (rojo) hasta `largo` del tramo pierna."""
    cab = centroide(masc, cx, cy, AMA)
    pie = centroide(masc, cx, cy, AZU)
    if not cab or not pie:
        return
    ux, uy = pie[0] - cab[0], pie[1] - cab[1]
    n = math.hypot(ux, uy)
    ux, uy = ux / n, uy / n
    piernas = [(x, y) for y in range(64) for x in range(64) if masc.getpixel((cx + x, cy + y)) == VER]
    pies = [(x, y) for y in range(64) for x in range(64) if masc.getpixel((cx + x, cy + y)) == AZU]
    if not piernas:
        return
    pr = lambda q: q[0] * ux + q[1] * uy
    p0 = min(pr(q) for q in piernas)
    p1 = min(pr(q) for q in pies) if pies else max(pr(q) for q in piernas)
    lim = p0 + largo * (p1 - p0)
    faldon = {q for q in piernas if pr(q) <= lim}
    # rellenar el hueco entre las dos piernas dentro de la zona del faldón (por filas y por columnas)
    relleno = set()
    for eje in (0, 1):
        lineas = {}
        for q in faldon:
            lineas.setdefault(q[1 - eje], []).append(q[eje])
        for k, vs in lineas.items():
            vs.sort()
            for a, b in zip(vs, vs[1:]):
                if 1 < b - a <= 6:
                    for v in range(a + 1, b):
                        q = (v, k) if eje == 0 else (k, v)
                        if pr(q) <= lim and masc.getpixel((cx + q[0], cy + q[1])) != ROJ:
                            relleno.add(q)
    todo = faldon | relleno
    # el faldón cae un píxel más ancho por fuera (vuelo del abrigo) en el borde del dobladillo
    for (x, y) in list(todo):
        base.putpixel((cx + x, cy + y), base.getpixel((cx + x, cy + y)))
    for q in todo:
        X, Y = cx + q[0], cy + q[1]
        p = base.getpixel((X, Y))
        if q in relleno:
            base.putpixel((X, Y), (GR[6],) * 3 + (255,))   # sombra entre los faldones
        elif p[:3] == CONTORNO or p[0] < 40:
            pass
        else:
            i = gris_idx(p[0])
            base.putpixel((X, Y), (GR[max(1, min(6, i))],) * 3 + (255,))
        masc.putpixel((X, Y), ROJ)
    # dobladillo: la última franja del faldón, oscura, y contorno donde toca la pierna
    for q in todo:
        if pr(q) > lim - 1.0:
            X, Y = cx + q[0], cy + q[1]
            p = base.getpixel((X, Y))
            if p[:3] != CONTORNO:
                base.putpixel((X, Y), (GR[6],) * 3 + (255,))
    for q in todo:
        for dx, dy in ((1, 0), (0, 1), (1, 1), (-1, 1), (1, -1)):
            v = (q[0] + dx, q[1] + dy)
            if v in todo or not (0 <= v[0] < 64 and 0 <= v[1] < 64):
                continue
            mv = masc.getpixel((cx + v[0], cy + v[1]))
            if mv == VER and pr(v) > lim - 0.5:
                base.putpixel((cx + v[0], cy + v[1]), CONTORNO + (255,))
    # contorno exterior del relleno (si da a vacío)
    for q in relleno:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            v = (q[0] + dx, q[1] + dy)
            if 0 <= v[0] < 64 and 0 <= v[1] < 64 and not base.getpixel((cx + v[0], cy + v[1]))[3]:
                base.putpixel((cx + v[0], cy + v[1]), CONTORNO + (255,))
                masc.putpixel((cx + v[0], cy + v[1]), ROJ)


# ---------------- bandolera ----------------
BANDOLERA = {  # puntos de pantalla relativos a la esquina de la caja amarilla (reposo); None = no se ve
    'S': [(16, 6), (13, 10), (10, 14), (8, 17)],
    'N': [(1, 7), (5, 11), (9, 15), (12, 18)],
    'E': [(10, 4), (10, 9), (11, 14), (12, 18)],
    'O': [(4, 5), (6, 10), (8, 15), (9, 19)],
}


def linea(pts, paso=0.25):
    out = []
    for (a, b) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / paso))
        for k in range(n):
            t = k / n
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    out.append(pts[-1])
    return out


def bandolera(base, masc, cx, cy, d, ancla, prm):
    pts = prm.get('bandolera', BANDOLERA)[d]
    if not pts:
        return
    ax, ay = cx + ancla[0], cy + ancla[1]
    vistos = []
    for (x, y) in linea(pts):
        q = (int(round(x + ax)), int(round(y + ay)))
        if q not in vistos:
            vistos.append(q)
    for k, (X, Y) in enumerate(vistos):
        for dx, dy, cara in ((0, 0, 'm'), (1, 0, 'b')):
            P = (X + dx, Y + dy)
            if not (cx <= P[0] < cx + 64 and cy <= P[1] < cy + 64):
                continue
            if masc.getpixel(P) != ROJ:
                continue
            p = base.getpixel(P)
            if p[:3] == CONTORNO:
                continue
            if cara == 'm':
                col = (LATON[2] if k % 4 == 0 else LATON[1]) if k % 2 == 0 else CUERO[1]
            else:
                col = CUERO[0]
            base.putpixel(P, col + (255,))
            masc.putpixel(P, VACIO)


# ---------------- pistoleras (funda con la culata de la pistola asomando) ----------------
FUNDA = [
    "oo....",
    "oGGo..",
    "oGMLo.",
    ".oLLLo",
    "..oLlo",
    "...oo.",
]
FUNDA_C = {'G': MADERA[3], 'M': HIERRO[3], 'L': CUERO[3], 'l': CUERO[1], 'o': CONTORNO}
FUNDAS = {'S': [(17, 18)], 'E': [(21, 15)], 'O': [(24, 14)], 'N': [(25, 16), (13, 17)]}


def fundas(base, masc, cx, cy, d, ancla, prm):
    for (fx, fy) in prm.get('fundas', FUNDAS)[d]:
        for j, fila in enumerate(FUNDA):
            for i, ch in enumerate(fila):
                if ch == '.':
                    continue
                P = (cx + ancla[0] + fx + i, cy + ancla[1] + fy + j)
                if not (cx <= P[0] < cx + 64 and cy <= P[1] < cy + 64):
                    continue
                if not base.getpixel(P)[3]:
                    continue  # la funda no agranda la silueta
                base.putpixel(P, FUNDA_C[ch] + (255,))
                masc.putpixel(P, VACIO)


# ---------------- composición ----------------
CENTRO = {'N': (5.5, 6.0), 'E': (4.5, 5.5), 'S': (5.5, 4.5), 'O': (6.0, 5.5)}
ANCLA_S = {'S': (6, 3), 'N': (6, 3), 'E': (5, 3), 'O': (6, 3)}
RIFLE_DELANTE = {'N': True, 'E': False, 'S': False, 'O': False}


def pintar(base, masc, cx, cy, d, ancla, cache, prm):
    celda = (cx, cy, cx + 64, cy + 64)

    def dentro(x, y):
        return celda[0] <= x < celda[2] and celda[1] <= y < celda[3]

    guardapolvo(base, masc, cx, cy, d, prm.get('largo', 0.78))
    bandolera(base, masc, cx, cy, d, ancla, prm)
    fundas(base, masc, cx, cy, d, ancla, prm)
    # rifle
    hx = cx + ancla[0] + CENTRO[d][0]
    hy = cy + ancla[1] + CENTRO[d][1]
    rp = cache['rifle_' + d]
    rp = {(x + int(round(hx)), y + int(round(hy))): c for (x, y), c in rp.items()}
    rc = contorno(rp)
    for q in list(rp) + list(rc):
        if not dentro(*q):
            continue
        if not RIFLE_DELANTE[d] and base.getpixel(q)[3]:
            continue
        base.putpixel(q, (rp[q] if q in rp else CONTORNO) + (255,))
        masc.putpixel(q, VACIO)
    # sombrero, siempre delante
    ax = cx + ancla[0] + ANCLA_S[d][0]
    ay = cy + ancla[1] + ANCLA_S[d][1]
    for (x, y), col in cache['somb'].items():
        X, Y = x + ax, y + ay
        if dentro(X, Y):
            base.putpixel((X, Y), col + (255,))
            masc.putpixel((X, Y), AMA)


def componer(origen, salida, prm):
    salida.mkdir(parents=True, exist_ok=True)
    # «sombrero»: false = sin sombrero (28-oct: el sombrero lo pone después arte/bardo/fuente/capa_sombrero.py, de PixelLab)
    cache = {'somb': {} if prm.get('sombrero') is False else pieza_sombrero(prm.get('sombrero', {}))}
    for d in 'NESO':
        cache['rifle_' + d] = rasterizar(rifle(d, **prm.get('rifle', {})), 0, 0)
    for nb, nm in (('base', 'mascara'), ('montado', 'montado_mascara')):
        base = Image.open(origen / f'{nb}.png').convert('RGBA')
        masc = Image.open(origen / f'{nm}.png').convert('RGBA')
        for r, d in enumerate('NESO'):
            for c in range(9):
                cx, cy = c * 64, r * 64
                a = caja(masc, cx, cy, AMA)
                if a is None:
                    continue
                pintar(base, masc, cx, cy, d, a[:2], cache, dict(prm, largo=prm.get('largo', 0.78) if nb == 'base' else 0.3))
        # alfa binario y máscara exacta: sin alfa en la base, nada en la máscara
        for y in range(base.height):
            for x in range(base.width):
                p = base.getpixel((x, y))
                if p[3] and p[3] < 255:
                    base.putpixel((x, y), p[:3] + (255,) if p[3] >= 128 else VACIO)
                if not base.getpixel((x, y))[3]:
                    masc.putpixel((x, y), VACIO)
                else:
                    q = masc.getpixel((x, y))
                    if q[3] and q[3] < 255:
                        masc.putpixel((x, y), q[:3] + (255,))
        base.save(salida / f'{nb}.png')
        masc.save(salida / f'{nm}.png')


if __name__ == '__main__':
    import json
    prm = json.loads(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].startswith('{') else {}
    componer(Path(sys.argv[1]), Path(sys.argv[2]), prm)
