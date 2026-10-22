# Ícono de la habilidad «Montar» (32x32 y 20x20) al estilo de los íconos de hechizo de Tibia de la barra: fondo verde
# azulado con destellos y una cabeza de caballo con brida dorada. Se añade al final de otmmo-32x32/20x20.png
# (clientId 23 en gamelib/spells.lua). Las demás piezas de la tira salen de arte/iconos-habilidades/desde_tibia.py.
#   python3 build.py
import sys; sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
import random
from pathlib import Path
from PIL import Image
from pixelstudio import Sprite

random.seed(5)
s = Sprite(32, 32)
# fondo: degradado diagonal verde azulado (oscuro abajo-izquierda, claro arriba-derecha) y destellos
for y in range(32):
    for x in range(32):
        t = (x + (31 - y)) / 62
        r, g, b = int(14 + 70 * t), int(58 + 110 * t), int(62 + 100 * t)
        s.px(x, y, (r, g, b))
for _ in range(14):
    x, y = random.randint(0, 31), random.randint(0, 31)
    s.px(x, y, "#d8fbf6")
# cabeza de caballo mirando a la izquierda
PELO, SOMBRA, CRIN, LUZ = "#8a5531", "#5e3820", "#2e1b0f", "#b47a4c"
s.polygon([(27, 31), (31, 31), (30, 14), (26, 6), (23, 3), (21, 6), (15, 8), (9, 12), (4, 18), (4, 22), (8, 24), (13, 23), (18, 22), (21, 31)], PELO)
s.polygon([(13, 23), (18, 22), (21, 31), (17, 31), (15, 26)], SOMBRA)          # garganta en sombra
s.polygon([(22, 4), (26, 6), (30, 14), (31, 25), (29, 25), (27, 15), (24, 9)], CRIN)  # crin
s.polygon([(21, 2), (23, 3), (22, 7), (20, 6)], SOMBRA)                       # oreja
s.line(9, 13, 17, 9, LUZ)                                                      # luz de la frente
s.px(16, 12, "#111111"); s.px(17, 12, "#f0f0f0")                               # ojo
s.px(6, 20, "#2a170c")                                                         # ollar
s.line(5, 22, 9, 23, SOMBRA)                                                   # boca
# brida dorada
ORO = "#e3c26a"
s.line(8, 16, 18, 13, ORO); s.line(12, 21, 18, 13, ORO); s.line(18, 13, 21, 18, ORO)
s.px(18, 13, "#fff2b0")
s.outline("#1b0f08", where="inside", only=PELO) if False else None
s.save_png(str(Path(__file__).parent / "montar-32.png"))
s.preview(str(Path(__file__).parent / "preview.png"), scale=8)
im = Image.open(Path(__file__).parent / "montar-32.png").convert("RGBA")
im.resize((20, 20), Image.LANCZOS).save(Path(__file__).parent / "montar-20.png")
print("ok")
