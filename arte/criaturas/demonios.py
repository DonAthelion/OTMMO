# Demonios del Brujo (diseño propio de OT-MMO, el Pozo bajo el Último Faro y la ceniza de las Tierras Grises):
#   tizon      Tizón del Pozo: brasa de carbón flotante con grietas encendidas y un solo ojo (a distancia).
#   carcelero  Carcelero del Pozo: mole de piedra de ceniza con yelmo-jaula, cadenas y un núcleo de brasa (aguanta).
#   ojo        Ojo del Pozo: ojo pálido envuelto en humo gris con tentáculos (rama Marchitez, Visión del Pozo).
#   python3 arte/criaturas/demonios.py → arte/criaturas/<nombre>/sprites.png + preview.png (+ criatura.json)
# Formato de la tira (igual que las bases de Tibia de 36 imágenes 64×64): reposo N, E, S, O y 8 pasos × (N, E, S, O).
# Perspectiva de Tibia: la criatura se apoya abajo a la derecha del lienzo de 64 y lo alto se va arriba-izquierda;
# luz de arriba a la izquierda; contorno oscuro en el borde de abajo y la derecha.
import json
import math
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
# paleta común (ceniza, carbón, brasa, pálido del Pozo)
CARBON = [(20, 17, 16), (38, 32, 30), (58, 50, 46), (84, 74, 68)]
BRASA = [(150, 44, 18), (228, 98, 32), (255, 168, 64), (255, 226, 140)]
CENIZA = [(52, 50, 54), (86, 84, 90), (124, 122, 128), (166, 164, 168), (204, 202, 204)]
HIERRO = [(30, 30, 36), (62, 62, 72), (104, 104, 116)]
POZO = [(64, 40, 86), (120, 78, 150), (190, 150, 210), (236, 220, 240)]
CONTORNO = (14, 11, 12)
DIRS = ("N", "E", "S", "O")


class Lienzo:
    def __init__(self):
        self.im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        self.px = self.im.load()

    def p(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < 64 and 0 <= y < 64:
            self.px[x, y] = tuple(c) + (255,)

    def hay(self, x, y):
        return 0 <= x < 64 and 0 <= y < 64 and self.px[x, y][3] > 0

    def elipse(self, cx, cy, rx, ry, ramp, luz=(-0.5, -0.6)):
        """Elipse rellena con sombreado por bandas (luz arriba-izquierda)."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx, dy = (x - cx) / max(rx, 0.5), (y - cy) / max(ry, 0.5)
                d = dx * dx + dy * dy
                if d <= 1.0:
                    l = -(dx * luz[0] + dy * luz[1]) * 0.8 + (1 - d) * 0.5
                    k = max(0, min(len(ramp) - 1, int((l + 0.6) / 1.6 * len(ramp))))
                    self.p(x, y, ramp[k])

    def contorno(self):
        """Contorno oscuro selectivo: abajo y a la derecha siempre; arriba-izquierda solo donde el color es claro."""
        orig = self.im.copy().load()
        for y in range(64):
            for x in range(64):
                if orig[x, y][3]:
                    continue
                vecinos = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                if any(0 <= a < 64 and 0 <= b < 64 and orig[a, b][3] for a, b in vecinos):
                    self.px[x, y] = CONTORNO + (255,)


def tizon(fase, d, reposo):
    L = Lienzo()
    bob = math.sin(fase / 8 * 2 * math.pi) * 1.5 if not reposo else 0
    cx, cy = 45, 42 + bob
    # estela de brasas que cae
    for i in range(6):
        t = (fase * 3 + i * 5) % 14
        L.p(cx + 2 + (i % 3) - 1, cy + 9 + t * 0.6, BRASA[1 if t < 7 else 0])
    # cuerpo: bloque de carbón irregular
    L.elipse(cx, cy, 9, 8, CARBON)
    L.elipse(cx - 3, cy - 5, 5, 4, CARBON)
    L.elipse(cx + 4, cy - 3, 4, 4, CARBON)
    # grietas encendidas
    grietas = [(-4, 1), (-3, 2), (-2, 2), (-1, 3), (2, -1), (3, 0), (3, 1), (4, 2), (-5, -3), (-4, -2), (0, 5), (1, 6)]
    brillo = 2 if fase % 4 < 2 else 1
    for gx, gy in grietas:
        if d == 0 or not (-1 <= gx <= 2 and -2 <= gy <= 1):
            L.p(cx + gx, cy + gy, BRASA[brillo])
    # brazos de humo en llamas a los lados
    lado = [(-1, 0), (1, 0)] if d in (0, 2) else ([(1, 0)] if d == 1 else [(-1, 0)])
    for sx, _ in lado:
        for k in range(4):
            L.p(cx + sx * (9 + k), cy - 1 - k + (1 if fase % 2 else 0), BRASA[2 - k // 2])
    # el ojo
    L.contorno()
    if d != 0:                                   # el ojo, encima del contorno para que se lea bien
        ox = {1: 4, 2: 0, 3: -4}[d]
        ey = cy - 3
        for dx in range(-2, 3):
            for dy in range(-2, 3):
                if abs(dx) + abs(dy) <= 3:
                    L.p(cx + ox + dx, ey + dy, BRASA[1] if abs(dx) == 2 or abs(dy) == 2 else BRASA[3])
        L.p(cx + ox + (1 if d == 1 else -1 if d == 3 else 0), ey, (60, 12, 0))
        L.p(cx + ox + (1 if d == 1 else -1 if d == 3 else 0), ey + 1, (60, 12, 0))
    return L.im


PIEDRA = [(34, 31, 32), (54, 49, 48), (78, 71, 67), (104, 96, 89), (134, 125, 115), (166, 157, 145)]  # ceniza cálida


def ruido(x, y):
    return ((x * 73856093) ^ (y * 19349663)) % 7


def roca(L, cx, cy, rx, ry, ramp, textura=True):
    """Bulto de piedra: rampa de 6 tonos con luz arriba-izquierda y vetas de textura (como la piedra de Tibia)."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx, dy = (x - cx) / max(rx, 0.5), (y - cy) / max(ry, 0.5)
            d2 = dx * dx + dy * dy
            if d2 <= 1.0:
                l = (-dx * 0.55 - dy * 0.75) * 0.9 + (1 - d2) * 0.6
                k = int((l + 0.75) / 1.9 * len(ramp))
                if textura:
                    k += (-1 if ruido(x, y) == 0 else 1 if ruido(x, y) == 1 else 0)
                L.p(x, y, ramp[max(0, min(len(ramp) - 1, k))])


def carcelero(fase, d, reposo):
    """Carcelero del Pozo: mole encorvada de piedra de ceniza, hombros de roca, brazos largos con cadenas y grilletes
    rotos, cabeza hundida entre los hombros dentro de un yelmo-jaula de hierro, y grietas de brasa en el pecho."""
    L = Lienzo()
    paso = 0 if reposo else math.sin(fase / 8 * 2 * math.pi)
    lado = d in (1, 3)
    sgn = 1 if d == 1 else -1                     # hacia dónde mira de perfil
    ob = lambda y: -(60 - y) * 0.34               # perspectiva oblicua marcada, como los gólems de Tibia
    cx, pie = 47, 61
    # piernas cortas y gruesas (de perfil, una delante de otra)
    piernas = ((-5, paso), (5, -paso)) if not lado else ((-3 * sgn, paso), (3 * sgn, -paso))
    for px_, s in sorted(piernas, key=lambda t: t[0] * (sgn if lado else 0)):
        lx = cx + px_ + (s * 2.5 * sgn if lado else 0)
        alza = max(0, s) * 2 if not lado else 0
        roca(L, lx + ob(55), pie - 5 - alza, 3.5, 5, PIEDRA)
        roca(L, lx + 0.5 + ob(59), pie - 1 - alza, 4, 2, PIEDRA[:4], False)
    # tronco encorvado
    ancho = 13 if not lado else 10
    roca(L, cx + ob(46) + (2 * sgn if lado else 0), 46, ancho, 11, PIEDRA)
    roca(L, cx + ob(36) + (3 * sgn if lado else 0), 36, ancho + 2, 8, PIEDRA)
    # grietas de brasa (pecho de frente, espalda de espaldas, costado de perfil)
    brillo = 2 if (fase % 4 < 2 or reposo) else 1
    grietas = [(0, -2), (1, -1), (1, 0), (0, 1), (-1, 2), (2, 1), (3, 2), (-2, -3)]
    if d == 2:
        for gx, gy in grietas:
            L.p(cx + ob(44) + gx, 44 + gy, BRASA[brillo + (1 if (gx, gy) == (1, 0) else 0)])
    elif d == 0:
        for gx, gy in grietas[:5]:
            L.p(cx + ob(42) + gx - 1, 42 + gy, BRASA[1])
    # brazos largos: el de atrás primero
    brazos = (-1, 1) if not lado else ((-sgn,), (sgn,))[0] + (sgn,)
    for b in (brazos if not lado else (-sgn, sgn)):
        if lado and b == -sgn:
            continue                               # de perfil el brazo de atrás queda tapado
        bx = cx + b * (ancho + 2) + (2 * sgn if lado else 0)
        vaiven = (paso * 2 * b) if not lado else paso * 3 * sgn
        alto = 31 if b < 0 else 34                # hombro izquierdo más alto: mole torcida
        roca(L, bx + ob(alto), alto, 6.5, 5.5, PIEDRA)  # hombro
        for k, y in enumerate(range(alto + 3, 55)):
            x = bx + ob(y) + vaiven * (y - 39) / 16
            for dx in range(-3, 4):
                L.p(x + dx, y, PIEDRA[max(0, min(5, 3 + (1 if dx < 0 else 0) - (1 if dx >= 2 else 0) - (1 if ruido(int(x) + dx, y) == 0 else 0)))])
        fx = bx + ob(56) + vaiven
        roca(L, fx, 56, 4.5, 3.5, PIEDRA)          # puño
        # cadena enrollada y grillete roto colgando
        for k, y in enumerate(range(44, 52, 2)):
            x = bx + ob(y) + vaiven * (y - 39) / 16
            L.p(x - 2, y, HIERRO[2]); L.p(x - 1, y + 1, HIERRO[1]); L.p(x + 1, y, HIERRO[1]); L.p(x + 2, y + 1, HIERRO[0])
        L.p(fx + 1, 59, HIERRO[2]); L.p(fx + 2, 60, HIERRO[1]); L.p(fx + 1, 61, HIERRO[0])
    # cabeza hundida entre los hombros: yelmo-jaula de hierro con rampa propia
    hx, hy = cx + ob(27) + ({1: 3, 3: -3}.get(d, 0)), 28
    roca(L, hx, hy, 6, 5.5, [HIERRO[0], HIERRO[1], HIERRO[1], HIERRO[2], (150, 150, 162)], False)
    for x in range(int(hx) - 4, int(hx) + 5, 2):     # barrotes
        for y in range(hy - 4, hy + 5):
            if L.hay(x, y):
                L.p(x, y, HIERRO[0])
    L.p(hx - 2, hy - 4, (180, 180, 190))              # brillo del metal arriba-izquierda
    if d != 0:
        ox = {1: 2, 2: 0, 3: -2}[d]
        for ex in ((-2, 1) if d == 2 else (0,)):
            L.p(hx + ox + ex, hy, BRASA[3]); L.p(hx + ox + ex + 1, hy, BRASA[2])
    L.contorno()
    return L.im


def ojo(fase, d, reposo):
    L = Lienzo()
    bob = math.sin(fase / 8 * 2 * math.pi) * 2 if not reposo else 0
    cx, cy = 45, 38 + bob
    # tentáculos de humo que ondulan hacia abajo
    for t in range(4):
        fx = cx - 6 + t * 4
        for k in range(10):
            ondula = math.sin((k + fase + t * 2) * 0.8) * 1.5
            L.p(fx + ondula, cy + 6 + k, CENIZA[3 - min(3, k // 3)])
            if k < 6:
                L.p(fx + 1 + ondula, cy + 6 + k, CENIZA[2])
    # velo de humo, con remolinos oscuros que giran
    L.elipse(cx, cy, 10, 9, CENIZA)
    L.elipse(cx - 4, cy - 6, 5, 4, CENIZA)
    for k in range(14):
        ang = k * 0.45 + fase * 0.4
        r = 4 + k * 0.4
        L.p(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 0.8, CENIZA[1])
    # el ojo (siempre se ve: mira hacia donde va, de espaldas se ve el reflejo violeta en el humo)
    if d == 0:
        for dx, dy in ((-3, -1), (-2, 0), (2, -1), (3, 0), (0, 2)):
            L.p(cx + dx, cy + dy, POZO[1])
    else:
        ox = {1: 3, 2: 0, 3: -3}[d]
        L.elipse(cx + ox, cy, 6, 5, [POZO[1], POZO[2], POZO[2], POZO[2]])   # halo violeta
        L.elipse(cx + ox, cy, 5, 4, [POZO[3], POZO[3], (250, 246, 236), (250, 246, 236)])
        parpadeo = (fase % 8 == 5) and not reposo
        if parpadeo:
            for x in range(-5, 6):
                L.p(cx + ox + x, cy, CENIZA[1])
        else:
            L.elipse(cx + ox + (1 if d == 1 else -1 if d == 3 else 0), cy, 2, 2, [POZO[0], POZO[1], POZO[1]])
            L.p(cx + ox + (1 if d == 1 else -1 if d == 3 else 0), cy, (10, 4, 14))
            L.p(cx + ox - 1, cy - 2, (255, 255, 255))
    L.contorno()
    return L.im


DEMONIOS = {
    "tizon": (tizon, 2010, "Tizón del Pozo"),
    "carcelero": (carcelero, 2011, "Carcelero del Pozo"),
    "ojo": (ojo, 2012, "Ojo del Pozo"),
}

for nombre, (fn, oid, titulo) in DEMONIOS.items():
    tira = Image.new("RGBA", (64 * 36, 64), (0, 0, 0, 0))
    for k in range(36):
        d = k % 4
        reposo = k < 4
        fase = 0 if reposo else (k - 4) // 4
        tira.paste(fn(fase, d, reposo), (k * 64, 0))
    (AQUI / nombre).mkdir(exist_ok=True)
    tira.save(AQUI / nombre / "sprites.png")
    # base 27 (lobo): misma estructura de 36 imágenes 64×64 (4 en reposo + 4×8 caminando)
    (AQUI / nombre / "criatura.json").write_text(json.dumps({"id": oid, "nombre": titulo, "base": 27}, ensure_ascii=False) + "\n")
    vista = Image.new("RGBA", (64 * 12, 64), (70, 66, 62, 255))
    vista.alpha_composite(tira.crop((0, 0, 64 * 12, 64)))
    vista.resize((64 * 12 * 3, 64 * 3), Image.NEAREST).save(AQUI / nombre / "preview.png")
    print(nombre, oid, "ok")
