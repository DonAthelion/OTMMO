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


ICONOS = [grito_sepulcral, mazazo_del_monarca, maldicion]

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
