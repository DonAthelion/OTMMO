#!/usr/bin/env python3
"""Íconos de la ventana de botín a dados (modules/game_botin, 23-oct-2026): dado (Necesidad), moneda (Codicia) y X
(Pasar). Mismas reglas que la familia de línea del HUD (generar-iconos-hud.py): trazo de 1,5 px con puntas redondas,
sin relleno salvo puntos, en blanco como máscara (el estilo los tiñe con image-color). Rejilla de 16x16 para que quepan
en un botón de 24 px. Se dibujan a 8 aumentos y se reducen.
Salida: client/otclient/modules/game_botin/iconos/*.png
"""
from pathlib import Path

from PIL import Image, ImageDraw

SALIDA = Path(__file__).resolve().parent.parent / "client/otclient/modules/game_botin/iconos"
K, T, TRAZO = 8, 16, 1.5
BLANCO = (255, 255, 255, 255)


def lienzo():
    img = Image.new("RGBA", (T * K, T * K), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def punta(d, x, y, w=TRAZO):
    r = w * K / 2
    d.ellipse([x * K - r, y * K - r, x * K + r, y * K + r], fill=BLANCO)


def linea(d, a, b):
    d.line([(a[0] * K, a[1] * K), (b[0] * K, b[1] * K)], fill=BLANCO, width=round(TRAZO * K))
    punta(d, *a)
    punta(d, *b)


def guardar(img, nombre):
    img.resize((T, T), Image.LANCZOS).save(SALIDA / f"{nombre}.png", optimize=True)


def dado():
    img, d = lienzo()
    d.rounded_rectangle([2.5 * K, 2.5 * K, 13.5 * K, 13.5 * K], radius=2.5 * K, outline=BLANCO, width=round(TRAZO * K))
    for x, y in ((5.5, 5.5), (8, 8), (10.5, 10.5)):  # cara del 3: a 16 px el 5 se empasta
        r = 1.1 * K
        d.ellipse([x * K - r, y * K - r, x * K + r, y * K + r], fill=BLANCO)
    guardar(img, "dado")


def moneda():
    img, d = lienzo()
    d.ellipse([2.25 * K, 2.25 * K, 13.75 * K, 13.75 * K], outline=BLANCO, width=round(TRAZO * K))
    d.ellipse([5.25 * K, 5.25 * K, 10.75 * K, 10.75 * K], outline=BLANCO, width=round(TRAZO * K))
    guardar(img, "moneda")


def pasar():
    img, d = lienzo()
    linea(d, (4, 4), (12, 12))
    linea(d, (12, 4), (4, 12))
    guardar(img, "pasar")


if __name__ == "__main__":
    SALIDA.mkdir(parents=True, exist_ok=True)
    dado()
    moneda()
    pasar()
    print("íconos en", SALIDA)
