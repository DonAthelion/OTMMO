# Marco Élite de la barra de vida (client/otclient/modules/game_elite/images/elite-barra.png): pixel art a mano,
# paleta del marco fino de VALDREN. Hueco exacto de 31 x 4 (la barra de OTClient) en (9, 4).
import sys
from PIL import Image
P = {
 'o': (16, 22, 28, 255),    # contorno (bg)
 'i': (50, 58, 69, 255),    # hierro
 'D': (99, 81, 52, 255),    # oro oscuro
 'G': (147, 125, 91, 255),  # oro
 'L': (199, 168, 107, 255), # oro claro (accent)
 'H': (238, 209, 151, 255), # brillo
 'E': (217, 154, 69, 255),  # ojo de brasa
}
def pintar(im, x0, y0, filas):
    for y, f in enumerate(filas):
        for x, ch in enumerate(f):
            if ch in P:
                im.putpixel((x0 + x, y0 + y), P[ch])

# ---- 1) barra sobre la criatura: hueco exacto de 31x4 (la barra de OTClient) ----
def barra():
    W, H = 49, 12
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    hx, hy, hw, hh = 9, 4, 31, 4   # hueco
    # aro de oro alrededor del hueco y contorno oscuro fuera
    for x in range(hx - 1, hx + hw + 1):
        im.putpixel((x, hy - 1), P['L']); im.putpixel((x, hy + hh), P['G'])
        im.putpixel((x, hy - 2), P['o']); im.putpixel((x, hy + hh + 1), P['o'])
    for y in range(hy - 1, hy + hh + 1):
        im.putpixel((hx - 1, y), P['G']); im.putpixel((hx + hw, y), P['G'])
        im.putpixel((hx - 2, y), P['o']); im.putpixel((hx + hw + 1, y), P['o'])
    # alas: tres plumas de dragón hacia fuera y arriba (izquierda; la derecha es el espejo)
    ala = [
        "oo......",
        "oHo.....",
        "oLGo.o..",
        ".oLGoHo.",
        "oo.oGLGo",
        "oLooGGGo",
        ".oGGGDGo",
        "..oDDGGo",
        "...oooDo",
        "......o.",
    ]
    pintar(im, 0, 1, ala)
    der = [f[::-1] for f in ala]
    pintar(im, W - 8, 1, der)
    # cresta: punta de oro arriba en el centro
    pass  # sin cresta: tocaba el nombre
    return im

b = barra(); b.save('elite-barra.png'); b.resize((b.width * 8, b.height * 8), Image.NEAREST).save('ver-barra.png')
