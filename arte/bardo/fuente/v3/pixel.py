"""Trovador v3 (27-oct): sombrero y laúd a mano, píxel a píxel por reglas, sobre el Ciudadano/Ciudadana de Tibia.
Estudio previo: sombreros de Tibia (tricornio del Pirata 151, sombrero del Bufón 273, Noble 132): ~13 px de ancho, se
apoyan en la mitad de arriba de la cabeza, la copa se inclina arriba-izquierda (la vertical de Tibia), 3-4 tonos con luz
arriba-izquierda y contorno oscuro de 1 px. Uso: python3 pixel.py ORIGEN(128|136 exportado) SALIDA VARIANTE(a|b|c)"""
import sys
from pathlib import Path
from PIL import Image

AMA, ROJ = (255, 255, 0, 255), (255, 0, 0, 255)
K = (24, 14, 8, 255)                       # contorno (marrón casi negro, como los de Tibia)
GR = [(236, 236, 236), (205, 205, 205), (163, 163, 163), (120, 120, 120), (84, 84, 84)]  # teñibles (claro → oscuro)
FIELTRO = [(150, 104, 62), (118, 78, 44), (88, 56, 30), (62, 38, 20), (44, 26, 14)]    # sin teñir (marrón)
PLUMA = [(236, 214, 170), (205, 170, 120), (160, 120, 80)]                              # pluma crema
PLUMA_R = [(214, 72, 46), (168, 36, 28), (118, 24, 20)]                                 # pluma roja
MAD = [(204, 140, 82), (164, 104, 56), (124, 74, 38), (88, 50, 26)]                     # madera del laúd
CUERDA = (226, 212, 176)
CORREA = (92, 56, 30)


def caja(m, cx, cy, color):
    xs, ys = [], []
    for y in range(64):
        for x in range(64):
            if m.getpixel((cx + x, cy + y)) == color:
                xs.append(x)
                ys.append(y)
    return (min(xs), min(ys), max(xs), max(ys)) if xs else None


def elipse(cx, cy, rx, ry):
    return {(x, y) for y in range(int(cy - ry) - 1, int(cy + ry) + 2) for x in range(int(cx - rx) - 1, int(cx + rx) + 2)
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1}


def contorno(px):
    return {(x + dx, y + dy) for (x, y) in px for dx in (-1, 0, 1) for dy in (-1, 0, 1)
            if (dx or dy) and (x + dx, y + dy) not in px}


def sombrero(d, ala=6.5, alto=4, rc=3.4, ladeo=0):
    """Píxeles del sombrero relativos al centro de la cabeza: {(x, y): tono 0-4 | 'b' cinta}. Ala elíptica vista desde
    arriba-delante; copa redonda que sube arriba-izquierda (1 px a la izquierda cada 2 de alto)."""
    px = {}
    ala_px = elipse(0, 0, ala, ala * 0.42)
    for (x, y) in ala_px:
        # luz del noroeste: más claro arriba-izquierda; el canto de delante (abajo) más oscuro
        t = 2 + (x / ala) * 1.2 + (y / (ala * 0.42)) * 1.3
        px[(x, y)] = max(0, min(4, round(t)))
    for h in range(alto + 1):
        cx, cy = -h * 0.5 + ladeo, -1 - h
        for (x, y) in elipse(cx, cy, rc * (1 - 0.08 * h), rc * 0.45):
            lado = (x + 0.5 - cx) / rc
            t = 1.5 + lado * 1.6 + (0.8 if h == 0 else 0) - (0.6 if h == alto else 0)
            px[(x, y)] = max(0, min(4, round(t)))
    # cinta: la fila más baja de la copa
    for (x, y) in elipse(0, -1, rc * 1.0, rc * 0.45):
        if (x, y - 1) in px and (x, y + 1) in px and y >= -1:
            px[(x, y)] = 'b'
    return px


def pluma(d, rc=3.4):
    """Pluma corta pegada a la cinta: nace en el costado de la copa y se tumba hacia atrás y un poco hacia arriba sobre
    el ala, gruesa en la base y fina en la punta (no sale como un garfio). Lado según la dirección (hacia la nuca)."""
    lado = {'S': 1, 'N': -1, 'E': -1, 'O': 1}[d]
    forma = [  # (dx, dy, tono): base gruesa pegada a la copa, punta que sube 2 px
        (0, 0, 1), (0, -1, 0), (1, 0, 1), (1, -1, 0), (2, -1, 0), (2, 0, 2), (3, -1, 0), (3, -2, 1), (4, -2, 1), (5, -3, 2),
    ]
    x0 = round(rc) - 1
    return {(lado * (x0 + dx), -2 + dy): t for dx, dy, t in forma}


def laud(d):
    """Laúd chico (caja 7×8, boca, mástil de 4 y clavijero) relativo al centro de la espalda; profundidad: delante/detrás."""
    px = {}
    caja_p = elipse(0, 0, 3.6, 4.2)
    for (x, y) in caja_p:
        t = 1 + (x / 3.6) * 1.2 + (y / 4.2) * 0.8
        px[(x, y)] = ('m', max(0, min(3, round(t))))
    for (x, y) in ((0, -1), (-1, -1), (0, -2)):
        if (x, y) in px:
            px[(x, y)] = ('k', 0)                     # boca
    for i in range(1, 5):                             # mástil arriba-izquierda (la vertical de Tibia)
        x, y = -1 - i // 2, -4 - i
        px[(x, y)] = ('m', 2)
        px[(x + 1, y)] = ('m', 3)
    px[(-4, -10)] = ('m', 1)
    px[(-3, -10)] = ('m', 2)
    px[(-4, -9)] = ('m', 2)
    return px


def pintar(base, masc, cx, cy, d, var, cuadro_montado):
    cab = caja(masc, cx, cy, AMA)
    cuerpo = caja(masc, cx, cy, ROJ)
    if not cab:
        return
    x0, y0, x1, y1 = cab
    hx, hy = cx + (x0 + x1 + 1) // 2, cy + y0 + 2   # el ala se apoya a media cabeza (enteros: sin huecos al redondear)
    put = lambda x, y, col, m: (base.putpixel((x, y), col), masc.putpixel((x, y), m))
    dentro = lambda x, y: cx <= x < cx + 64 and cy <= y < cy + 64
    # laúd (variantes a y c): detrás del cuerpo salvo de espaldas (N), donde va encima
    if var in ('a', 'c') and cuerpo:
        bx0, by0, bx1, by1 = cuerpo
        off = {'N': (0.5, 0.42), 'S': (0.45, 0.3), 'E': (-0.05, 0.4), 'O': (1.05, 0.4)}[d]
        lx = cx + bx0 + round((bx1 - bx0) * off[0])
        ly = cy + by0 + round((by1 - by0) * off[1])
        lp = laud(d)
        pix = {(lx + x, ly + y): v for (x, y), v in lp.items()}
        borde = contorno(set(pix))
        for (x, y) in list(pix) + list(borde):
            if not dentro(x, y):
                continue
            if d != 'N' and base.getpixel((x, y))[3]:
                continue                               # detrás del cuerpo
            if (x, y) in pix:
                k, t = pix[(x, y)]
                put(x, y, K if k == 'k' else MAD[t] + (255,), (0, 0, 0, 0))
            else:
                put(x, y, K, (0, 0, 0, 0))
        # correa en el pecho (de frente y de lado)
        if d in ('S', 'E', 'O'):
            for i in range(0, 9):
                x = round(cx + bx0 + (bx1 - bx0) * (0.75 - i * 0.07))
                y = round(cy + by0 + 1 + i)
                if dentro(x, y) and masc.getpixel((x, y)) == ROJ:
                    put(x, y, CORREA + (255,), (0, 0, 0, 0))
    # sombrero (todas): teñible con el color de la cabeza (a, c) o fieltro marrón (b)
    tens = var != 'b'
    s = sombrero(d, ala=6.2 if var != 'c' else 5.6, alto=4 if var != 'c' else 3)
    pl = pluma(d)
    sp = {(round(hx + x), round(hy + y)): v for (x, y), v in s.items()}
    pp = {(round(hx + x), round(hy + y)): v for (x, y), v in pl.items()}
    todo = set(sp) | set(pp)
    for (x, y) in contorno(todo):
        if dentro(x, y):
            put(x, y, K, AMA if tens and (x, y) not in pp else (0, 0, 0, 0))
    for (x, y), v in sp.items():
        if not dentro(x, y):
            continue
        if v == 'b':  # cinta de cuero sin teñir: separa el sombrero del pelo (los dos llevan el color de la cabeza)
            put(x, y, (FIELTRO[3] if tens else (150, 40, 32)) + (255,), (0, 0, 0, 0))
            continue
        col = (GR[v] if tens else FIELTRO[v]) + (255,)
        put(x, y, col, AMA if tens else (0, 0, 0, 0))
    ramp = PLUMA_R if var == 'c' else PLUMA
    for (x, y), v in pp.items():
        if dentro(x, y):
            put(x, y, ramp[v] + (255,), (0, 0, 0, 0))


def componer(origen, salida, var):
    salida.mkdir(parents=True, exist_ok=True)
    for nb, nm in (('base', 'mascara'), ('montado', 'montado_mascara')):
        base = Image.open(origen / f'{nb}.png').convert('RGBA')
        masc = Image.open(origen / f'{nm}.png').convert('RGBA')
        for r, d in enumerate('NESO'):
            for c in range(9):
                pintar(base, masc, c * 64, r * 64, d, var, nb == 'montado')
        base.save(salida / f'{nb}.png')
        masc.save(salida / f'{nm}.png')


if __name__ == '__main__':
    componer(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
