#!/usr/bin/env python3
"""Pixel art del HUD de canciones y del libro del Bardo (client/otclient/modules/game_bardo/images).

  python3 -I arte/bardo/hud.py

Todo a mano, píxel a píxel, con la paleta del juego: pizarra (DESIGN.md), oro #C7A86B y los cuatro colores de las
notas de Tibia que ven los demás al marcar (CONST_ME_SOUND_YELLOW/RED/BLUE/PURPLE): ↑ amarillo, → rojo, ↓ azul,
← violeta. Las flechas se distinguen por FORMA (dirección) además de por color (daltonismo: PRODUCT.md).
"""
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
OUT = RAIZ / "client/otclient/modules/game_bardo/images"

CONTORNO = (14, 18, 22, 255)
ORO = (199, 168, 107, 255)
ORO_CLARO = (236, 214, 160, 255)
ORO_OSCURO = (122, 98, 58, 255)
BG = (16, 22, 28, 255)
BG2 = (25, 33, 39, 255)
SURF = (35, 44, 50, 255)
BORDE = (57, 68, 76, 255)
BORDE_HOVER = (78, 90, 99, 255)
ERROR = (201, 66, 66, 255)
NOTAS = {  # (relleno, luz, sombra)
    "U": ((224, 190, 87, 255), (247, 228, 150, 255), (150, 118, 40, 255)),
    "R": ((207, 94, 74, 255), (240, 150, 128, 255), (130, 48, 38, 255)),
    "D": ((79, 134, 208, 255), (150, 190, 240, 255), (40, 74, 128, 255)),
    "L": ((156, 108, 200, 255), (204, 168, 236, 255), (92, 58, 128, 255)),
}

# Flecha hacia arriba en una rejilla de 12×12 (1 = cuerpo); las otras se giran.
FLECHA = [
    "000001100000",
    "000011110000",
    "000111111000",
    "001111111100",
    "011111111110",
    "111111111111",
    "000111111000",
    "000111111000",
    "000111111000",
    "000111111000",
    "000111111000",
    "000111111000",
]


def flecha(d, escala):
    n = len(FLECHA)
    giro = {"U": 0, "L": 90, "D": 180, "R": 270}[d]
    mascara = Image.new("L", (n, n), 0)
    mascara.putdata([255 if c == "1" else 0 for f in FLECHA for c in f])
    mascara = mascara.rotate(giro)  # se gira la FORMA; la luz se pone después (siempre del noroeste)
    lleno = {(x + 1, y + 1) for y in range(n) for x in range(n) if mascara.getpixel((x, y)) > 127}
    base = Image.new("RGBA", (n + 2, n + 2), (0, 0, 0, 0))
    px = base.load()
    relleno, luz, sombra = NOTAS[d]
    for (x, y) in lleno:
        if (x - 1, y) not in lleno or (x, y - 1) not in lleno:
            px[x, y] = luz
        elif (x + 1, y) not in lleno or (x, y + 1) not in lleno:
            px[x, y] = sombra
        else:
            px[x, y] = relleno
    for y in range(n + 2):
        for x in range(n + 2):
            if (x, y) not in lleno and any((x + dx, y + dy) in lleno for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                px[x, y] = CONTORNO
    return base.resize((base.width * escala, base.height * escala), Image.NEAREST)


def casilla(estado, t=34):
    """Casilla de la tira: vacía, marcada, a tiempo (oro), fuera de pulso (apagada), no lleva a ninguna canción (rojo)."""
    im = Image.new("RGBA", (t, t), (0, 0, 0, 0))
    px = im.load()
    borde = {"vacia": BORDE, "llena": BORDE_HOVER, "atiempo": ORO, "fuera": BORDE, "mal": ERROR}[estado]
    fondo = {"vacia": BG, "llena": BG2, "atiempo": BG2, "fuera": BG, "mal": (40, 22, 24, 255)}[estado]
    for y in range(t):
        for x in range(t):
            esquina = (x in (0, t - 1)) and (y in (0, t - 1))
            if esquina:
                continue  # esquinas recortadas de 1 px: pixel art, no rectángulo de oficina
            if x in (0, t - 1) or y in (0, t - 1):
                px[x, y] = borde
            else:
                px[x, y] = fondo
    # hundido: sombra interior arriba-izquierda
    for i in range(1, t - 1):
        if estado != "atiempo":
            px[i, 1] = (10, 14, 18, 255)
            px[1, i] = (10, 14, 18, 255)
    if estado == "atiempo":  # remaches de oro en las esquinas interiores
        for (x, y) in ((2, 2), (t - 3, 2), (2, t - 3), (t - 3, t - 3)):
            px[x, y] = ORO_CLARO
    return im


def pulso(encendido):
    """Rombo del metrónomo, 11×11: apagado (borde) o encendido (oro con brillo)."""
    im = Image.new("RGBA", (11, 11), (0, 0, 0, 0))
    px = im.load()
    for y in range(11):
        for x in range(11):
            d = abs(x - 5) + abs(y - 5)
            if d == 5:
                px[x, y] = CONTORNO
            elif d < 5:
                if encendido:
                    px[x, y] = ORO_CLARO if (x + y < 9 and d < 3) else ORO
                else:
                    px[x, y] = SURF if d < 4 else BORDE
    if encendido:
        px[4, 3] = (255, 248, 226, 255)
    return im


def nota():
    """Corchea de oro de 11×14 para el título del libro y del HUD."""
    dib = [
        "00000110000",
        "00000111100",
        "00000110110",
        "00000110011",
        "00000110001",
        "00000110001",
        "00000110000",
        "00000110000",
        "00111110000",
        "01111110000",
        "11111110000",
        "11111110000",
        "01111100000",
        "00111000000",
    ]
    im = Image.new("RGBA", (13, 16), (0, 0, 0, 0))
    px = im.load()
    lleno = {(x + 1, y + 1) for y, f in enumerate(dib) for x, c in enumerate(f) if c == "1"}
    for (x, y) in lleno:
        px[x, y] = ORO_CLARO if (x - 1, y) not in lleno else ORO
    for y in range(16):
        for x in range(13):
            if (x, y) not in lleno and any((x + dx, y + dy) in lleno for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                px[x, y] = CONTORNO
    return im


def destello(k, n=6, t=64):
    """Cuadro k del destello de «Afinada»: cruz de cuatro puntas y chispas que se abren y se apagan."""
    im = Image.new("RGBA", (t, t), (0, 0, 0, 0))
    px = im.load()
    c = t // 2
    largo = [6, 12, 18, 22, 24, 24][k]
    alfa = [255, 255, 255, 210, 140, 70][k]
    def p(x, y, col):
        if 0 <= x < t and 0 <= y < t:
            px[x, y] = col[:3] + (alfa,)
    for i in range(-largo, largo + 1):
        grosor = 1 if abs(i) > largo // 2 else 2
        col = ORO_CLARO if abs(i) < largo // 3 else ORO
        for g in range(-grosor + 1, grosor):
            p(c + i, c + g, col)
            p(c + g, c + i, col)
    centro = [2, 3, 4, 3, 2, 1][k]
    for y in range(-centro, centro + 1):
        for x in range(-centro, centro + 1):
            if abs(x) + abs(y) <= centro:
                p(c + x, c + y, (255, 248, 226, 255))
    r = [8, 14, 19, 23, 26, 28][k]
    for (dx, dy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        x, y = c + int(dx * r * 0.7), c + int(dy * r * 0.7)
        for (ox, oy) in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
            p(x + ox, y + oy, ORO if (ox or oy) else ORO_CLARO)
    return im


def placa(afinada, t=32):
    """Placa del HUD (9 cortes, borde 6): pizarra casi opaca, borde de 1 px con las esquinas recortadas y remaches de
    oro de 2×2 en las esquinas. Afinada: el borde entero pasa a oro."""
    im = Image.new("RGBA", (t, t), (0, 0, 0, 0))
    px = im.load()
    fondo = (16, 22, 28, 236)
    borde = ORO if afinada else BORDE
    for y in range(t):
        for x in range(t):
            if (x in (0, t - 1)) and (y in (0, t - 1)):
                continue
            px[x, y] = borde if (x in (0, t - 1) or y in (0, t - 1)) else fondo
    for (x, y) in ((1, 1), (t - 2, 1), (1, t - 2), (t - 2, t - 2)):
        px[x, y] = borde
    for (x, y) in ((3, 3), (t - 5, 3), (3, t - 5), (t - 5, t - 5)):
        for dx in (0, 1):
            for dy in (0, 1):
                px[x + dx, y + dy] = ORO_CLARO if (dx, dy) == (0, 0) else (ORO if afinada else ORO_OSCURO)
    return im


def barra(estado, w=34, h=6):
    """Pulso bajo cada casilla: vacía (hueco), la siguiente (borde de oro), latiendo (llena de oro), a tiempo (oro),
    fuera de pulso (gris). Lleno = a tiempo; hueco = fuera: se lee por forma, no solo por color."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y in range(h):
        for x in range(w):
            if (x in (0, w - 1)) and (y in (0, h - 1)):
                continue
            canto = x in (0, w - 1) or y in (0, h - 1)
            if estado == "vacia":
                px[x, y] = BORDE if canto else (0, 0, 0, 0)
            elif estado == "siguiente":
                px[x, y] = ORO_OSCURO if canto else (0, 0, 0, 0)
            elif estado == "late":
                px[x, y] = ORO if canto else (ORO_CLARO if y == 1 else ORO)
            elif estado == "atiempo":
                px[x, y] = ORO_OSCURO if canto else ORO
            elif estado == "fuera":
                px[x, y] = BORDE if canto else ((90, 102, 110, 255) if (x // 2) % 2 == 0 else (0, 0, 0, 0))
    return im


def pentagrama(w=200, h=34):
    """Cinco líneas de pentagrama detrás de las casillas: lo que se marca son notas."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for k in range(5):
        y = 5 + k * 6
        for x in range(w):
            px[x, y] = (57, 68, 76, 150)
    return im


MINI = [  # flecha arriba de 7×7 para la secuencia sobre el botón de la barra
    "...1...",
    "..111..",
    ".11111.",
    "1111111",
    "..111..",
    "..111..",
    "..111..",
]


def flecha_mini(d):
    giro = {"U": 0, "L": 90, "D": 180, "R": 270}[d]
    m = Image.new("L", (7, 7), 0)
    m.putdata([255 if c == "1" else 0 for f in MINI for c in f])
    m = m.rotate(giro)
    im = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
    relleno = NOTAS[d][1]
    for y in range(7):
        for x in range(7):
            if m.getpixel((x, y)) > 127:
                im.putpixel((x + 1, y + 1), relleno)
    lleno = {(x, y) for y in range(9) for x in range(9) if im.getpixel((x, y))[3]}
    for y in range(9):
        for x in range(9):
            if (x, y) not in lleno and any((x + dx, y + dy) in lleno for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                im.putpixel((x, y), CONTORNO)
    return im


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for d in "URDL":
        flecha(d, 2).save(OUT / f"flecha-{d}.png")      # 28×28: la tira del HUD
        flecha(d, 1).save(OUT / f"flecha-{d}-chica.png")  # 14×14: secuencias del libro
        flecha_mini(d).save(OUT / f"flecha-{d}-mini.png")  # 9×9: secuencia sobre el botón de la barra de acción
    tira = Image.new("RGBA", (34, 34 * 5), (0, 0, 0, 0))
    for i, e in enumerate(("vacia", "llena", "atiempo", "fuera", "mal")):
        tira.paste(casilla(e), (0, 34 * i))
    tira.save(OUT / "casilla.png")
    p = Image.new("RGBA", (11, 22), (0, 0, 0, 0))
    p.paste(pulso(False), (0, 0))
    p.paste(pulso(True), (0, 11))
    pass  # el rombo quedó en desuso (v1): el pulso es la barra
    nota().save(OUT / "nota.png")
    pl = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
    pl.paste(placa(False), (0, 0))
    pl.paste(placa(True), (0, 32))
    pl.save(OUT / "placa.png")
    ba = Image.new("RGBA", (34, 30), (0, 0, 0, 0))
    for i, e in enumerate(("vacia", "siguiente", "late", "atiempo", "fuera")):
        ba.paste(barra(e), (0, 6 * i))
    ba.save(OUT / "barra.png")
    pentagrama().save(OUT / "pentagrama.png")
    d = Image.new("RGBA", (64 * 6, 64), (0, 0, 0, 0))
    for k in range(6):
        d.paste(destello(k), (64 * k, 0))
    d.save(OUT / "destello.png")
    # vista previa ×4 para revisar a ojo
    prev = Image.new("RGBA", (420, 180), BG)
    x = 8
    for dd in "URDL":
        prev.alpha_composite(flecha(dd, 2), (x, 8))
        x += 34
    prev.alpha_composite(tira.rotate(0), (150, 4))
    prev.alpha_composite(p, (200, 8))
    prev.alpha_composite(nota(), (220, 8))
    prev.alpha_composite(d.crop((128, 0, 192, 64)), (240, 4))
    prev.resize((prev.width * 3, prev.height * 3), Image.NEAREST).save(RAIZ / "arte/bardo/preview-hud.png")
    print("ok", OUT)


if __name__ == "__main__":
    main()
