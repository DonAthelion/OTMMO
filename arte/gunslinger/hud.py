#!/usr/bin/env python3
"""Pixel art del HUD del Gunslinger: recámara y barra de recarga activa (client/otclient/modules/game_gunslinger/images).

  python3 -I arte/gunslinger/hud.py

Todo a mano, píxel a píxel, con la paleta del juego (DESIGN.md: pizarra, hierro) y el oro #C7A86B solo donde importa
(la zona dorada y la recámara dorada). Cada estado se distingue por FORMA además de por color (PRODUCT.md):
  - bala cargada = casquillo de latón con punta de plomo; gastada = solo el contorno hueco; dorada = latón claro con
    un rombo en la base;
  - zona blanca = franja baja; zona dorada = franja alta que sobresale por arriba y por abajo; fallo = rayado.
"""
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
OUT = RAIZ / "client/otclient/modules/game_gunslinger/images"

C = (14, 18, 22, 255)  # contorno
BG = (16, 22, 28, 255)
BG2 = (25, 33, 39, 255)
SURF = (35, 44, 50, 255)
BORDE = (57, 68, 76, 255)
HIERRO = (92, 104, 112, 255)
HIERRO_CLARO = (138, 150, 156, 255)
ORO = (199, 168, 107, 255)
ORO_CLARO = (236, 214, 160, 255)
ORO_OSCURO = (122, 98, 58, 255)
LATON = (150, 116, 66, 255)  # 28-oct: más apagado (bronce) para que la dorada se distinga de un vistazo
LATON_CLARO = (184, 150, 96, 255)
LATON_OSCURO = (96, 70, 38, 255)
DORADO = (240, 190, 40, 255)  # recámara dorada: oro saturado, no latón claro
DORADO_CLARO = (255, 236, 150, 255)
DORADO_OSCURO = (170, 112, 16, 255)
PLOMO = (120, 124, 130, 255)
PLOMO_CLARO = (170, 174, 178, 255)
HUESO = (214, 208, 194, 255)
HUESO_OSCURO = (150, 144, 132, 255)
BRASA = (217, 154, 69, 255)
ERROR = (201, 66, 66, 255)
ERROR_OSCURO = (110, 34, 36, 255)
T = (0, 0, 0, 0)


def lienzo(w, h):
    return Image.new("RGBA", (w, h), T)


def rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = col


def bala(w, h, estado):
    """Cartucho vertical w×h: punta de plomo arriba, casquillo de latón, culote abajo."""
    im = lienzo(w, h)
    px = im.load()
    punta = max(2, h // 4)
    if estado == "vacia":
        # contorno hueco del casquillo (sin punta): se lee como «gastada» por forma
        for y in range(punta, h):
            px[0, y] = BORDE
            px[w - 1, y] = BORDE
        for x in range(w):
            px[x, h - 1] = BORDE
            px[x, punta] = BORDE
        return im
    cuerpo, luz, sombra = (LATON, LATON_CLARO, LATON_OSCURO) if estado == "llena" else (DORADO, DORADO_CLARO, DORADO_OSCURO)
    punta_c, punta_l = (PLOMO, PLOMO_CLARO) if estado == "llena" else (DORADO, DORADO_CLARO)  # la dorada, de oro entera
    # punta ojival
    for y in range(punta):
        ancho = max(1, round((w - 2) * (y + 1) / punta))
        x0 = 1 + ((w - 2) - ancho) // 2
        for x in range(x0, x0 + ancho):
            px[x, y] = punta_l if x == x0 else punta_c
    rect(px, 1, punta, w - 2, h - 2, cuerpo)
    for y in range(punta, h - 1):
        px[1, y] = luz
        px[w - 2, y] = sombra
    rect(px, 0, h - 2, w - 1, h - 1, sombra)  # culote
    if estado == "dorada":
        # brillo: una línea clara a lo largo y el contorno exterior oscuro (se recorta sobre la placa)
        for y in range(1, h - 2):
            px[min(2, w - 2), y] = DORADO_CLARO
        for y in range(h):
            for x in range(w):
                if px[x, y][3] == 0 and any(0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] and px[x + dx, y + dy] != C
                                            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = (60, 40, 8, 255)
    return im


def hoja_balas(w, h, nombre):
    """Tira de 3 estados (llena, vacia, dorada) en horizontal: image-clip x = 0, w, 2w."""
    im = lienzo(w * 3, h)
    for i, e in enumerate(("llena", "vacia", "dorada")):
        im.paste(bala(w, h, e), (i * w, 0))
    im.save(OUT / f"bala-{nombre}.png")


def placa():
    """Placa de hierro 9-slice (32×32, borde 6): pizarra con borde de hierro y remaches de oro en las esquinas."""
    im = lienzo(32, 32)
    px = im.load()
    rect(px, 0, 0, 31, 31, C)
    rect(px, 1, 1, 30, 30, HIERRO)
    rect(px, 2, 2, 29, 29, BORDE)
    rect(px, 3, 3, 28, 28, BG2)
    for x in range(3, 29):
        px[x, 3] = SURF  # luz de arriba
    for x in range(1, 31):
        px[x, 1] = HIERRO_CLARO
    for (x, y) in ((2, 2), (29, 2), (2, 29), (29, 29)):
        px[x, y] = ORO
    im.save(OUT / "placa.png")
    # la misma en brasa (recámara vacía) y en rojo (encasquillada): solo cambia el canto de hierro
    for nombre, canto, luz in (("placa-vacia", BRASA, (240, 196, 130, 255)), ("placa-atasco", ERROR, (232, 130, 130, 255))):
        b = im.copy()
        q = b.load()
        rect(q, 1, 1, 30, 30, canto)
        rect(q, 2, 2, 29, 29, BORDE)
        rect(q, 3, 3, 28, 28, BG2)
        for x in range(3, 29):
            q[x, 3] = SURF
        for x in range(1, 31):
            q[x, 1] = luz
        b.save(OUT / f"{nombre}.png")


def pista():
    """Carril de la barra de recarga (9-slice 24×18, borde 5): ranura oscura con marcas de hierro."""
    im = lienzo(24, 18)
    px = im.load()
    rect(px, 0, 0, 23, 17, C)
    rect(px, 1, 1, 22, 16, HIERRO)
    rect(px, 2, 2, 21, 15, BG)
    for x in range(2, 22):
        px[x, 2] = (10, 14, 18, 255)  # sombra interior arriba
    for x in range(1, 23):
        px[x, 1] = HIERRO_CLARO
    im.save(OUT / "pista.png")


def zona(nombre, alto, relleno, luz, sombra):
    """Franja estirable (8 de ancho, borde 2): la blanca baja, la dorada alta (sobresale del carril)."""
    im = lienzo(8, alto)
    px = im.load()
    rect(px, 0, 0, 7, alto - 1, C)
    rect(px, 1, 1, 6, alto - 2, relleno)
    for x in range(1, 7):
        px[x, 1] = luz
        px[x, alto - 2] = sombra
    im.save(OUT / f"{nombre}.png")


def rayado():
    """Fallo: rayado diagonal rojo para pintar el carril entero (se repite)."""
    im = lienzo(8, 8)
    px = im.load()
    for y in range(8):
        for x in range(8):
            px[x, y] = ERROR if (x + y) % 8 < 3 else ERROR_OSCURO
    im.save(OUT / "rayado.png")


def aguja():
    """Aguja de la barra: 7×24, un triángulo arriba y otro abajo, varilla clara en medio."""
    im = lienzo(7, 24)
    px = im.load()
    for y, (a, b) in enumerate(((0, 6), (1, 5), (2, 4))):
        for x in range(a, b + 1):
            px[x, y] = HUESO if x != a and x != b else C
            px[x, 23 - y] = HUESO if x != a and x != b else C
    rect(px, 2, 3, 4, 20, C)
    rect(px, 3, 3, 3, 20, (250, 246, 236, 255))
    im.save(OUT / "aguja.png")


GLIFO_R = ["11110", "11011", "11011", "11110", "11011", "11011", "11011"]


def tecla():
    """Tecla «R» (20×20): casilla de pizarra con la letra en hueso (trazo de 2 px); abajo, el canto de la tecla."""
    im = lienzo(20, 20)
    px = im.load()
    rect(px, 0, 0, 19, 19, C)
    rect(px, 1, 1, 18, 18, BORDE)
    rect(px, 2, 2, 17, 15, SURF)
    rect(px, 2, 16, 17, 17, BG)
    for y, f in enumerate(GLIFO_R):
        for x, ch in enumerate(f):
            if ch == "1":
                px[7 + x, 5 + y] = HUESO
    im.save(OUT / "tecla-r.png")


# Siluetas 20×12 de cada familia (1 = metal, 2 = madera/culata, 3 = oro de la mira)
ARMAS = {
    "pistolas": [
        "00000000000000000000",
        "01111111100111111110",
        "11111111111111111111",
        "01111111110111111110",
        "00002221000000222100",
        "00002210000000221000",
        "00022210000002221000",
        "00022200000002220000",
        "00022000000002200000",
        "00000000000000000000",
        "00000000000000000000",
        "00000000000000000000",
    ],
    "rifle": [
        "00000000000000000000",
        "00000000000003000000",
        "22200000000001110000",
        "22221111111111111111",
        "22222111111111111111",
        "22220000221000000000",
        "22200000210000000000",
        "02000000000000000000",
        "00000000000000000000",
        "00000000000000000000",
        "00000000000000000000",
        "00000000000000000000",
    ],
    "metralleta": [
        "00000000000000000000",
        "00000001100000000000",
        "02200111111111111110",
        "22221111111111111111",
        "22221111111111111110",
        "02200011102211000000",
        "00000111102210000000",
        "00000111100220000000",
        "00000011000000000000",
        "00000000000000000000",
        "00000000000000000000",
        "00000000000000000000",
    ],
}


def icono_arma(nombre):
    filas = ARMAS[nombre]
    w, h = len(filas[0]), len(filas)
    im = lienzo(w + 2, h + 2)
    px = im.load()
    col = {"1": (HIERRO, HIERRO_CLARO), "2": ((112, 76, 46, 255), (150, 106, 66, 255)), "3": (ORO, ORO_CLARO)}
    lleno = {}
    for y, f in enumerate(filas):
        for x, ch in enumerate(f):
            if ch != "0":
                lleno[(x + 1, y + 1)] = ch
    for (x, y), ch in lleno.items():
        base, luz = col[ch]
        px[x, y] = luz if (x, y - 1) not in lleno else base
    for y in range(h + 2):
        for x in range(w + 2):
            if (x, y) not in lleno and any((x + dx, y + dy) in lleno for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                px[x, y] = C
    im.save(OUT / f"arma-{nombre}.png")


def destello():
    """Destello dorado de la recarga perfecta (64×16 en 4 cuadros de 16×16 apilados en vertical: 16×64)."""
    im = lienzo(16, 64)
    px = im.load()
    for k, r in enumerate((2, 4, 6, 7)):
        cy = k * 16 + 8
        for d in range(-r, r + 1):
            for (x, y) in ((8 + d, cy), (8, cy + d)):
                if 0 <= x < 16 and k * 16 <= y < k * 16 + 16:
                    px[x, y] = ORO_CLARO if abs(d) < r - 1 else ORO
        if k >= 2:
            for d in range(1, r - 2):
                for (x, y) in ((8 + d, cy + d), (8 - d, cy - d), (8 + d, cy - d), (8 - d, cy + d)):
                    px[x, y] = ORO
    im.save(OUT / "destello.png")


def segmentos():
    """Cargador de la metralleta (28-oct): un segmento por bala, 9-slice de 5x12 (borde 1) que el Lua estira al ancho
    que quepa. llena = bronce con luz arriba; vacia = ranura hundida; dorada = oro saturado."""
    for nombre, cuerpo, luz, sombra in (("llena", LATON, LATON_CLARO, LATON_OSCURO), ("dorada", DORADO, DORADO_CLARO, DORADO_OSCURO)):
        im = lienzo(5, 12)
        px = im.load()
        rect(px, 0, 0, 4, 11, C)
        rect(px, 1, 1, 3, 10, cuerpo)
        for x in range(1, 4):
            px[x, 1] = luz
            px[x, 10] = sombra
        im.save(OUT / f"seg-{nombre}.png")
    im = lienzo(5, 12)
    px = im.load()
    rect(px, 0, 0, 4, 11, BG)
    for x in range(5):
        px[x, 11] = BORDE
    for y in range(12):
        px[4, y] = BORDE
    im.save(OUT / "seg-vacia.png")


def placa_dorada():
    """Placa con el canto en oro: la recámara dorada se ve en todo el marco, no solo en las balas."""
    b = Image.open(OUT / "placa.png").convert("RGBA")
    q = b.load()
    rect(q, 1, 1, 30, 30, DORADO_OSCURO)
    rect(q, 2, 2, 29, 29, BORDE)
    rect(q, 3, 3, 28, 28, BG2)
    for x in range(3, 29):
        q[x, 3] = SURF
    for x in range(1, 31):
        q[x, 1] = DORADO
    b.save(OUT / "placa-dorada.png")


def rombo():
    """Rombo dorado 9x9 (marca de la recámara dorada en la línea de estado: forma además de color)."""
    im = lienzo(9, 9)
    px = im.load()
    for y in range(9):
        r = 4 - abs(4 - y)
        for x in range(4 - r, 5 + r):
            borde = abs(x - 4) == r
            px[x, y] = C if borde else (DORADO_CLARO if x < 4 and y < 4 else DORADO)
    im.save(OUT / "rombo.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    placa()
    pista()
    zona("zona-blanca", 12, HUESO, (240, 236, 226, 255), HUESO_OSCURO)
    zona("zona-dorada", 18, ORO, ORO_CLARO, ORO_OSCURO)
    rayado()
    aguja()
    tecla()
    hoja_balas(7, 16, "pistolas")
    hoja_balas(9, 22, "rifle")
    hoja_balas(5, 11, "metralleta")
    for n in ARMAS:
        icono_arma(n)
    destello()
    segmentos()
    placa_dorada()
    rombo()
    print(f"HUD del Gunslinger en {OUT}")


if __name__ == "__main__":
    main()
