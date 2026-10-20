"""Iconos de habilidad de OT-MMO (etapa 9 del rediseño). 32x32, uno por habilidad.
Fuente única: este script. Genera la tira de 32 px y la de 20 px (enfriamientos) que usa el cliente
(client/otclient/data/images/game/spells/otmmo-*.png); el orden de la tira = clientId en spells.lua.
Paleta: hierro/ceniza de la piel + un acento por clase (Guardián oro, Druida verde, Hechicero arcano).
Luz desde arriba a la izquierda.
"""
import sys
from pathlib import Path
sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite, ramp, mix
from PIL import Image

AQUI = Path(__file__).resolve().parent
SALIDA = AQUI.parent.parent / "client/otclient/data/images/game/spells"

ASH, I950, I800, I700, I500, I300, BONE = "#0e0d0b", "#13110e", "#24211b", "#302c24", "#4b4539", "#8a8170", "#ebe5d8"
ORO = ["#3a2c17", "#6b5230", "#a3824c", "#c7a86b", "#ecd9a6"]
VERDE = ["#16261a", "#2c4a2a", "#4f7a3f", "#7fae5a", "#c4e39a"]
ARCANO = ["#1c1530", "#3a2a63", "#6550a8", "#9c86e0", "#dcd0ff"]
HIELO = ["#12233a", "#24466e", "#4a7fb3", "#8cc2e8", "#e2f4ff"]
SANGRE = "#a5463b"


def base(acento):
    """Fondo común: ceniza con viñeta y un tinte de la clase arriba a la izquierda; marco de hierro."""
    s = Sprite(32, 32)
    s.rect(0, 0, 31, 31, ASH)
    # resplandor de la clase en tres pasos suaves (sin borde duro)
    for r, t in [(17, 0.25), (13, 0.5), (9, 0.8)]:
        s.circle(11, 10, r, mix(I950, acento[0], t), fill=True)
    s.rect(0, 0, 31, 31, I500, fill=False)
    s.line(1, 1, 30, 1, I700)
    s.line(1, 1, 1, 30, I700)
    return s


def golpe_aturdidor():
    s = base(ORO)
    # maza: mango en diagonal y cabeza arriba a la derecha
    for d in range(3):
        s.line(6 + d, 26, 16 + d, 16, ["#5a4128", "#7a5a38", "#5a4128"][d])   # mango de madera
    s.rect(5, 25, 8, 27, ORO[2])                                             # pomo
    s.circle(20, 11, 6, I500, fill=True); s.circle(19, 10, 5, I300, fill=True)
    s.circle(18, 9, 2, BONE, fill=True)
    for x, y in [(20, 3), (27, 11), (20, 18), (13, 11), (25, 6), (25, 16), (15, 6)]:  # púas
        s.px(x, y, I300); s.px(x, y + 1 if y < 11 else y - 1, I500)
    # estrellas del aturdimiento
    for cx, cy in [(8, 8), (26, 21), (11, 15)]:
        s.px(cx, cy, ORO[4]); s.px(cx - 1, cy, ORO[3]); s.px(cx + 1, cy, ORO[3]); s.px(cx, cy - 1, ORO[3]); s.px(cx, cy + 1, ORO[3])
    return s


def provocacion():
    s = base(ORO)
    # yelmo de frente
    s.polygon([(10, 12), (12, 7), (18, 7), (20, 12), (20, 25), (10, 25)], I500)   # yelmo cerrado
    s.polygon([(10, 12), (12, 7), (17, 7), (19, 12), (19, 24), (10, 24)], I300, )
    s.rect(11, 14, 19, 15, ASH)                       # ranura de la visera
    s.line(15, 17, 15, 23, I500)                       # nervio
    s.line(12, 8, 12, 12, BONE); s.px(13, 8, BONE)     # luz
    s.rect(14, 4, 16, 6, SANGRE); s.px(15, 3, SANGRE)  # penacho
    s.outline(ASH, where="outside")
    # ondas del grito (oro), a la derecha
    for r, c in [(5, ORO[3]), (8, ORO[2]), (11, ORO[1])]:
        for dy in range(-r + 2, r - 1):
            x = 20 + int((r * r - dy * dy) ** 0.5)
            if x < 30:
                s.px(x, 16 + dy, c)
    s.rect(4, 8, 5, 15, SANGRE); s.rect(4, 17, 5, 18, SANGRE)   # signo «!»
    return s


def muro_de_escudos():
    s = base(ORO)
    pts = [(8, 6), (24, 6), (24, 16), (16, 27), (8, 16)]
    s.polygon(pts, I300)
    s.polygon([(10, 8), (22, 8), (22, 16), (16, 24), (10, 16)], I500)
    s.rect(15, 9, 17, 22, ORO[3]); s.rect(11, 13, 21, 15, ORO[3])          # cruz
    s.line(16, 9, 16, 22, ORO[4]); s.line(11, 14, 21, 14, ORO[4])
    s.line(8, 6, 24, 6, BONE); s.line(8, 6, 8, 15, BONE)                    # luz arriba-izquierda
    s.outline(ASH, where="outside")
    return s


def curacion_directa():
    s = base(VERDE)
    s.circle(16, 16, 9, VERDE[1], fill=True); s.circle(15, 15, 7, VERDE[2], fill=True)
    s.rect(13, 8, 18, 23, VERDE[3]); s.rect(8, 13, 23, 18, VERDE[3])        # cruz de luz
    s.rect(14, 9, 16, 22, VERDE[4]); s.rect(9, 14, 22, 16, VERDE[4])
    s.rect(14, 14, 16, 16, BONE)
    for x, y in [(6, 7), (25, 9), (24, 25)]:
        s.px(x, y, VERDE[4])
    return s


def regeneracion():
    s = base(VERDE)
    s.line(16, 26, 16, 14, VERDE[1]); s.line(17, 26, 17, 14, VERDE[2])        # tallo
    s.ellipse(6, 9, 16, 16, VERDE[2]); s.ellipse(7, 9, 15, 14, VERDE[3], only=VERDE[2])   # hoja izq.
    s.ellipse(17, 6, 27, 13, VERDE[2]); s.ellipse(18, 6, 26, 11, VERDE[3], only=VERDE[2])  # hoja der.
    s.line(8, 12, 15, 13, VERDE[1]); s.line(19, 9, 26, 9, VERDE[1])          # nervios
    s.rect(11, 26, 22, 28, I700); s.line(11, 26, 22, 26, I500)              # tierra
    for x, y in [(6, 21), (26, 18), (22, 3)]:
        s.px(x, y, VERDE[4])
    return s


def raices():
    s = base(VERDE)
    s.rect(2, 26, 29, 29, I700); s.line(2, 26, 29, 26, I500)
    OSC, MED, CLA = "#3d2c1b", "#6b4e30", "#94704a"
    # raíz izquierda: sube y se curva hacia el centro
    for pts in ([(5, 26), (6, 18), (9, 11), (14, 7)], [(26, 26), (25, 18), (22, 11), (17, 7)], [(14, 26), (16, 19), (15, 13)]):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            s.line(x0 - 1, y0, x1 - 1, y1, OSC); s.line(x0, y0, x1, y1, MED); s.line(x0 + 1, y0, x1 + 1, y1, OSC)
            s.line(x0, y0, x1, y1 + 1, CLA) if x1 < 16 else None
    for x, y in [(14, 6), (17, 6), (15, 12), (8, 12), (23, 12)]:              # brotes
        s.px(x, y, VERDE[3]); s.px(x + 1, y, VERDE[2])
    s.line(7, 20, 24, 20, OSC); s.line(7, 19, 24, 19, MED)                   # se entrelazan
    return s


def proyectil_arcano():
    s = base(ARCANO)
    s.line(6, 26, 17, 15, ARCANO[1]); s.line(8, 26, 18, 16, ARCANO[1]); s.line(6, 24, 16, 14, ARCANO[1])
    s.line(9, 23, 17, 15, ARCANO[2]); s.line(12, 20, 17, 15, ARCANO[3])      # estela que se afina
    for x, y in [(5, 21), (11, 27), (8, 18), (14, 24)]:                      # chispas
        s.px(x, y, ARCANO[3])
    s.circle(22, 10, 6, ARCANO[2], fill=True); s.circle(21, 9, 4, ARCANO[3], fill=True)
    s.circle(20, 8, 2, ARCANO[4], fill=True); s.px(19, 7, BONE)
    return s


def nova_de_hielo():
    s = base(HIELO)
    c = (16, 16)
    for dx, dy in [(1, 0), (0, 1), (1, 1), (1, -1)]:
        s.line(c[0] - 11 * dx, c[1] - 11 * dy, c[0] + 11 * dx, c[1] + 11 * dy, HIELO[2])
    s.line(5, 16, 27, 16, HIELO[3]); s.line(16, 5, 16, 27, HIELO[3])
    for (x, y) in [(5, 16), (27, 16), (16, 5), (16, 27)]:                 # puntas
        s.circle(x, y, 1, HIELO[4], fill=True)
    s.circle(16, 16, 3, HIELO[3], fill=True); s.circle(16, 16, 1, BONE, fill=True)
    return s


def escudo_arcano():
    s = base(ARCANO)
    s.circle(16, 16, 11, ARCANO[2]); s.circle(16, 16, 10, ARCANO[1])
    s.circle(16, 16, 7, ARCANO[3])
    s.polygon([(16, 10), (21, 19), (11, 19)], ARCANO[2], fill=False)         # runa
    s.px(16, 15, ARCANO[4]); s.px(16, 16, ARCANO[4])
    for x, y in [(9, 8), (8, 9), (10, 7)]:                                   # reflejo arriba-izquierda
        s.px(x, y, ARCANO[4])
    return s


# Orden = clientId en modules/gamelib/spells.lua
ICONOS = [golpe_aturdidor, provocacion, muro_de_escudos, curacion_directa, regeneracion, raices,
          proyectil_arcano, nova_de_hielo, escudo_arcano]

if __name__ == "__main__":
    tmp = AQUI / "piezas"; tmp.mkdir(exist_ok=True)
    piezas = []
    for i, f in enumerate(ICONOS):
        p = tmp / f"{i}-{f.__name__}.png"
        f().save_png(str(p))
        piezas.append(Image.open(p).convert("RGBA"))
    tira = Image.new("RGBA", (32 * len(piezas), 32))
    for i, im in enumerate(piezas):
        tira.paste(im, (32 * i, 0))
    SALIDA.mkdir(parents=True, exist_ok=True)
    tira.save(SALIDA / "otmmo-32x32.png")
    tira.resize((20 * len(piezas), 20), Image.NEAREST if False else Image.LANCZOS).save(SALIDA / "otmmo-20x20.png")
    tira.resize((tira.width * 6, 32 * 6), Image.NEAREST).save(AQUI / "preview.png")
    print("ok", SALIDA)
