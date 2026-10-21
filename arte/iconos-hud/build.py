"""Íconos del micromenú (abajo a la derecha) y aro del minimapa redondo. Mismo estilo que
arte/iconos-habilidades (32x32, hierro/ceniza, luz arriba a la izquierda), con acento oro.
Genera client/otclient/data/images/game/hud/micromenu.png (tira 32 px, orden = ICONOS en game_hud.lua)
y aro-minimapa.png (anillo dorado, centro transparente)."""
import sys, math
from pathlib import Path
sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "iconos-habilidades"))
from pixelstudio import Sprite, mix
from PIL import Image, ImageDraw
from build import base, ASH, I950, I800, I700, I500, I300, BONE, ORO, VERDE, ARCANO, SANGRE

AQUI = Path(__file__).resolve().parent
SALIDA = AQUI.parent.parent / "client/otclient/data/images/game/hud"
MADERA = ["#3a2616", "#5a4128", "#7a5a38", "#9c7a4c"]
CUERO = ["#3a2216", "#6a3e22", "#9a6232", "#c48a4a"]
PAPEL = ["#6b5a3a", "#a89068", "#d8c49a", "#f0e2bc"]


def personaje():
    s = base(ORO)
    s.polygon([(10, 12), (12, 6), (20, 6), (22, 12), (22, 26), (10, 26)], I500)
    s.polygon([(11, 12), (13, 7), (19, 7), (21, 12), (21, 25), (11, 25)], I300)
    s.rect(12, 14, 20, 15, ASH); s.line(16, 17, 16, 24, I500)
    s.line(13, 8, 12, 12, BONE)
    s.rect(15, 3, 17, 5, ORO[3]); s.px(16, 2, ORO[4])
    s.outline(ASH, where="outside")
    return s


def bolsas():
    s = base(ORO)
    s.polygon([(8, 14), (12, 10), (20, 10), (24, 14), (25, 26), (7, 26)], CUERO[1])
    s.polygon([(9, 14), (12, 11), (20, 11), (23, 14), (24, 25), (8, 25)], CUERO[2])
    s.rect(12, 6, 20, 10, CUERO[0], fill=False)                      # asa
    s.rect(8, 15, 24, 17, CUERO[0])                                   # solapa
    s.rect(15, 16, 17, 19, ORO[3]); s.px(16, 18, ORO[4])              # hebilla
    s.line(9, 14, 12, 11, CUERO[3])
    s.outline(ASH, where="outside")
    return s


def hechizos():
    s = base(ARCANO)
    s.rect(7, 8, 25, 25, ARCANO[1]); s.rect(8, 9, 24, 24, ARCANO[2])  # tapa
    s.rect(9, 10, 23, 23, PAPEL[2], fill=False)
    s.line(16, 8, 16, 25, ARCANO[0])                                  # lomo
    s.circle(16, 16, 4, ARCANO[4]); s.px(16, 16, BONE)                # runa
    s.line(8, 9, 14, 9, ARCANO[3])
    s.outline(ASH, where="outside")
    return s


def grupo():
    s = base(ORO)
    for cx, cy, c in [(9, 13, I500), (23, 13, I500)]:            # dos al fondo
        s.circle(cx, cy, 3, c, fill=True)
        s.polygon([(cx - 4, cy + 12), (cx - 3, cy + 5), (cx + 3, cy + 5), (cx + 4, cy + 12)], c)
    s.outline(ASH, where="outside")
    cx, cy = 16, 12                                                 # el del centro, delante
    s.circle(cx, cy, 4, ASH, fill=True); s.circle(cx, cy, 3, BONE, fill=True)
    s.polygon([(cx - 6, cy + 15), (cx - 5, cy + 6), (cx + 5, cy + 6), (cx + 6, cy + 15)], ASH)
    s.polygon([(cx - 5, cy + 14), (cx - 4, cy + 7), (cx + 4, cy + 7), (cx + 5, cy + 14)], ORO[3])
    s.line(cx - 4, cy + 7, cx - 5, cy + 14, ORO[4])
    return s


def amigos():
    s = base(ORO)
    s.circle(12, 12, 5, SANGRE, fill=True); s.circle(20, 12, 5, SANGRE, fill=True)
    s.polygon([(7, 13), (25, 13), (16, 25)], SANGRE)
    s.px(10, 9, "#e88a7a"); s.px(11, 9, "#e88a7a"); s.px(10, 10, "#e88a7a")
    s.outline(ASH, where="outside")
    return s


def oficios():
    s = base(ORO)
    for d in range(3):
        s.line(9 + d, 25, 19 + d, 15, MADERA[d + 1 if d < 2 else 1])
    s.polygon([(16, 7), (24, 7), (26, 12), (22, 15), (14, 11)], I500)
    s.polygon([(17, 8), (23, 8), (24, 11), (21, 13), (16, 10)], I300)
    s.line(17, 8, 23, 8, BONE)
    s.outline(ASH, where="outside")
    return s


def contratos():
    s = base(ORO)
    s.rect(9, 7, 23, 25, PAPEL[2]); s.rect(9, 7, 23, 8, PAPEL[1])
    s.rect(7, 5, 25, 7, PAPEL[1]); s.rect(7, 25, 25, 27, PAPEL[1])   # rodillos
    for y in (11, 14, 17):
        s.line(11, y, 21, y, PAPEL[0])
    s.circle(18, 21, 2, SANGRE, fill=True)                            # sello
    s.outline(ASH, where="outside")
    return s


def mapa():
    s = base(VERDE)
    s.polygon([(6, 9), (12, 7), (20, 9), (26, 7), (26, 24), (20, 26), (12, 24), (6, 26)], PAPEL[2])
    s.line(12, 7, 12, 24, PAPEL[1]); s.line(20, 9, 20, 26, PAPEL[1])
    s.line(8, 20, 14, 14, VERDE[2]); s.line(14, 14, 18, 18, VERDE[2]); s.line(18, 18, 24, 11, VERDE[2])
    s.px(23, 11, SANGRE); s.px(24, 12, SANGRE); s.px(23, 12, SANGRE); s.px(24, 11, SANGRE)  # equis
    s.outline(ASH, where="outside")
    return s


def opciones():
    s = base(ORO)
    for a in range(0, 360, 45):
        x = 16 + round(10 * math.cos(math.radians(a))); y = 16 + round(10 * math.sin(math.radians(a)))
        s.rect(x - 1, y - 1, x + 1, y + 1, I300)
    s.circle(16, 16, 8, I300, fill=True); s.circle(16, 16, 7, I500, fill=True)
    s.circle(16, 16, 3, ASH, fill=True); s.px(12, 12, BONE); s.px(13, 11, BONE)
    s.outline(ASH, where="outside")
    return s


def salir():
    s = base(ORO)
    s.rect(9, 6, 21, 26, MADERA[0]); s.rect(10, 7, 20, 26, MADERA[2])
    s.line(15, 7, 15, 26, MADERA[1])
    s.px(18, 17, ORO[4]); s.px(18, 16, ORO[3])
    s.polygon([(23, 13), (27, 16), (23, 19)], SANGRE)                # flecha
    s.rect(20, 15, 23, 17, SANGRE)
    s.outline(ASH, where="outside")
    return s


ICONOS = [personaje, bolsas, hechizos, grupo, amigos, oficios, contratos, mapa, opciones, salir]


def aro(d=164, grosor=6):
    """Anillo dorado con biselado y 4 remaches; centro transparente (el minimapa redondo va debajo)."""
    im = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    c = [(58, 44, 23), (107, 82, 48), (163, 130, 76), (199, 168, 107), (236, 217, 166)]
    for i, col in enumerate([c[0], c[1], c[3], c[2], c[1], c[0]]):
        k = i * grosor // 6
        dr.ellipse((k, k, d - 1 - k, d - 1 - k), outline=col + (255,), width=max(2, grosor // 6 + 2))
    # brillo arriba a la izquierda
    dr.arc((1, 1, d - 2, d - 2), 200, 250, fill=c[4] + (255,), width=2)
    r = d / 2
    for a in (45, 135, 225, 315):
        x = r + (r - grosor / 2) * math.cos(math.radians(a)); y = r + (r - grosor / 2) * math.sin(math.radians(a))
        dr.ellipse((x - 4, y - 4, x + 4, y + 4), fill=c[1] + (255,), outline=c[0] + (255,))
        dr.point((x - 1, y - 1), fill=c[4] + (255,))
    # norte
    dr.polygon([(r - 5, 1), (r + 5, 1), (r, -6 + 14)], fill=c[3] + (255,), outline=c[0] + (255,))
    return im


if __name__ == "__main__":
    SALIDA.mkdir(parents=True, exist_ok=True)
    tmp = AQUI / "piezas"; tmp.mkdir(exist_ok=True)
    tira = Image.new("RGBA", (32 * len(ICONOS), 32))
    for i, f in enumerate(ICONOS):
        p = tmp / f"{i}-{f.__name__}.png"
        f().save_png(str(p))
        tira.paste(Image.open(p).convert("RGBA"), (32 * i, 0))
    tira.save(SALIDA / "micromenu.png")
    aro().save(SALIDA / "aro-minimapa.png")
    prev = Image.new("RGBA", (tira.width * 6, 32 * 6 + 180 * 1), (20, 18, 16, 255))
    prev.paste(tira.resize((tira.width * 6, 32 * 6), Image.NEAREST), (0, 0))
    a = aro(); prev.paste(a, (10, 32 * 6 + 4), a)
    prev.save(AQUI / "preview.png")
    print("ok", SALIDA)
