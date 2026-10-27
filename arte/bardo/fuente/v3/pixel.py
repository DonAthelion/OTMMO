"""Trovador v3 (27-oct): sombrero y laúd a mano, píxel a píxel por reglas, sobre el Ciudadano/Ciudadana de Tibia.
Estudio previo: sombreros de Tibia (tricornio del Pirata 151, sombrero del Bufón 273, Noble 132): ~13 px de ancho, se
apoyan en la mitad de arriba de la cabeza, la copa se inclina arriba-izquierda (la vertical de Tibia), 3-4 tonos con luz
arriba-izquierda y contorno oscuro de 1 px. Uso: python3 pixel.py ORIGEN(128|136 exportado) SALIDA VARIANTE(a|b|c) [ALTO_LAUD 10|13]"""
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


# Laúd v3b (pedido del 27-oct: «el laúd a la espalda no se ve bien»): el objeto «lute» de Tibia (2950, 27×29 px,
# mástil arriba-izquierda) reducido a ~10 o ~13 px de alto, pasado a 4 tonos de su propia madera + boca + contorno de 1 px,
# y colgado como el carcaj del Cazador: en diagonal sobre la espalda, caja abajo y mástil por encima del hombro.
RAIZ = Path(__file__).resolve().parents[4]
MAD_T = [(222, 168, 102), (186, 126, 66), (142, 90, 46), (100, 62, 30)]   # sacados del laúd de Tibia (claro → oscuro)
BOCA = (40, 22, 14)
_LAUD = {}


def laud_tibia(alto):
    if alto in _LAUD:
        return _LAUD[alto]
    import subprocess, tempfile
    t = Path(tempfile.mkdtemp())
    subprocess.run([sys.executable, "-I", str(RAIZ / "arte/bardo/exportar_atuendo.py"), "--objeto", "2950", str(t)], check=True,
                   capture_output=True)
    src = Image.open(t / "2950_00.png").convert("RGBA")
    c = src.crop(src.getbbox())
    r = c.resize((max(1, round(c.width * alto / c.height)), alto), Image.BOX)
    px = {}
    for y in range(r.height):
        for x in range(r.width):
            p = r.getpixel((x, y))
            if p[3] >= 110:
                lum = 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]
                px[(x, y)] = BOCA if lum < 55 else MAD_T[0 if lum > 135 else 1 if lum > 105 else 2 if lum > 80 else 3]
    for q in contorno(set(px)):
        pass
    # contorno: el borde exterior de la figura pasa al tono de contorno (como los objetos de Tibia, sin crecer)
    borde = {q for q in px if any((q[0] + dx, q[1] + dy) not in px for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    for q in borde:
        px[q] = K[:3]
    _LAUD[alto] = px
    return px


# dónde va en cada dirección (fracción de la caja del cuerpo, rojo de la máscara) y si se refleja (mástil arriba-derecha)
COLGADO = {
    'N': (0.62, 0.62, False, 'encima'),   # de espaldas: entero sobre la espalda, mástil hacia el hombro izquierdo de pantalla
    'S': (0.95, 0.40, True, 'detras'),    # de frente: asoman el mástil y el borde de la caja por el lado derecho
    'E': (-0.40, 0.45, False, 'detras'),  # mira a la derecha: la espalda queda a la izquierda; caja y mástil bien fuera
    'O': (1.30, 0.42, True, 'detras'),    # mira a la izquierda: la espalda queda a la derecha; caja y mástil bien fuera
}


def colgar_laud(base, masc, cx, cy, d, cuerpo, alto):
    bx0, by0, bx1, by1 = cuerpo
    fx, fy, espejo, capa = COLGADO[d]
    lp = laud_tibia(alto)
    w = max(x for x, _ in lp) + 1
    h = max(y for _, y in lp) + 1
    # el centro de la caja (abajo a la derecha del sprite) se pone en el punto de la espalda
    ox = cx + bx0 + round((bx1 - bx0) * fx) - (w - 1 - round(w * 0.35) if not espejo else round(w * 0.35))
    oy = cy + by0 + round((by1 - by0) * fy) - round(h * 0.65)
    for (x, y), col in lp.items():
        X = ox + ((w - 1 - x) if espejo else x)
        Y = oy + y
        if not (cx <= X < cx + 64 and cy <= Y < cy + 64):
            continue
        if capa == 'detras' and base.getpixel((X, Y))[3]:
            continue
        base.putpixel((X, Y), col + (255,))
        masc.putpixel((X, Y), (0, 0, 0, 0))
    if capa == 'detras':
        # repintado del cruce: donde la caja o el mástil quedan cortados por el cuerpo, el canto del cuerpo pasa a contorno
        for (x, y), col in lp.items():
            X = ox + ((w - 1 - x) if espejo else x)
            Y = oy + y
            if cx <= X < cx + 64 and cy <= Y < cy + 64 and base.getpixel((X, Y))[3] and base.getpixel((X, Y))[:3] != col:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    q = (X + dx, Y + dy)
                    if cx <= q[0] < cx + 64 and cy <= q[1] < cy + 64 and base.getpixel(q)[:3] in MAD_T:
                        base.putpixel((X, Y), K)
                        break


def pintar(base, masc, cx, cy, d, var, cuadro_montado, alto_laud=0):
    cab = caja(masc, cx, cy, AMA)
    cuerpo = caja(masc, cx, cy, ROJ)
    if not cab:
        return
    x0, y0, x1, y1 = cab
    hx, hy = cx + (x0 + x1 + 1) // 2, cy + y0 + 2   # el ala se apoya a media cabeza (enteros: sin huecos al redondear)
    put = lambda x, y, col, m: (base.putpixel((x, y), col), masc.putpixel((x, y), m))
    dentro = lambda x, y: cx <= x < cx + 64 and cy <= y < cy + 64
    # laúd (variantes a y c): el de Tibia reducido, colgado como el carcaj del Cazador
    if var in ('a', 'c') and cuerpo and alto_laud:
        colgar_laud(base, masc, cx, cy, d, cuerpo, alto_laud)
        bx0, by0, bx1, by1 = cuerpo
        if d in ('S', 'E', 'O'):  # correa en el pecho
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


def componer(origen, salida, var, alto_laud=13):
    salida.mkdir(parents=True, exist_ok=True)
    for nb, nm in (('base', 'mascara'), ('montado', 'montado_mascara')):
        base = Image.open(origen / f'{nb}.png').convert('RGBA')
        masc = Image.open(origen / f'{nm}.png').convert('RGBA')
        for r, d in enumerate('NESO'):
            for c in range(9):
                pintar(base, masc, c * 64, r * 64, d, var, nb == 'montado', alto_laud)
        base.save(salida / f'{nb}.png')
        masc.save(salida / f'{nm}.png')


if __name__ == '__main__':
    componer(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 13)
