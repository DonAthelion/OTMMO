"""Iconos de habilidades de jefe (avisos estilo DBM). 32x32, mismo estilo que arte/iconos-habilidades.
Fuente única: este script. Genera client/otclient/data/images/game/avisos/jefe-32.png (barras de próximas)
y jefe-64.png (banda principal, x2 sin suavizar). El orden de la tira = ICONOS en game_avisos.lua.
Acento por tipo de aviso: ¡ESCÓNDETE! amarillo hueso, ¡DEFIÉNDETE! naranja, ¡INTERRUMPE! morado.
"""
import sys
from pathlib import Path
sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "iconos-habilidades"))
from pixelstudio import Sprite, mix
from PIL import Image
from build import base, ASH, I950, I800, I700, I500, I300, BONE, SANGRE, ARCANO

AQUI = Path(__file__).resolve().parent
SALIDA = AQUI.parent.parent / "client/otclient/data/images/game/avisos"

HUESO = ["#2a2414", "#5a4a24", "#9c8440", "#e8c050", "#fbeaa8"]
FUEGO = ["#2e160c", "#6a2e14", "#b4541e", "#e8823a", "#ffc890"]
MALDITO = ["#1e0f2a", "#40205e", "#7a3fae", "#b56ae0", "#ecc8ff"]


def craneo(s, cx, cy, hueso, sombra, ojos):
    """Cráneo de frente, 12x12 aprox."""
    s.circle(cx, cy, 6, sombra, fill=True)
    s.circle(cx - 1, cy - 1, 5, hueso, fill=True)
    s.rect(cx - 4, cy + 4, cx + 3, cy + 7, hueso)                  # mandíbula
    s.rect(cx - 4, cy + 7, cx + 3, cy + 7, sombra)
    for x in range(cx - 3, cx + 3, 2):                             # dientes
        s.px(x, cy + 5, sombra)
    s.rect(cx - 4, cy - 1, cx - 2, cy + 1, ojos); s.rect(cx + 1, cy - 1, cx + 3, cy + 1, ojos)
    s.px(cx, cy + 2, ASH); s.px(cx - 1, cy + 3, ASH)               # nariz
    s.px(cx - 4, cy - 4, BONE); s.px(cx - 3, cy - 5, BONE)         # luz arriba-izquierda


def grito_sepulcral():
    s = base(HUESO)
    craneo(s, 12, 14, HUESO[3], HUESO[1], ASH)
    s.rect(9, 19, 14, 21, ASH)                                       # boca abierta en grito
    # ondas del grito hacia la derecha
    for r, c in [(6, HUESO[4]), (9, HUESO[3]), (12, HUESO[2])]:
        for dy in range(-r + 2, r - 1):
            x = 17 + int((r * r - dy * dy) ** 0.5)
            if x < 31:
                s.px(x, 18 + dy, c)
    return s


def mazazo_del_monarca():
    s = base(FUEGO)
    import math
    # mango de madera desde arriba a la derecha hasta la cabeza
    for d in range(3):
        s.line(26 + d - 1, 3, 15 + d - 1, 16, ["#5a4128", "#7a5a38", "#5a4128"][d])
    s.rect(25, 2, 28, 4, FUEGO[3])                                            # pomo de bronce
    # cabeza: bloque de hierro perpendicular al mango, centrado en (12,19)
    dx, dy = -11 / math.hypot(11, 13), 13 / math.hypot(11, 13)                # dirección del mango
    px, py = dy, -dx                                                            # perpendicular
    def esquina(a, b):
        return (round(12 + px * a + dx * b), round(19 + py * a + dy * b))
    s.polygon([esquina(-8, -4), esquina(8, -4), esquina(8, 4), esquina(-8, 4)], I700)
    s.polygon([esquina(-7, -3), esquina(7, -3), esquina(7, 3), esquina(-7, 3)], I300)
    s.polygon([esquina(-2, -4), esquina(2, -4), esquina(2, 4), esquina(-2, 4)], I500)     # zuncho central
    s.line(*esquina(-7, -3), *esquina(7, -3), BONE)                           # filo iluminado
    # impacto en el suelo
    s.line(2, 30, 29, 30, FUEGO[1])
    for x, y in [(3, 27), (20, 28), (24, 26), (5, 24), (22, 24)]:
        s.px(x, y, FUEGO[4])
    s.line(6, 29, 3, 26, FUEGO[3]); s.line(17, 29, 21, 26, FUEGO[3])
    return s


def maldicion():
    s = base(MALDITO)
    # runa de maldición: ojo dentro de un círculo con picos
    s.circle(16, 16, 11, MALDITO[2]); s.circle(16, 16, 10, MALDITO[1])
    for x, y in [(16, 3), (29, 16), (16, 29), (3, 16), (7, 7), (25, 7), (25, 25), (7, 25)]:
        s.px(x, y, MALDITO[3])
    s.polygon([(7, 16), (12, 11), (20, 11), (25, 16), (20, 21), (12, 21)], MALDITO[2])   # ojo
    s.polygon([(8, 16), (12, 12), (20, 12), (24, 16), (20, 20), (12, 20)], MALDITO[4])
    s.circle(16, 16, 3, MALDITO[1], fill=True); s.circle(16, 16, 1, ASH, fill=True)
    s.px(15, 15, BONE)
    # lágrimas de sombra
    s.line(12, 21, 11, 25, MALDITO[2]); s.line(20, 21, 21, 25, MALDITO[2])
    return s


HIELO_AZ = ["#0f1e30", "#1e3c66", "#3d6fb0", "#5aa8e0", "#cfe8ff"]
VERDE_M = ["#0f2416", "#1f4a2c", "#3f8a55", "#6ac08a", "#c8f0d4"]


def golpe_del_monarca():
    s = base(FUEGO)
    # espada ancha en diagonal con un abanico de corte delante (el cono)
    for r, c in [(12, FUEGO[1]), (10, FUEGO[2]), (8, FUEGO[3])]:
        for dy in range(-r + 1, r):
            x = 6 + int((r * r - dy * dy) ** 0.5)
            if x < 30:
                s.px(x, 16 + dy, c)
    s.line(4, 27, 20, 11, I300); s.line(5, 27, 21, 11, BONE); s.line(4, 26, 20, 10, I500)   # hoja
    s.line(21, 10, 26, 5, I700); s.line(22, 10, 27, 5, I500)                              # punta
    s.rect(3, 24, 8, 25, FUEGO[3]); s.rect(5, 22, 6, 27, FUEGO[3])                         # guarda
    s.px(3, 28, FUEGO[4]); s.px(2, 29, FUEGO[2])                                           # pomo
    return s


def llamado_de_los_muertos():
    s = base(VERDE_M)
    # mano esquelética que sale de la tierra
    s.rect(2, 26, 29, 29, "#3a2a1a"); s.line(2, 26, 29, 26, "#5a4128")
    for x, top in [(10, 9), (13, 6), (16, 5), (19, 7)]:          # dedos
        s.rect(x, top, x + 1, 19, BONE); s.px(x, top + 4, I300); s.px(x, top + 8, I300)
    s.line(22, 18, 25, 13, BONE); s.line(23, 18, 26, 13, BONE)    # pulgar
    s.rect(9, 18, 23, 21, BONE); s.rect(12, 21, 19, 26, BONE)      # palma y muñeca
    s.line(12, 22, 12, 26, I300)
    for x, y in [(6, 12), (26, 8), (5, 20), (27, 22)]:            # almas verdes
        s.px(x, y, VERDE_M[4]); s.px(x, y + 1, VERDE_M[3])
    return s


def marca_de_la_muerte():
    s = base(HIELO_AZ)
    # cráneo pequeño dentro de una diana
    for r, c in [(13, HIELO_AZ[2]), (10, HIELO_AZ[1]), (7, HIELO_AZ[3])]:
        s.circle(16, 16, r, c)
    for x in (2, 29):
        s.line(x, 16, x + (3 if x == 2 else -3), 16, HIELO_AZ[4])
    for y in (2, 29):
        s.line(16, y, 16, y + (3 if y == 2 else -3), HIELO_AZ[4])
    s.circle(16, 15, 4, BONE, fill=True)
    s.rect(14, 18, 18, 20, BONE)
    s.px(14, 15, ASH); s.px(15, 15, ASH); s.px(17, 15, ASH); s.px(18, 15, ASH)
    s.px(16, 17, ASH)
    return s


def estallido_de_la_cripta():
    s = base(SANGRE_R)
    # suelo que revienta: grietas y llamarada
    s.rect(2, 24, 29, 29, I700)
    for x0, x1 in [(4, 9), (12, 20), (23, 28)]:
        s.line(x0, 24, x1, 29, ASH)
    for r, c in [(11, SANGRE_R[1]), (8, SANGRE_R[2]), (5, SANGRE_R[3]), (2, SANGRE_R[4])]:
        s.circle(16, 22, r, c, fill=True)
    s.rect(2, 25, 29, 29, I700)
    s.line(2, 25, 29, 25, I500)
    for x, y in [(6, 8), (25, 6), (10, 4), (21, 11), (16, 3)]:     # escombros
        s.rect(x, y, x + 1, y + 1, I300)
    return s


SANGRE_R = ["#2a0c0a", "#6a1a14", "#b0362a", "#e04a3b", "#ffb0a0"]

ICONOS = [grito_sepulcral, mazazo_del_monarca, maldicion, golpe_del_monarca, llamado_de_los_muertos,
          marca_de_la_muerte, estallido_de_la_cripta]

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
    tira.save(SALIDA / "jefe-32.png")
    tira.resize((tira.width * 2, 64), Image.NEAREST).save(SALIDA / "jefe-64.png")
    tira.resize((tira.width * 8, 32 * 8), Image.NEAREST).save(AQUI / "preview.png")
    print("ok", SALIDA)
