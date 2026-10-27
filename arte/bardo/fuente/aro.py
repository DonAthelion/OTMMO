"""Aro del ritmo del Bardo: se cierra sobre la casilla siguiente y llega a 34 px justo en el latido.
Fila 0: aproximándose (pergamino). Fila 1: dentro de la ventana de tolerancia (oro). 12 fotogramas de 72 px."""
from PIL import Image, ImageDraw
import sys

N, T = 12, 72
TONOS = [((232, 220, 192, 150), (40, 30, 20, 120)), ((240, 214, 144, 255), (90, 62, 24, 200))]
im = Image.new('RGBA', (T * N, T * 2), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
for fila, (luz, sombra) in enumerate(TONOS):
    for k in range(N):
        lado = round(72 - (72 - 34) * k / (N - 1))
        o = (T - lado) // 2
        x0, y0 = k * T + o, fila * T + o
        caja = [x0, y0, x0 + lado - 1, y0 + lado - 1]
        d.rounded_rectangle(caja, radius=5, outline=sombra, width=4)
        d.rounded_rectangle([caja[0] + 1, caja[1] + 1, caja[2] - 1, caja[3] - 1], radius=4, outline=luz, width=2)
im.save(sys.argv[1])
