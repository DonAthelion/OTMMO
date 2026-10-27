"""Compone el trovador/trovadora sobre las láminas del Ciudadano/Ciudadana de Tibia.
uso: python3 componer.py <origen tibia 128|136> <salida dir>"""
import sys
import math
from pathlib import Path
from PIL import Image
import bardo3d as B3

G = [48, 68, 95, 128, 161, 189, 218, 242]
GRIS = [(g, g, g) for g in G]
ROJO = [(63, 3, 3), (119, 24, 26), (157, 8, 13), (202, 61, 34), (236, 133, 87)]
MADERA = [(46, 25, 2), (74, 42, 23), (115, 61, 36), (159, 93, 56), (194, 129, 85), (222, 181, 137)]
ORO = [(144, 94, 28), (234, 144, 40), (255, 215, 98), (255, 243, 121)]
CONTORNO = (6, 2, 1)
OSCURO = (28, 15, 8)
AMA, ROJ, VER, AZU = (255, 255, 0, 255), (255, 0, 0, 255), (0, 255, 0, 255), (0, 0, 255, 255)

MAT = {  # material: (rampa, ganancia, sesgo, teñible)
    'ala': (GRIS, 1.0, -0.2, True),
    'ala_abajo': (GRIS, 0.6, -1.2, True),
    'copa': (GRIS, 1.1, -0.6, True),
    'cinta': (GRIS, 0.4, -3.2, True),
    'pluma': (ROJO, 0.9, -0.3, False),
    'pluma_cana': (ROJO, 0.9, 0.4, False),
    'caja': (MADERA, 1.0, -0.3, False),
    'caja2': (MADERA, 1.0, -1.5, False),
    'tapa': (MADERA, 0.5, 1.0, False),
    'mastil': (MADERA, 0.8, -0.6, False),
    'clavijero': (MADERA, 0.8, -0.4, False),
    'oro': (MADERA, 0.6, 1.5, False),
}


def color(mat, luz):
    ramp, gan, ses, _ = MAT[mat]
    n = len(ramp)
    i = round((luz * 0.5 + 0.5) * (n - 1) * gan + ses + (n - 1) * (1 - gan) / 2)
    return max(0, min(n - 1, i))


def rasterizar(puntos, ox, oy):
    """-> dict (x,y) -> (prof, mat, idx)"""
    zb = {}
    for sx, sy, prof, mat, luz, cara in puntos:
        x, y = int(round(sx + ox)), int(round(sy + oy))
        pr = prof + 0.02 * cara
        if (x, y) not in zb or pr > zb[(x, y)][0]:
            zb[(x, y)] = (pr, mat, color(mat, luz))
    # líneas interiores: donde el vecino está bastante más cerca, oscurecer
    out = {}
    for (x, y), (pr, mat, i) in zb.items():
        borde = False
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            v = zb.get((x + dx, y + dy))
            if v and v[0] - pr > 2.2 and MAT[v[1]][0] is MAT[mat][0]:
                borde = True
            if v and MAT[v[1]][0] is not MAT[mat][0] and v[0] > pr:
                borde = True
        out[(x, y)] = (pr, mat, 0 if borde else i)
    return out


def contorno(pix):
    c = set()
    for (x, y) in pix:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in pix:
                c.add(q)
    return c


def rgb(mat, i):
    return MAT[mat][0][i]


# centro de la cabeza respecto a la esquina sup-izq de la caja amarilla (Ciudadano en reposo)
CENTRO = {'N': (5.5, 6.0), 'E': (4.5, 5.5), 'S': (5.5, 4.5), 'O': (6.0, 5.5)}
# ajuste fino del sombrero (pantalla) por dirección
AJ_SOMB = {'N': (0, 0), 'E': (0, 0), 'S': (0, 0), 'O': (0, 0)}
CAPA_LAUD = {'N': 'delante', 'E': 'delante', 'S': 'detras', 'O': 'delante'}


def caja_amarilla(m, cx, cy):
    xs, ys = [], []
    for y in range(64):
        for x in range(64):
            if m.getpixel((cx + x, cy + y)) == AMA:
                xs.append(x)
                ys.append(y)
    return (min(xs), min(ys)) if xs else None


def piezas(d, prm):
    s = B3.sombrero(d, **prm.get('sombrero', {}))
    l = B3.laud(d, **prm.get('laud', {}))
    return s, l


import sombrero2d as S2

ANCLA_S = {'S': (5, 2), 'N': (5, 2), 'E': (4, 2), 'O': (6, 2)}
PLUMA = {
    'S': [(-6, -2), (-14, -12), (-4, -17)],
    'N': [(6, -2), (14, -12), (4, -17)],
    'E': [(-4, -4), (-13, -14), (-15, -3)],
    'O': [(3, -6), (12, -15), (15, -3)],
}
PLUMA_C = {'l': (202, 61, 34), 'm': (157, 8, 13), 'd': (119, 24, 26)}


def trazo(pts, pasos=8):
    out = []
    for (a, b) in zip(pts, pts[1:]):
        for k in range(pasos):
            t = k / pasos
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    out.append(pts[-1])
    return out


def pieza_sombrero(d, prm):
    G = {i + 1: (g, g, g) for i, g in enumerate([242, 218, 189, 161, 128, 95, 68, 48])}
    pix = {}
    for (x, y), (t, parte) in S2.sombrero(**prm.get('sombrero2d', {})).items():
        pix[(x, y)] = (G[max(1, t - 1) if t <= 5 else t], True)
    for q in contorno(pix):
        pix[q] = (CONTORNO, True)
    # pluma: curva de Bézier con grosor que crece y se afina; luz arriba-izq, sombra abajo-der
    k = prm.get('pluma_escala', 1.0)  # 27-oct: pluma más corta (0,6) para que no se lea como pieza suelta
    P0, P1, P2 = [(px * k, py * k) for px, py in PLUMA[d]]
    pl = {}
    cen = set()
    N = 80
    for i in range(N + 1):
        t = i / N
        x = (1 - t) ** 2 * P0[0] + 2 * (1 - t) * t * P1[0] + t * t * P2[0]
        y = (1 - t) ** 2 * P0[1] + 2 * (1 - t) * t * P1[1] + t * t * P2[1]
        tx = 2 * (1 - t) * (P1[0] - P0[0]) + 2 * t * (P2[0] - P1[0])
        ty = 2 * (1 - t) * (P1[1] - P0[1]) + 2 * t * (P2[1] - P1[1])
        n = (tx * tx + ty * ty) ** 0.5 or 1
        nx, ny = -ty / n, tx / n
        w = (0.15 + 0.75 * math.sin(math.pi * min(1.0, t ** 0.7))) * prm.get('pluma_ancho', 1.0)
        for k in range(-8, 9):
            s = k / 8 * w
            X, Y = int(round(x + nx * s)), int(round(y + ny * s))
            pl[(X, Y)] = 'm'
        cen.add((int(round(x)), int(round(y))))
    for (x, y) in list(pl):
        arriba = (x, y - 1) not in pl or (x - 1, y) not in pl
        abajo = (x, y + 1) not in pl or (x + 1, y) not in pl
        if arriba and not abajo:
            pl[(x, y)] = 'l'
        elif abajo and not arriba:
            pl[(x, y)] = 'd'
    for q in cen:
        if pl.get(q) == 'm':
            pl[q] = 'l'
    for q in contorno(pl):
        if q not in pix or pix[q][0] == CONTORNO:
            pix[q] = (CONTORNO, False)
        else:
            pix[q] = (CONTORNO, True)
    for q, v in pl.items():
        pix[q] = (PLUMA_C[v], False)
    return pix


CUELLO = {'S': (8, 11), 'N': (9, 11), 'E': (7, 10), 'O': (10, 10)}
CAPA_R = {'S': (6.0, 7.0), 'N': (6.5, 7.5), 'E': (5.5, 6.0), 'O': (6.0, 6.5)}
GR = [242, 218, 189, 161, 128, 95, 68, 48]


def gris_idx(v):
    return min(range(8), key=lambda i: abs(GR[i] - v))


def capa_corta(base, masc, cx, cy, d, ancla, dentro):
    nx, ny = cx + ancla[0] + CUELLO[d][0], cy + ancla[1] + CUELLO[d][1]
    A, Bq = CAPA_R[d]
    ux, uy = 0.6, 0.8
    dentro_capa = set()
    for y in range(ny - 12, ny + 14):
        for x in range(nx - 12, nx + 14):
            if not dentro(x, y):
                continue
            px = base.getpixel((x, y))
            if not px[3] or masc.getpixel((x, y)) != ROJ:
                continue
            al = (x - nx) * ux + (y - ny) * uy
            ac = -(x - nx) * uy + (y - ny) * ux
            if (al / A) ** 2 + (ac / Bq) ** 2 <= 1.0 and al > -4:
                dentro_capa.add((x, y))
    for (x, y) in dentro_capa:
        p = base.getpixel((x, y))
        if p[:3] == CONTORNO or p[0] < 40:
            masc.putpixel((x, y), ROJ)
            continue
        i = gris_idx(p[0])
        borde = any((x + dx, y + dy) not in dentro_capa and dentro(x + dx, y + dy)
                    and base.getpixel((x + dx, y + dy))[3] and masc.getpixel((x + dx, y + dy)) == ROJ
                    for dx, dy in ((1, 0), (0, 1), (1, 1)))
        if borde:
            i = 7
        else:
            i = max(1, min(6, i + 1))
        base.putpixel((x, y), (GR[i],) * 3 + (255,))
        masc.putpixel((x, y), ROJ)


def pintar(base, masc, cx, cy, d, ancla, cache, prm):
    hx = cx + ancla[0] + CENTRO[d][0] + AJ_SOMB[d][0]
    hy = cy + ancla[1] + CENTRO[d][1] + AJ_SOMB[d][1]
    s, l = cache[d]
    celda = (cx, cy, cx + 64, cy + 64)

    def dentro(x, y):
        return celda[0] <= x < celda[2] and celda[1] <= y < celda[3]

    capa_corta(base, masc, cx, cy, d, ancla, dentro)
    # 1) laúd
    lp = rasterizar(l, hx, hy)
    lc = contorno(lp)
    detras = CAPA_LAUD[d] == 'detras'
    for (x, y) in list(lp) + list(lc):
        if not dentro(x, y):
            continue
        if detras and base.getpixel((x, y))[3]:
            continue
        if (x, y) in lp:
            _, mat, i = lp[(x, y)]
            base.putpixel((x, y), rgb(mat, i) + (255,))
        else:
            base.putpixel((x, y), CONTORNO + (255,))
        masc.putpixel((x, y), (0, 0, 0, 0))
    # 2) correa por delante (vistas de frente y de lado)
    if d in ('S', 'E', 'O'):
        pts = B3.correa(d)
        for (a, b) in zip(pts, pts[1:]):
            n = 12
            for k in range(n + 1):
                t = k / n
                x = int(round(a[0] + (b[0] - a[0]) * t + hx))
                y = int(round(a[1] + (b[1] - a[1]) * t + hy))
                if dentro(x, y) and base.getpixel((x, y))[3] and masc.getpixel((x, y)) == ROJ \
                        and sum(base.getpixel((x, y))[:3]) > 150:
                    base.putpixel((x, y), (74, 42, 23, 255))
                    masc.putpixel((x, y), (0, 0, 0, 0))
    # 3) sombrero y pluma, siempre delante
    ax = cx + ancla[0] + ANCLA_S[d][0]
    ay = cy + ancla[1] + ANCLA_S[d][1]
    for (x, y), (col, teñ) in cache['somb_' + d].items():
        X, Y = x + ax, y + ay
        if dentro(X, Y):
            base.putpixel((X, Y), col + (255,))
            masc.putpixel((X, Y), AMA if teñ else (0, 0, 0, 0))

def componer(origen, salida, prm):
    salida.mkdir(parents=True, exist_ok=True)
    cache = {d: piezas(d, prm) for d in 'NESO'}
    for d in 'NESO':
        cache['somb_' + d] = pieza_sombrero(d, prm)
    for nb, nm in (('base', 'mascara'), ('montado', 'montado_mascara')):
        base = Image.open(origen / f'{nb}.png').convert('RGBA')
        masc = Image.open(origen / f'{nm}.png').convert('RGBA')
        for r, d in enumerate('NESO'):
            for c in range(9):
                cx, cy = c * 64, r * 64
                a = caja_amarilla(masc, cx, cy)
                if a is None:
                    continue
                pintar(base, masc, cx, cy, d, a, cache, prm)
        base.save(salida / f'{nb}.png')
        masc.save(salida / f'{nm}.png')


if __name__ == '__main__':
    import json
    prm = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
    componer(Path(sys.argv[1]), Path(sys.argv[2]), prm)
