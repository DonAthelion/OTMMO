"""Escenas pixel art de los minijuegos de crafteo de Valdren (160x96, x3 nearest).
Regenera todo: python3 build.py
Escribe tambien lo que usa el cliente en client/otclient/data/images/crafteo/: <oficio>.png (hojas del juego: herreria 7,
sastreria 22, carpinteria 9, cocina 4 con QUEMADO, alquimia 2 + alquimia_liquido.png, la mascara que se tiñe),
flechas.png (veta) y texto/<palabra>.png. Depende de pixelstudio (skill pixel-art-studio)."""
import sys, math, random, os
sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite, mix

AQUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("SALIDA", AQUI)  # hojas de muestra, GIF y previas (SALIDA=/tmp/... para no llenar el repo)
CLIENTE = os.path.join(AQUI, "..", "..", "client", "otclient", "data", "images", "crafteo")
W, H = 160, 96

# ---------------- paleta Valdren ----------------
INK = "#0A0E12"
SL = ["#0E1317", "#151C22", "#1D262D", "#283239", "#36424A", "#4C5961", "#6B787F", "#939EA3"]
IR = ["#1F252A", "#353D43", "#4E585F", "#6D777D", "#98A1A5", "#C9CFD1"]
FI = ["#3B1210", "#6E1D12", "#A8321A", "#D9572A", "#EE8A35", "#F7BD55", "#FCE59A", "#FFF8E6"]
WD = ["#24160F", "#3E2617", "#5C3820", "#7E4F2C", "#A06A3C", "#C48E5A", "#DDB07A"]
LT = ["#2E1C14", "#4B2E1E", "#6B4429", "#8A5A36"]
GD = ["#5E4A2A", "#8E7444", "#C7A86B", "#E2C98F"]
WARM = "#E0662A"

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def new_sprite(n, durs):
    s = Sprite(W, H)
    s.layer_order = ["bg", "fg"]
    s.frames[0].cels = {"bg": s._blank(), "fg": s._blank()}
    s.frames[0].duration = durs[0]
    for i in range(1, n):
        s.add_frame(copy=False, duration=durs[i])
    return s


def thick(s, x0, y0, x1, y1, c, w=2):
    for k in range(w):
        s.line(x0, y0 + k, x1, y1 + k, c)


def quad(s, c, cx, cy, ux, uy, a, b, fill=True):
    """rectangulo rotado: centro, eje u, semilado a (sobre u) y b (perpendicular)."""
    px_, py_ = -uy, ux
    pts = [(cx + ux * a + px_ * b, cy + uy * a + py_ * b),
           (cx + ux * a - px_ * b, cy + uy * a - py_ * b),
           (cx - ux * a - px_ * b, cy - uy * a - py_ * b),
           (cx - ux * a + px_ * b, cy - uy * a + py_ * b)]
    s.polygon([(round(x), round(y)) for x, y in pts], c, fill=fill)


# ---------------- fondo ----------------

def wall(s, y1=62, seed=1, row_h=7, brick=16):
    rnd = random.Random(seed)
    s.rect(0, 0, W - 1, y1, SL[2])
    r = 0
    for y in range(0, y1 + 1, row_h):
        s.line(0, y, W - 1, y, SL[0])
        off = (r % 2) * (brick // 2)
        for x in range(-off, W, brick):
            s.line(x, y, x, min(y + row_h, y1), SL[0])
            if x + 1 >= 0:
                tone = rnd.choice([SL[2], SL[2], SL[3], SL[1]])
                s.rect(max(x + 1, 0), y + 1, min(x + brick - 1, W - 1), min(y + row_h - 1, y1), tone)
                s.line(max(x + 1, 0), y + 1, min(x + brick - 2, W - 1), y + 1, SL[3] if tone != SL[3] else SL[4])
        r += 1
    s.noise(0, 0, W - 1, y1, SL[1], density=0.05, seed=seed)
    # zocalo
    s.line(0, y1, W - 1, y1, INK)


def floor(s, y0=63, seed=2):
    s.rect(0, y0, W - 1, H - 1, SL[1])
    for y in range(y0 + 1, H, 5):
        s.line(0, y, W - 1, y, SL[0])
    for i, y in enumerate(range(y0 + 1, H, 5)):
        for x in range((i * 23) % 31, W, 31):
            s.line(x, y, x, min(y + 4, H - 1), SL[0])
    s.noise(0, y0, W - 1, H - 1, SL[2], density=0.06, seed=seed)


def light_pass(s, lx, ly, r, warm=WARM, strength=0.22, vign=True):
    """luz calida por bandas con tramado en el borde + vineta. Se aplica al fondo."""
    im = s._img()
    p = im.load()
    for y in range(H):
        for x in range(W):
            c = p[x, y]
            if c[3] == 0:
                continue
            d = math.hypot(x - lx, (y - ly) * 1.3) / r
            t = BAYER[y % 4][x % 4] / 16.0 * 0.25
            band = 3 if d < 0.35 + t else 2 if d < 0.6 + t else 1 if d < 0.9 + t else 0
            col = c[:3]
            if band:
                col = mix(col, warm, strength * band / 3)
            if vign:
                e = max(abs(x - W / 2) / (W / 2), abs(y - H / 2) / (H / 2))
                vb = 2 if e > 0.93 + t * 0.3 else 1 if e > 0.82 + t * 0.3 else 0
                if vb:
                    col = mix(col, "#05080A", 0.22 * vb)
            p[x, y] = tuple(int(v) for v in hex_to(col)) + (255,)


def hex_to(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))
    return c[:3]


def fire(s, x0, x1, ybase, height, seed, small=False):
    """llamas: columnas de altura ruidosa, rampa de fuego de abajo a arriba."""
    rnd = random.Random(seed)
    for x in range(x0, x1 + 1):
        cxn = 1 - abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2 + 0.01))
        h = int(height * (0.35 + 0.65 * cxn) * rnd.uniform(0.6, 1.05))
        for k in range(h):
            y = ybase - k
            f = k / max(h, 1)
            idx = 7 if f < 0.18 else 6 if f < 0.35 else 5 if f < 0.55 else 4 if f < 0.72 else 3 if f < 0.88 else 2
            if small:
                idx = max(idx - 1, 2)
            s.px(x, y, FI[idx])
    # chispitas sueltas
    for _ in range(3):
        x = rnd.randint(x0, x1)
        s.px(x, ybase - height - rnd.randint(1, 6), FI[rnd.choice([4, 5, 6])])


def logs(s, x0, x1, y):
    s.rect(x0, y, x1, y + 3, WD[1])
    s.line(x0, y, x1, y, WD[3])
    s.rect(x0 + 6, y - 3, x1 - 6, y, WD[2])
    s.line(x0 + 6, y - 3, x1 - 6, y - 3, WD[4])
    s.px(x0, y + 1, WD[4]); s.px(x1, y + 1, WD[0])


# ====================================================================
# HERRERIA: ciclo completo de golpe
# ====================================================================

HERR = [  # (angulo del martillo, ms, fase)
    (116, 500, "alto"),
    (140, 60, "baja"),
    (163, 45, "baja"),
    (180, 120, "golpe"),
    (173, 80, "rebote"),
    (153, 90, "chispas"),
    (130, 120, "chispas2"),
]
IMPACT = (79, 52)


def forge_bg(s, seed):
    s.layer("bg")
    wall(s, 62, seed=3)
    floor(s, 63)
    # fragua al fondo izquierda: arco de piedra con boca de fuego
    s.rect(2, 14, 40, 62, SL[3])
    s.rect(2, 14, 40, 16, SL[4])
    s.line(2, 14, 40, 14, SL[5])
    for y in range(18, 62, 6):
        s.line(3, y, 39, y, SL[1])
    s.rect(8, 32, 34, 54, FI[0])
    s.ellipse(8, 26, 34, 40, FI[0])
    s.rect(10, 34, 32, 54, FI[1])
    fire(s, 10, 32, 54, 18, seed)
    s.rect(6, 55, 36, 58, SL[4]); s.line(6, 55, 36, 55, SL[5])
    # campana / chimenea
    s.polygon([(0, 0), (44, 0), (40, 14), (2, 14)], SL[3])
    s.line(2, 13, 40, 13, SL[5])
    # herramientas colgadas a la derecha
    s.line(132, 6, 150, 6, WD[2])
    for x, l in ((136, 16), (142, 20), (148, 14)):
        s.line(x, 7, x, 7 + l, IR[2])
        s.rect(x - 1, 7 + l, x + 1, 9 + l, IR[3])
    # cubo de temple a la derecha abajo
    s.rect(138, 66, 156, 84, WD[1])
    s.rect(138, 66, 156, 67, WD[3])
    for x in (141, 147, 153):
        s.line(x, 68, x, 84, WD[0])
    s.line(138, 72, 156, 72, IR[2]); s.line(138, 80, 156, 80, IR[2])
    s.rect(139, 67, 155, 67, "#2C4A5A")
    light_pass(s, 22, 44, 95)
    s.layer("fg")


def anvil(s, flash):
    # tocon
    s.rect(64, 76, 98, 93, WD[2])
    s.rect(64, 76, 98, 77, WD[4])
    s.line(64, 76, 64, 93, WD[1]); s.line(98, 76, 98, 93, WD[0])
    for x in (70, 79, 90):
        s.line(x, 79, x, 92, WD[1])
    s.rect(62, 93, 100, 95, SL[0])
    # yunque (silueta): cuerno, cara, cintura, pie
    body = IR[1]
    s.polygon([(36, 57), (54, 56), (54, 63), (46, 62), (40, 60)], body)  # cuerno
    s.rect(52, 56, 112, 63, body)                                       # cara
    s.polygon([(70, 63), (94, 63), (90, 70), (74, 70)], body)           # cintura
    s.polygon([(66, 70), (98, 70), (102, 76), (62, 76)], body)          # pie
    s.outline(INK, where="outside")
    # luz: canto superior de la cara y del cuerno, luz de fragua por la izquierda
    s.line(38, 57, 53, 56, IR[3])
    s.line(52, 56, 112, 56, IR[4])
    s.line(52, 57, 112, 57, IR[3])
    s.line(52, 63, 112, 63, IR[0])
    s.line(53, 58, 53, 62, IR[2])
    s.line(62, 70, 102, 70, IR[2])
    s.line(71, 64, 75, 69, IR[2])
    s.rect(104, 58, 110, 61, IR[0])  # agujero hardy
    # reflejo calido del lingote sobre la cara
    warm = FI[5] if flash else FI[3]
    s.line(62, 56, 96, 56, warm)
    s.line(66, 57, 92, 57, FI[2])


def ingot(s, phase):
    flash = phase == "golpe"
    x0, x1, y0, y1 = 64, 94, 51, 55
    if phase in ("rebote",):
        y0 += 1  # aplastado tras el golpe
    s.rect(x0, y0, x1, y1, FI[3])
    s.rect(x0 + 1, y0, x1 - 1, y0 + 1, FI[6] if flash else FI[5])
    s.line(x0 + 2, y0, x1 - 3, y0, FI[7] if flash else FI[6])
    s.line(x0, y1, x1, y1, FI[2])
    s.px(x0, y0, FI[2]); s.px(x1, y0, FI[2])
    if flash:
        s.rect(74, y0, 86, y0 + 2, FI[7])
    # bordes un poco mas frios
    s.line(x0, y0 + 1, x0, y1, FI[2]); s.line(x1, y0 + 1, x1, y1, FI[1])


def tongs(s):
    for dy, c in ((0, IR[3]), (1, IR[1])):
        s.line(66, 52 + dy, 46, 64 + dy, c)
        s.line(66, 55 + dy, 48, 67 + dy, c)
        s.line(46, 64 + dy, 26, 82 + dy, c)
        s.line(48, 67 + dy, 30, 85 + dy, c)
    s.rect(62, 52, 66, 56, IR[2])


def hammer(s, ang, smear_from=None):
    t = (180 - ang) / 64.0  # 0 en golpe, 1 alto
    hx = 120 + 6 * t
    hy = 47 - 8 * t
    L = 35
    a = math.radians(ang)
    ux, uy = math.cos(a), -math.sin(a)
    cx, cy = hx + ux * L, hy + uy * L
    # estela de movimiento
    if smear_from is not None:
        for k, frac in enumerate((0.33, 0.66)):
            aa = math.radians(smear_from + (ang - smear_from) * frac)
            sx, sy = math.cos(aa), -math.sin(aa)
            quad(s, SL[4] if k == 0 else SL[5], hx + sx * L, hy + sy * L, sx, sy, 4, 7)
    # mango
    ex, ey = cx - ux * 4, cy - uy * 4
    thick(s, hx, hy - 1, ex, ey - 1, WD[2], 3)
    s.line(hx, hy, ex, ey, WD[5])
    # cabeza
    quad(s, INK, cx, cy, ux, uy, 5.5, 8.5)
    quad(s, IR[2], cx, cy, ux, uy, 4.5, 7.5)
    quad(s, IR[3], cx - ux * 0.8, cy - uy * 0.8, ux, uy, 2.5, 5.5)
    # cara de golpe (lado perpendicular "abajo" en golpe) mas clara
    px_, py_ = -uy, ux
    fx, fy = cx - px_ * 7, cy - py_ * 7
    quad(s, IR[5], fx, fy, ux, uy, 4, 0.6)
    # mano + antebrazo (cuero)
    s.polygon([(round(hx) - 2, round(hy) - 3), (163, round(hy) - 9), (163, round(hy) + 5), (round(hx) + 1, round(hy) + 4)], LT[1])
    s.line(round(hx), round(hy) - 3, 163, round(hy) - 9, LT[3])
    s.circle(round(hx), round(hy) + 1, 3, LT[2], fill=True)
    s.px(round(hx) - 1, round(hy) - 1, LT[3])
    s.polygon([(140, round(hy) - 8), (146, round(hy) - 9), (146, round(hy) + 5), (140, round(hy) + 4)], LT[0])  # puno de la manga
    s.line(140, round(hy) - 8, 146, round(hy) - 9, LT[2])


def sparks(s, phase):
    rnd = random.Random(7)
    parts = [(rnd.uniform(-3.2, 3.2), rnd.uniform(-3.6, -0.6)) for _ in range(26)]
    px0, py0 = IMPACT
    k = {"golpe": 0, "rebote": 1, "chispas": 2, "chispas2": 3}.get(phase)
    if k is None:
        return
    if k == 0:
        # destello en cruz
        for d in range(1, 8):
            c = FI[7] if d < 4 else FI[6]
            s.px(px0 - d, py0, c); s.px(px0 + d, py0, c)
            if d < 6:
                s.px(px0, py0 - d, c)
        for d in range(1, 4):
            s.px(px0 - d, py0 - d, FI[6]); s.px(px0 + d, py0 - d, FI[6])
        for vx, vy in parts[:12]:
            s.line(px0, py0, round(px0 + vx * 3), round(py0 + vy * 2.4), FI[6])
        return
    cols = {1: (FI[7], FI[6]), 2: (FI[6], FI[5]), 3: (FI[4], FI[3])}[k]
    for i, (vx, vy) in enumerate(parts):
        if k == 3 and i % 2:
            continue
        sp = 4.2
        x1 = px0 + vx * sp * k
        y1 = py0 + vy * sp * k + 0.9 * k * k * 2
        x0 = px0 + vx * sp * (k - 0.5)
        y0 = py0 + vy * sp * (k - 0.5) + 0.9 * (k - 0.5) ** 2 * 2
        s.line(round(x0), round(y0), round(x1), round(y1), cols[1])
        s.px(round(x1), round(y1), cols[0])


def build_herreria():
    s = new_sprite(len(HERR), [d for _, d, _ in HERR])
    prev = HERR[-1][0]
    for i, (ang, _, ph) in enumerate(HERR):
        s.frame(i + 1)
        forge_bg(s, seed=10 + i)
        anvil(s, ph == "golpe")
        tongs(s)
        ingot(s, ph)
        hammer(s, ang, smear_from=prev if ph == "baja" else None)
        sparks(s, ph)
        prev = ang
    s.tag("golpe", 1, len(HERR))
    return s


# ====================================================================
# ALQUIMIA: caldero que cambia de color
# ====================================================================
LIQ = {"verde": ["#1E4A2E", "#2F7A45", "#52A674", "#9AD7A0"],
       "violeta": ["#2E1E4A", "#4E3584", "#7A5BC0", "#B9A2EC"],
       "mezcla": ["#253A44", "#3B5E78", "#5C83A8", "#A3C2DC"],
       # neutro para el juego: el cliente pone encima la mascara (alquimia_liquido.png) tenida con el matiz del instante
       "gris": ["#3C3C3C", "#6E6E6E", "#A8A8A8", "#E6E6E6"]}


def alq_bg(s, seed):
    s.layer("bg")
    wall(s, 60, seed=5)
    floor(s, 61, seed=6)
    # estante con frascos
    s.rect(104, 18, 156, 20, WD[2]); s.line(104, 18, 156, 18, WD[4])
    for x, c, h in ((108, "#7A5BC0", 9), (117, "#52A674", 7), (126, "#C94242", 10), (136, "#347CCD", 8), (146, "#C7A86B", 6)):
        s.rect(x, 17 - h, x + 5, 17, c)
        s.rect(x + 1, 17 - h - 3, x + 4, 17 - h, IR[4])
        s.px(x + 1, 17 - h + 1, "#E2E5E6")
    s.rect(4, 26, 40, 28, WD[2]); s.line(4, 26, 40, 26, WD[4])
    for x in (8, 18, 28):
        s.ellipse(x, 16, x + 8, 25, "#5E4A2A"); s.rect(x + 3, 13, x + 5, 16, WD[3])
    light_pass(s, 80, 80, 90, warm=WARM, strength=0.25)
    s.layer("fg")


def cauldron(s, liq, seed, drop_y=None, splash=0):
    s.layer("bg")
    fire(s, 58, 102, 91, 14, seed)
    logs(s, 56, 104, 91)
    s.layer("fg")
    # patas
    for x in (60, 97):
        s.rect(x, 74, x + 3, 84, IR[0])
    # cuerpo
    s.ellipse(48, 44, 112, 80, IR[1])
    s.ellipse(52, 46, 106, 76, IR[2], only=IR[1])
    s.ellipse(50, 48, 100, 78, IR[1], only=IR[2])
    s.outline(INK, where="outside")
    s.line(56, 56, 60, 66, IR[3]); s.px(57, 54, IR[4])
    # luz del fuego en el vientre
    s.line(64, 80, 96, 80, FI[2]); s.line(70, 79, 90, 79, FI[3], only=IR[1])
    # borde (boca)
    s.ellipse(46, 42, 114, 54, IR[3])
    s.ellipse(49, 44, 111, 52, LIQ[liq][1])
    L = LIQ[liq]
    s.ellipse(52, 45, 108, 51, L[2])
    s.line(58, 46, 80, 46, L[3])
    s.line(46, 48, 46, 49, IR[4])
    # burbujas
    rnd = random.Random(seed)
    for _ in range(5):
        x, y = rnd.randint(56, 104), rnd.randint(45, 50)
        s.px(x, y, L[3]); s.px(x + 1, y, L[3]) if rnd.random() < 0.5 else None
    # vapor
    for k in range(2):
        bx = 66 + k * 26 + (seed % 3) * 2
        for j in range(3):
            r = 2 + j
            yy = 36 - j * 9 - (seed % 2) * 2
            s.circle(bx + j * (1 if k else -1) * 2, yy, r, mix(L[3], SL[3], 0.7 + j * 0.08), fill=True); s.px(bx + j * (1 if k else -1) * 2 - 1, yy - 1, mix(L[3], SL[3], 0.5))
    if drop_y is not None:
        # seta roja cayendo
        x = 80
        s.ellipse(x - 5, drop_y, x + 5, drop_y + 5, "#C94242")
        s.rect(x - 2, drop_y + 5, x + 2, drop_y + 9, "#E8DCC2")
        s.px(x - 2, drop_y + 1, "#F1E6D2"); s.px(x + 2, drop_y + 2, "#F1E6D2")
        s.outline(INK, where="outside")
    if splash:
        for dx, dy in ((-14, -6), (-9, -11), (-3, -14), (4, -13), (10, -10), (15, -5), (-18, -2), (19, -2)):
            s.rect(80 + dx, 44 + dy, 81 + dx, 45 + dy, L[3] if splash == 1 else L[2])
        s.ellipse(70, 45, 90, 50, L[3])


def build_alquimia():
    s = new_sprite(3, [280, 160, 360])
    s.frame(1); alq_bg(s, 1); cauldron(s, "verde", 1, drop_y=18)
    s.frame(2); alq_bg(s, 2); cauldron(s, "mezcla", 2, drop_y=None, splash=1)
    s.frame(3); alq_bg(s, 3); cauldron(s, "violeta", 3)
    return s


def build_alquimia_juego():
    """Juego «Matiz»: 0 calmo, 1 salpicadura; el liquido en grises (la mascara lo tiñe en el cliente)."""
    s = new_sprite(2, [360, 160])
    s.frame(1); alq_bg(s, 1); cauldron(s, "gris", 1)
    s.frame(2); alq_bg(s, 2); cauldron(s, "gris", 2, splash=1)
    return s


def mascara_liquido(sheet_path, out_path):
    """Solo los pixeles del liquido gris (y su salpicadura), en blanco a gris: setImageColor los tiñe."""
    from PIL import Image
    im = Image.open(sheet_path).convert("RGBA")
    grises = {hex_to(c) for c in LIQ["gris"]}
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    pi, po = im.load(), out.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = pi[x, y]
            if a and (r, g, b) in grises:
                v = min(255, int(r * 1.1) + 20)
                po[x, y] = (v, v, v, 255)
    out.save(out_path)


# ====================================================================
# CARPINTERIA: tablon y gubia siguiendo la veta
# ====================================================================

def grain_y(x):
    return 60 + 5 * math.sin(x / 13.0) + 2 * math.sin(x / 5.0 + 1)


def carp_bg(s):
    s.layer("bg")
    wall(s, 40, seed=8)
    # pared de tablas en lugar de piedra arriba a la derecha (taller)
    s.rect(0, 41, W - 1, H - 1, WD[0])
    # banco de trabajo
    s.rect(0, 44, W - 1, 82, WD[2])
    s.line(0, 44, W - 1, 44, WD[4])
    s.rect(0, 83, W - 1, 86, WD[1])
    for x in (10, 148):
        s.rect(x, 87, x + 6, 95, WD[1])
    # herramientas en la pared
    s.line(20, 10, 20, 30, WD[3]); s.rect(16, 30, 24, 33, IR[3])  # mazo
    s.polygon([(120, 10), (150, 10), (150, 14), (120, 14)], IR[2])
    for x in range(121, 150, 2):
        s.px(x, 15, IR[3])  # sierra
    s.rect(150, 9, 156, 16, WD[3])
    light_pass(s, 40, 10, 140, warm="#E2C98F", strength=0.18)
    s.layer("fg")


def plank(s, cut_to):
    x0, x1, y0, y1 = 10, 150, 50, 72
    s.rect(x0, y0, x1, y1, WD[4])
    s.line(x0, y0, x1, y0, WD[6])
    s.line(x0, y1, x1, y1, WD[2])
    s.rect(x0, y1 + 1, x1, y1 + 3, WD[3])
    # vetas secundarias
    for off, c in ((-8, WD[3]), (-4, WD[5]), (6, WD[3]), (9, WD[5])):
        for x in range(x0 + 1, x1):
            y = round(grain_y(x) + off * (0.8 + 0.2 * math.sin(x / 9.0)))
            if y0 < y < y1:
                s.px(x, y, c)
    s.ellipse(110, 63, 118, 68, WD[3]); s.ellipse(112, 64, 116, 67, WD[2])  # nudo
    # veta objetivo (la que se sigue): punteada clara
    for x in range(x0 + 1, x1):
        y = round(grain_y(x))
        if x <= cut_to:
            s.px(x, y, WD[1]); s.px(x, y + 1, WD[6]); s.px(x, y - 1, WD[2])
        elif x % 3 == 0:
            s.px(x, y, GD[3])
    s.outline(INK, where="outside")


def chisel(s, x, seed):
    y = round(grain_y(x))
    # virutas rizadas detras de la hoja
    rnd = random.Random(seed)
    for k in range(4):
        cx, cy = x - 4 - k * 5, y - 4 - rnd.randint(0, 4)
        s.circle(cx, cy, 2, WD[6]); s.px(cx, cy, WD[5]); s.px(cx + 1, cy, WD[4])
    # hoja de acero: sobre la veta, inclinada
    s.polygon([(x, y), (x + 3, y - 1), (x + 18, y - 14), (x + 15, y - 16)], IR[3])
    s.line(x + 1, y - 1, x + 16, y - 15, IR[5])
    # mango de madera
    s.polygon([(x + 15, y - 16), (x + 19, y - 13), (x + 34, y - 28), (x + 29, y - 32)], WD[3])
    s.line(x + 17, y - 15, x + 31, y - 30, WD[5])
    s.rect(x + 14, y - 17, x + 19, y - 13, IR[2])  # virola
    s.px(x, y, IR[5])


def build_carpinteria():
    xs = (40, 78, 114)
    s = new_sprite(3, [260, 260, 260])
    for i, x in enumerate(xs):
        s.frame(i + 1); carp_bg(s); plank(s, x); chisel(s, x, i)
    return s


def build_carpinteria_juego(n=8):
    """Juego «La veta»: fotograma k = la gubia tras k flechas (0..n), el corte oscuro hasta ahi."""
    s = new_sprite(n + 1, [200] * (n + 1))
    for k in range(n + 1):
        x = 14 + round(k * 120 / n)
        s.frame(k + 1); carp_bg(s); plank(s, x); chisel(s, x, k)
    return s


# ====================================================================
# SASTRERIA: aguja e hilo cosiendo tela
# ====================================================================
CL = ["#3A1418", "#5E1F26", "#84303A", "#A9474F"]  # pano granate
LIN = ["#2C3E4A", "#41596A", "#5C7A8E"]


def sast_bg(s):
    s.layer("bg")
    wall(s, 36, seed=11)
    s.rect(0, 37, W - 1, H - 1, WD[1])  # mesa
    s.line(0, 37, W - 1, 37, WD[3])
    for y in range(42, H, 9):
        s.line(0, y, W - 1, y, WD[0])
    # carrete y tijeras
    s.rect(132, 18, 146, 20, WD[4]); s.rect(134, 21, 144, 31, GD[2]); s.rect(132, 32, 146, 34, WD[4])
    for y in range(22, 31, 2):
        s.line(134, y, 144, y, GD[1])
    s.circle(14, 26, 3, IR[3]); s.circle(22, 26, 3, IR[3]); s.line(16, 23, 30, 14, IR[4]); s.line(20, 23, 6, 14, IR[4])
    light_pass(s, 80, 10, 130, warm="#E2C98F", strength=0.16)
    s.layer("fg")


def cloth(s, stitches, base=14, total=16):
    x0, x1, y0, y1 = 8, 152, 46, 84
    s.rect(x0, y0, x1, y1, CL[2])
    s.rect(x0, y0, x1, 62, CL[2]); s.rect(x0, 66, x1, y1, LIN[1])  # dos piezas
    s.line(x0, 64, x1, 64, CL[0]); s.line(x0, 65, x1, 65, LIN[0])
    s.dither(x0, y0, x1, 62, CL[2], CL[3], mix=0.18)
    s.dither(x0, 66, x1, y1, LIN[1], LIN[2], mix=0.15)
    s.line(x0, y0, x1, y0, CL[3]); s.line(x0, y1, x1, y1, LIN[0])
    s.outline(INK, where="outside")
    # puntadas hechas (hilo dorado sobre la union)
    for i in range(stitches):
        x = base + i * 9
        s.line(x, 62, x + 5, 67, GD[3]); s.px(x + 5, 67, GD[2])
    # guia: marcas de las que faltan
    for i in range(stitches, total):
        x = base + i * 9
        s.px(x, 62, CL[0]); s.px(x + 5, 67, LIN[0])


def needle(s, x, y, ang_up):
    # aguja: linea de 14 px, ojo arriba; hilo desde el ojo hasta la ultima puntada
    a = math.radians(ang_up)
    ux, uy = math.cos(a), -math.sin(a)
    tx, ty = x, y
    ex, ey = x + ux * 14, y + uy * 14
    return (tx, ty, ex, ey)


def stitch_frame(s, stitches, tip, thread_from, inside, base=14, total=16):
    cloth(s, stitches, base, total)
    tx, ty = tip
    ex, ey = tx + 10, ty - 18
    # hilo
    lx, ly = thread_from
    mx, my = (lx + ex) / 2, min(ly, ey) - 10
    prev = (lx, ly)
    for k in range(1, 13):
        t = k / 12
        x = (1 - t) ** 2 * lx + 2 * (1 - t) * t * mx + t * t * ex
        y = (1 - t) ** 2 * ly + 2 * (1 - t) * t * my + t * t * ey
        s.line(round(prev[0]), round(prev[1]), round(x), round(y), GD[3])
        prev = (x, y)
    # aguja (parte enterrada no se dibuja)
    for k in range(16):
        t = k / 15
        x, y = round(tx + (ex - tx) * t), round(ty + (ey - ty) * t)
        if inside and y > 61:
            continue
        s.px(x, y, IR[5] if k % 3 else IR[4])
        s.px(x + 1, y, IR[3]); s.px(x - 1, y, IR[2])
    s.px(round(ex), round(ey), INK); s.px(round(ex) + 1, round(ey) - 1, IR[4])
    if inside:
        s.px(tx - 1, 62, CL[0]); s.px(tx + 1, 62, CL[0])


def build_sastreria():
    s = new_sprite(3, [240, 200, 240])
    s.frame(1); sast_bg(s); stitch_frame(s, 6, (70, 52), (68, 67), False)
    s.frame(2); sast_bg(s); stitch_frame(s, 6, (68, 64), (68, 67), True)
    s.frame(3); sast_bg(s); stitch_frame(s, 7, (79, 52), (77, 67), False)
    return s


def build_sastreria_juego(n=10, base=36):
    """Juego «Puntadas»: fotograma 2k = aguja arriba sobre la marca k (k puntadas hechas), 2k+1 = aguja dentro."""
    s = new_sprite(2 * (n + 1), [200] * (2 * (n + 1)))
    for k in range(n + 1):
        x = base + k * 9
        desde = (base + (k - 1) * 9 + 5, 67) if k else (base - 6, 64)
        s.frame(2 * k + 1); sast_bg(s); stitch_frame(s, k, (x + 2, 52), desde, False, base, n)
        s.frame(2 * k + 2); sast_bg(s); stitch_frame(s, k, (x, 64), desde, True, base, n)
    return s


# ====================================================================
# COCINA: sarten al fuego, el filete se dora
# ====================================================================
MEAT = {"crudo": ["#6E2A2E", "#A2434A", "#C9686A", "#E59A8E"],
        "dorado": ["#5A2C16", "#8E4A22", "#B8702E", "#D99A52"],
        "punto": ["#3E1E10", "#6B3518", "#94532A", "#C27E42"],
        "quemado": ["#0E0B0A", "#1C1512", "#2E2420", "#463831"]}


def coc_bg(s, seed):
    s.layer("bg")
    wall(s, 54, seed=13)
    floor(s, 55, seed=14)
    # hogar de piedra
    s.rect(18, 66, 142, 95, SL[3])
    s.line(18, 66, 142, 66, SL[5])
    for y in range(72, 96, 6):
        s.line(19, y, 141, y, SL[1])
    s.rect(46, 70, 114, 95, FI[0])
    fire(s, 48, 112, 92, 16, seed)
    logs(s, 50, 110, 91)
    # ristra de ajos y sarten colgada
    s.line(8, 0, 8, 30, WD[3])
    for y in (10, 17, 24):
        s.ellipse(4, y, 12, y + 7, "#E8DCC2")
    s.circle(146, 20, 9, IR[1], fill=True); s.line(146, 0, 146, 11, IR[2])
    light_pass(s, 80, 80, 100, strength=0.25)
    s.layer("fg")


def pan(s, meat, seed, sizzle):
    # rejilla
    s.line(40, 70, 120, 70, IR[1])
    # sarten vista de lado-arriba
    s.ellipse(40, 54, 120, 72, IR[0])
    s.ellipse(42, 54, 118, 68, IR[2])
    s.ellipse(46, 56, 114, 66, IR[1])
    s.rect(118, 59, 150, 62, IR[1]); s.line(118, 59, 150, 59, IR[3]); s.rect(144, 58, 152, 63, WD[2])
    s.outline(INK, where="outside")
    s.line(50, 55, 110, 55, IR[3])
    # aceite
    s.ellipse(50, 58, 110, 65, "#2B2F2A")
    M = MEAT[meat]
    s.ellipse(58, 52, 100, 64, M[0])
    s.ellipse(59, 52, 99, 62, M[1])
    s.ellipse(62, 53, 92, 59, M[2])
    s.line(66, 53, 84, 53, M[3])
    grasa = {"crudo": "#E8DCC2", "quemado": "#3A302A"}.get(meat, "#CDB894")
    s.circle(70, 57, 2, grasa, fill=True)  # hueso/grasa
    if meat == "quemado":
        for x in (66, 74, 83, 90):  # grietas carbonizadas y brasas
            s.line(x, 55, x - 4, 61, INK)
        for x, y in ((72, 58), (86, 56), (64, 60)):
            s.px(x, y, FI[3])
    if meat == "punto":
        for x in (68, 76, 84, 92):
            s.line(x, 55, x - 6, 61, M[0])
    # verduras
    for x, c in ((52, "#52A674"), (104, "#D99A45"), (108, "#52A674")):
        s.circle(x, 61, 2, c, fill=True)
    rnd = random.Random(seed)
    for _ in range(sizzle):
        x, y = rnd.randint(46, 114), rnd.randint(42, 54)
        s.px(x, y, "#E2E5E6" if rnd.random() < 0.5 else FI[6])
    if meat == "quemado":  # humo negro en columnas, sin vapor blanco
        for k in range(4):
            bx = 62 + k * 11
            for j in range(5):
                xx, yy = bx + int(3 * math.sin(j * 1.1 + k + seed)), 46 - j * 8
                c = mix("#1A1614", SL[3], 0.35 + 0.12 * j)
                s.circle(xx, yy, 1 + j // 2, c, fill=j > 0)
        verd = ((52, "#2A2A1E"), (104, "#3A2A18"), (108, "#2A2A1E"))
        for x, c in verd:
            s.circle(x, 61, 2, c, fill=True)
        return
    # vapor
    if sizzle > 4:
        for k in range(4):
            bx = 62 + k * 10
            for j in range(4):
                s.px(bx + int(2 * math.sin(j * 1.4 + k + seed)), 44 - j * 5, mix("#E2E5E6", SL[3], 0.45 + 0.12 * j))


def build_cocina():
    """0 crudo, 1 dorandose, 2 en su punto, 3 QUEMADO (el juego elige el fotograma por el medidor)."""
    s = new_sprite(4, [300, 300, 360, 400])
    for i, (m, z) in enumerate((("crudo", 2), ("dorado", 6), ("punto", 9), ("quemado", 3))):
        s.frame(i + 1); coc_bg(s, 20 + i); pan(s, m, i, z)
    return s


# ====================================================================
# FLECHAS de la veta (Carpinteria): 4 direcciones x 4 estados, 13x13
# ====================================================================
FLECHA = ["0000001000000", "0000011100000", "0000111110000", "0001111111000", "0011111111100", "0111111111110",
          "0000111110000", "0000111110000", "0000111110000", "0000111110000", "0000111110000", "0000111110000",
          "0000000000000"]  # hacia arriba


def build_flechas(path):
    """Hoja 208x13: x = (estado*4 + dir-1)*13; dir 1 arriba 2 abajo 3 izquierda 4 derecha; estado 0 pendiente,
    1 la actual (oro), 2 bien (verde), 3 mal (rojo)."""
    from PIL import Image
    rampas = [("#36424A", "#6B787F"), ("#8E7444", "#E2C98F"), ("#2F7A45", "#9AD7A0"), ("#6E1D12", "#DC6B6B")]
    im = Image.new("RGBA", (13 * 16, 13), (0, 0, 0, 0))
    base = [[c == "1" for c in fila] for fila in FLECHA]
    def girar(m, d):
        n = len(m)
        if d == 1:
            return m
        if d == 2:
            return [fila[:] for fila in m[::-1]]
        if d == 3:
            return [[m[x][y] for x in range(n)] for y in range(n)]
        izq = [[m[x][y] for x in range(n)] for y in range(n)]
        return [fila[::-1] for fila in izq]
    for e, (osc, cla) in enumerate(rampas):
        for d in range(1, 5):
            m = girar(base, d)
            ox = (e * 4 + d - 1) * 13
            for y in range(13):
                for x in range(13):
                    if m[y][x]:
                        borde = any(not (0 <= x + dx < 13 and 0 <= y + dy < 13 and m[y + dy][x + dx])
                                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                        im.putpixel((ox + x, y), hex_to(osc if borde else cla) + (255,))
                    elif any(0 <= x + dx < 13 and 0 <= y + dy < 13 and m[y + dy][x + dx]
                             for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        im.putpixel((ox + x, y), hex_to(INK) + (255,))
    im.save(path)


# ====================================================================
# TEXTO DE FEEDBACK (fuente pixel propia 5x7)
# ====================================================================
G = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "!": ["1", "1", "1", "1", "1", "0", "1"],
    "¡": ["1", "0", "1", "1", "1", "1", "1"],
    " ": ["000"],
}


def text_sprite(txt, ramp):
    wds = [len(G[ch][0]) for ch in txt]
    w = sum(wds) + (len(txt) - 1) + 4
    h = 7 + 4
    s = Sprite(w, h)
    x = 2
    for ch in txt:
        g = G[ch]
        for yy, row in enumerate(g):
            for xx, b in enumerate(row):
                if b == "1":
                    c = ramp[2] if yy < 3 else ramp[1] if yy < 6 else ramp[0]
                    s.px(x + xx, 2 + yy, c)
        x += len(g[0]) + 1
    s.outline(INK, where="outside")
    # sombra de 1 px abajo
    im = s._img(); p = im.load()
    for yy in range(h - 1, 0, -1):
        for xx in range(w):
            if p[xx, yy][3] == 0 and p[xx, yy - 1][3] and p[xx, yy - 1][:3] == hex_to(INK):
                p[xx, yy] = hex_to("#05080A") + (255,)
    return s


# ====================================================================
def main():
    for d in (os.path.join(OUT, "frames"), os.path.join(OUT, "texto"), os.path.join(CLIENTE, "texto")):
        os.makedirs(d, exist_ok=True)
    scenes = {"herreria": build_herreria(), "alquimia": build_alquimia(),
              "carpinteria": build_carpinteria(), "sastreria": build_sastreria(),
              "cocina": build_cocina()}
    for name, s in scenes.items():
        s.save_spritesheet(os.path.join(OUT, f"{name}_sheet.png"), layout="horizontal", scale=1)
        s.save_spritesheet(os.path.join(OUT, f"{name}_sheet_x3.png"), layout="horizontal", scale=3, json_path=None)
        s.save_gif(os.path.join(OUT, f"{name}_x3.gif"), scale=3)
        for i in range(s.n_frames):
            s.save_png(os.path.join(OUT, "frames", f"{name}_{i + 1}.png"), frame=i + 1)
        s.preview(os.path.join(OUT, f"preview_{name}.png"), scale=3, labels=True, cols=4)
    texts = {"bien": ("¡BIEN!", ["#9AA7AE", "#C9CFD1", "#F2F4F4"]),
             "muybien": ("¡MUY BIEN!", ["#2F7A45", "#52A674", "#9AD7A0"]),
             "excelente": ("¡EXCELENTE!", ["#8E7444", "#C7A86B", "#E2C98F"]),
             "perfecto": ("¡PERFECTO!", [FI[4], FI[5], FI[7]]),
             "fallo": ("FALLO", ["#6E1D12", "#C94242", "#DC6B6B"]),
             "quemado": ("¡QUEMADO!", ["#3B1210", "#A8321A", "#EE8A35"])}
    for k, (t, r) in texts.items():
        ts = text_sprite(t, r)
        ts.save_png(os.path.join(OUT, "texto", f"{k}.png"))
        ts.save_png(os.path.join(OUT, "texto", f"{k}_x3.png"), scale=3)
        ts.save_png(os.path.join(CLIENTE, "texto", f"{k}.png"))
    # hojas que usa el cliente (5-nov): data/images/crafteo/<oficio>.png
    juego = {"herreria": scenes["herreria"], "sastreria": build_sastreria_juego(), "carpinteria": build_carpinteria_juego(),
             "cocina": scenes["cocina"], "alquimia": build_alquimia_juego()}
    for name, s in juego.items():
        s.save_spritesheet(os.path.join(CLIENTE, f"{name}.png"), layout="horizontal", scale=1, json_path=None)
        s.preview(os.path.join(OUT, f"juego_{name}.png"), scale=2, labels=True, cols=6)
    mascara_liquido(os.path.join(CLIENTE, "alquimia.png"), os.path.join(CLIENTE, "alquimia_liquido.png"))
    build_flechas(os.path.join(CLIENTE, "flechas.png"))


if __name__ == "__main__":
    main()
