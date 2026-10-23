#!/usr/bin/env python3
# Madre Sorda (jefa final de mazmorra, diseño propio de VALDREN): abadesa vieja y encorvada con el hábito y la toca
# empapados, tapones de cera en los oídos, y un báculo alto del que cuelga un farol APAGADO (con su vela sin encender).
#   python3 arte/criaturas/madre_sorda/dibujar.py → sprites.png + preview.png + criatura.json en esta carpeta
# Formato de la tira (igual que las bases de Tibia de 36 imágenes 64×64): reposo N, E, S, O y 8 pasos × (N, E, S, O).
# Base 27 (lobo), como el Carcelero: es un outfit de 36 imágenes 64×64 que cabe en UNA hoja de sprites.
# Cómo se dibuja: cada pieza se pinta «de pie» en un lienzo recto y al final cada fila se desplaza a la izquierda en
# proporción a su altura (la perspectiva oblicua de Tibia: lo alto se va arriba-izquierda). Luz de arriba a la izquierda;
# contorno oscuro de 1 px por fuera.
import json
import math
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
ID, NOMBRE, BASE = 2013, "Madre Sorda", 27

# ── paleta (presupuesto ~30 colores) ─────────────────────────────────────────────────────────────────────────────
HABITO = [(16, 24, 28), (24, 36, 41), (34, 50, 55), (48, 67, 71), (66, 88, 90)]  # gris verdoso empapado
VELO = [(12, 18, 22), (20, 30, 35), (30, 44, 49), (42, 60, 64)]                   # velo, un punto más oscuro
TOCA = [(112, 120, 122), (156, 164, 166), (196, 202, 202), (226, 230, 228)]       # toca: blanco sucio de ceniza
PIEL = [(92, 84, 78), (150, 140, 120), (192, 182, 160), (214, 206, 186)]       # cara pálida
CERA = [(150, 116, 36), (222, 190, 92), (248, 230, 150)]                          # tapones de cera
MADERA = [(34, 26, 22), (56, 42, 34), (82, 64, 50)]
HIERRO = [(28, 30, 34), (56, 58, 64), (96, 98, 106)]
VIDRIO = [(36, 44, 46), (58, 68, 70), (150, 160, 158)]                            # cristal del farol (apagado)
AGUA = [(58, 96, 104), (108, 150, 158), (176, 206, 210)]
CENIZA = [(78, 76, 78), (112, 110, 112), (146, 144, 146)]
CONTORNO = (10, 13, 15)
DIRS = ("N", "E", "S", "O")

W, H = 112, 64          # lienzo recto (más ancho: luego se inclina)
GY = 61                 # suelo (fila del bajo del hábito)
CX = 58                 # centro del cuerpo en el suelo, en el lienzo recto
K = 0.46                # inclinación oblicua (px a la izquierda por fila de altura)
DX = CX - 46            # en pantalla el pie queda en x≈46 (la criatura se apoya abajo a la derecha, como en Tibia)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


class Recto:
    """Lienzo «de pie». Las piezas se pintan en orden (lo de atrás primero)."""

    def __init__(self):
        self.im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        self.px = self.im.load()

    def p(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H and c is not None:
            self.px[x, y] = tuple(c[:3]) + (255,)

    def hay(self, x, y):
        x, y = int(round(x)), int(round(y))
        return 0 <= x < W and 0 <= y < H and self.px[x, y][3] > 0

    def color(self, x, y):
        return self.px[int(x), int(y)][:3] if self.hay(x, y) else None

    def elipse(self, cx, cy, rx, ry, ramp, base=0.55, luz=0.5, solo=None):
        """Elipse rellena con luz arriba-izquierda (bandas anchas, sin almohadillado)."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx, dy = (x - cx) / max(rx, 0.5), (y - cy) / max(ry, 0.5)
                if dx * dx + dy * dy <= 1.0:
                    if solo is not None and not solo(x, y):
                        continue
                    v = base - luz * (0.75 * dx + 0.55 * dy)
                    self.p(x, y, ramp[clamp(int(v * len(ramp)), 0, len(ramp) - 1)])


def inclinar(r, out=None, ancla=None):
    """Lienzo recto → 64×64 de Tibia: cada fila se desplaza a la izquierda según su altura sobre el suelo.
    Con ancla, toda la capa se desplaza lo que toca a esa fila y no se inclina: la cabeza y el farol (que cuelga a
    plomo) quedan derechos, como las cabezas de los monjes de Tibia, y la cara no se deforma."""
    out = out or Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    src, dst = r.im.load(), out.load()
    for y in range(H):
        d = int(round((GY - (y if ancla is None else ancla)) * K))
        for x in range(W):
            if src[x, y][3]:
                sx = x - DX - d
                if 0 <= sx < 64:
                    dst[sx, y] = src[x, y]
    return out


def contorno(im, color=CONTORNO):
    px = im.load()
    orig = im.copy().load()
    for y in range(64):
        for x in range(64):
            if orig[x, y][3]:
                continue
            if any(0 <= a < 64 and 0 <= b < 64 and orig[a, b][3] for a, b in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                px[x, y] = color + (255,)
    return im


# ── piezas ───────────────────────────────────────────────────────────────────────────────────────────────────────
def habito(r, d, fase, paso, reposo):
    """Cuerpo: campana de tela empapada, con pliegues que se mecen, regueros de agua y el bajo manchado de ceniza."""
    lado = d in (1, 3)
    sgn = 1 if d == 1 else -1
    yt = 29 if not lado else 30
    hw0, hw1 = (8.5, 12.5) if not lado else (6.0, 10.0)
    meneo = 0 if reposo else paso * 0.8
    filas = {}
    for y in range(yt, GY + 1):
        v = (y - yt) / (GY - yt)
        hw = hw0 + (hw1 - hw0) * v ** 0.8
        if y - yt < 4:                                    # hombros redondeados
            hw *= math.sqrt(1 - ((4 - (y - yt)) / 5.0) ** 2)
        c = CX + meneo * v
        izq, der = c - hw, c + hw
        if lado:                                          # de perfil: espalda jorobada y vientre recto
            c = CX + sgn * (3 - 3 * v) + meneo * v
            joroba = 3.5 * math.exp(-((y - (yt + 4)) / 6.5) ** 2)
            izq, der = c - hw, c + hw
            if sgn > 0:
                izq -= joroba
            else:
                der += joroba
        filas[y] = (izq, der)
        for x in range(int(math.floor(izq)), int(math.ceil(der)) + 1):
            u = (x - (izq + der) / 2) / max((der - izq) / 2, 1)
            val = 0.60 - 0.42 * u - 0.22 * v
            # pliegues verticales: cresta clara a la izquierda, surco oscuro a la derecha
            for fu in ((-0.55, 0.0, 0.5) if not lado else (-0.3, 0.35)):
                fx = (izq + der) / 2 + fu * (der - izq) / 2 + meneo * 0.6 * v
                if v > 0.18:
                    if abs(x - fx) < 0.5:
                        val -= 0.22
                    elif abs(x - (fx - 1)) < 0.5:
                        val += 0.12
            r.p(x, y, HABITO[clamp(int(val * 5), 0, 4)])
    # bajo deshilachado y endurecido de ceniza (dos filas), con puntas que gotean
    for x in range(int(filas[GY][0]), int(filas[GY][1]) + 1):
        h = (x * 7 + 3) % 5
        if h == 0:
            r.p(x, GY, None) if False else r.p(x, GY, CENIZA[0])
        elif h in (1, 3):
            r.p(x, GY, CENIZA[1] if x < CX else CENIZA[0])
        if h == 2:
            r.p(x, GY - 1, CENIZA[0])
        if (x * 5) % 17 == 0:
            r.p(x, GY + 1, AGUA[1])                        # gota colgando del bajo
    # charquito a los lados
    for dx in (-hw1 - 2, -hw1 - 1, hw1 + 1, hw1 + 2, hw1 + 3):
        r.p(CX + dx, GY + 1, AGUA[0] if dx < 0 else AGUA[1] if dx == hw1 + 2 else AGUA[0])
    # regueros de agua que bajan por la tela (se mueven al caminar)
    regs = (-0.35, 0.15, 0.6) if not lado else (-0.1, 0.45)
    for i, ru in enumerate(regs):
        for k in range(3):
            y = yt + 8 + (fase * 3 + i * 9 + k) % 22
            if y in filas:
                izq, der = filas[y]
                x = (izq + der) / 2 + ru * (der - izq) / 2
                r.p(x, y, AGUA[2] if k == 2 else AGUA[1])
    # cordón de ceniza a la cintura, con el nudo y el cabo colgando
    yc = 41
    if yc in filas:
        izq, der = filas[yc]
        for x in range(int(math.ceil(izq)), int(math.floor(der)) + 1):
            r.p(x, yc, CENIZA[2] if x < (izq + der) / 2 - 2 else CENIZA[1])
        if d == 2:
            kx = (izq + der) / 2 + 2
            for k in range(1, 8):
                r.p(kx + (k > 4) * (1 if paso > 0 else 0), yc + k, CENIZA[1] if k < 6 else CENIZA[0])
            r.p(kx - 1, yc + 1, CENIZA[2])
        elif lado:
            kx = (izq + der) / 2 + sgn * 3
            for k in range(1, 6):
                r.p(kx, yc + k, CENIZA[1])
    return filas


def pies(r, d, paso, reposo):
    """Puntas de los zapatos asomando bajo el hábito, alternas al caminar."""
    if reposo:
        return
    if d in (1, 3):
        sgn = 1 if d == 1 else -1
        x = CX + sgn * (7 + round(paso * 2))
        for k in range(3):
            r.p(x + sgn * k, GY, HIERRO[0] if k < 2 else HIERRO[1])
    elif d == 2:
        x = CX - 4 if paso > 0 else CX + 3
        for k in range(3):
            r.p(x + k, GY + 1, HIERRO[0] if k else HIERRO[1])


def cabeza(r, d, bob):
    """Velo, toca, cara y los tapones de cera. Devuelve el centro de la cara."""
    lado = d in (1, 3)
    sgn = 1 if d == 1 else -1
    if d == 2:                                            # de frente
        hx, hy = CX - 1, 27 + bob
        r.elipse(hx, hy - 2, 7.5, 7, VELO, base=0.6)       # capucha del velo detrás (sobresale: joroba)
        for y in range(int(hy), 36):                       # caída del velo sobre los hombros
            hw = 7 + (y - hy) * 0.25
            c = hx + (y - hy) * K                          # la capa no se inclina: se compensa a mano
            for x in range(int(c - hw), int(c + hw) + 1):
                if not r.hay(x, y) or y < hy + 3:
                    u = (x - c) / hw
                    r.p(x, y, VELO[clamp(int((0.55 - 0.45 * u) * 4), 0, 3)])
        r.elipse(hx + 2, hy + 6, 6, 3, TOCA, base=0.55, solo=lambda x, y: y >= hy + 3)  # gorguera (babero de la toca)
        r.elipse(hx, hy, 5, 5.5, TOCA, base=0.62)          # toca que enmarca la cara
        r.elipse(hx, hy + 0.5, 3, 4, PIEL, base=0.62)      # cara
        # ojos cerrados, nariz, boca fina y arrugas
        for x in (hx - 2, hx - 1, hx + 1, hx + 2):
            r.p(x, hy, PIEL[0])
        r.p(hx - 2, hy - 1, PIEL[3])
        r.p(hx, hy + 1, PIEL[1]); r.p(hx, hy + 2, PIEL[0])
        r.p(hx - 1, hy + 3, PIEL[0]); r.p(hx + 1, hy + 3, PIEL[0]); r.p(hx, hy + 3, PIEL[1])
        # gotas en la frente de la toca
        r.p(hx + 3, hy - 4, AGUA[2])
        for ox in (-6, 5):                                 # tapones: a los dos lados, sobre el velo oscuro
            tapon(r, hx + ox, hy)
    elif d == 0:                                          # de espaldas: el velo lo tapa todo
        hx, hy = CX + 1, 27 + bob
        r.elipse(hx, hy - 1, 7.5, 7.5, VELO, base=0.62)
        for y in range(int(hy), 44):                       # el velo cae por la espalda hasta la cintura
            hw = 7.5 - max(0, y - hy - 6) * 0.35
            c = hx + (y - hy) * K
            for x in range(int(c - hw), int(c + hw) + 1):
                u = (x - c) / max(hw, 1)
                val = 0.58 - 0.45 * u - 0.1 * (y - hy) / 16
                if abs(x - round(c)) < 0.5 and y > hy + 4:
                    val -= 0.25                            # costura central
                r.p(x, y, VELO[clamp(int(val * 4), 0, 3)])
        r.p(hx - 3, hy - 6, VELO[3]); r.p(hx - 4, hy - 5, VELO[3])  # brillo de tela mojada
        for ox in (-8, 7):                                 # los tapones asoman a los lados
            tapon(r, hx + ox, hy + 1)
        r.p(hx + 6, hy + 10, AGUA[1]); r.p(hx + 6, hy + 11, AGUA[2])
    else:                                                 # de perfil: cabeza adelantada y baja, joroba detrás
        hx, hy = CX + sgn * 5, 29 + bob
        r.elipse(hx - sgn * 1.5, hy - 2, 6.5, 6.5, VELO, base=0.6)   # velo sobre la cabeza
        for y in range(int(hy - 1), 42):                   # caída del velo por la joroba
            x0 = hx - sgn * (2 + (y - hy) * 0.15) + max(0, y - hy) * K
            ancho = 5 + max(0, 8 - abs(y - (hy + 4))) * 0.4
            for k in range(int(ancho)):
                x = x0 - sgn * k
                val = 0.55 - 0.4 * sgn * (-k / ancho) - 0.1
                r.p(x, y, VELO[clamp(int(val * 4), 0, 3)])
        # toca: cara de perfil enmarcada; la parte de delante queda abierta
        r.elipse(hx + sgn * 1, hy, 4, 5.5, TOCA, base=0.62)
        r.elipse(hx + sgn * 2.5, hy + 0.5, 2.2, 4, PIEL, base=0.6)
        r.elipse(hx + sgn * 0.5 + 1, hy + 5.5, 3.5, 2, TOCA, base=0.5, solo=lambda x, y: y >= hy + 4)
        r.p(hx + sgn * 5, hy + 1, PIEL[1])                 # nariz
        r.p(hx + sgn * 3, hy - 1, PIEL[0]); r.p(hx + sgn * 4, hy - 1, PIEL[0])  # ojo cerrado
        r.p(hx + sgn * 4, hy + 3, PIEL[0])                 # boca
        tapon(r, hx - sgn * 1, hy)                         # el tapón de este lado, bien a la vista
    return hx, hy


def tapon(r, x, y):
    """Tapón de cera: bolita de 2×2 con brillo arriba-izquierda y sombra abajo-derecha."""
    x, y = int(round(x)), int(round(y))
    r.p(x, y, CERA[2]); r.p(x + 1, y, CERA[1]); r.p(x, y + 1, CERA[1]); r.p(x + 1, y + 1, CERA[0])


def manga(r, x0, y0, x1, y1, grueso=3.0):
    """Manga ancha del hábito, de un hombro a la mano."""
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / n
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        rr = grueso * (0.8 + 0.5 * t)                      # se ensancha hacia el puño
        r.elipse(x, y, rr, rr * 0.9, HABITO, base=0.62)


def mano(r, x, y):
    for dx, dy, c in ((-1, 0, PIEL[2]), (0, -1, PIEL[3]), (1, 0, PIEL[1]), (0, 1, PIEL[1]), (-1, 1, PIEL[1]), (1, 1, PIEL[0]), (0, 0, PIEL[2])):
        r.p(x + dx, y + dy, c)


def baculo(r, x, sentido, ancho=4):
    """Báculo de madera hasta el suelo con el cayado arriba, curvado hacia «sentido» (±1). Devuelve el gancho."""
    top = 5
    for y in range(top + 2, GY + 1):
        r.p(x, y, MADERA[2]); r.p(x + 1, y, MADERA[0] if y % 6 else MADERA[1])
    x0 = x + (1 if sentido > 0 else 0)
    curva = [(0, 1), (0, 0)] + [(sentido * k, -1) for k in range(1, ancho)] + [(sentido * ancho, 0), (sentido * ancho, 1)]
    for dx, dy in curva:
        r.p(x0 + dx, top + 1 + dy, MADERA[2] if dy < 0 else MADERA[1])
    return x0 + sentido * ancho, top + 2


def farol(r, gx, gy, fase, reposo, oscila):
    """Farol APAGADO colgando a plomo del gancho: tapa, marco de hierro, cristal oscuro sin luz y una vela muerta."""
    lx = gx + oscila
    r.p(gx, gy + 1, HIERRO[1]); r.p(round((gx + lx) / 2), gy + 2, HIERRO[2])
    ly = gy + 3
    for k in range(-1, 2):                                 # tapa
        r.p(lx + k, ly, HIERRO[2] if k < 0 else HIERRO[1])
    for k in range(-2, 3):
        r.p(lx + k, ly + 1, HIERRO[1] if k < 1 else HIERRO[0])
    for y in range(ly + 2, ly + 8):                        # cuerpo
        for k in range(-3, 4):
            if abs(k) == 3:
                c = HIERRO[1] if k < 0 else HIERRO[0]
            elif k == 0:
                c = HIERRO[0]
            else:
                c = VIDRIO[1] if k < 0 else VIDRIO[0]
            r.p(lx + k, y, c)
    r.p(lx - 2, ly + 2, VIDRIO[2]); r.p(lx - 2, ly + 3, VIDRIO[1])  # reflejo frío en el cristal
    r.p(lx + 1, ly + 7, TOCA[1]); r.p(lx + 1, ly + 6, TOCA[0]); r.p(lx + 1, ly + 5, HIERRO[0])  # cabo de vela y mecha negra
    for k in range(-2, 3):                                 # base
        r.p(lx + k, ly + 8, HIERRO[1] if k < 1 else HIERRO[0])
    r.p(lx, ly + 9, HIERRO[0])
    gy2 = ly + 11 + ((fase * 3) % 12 if not reposo else 1)  # gota que cae del farol
    r.p(lx, gy2, AGUA[2]); r.p(lx, gy2 - 1, AGUA[1])


def madre(fase, d, reposo):
    cuerpo, frente, cab, luz = Recto(), Recto(), Recto(), Recto()
    paso = 0 if reposo else math.sin(fase / 8 * 2 * math.pi)
    bob = 0 if reposo else (1 if fase in (2, 6) else 0)    # cabeceo de 1 px en el paso alto
    oscila = 0 if reposo else round(math.sin(fase / 8 * 2 * math.pi - 0.9) * 1.4)
    sgn = 1 if d == 1 else -1
    if d == 2:          # de frente: báculo en su mano izquierda (a nuestra derecha), farol hacia fuera
        bx = CX + 12 + round(paso * 0.6)
        pies(cuerpo, d, paso, reposo)
        habito(cuerpo, d, fase, paso, reposo)
        manga(cuerpo, CX - 7, 32 + bob, CX - 3, 38 + bob, 2.6)  # brazo derecho recogido sobre el vientre
        mano(cuerpo, CX - 2, 39 + bob)
        gancho = baculo(frente, bx, +1, 8)
        manga(frente, CX + 8, 31 + bob, bx - 1, 37 + bob, 2.8)
        mano(frente, bx, 38 + bob)
    elif d == 0:        # de espaldas: el báculo queda a nuestra izquierda
        bx = CX - 12 - round(paso * 0.6)
        habito(cuerpo, d, fase, paso, reposo)
        gancho = baculo(frente, bx, -1)
        manga(frente, CX - 8, 31 + bob, bx + 2, 37 + bob, 2.8)
    else:               # de perfil: el báculo va delante, el farol cuelga hacia donde camina
        bx = CX + sgn * 11 + round(paso * 1.5) * sgn - (1 if sgn < 0 else 0)
        capa_b = cuerpo if d == 1 else frente  # al este el brazo del báculo es el del fondo: báculo detrás
        gancho = baculo(capa_b, bx, sgn, 8 if sgn > 0 else 4)
        pies(cuerpo, d, paso, reposo)
        habito(cuerpo, d, fase, paso, reposo)
        manga(frente, CX + sgn * 1, 33 + bob, bx - sgn * 1, 37 + bob, 2.8)
        mano(frente, bx if sgn > 0 else bx + 1, 37 + bob)
    hx, hy = cabeza(cab, d, bob)
    farol(luz, gancho[0], gancho[1], fase, reposo, oscila)
    im = inclinar(cuerpo)
    if d == 3:
        inclinar(cab, im, ancla=hy)
        inclinar(frente, im)
    else:
        inclinar(frente, im) if d == 0 else None
        inclinar(cab, im, ancla=hy)
        if d != 0:
            inclinar(frente, im)
    inclinar(luz, im, ancla=gancho[1])
    return contorno(im)


def generar():
    tira = Image.new("RGBA", (64 * 36, 64), (0, 0, 0, 0))
    for k in range(36):
        d = k % 4
        reposo = k < 4
        fase = 0 if reposo else (k - 4) // 4
        tira.paste(madre(fase, d, reposo), (k * 64, 0))
    tira.save(AQUI / "sprites.png")
    (AQUI / "criatura.json").write_text(json.dumps({"id": ID, "nombre": NOMBRE, "base": BASE}, ensure_ascii=False) + "\n")
    vista = Image.new("RGBA", (64 * 12, 64), (70, 66, 62, 255))
    vista.alpha_composite(tira.crop((0, 0, 64 * 12, 64)))
    vista.resize((64 * 12 * 3, 64 * 3), Image.NEAREST).save(AQUI / "preview.png")
    print(f"madre_sorda {ID} ok")


if __name__ == "__main__":
    generar()
