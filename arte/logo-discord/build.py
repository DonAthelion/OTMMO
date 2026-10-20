"""Logo de la aplicación de Discord de OT-MMO: el Último Faro de Vigilia sobre un mar nocturno.
64x64, luz desde el faro (arriba al centro). Exporta 512 y 1024 (x8 / x16, sin suavizar)."""
import sys, math
sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite, mix
from pathlib import Path

NOCHE = ["#07070b", "#0d0e16", "#151726", "#1f2338"]
MAR = ["#0a1220", "#11213a", "#1b3556", "#2b5075"]
PIEDRA = ["#1b1916", "#2e2a24", "#4b4539", "#6e6655", "#9a907b"]
ORO = ["#3a2c17", "#6b5230", "#a3824c", "#c7a86b", "#ecd9a6", "#fff6d8"]
ROCA = ["#121110", "#22201c", "#36322b"]

s = Sprite(64, 64)
CX = 32

# Cielo: degradado oscuro con un halo dorado alrededor de la linterna
for y in range(64):
    c = NOCHE[min(3, y // 12)] if y < 40 else NOCHE[1]
    s.line(0, y, 63, y, c)
for r, t in [(16, 0.14), (12, 0.26), (8, 0.45), (5, 0.7)]:
    s.circle(CX, 16, r, mix(NOCHE[1], ORO[2], t), fill=True, only=None)
# Haces de luz: dos conos tenues a izquierda y derecha
for lado in (-1, 1):
    for i in range(1, 30):
        x = CX + lado * (4 + i)
        alto = i // 5
        for dy in range(-alto, alto + 1):
            y = 16 + dy
            if 0 <= x < 64 and 0 <= y < 64:
                s.px(x, y, mix(s.get(x, y) or NOCHE[2], ORO[3], max(0.10, 0.75 - i * 0.022)))
# Estrellas
for x, y in [(6, 6), (12, 30), (54, 8), (58, 27), (47, 4), (9, 15), (20, 3), (44, 30), (3, 24)]:
    s.px(x, y, "#8a8aa8")

# Mar: bandas con reflejo dorado en el centro
for y in range(46, 64):
    s.line(0, y, 63, y, MAR[0] if y > 56 else (MAR[1] if y > 50 else MAR[2]))
for y in range(47, 62):
    w = 1 + (y - 47) // 4
    o = (1 if (y // 2) % 2 else -1)
    c = ORO[3] if y < 51 else (ORO[2] if y < 56 else ORO[1])
    if y % 2 == 0:
        s.line(CX - w + o, y, CX + w + o, y, c)
for x, y in [(8, 48), (14, 50), (50, 49), (57, 52), (20, 55), (44, 57)]:
    s.line(x, y, x + 3, y, MAR[3])

# Roca de la base
s.polygon([(14, 50), (20, 43), (27, 41), (38, 41), (45, 43), (51, 50)], ROCA[1])
s.polygon([(17, 49), (22, 44), (28, 42), (33, 42)], ROCA[2])
s.line(14, 50, 51, 50, ROCA[0])

# Torre: tronco que se estrecha, con franjas de piedra y luz por la izquierda
for y in range(22, 43):
    t = (y - 22) / 20
    half = int(round(4 + 3 * t))
    for x in range(CX - half, CX + half + 1):
        base = PIEDRA[2] if x < CX - 1 else (PIEDRA[1] if x < CX + half - 1 else PIEDRA[0])
        if (y // 5) % 2 == 0:
            base = mix(base, "#5a1e1a", 0.55)  # franjas rojizas de faro
        s.px(x, y, base)
    s.px(CX - half, y, PIEDRA[4])
# Puerta y ventana encendidas
s.rect(CX - 1, 37, CX + 1, 42, ORO[2]); s.px(CX, 37, ORO[1])
s.rect(CX - 1, 29, CX, 31, ORO[4])
# Balcón y linterna
s.rect(CX - 7, 20, CX + 7, 22, PIEDRA[1]); s.line(CX - 7, 20, CX + 7, 20, PIEDRA[3])
s.rect(CX - 4, 12, CX + 4, 19, PIEDRA[0])
s.rect(CX - 3, 13, CX + 3, 19, ORO[3])
s.rect(CX - 1, 14, CX + 1, 18, ORO[5])
s.px(CX - 3, 16, PIEDRA[0]); s.px(CX + 3, 16, PIEDRA[0])  # montantes
# Cúpula
s.polygon([(CX - 5, 12), (CX, 7), (CX + 5, 12)], PIEDRA[2])
s.line(CX - 5, 12, CX, 7, PIEDRA[4])
s.px(CX, 5, ORO[4]); s.px(CX, 6, ORO[3])

# Contorno oscuro de torre, balcón y cúpula (silueta legible a 32 px)
for y in range(5, 43):
    for x in range(CX - 9, CX + 10):
        c = s.get(x, y)
        if c and c[:3] in [tuple(int(h[i:i+2], 16) for i in (1, 3, 5)) for h in PIEDRA[:3]]:
            pass
s.rect(CX - 4, 12, CX + 4, 19, PIEDRA[0], fill=False)

# Marco: anillo dorado (Discord recorta en círculo, así que el aro queda dentro)
for r, c in [(31, ORO[1]), (30, ORO[3]), (29, ORO[1])]:
    s.circle(CX, 32, r, c)
for y in range(64):
    for x in range(64):
        if (x - 31.5) ** 2 + (y - 31.5) ** 2 > 31.8 ** 2:
            s.px(x, y, NOCHE[0])

s.preview("preview.png", scale=8)
s.stats()
s.save_png("logo-64.png")
s.save_png("logo-512.png", scale=8)
s.save_png("logo-1024.png", scale=16)
