#!/usr/bin/env python3
"""Imágenes de la barra de acción (fase 3 del rework de UI, 22-oct-2026; antes «hierro y ceniza» del 20-oct).

Salida: client/otclient/data/images/game/actionbar/otmmo-*.png
Paleta: tokens pizarra de la guía de diseño (vault OT-MMO/diseno/guia-de-diseno.md A.2 = data/styles/0-vars.otui).
La barra es un contenedor pizarra (bg-2, borde 1 px, radio 4) con casillas cuadradas iguales (bg, borde, radio 2):
concepto A.6b. Sin esquineras doradas ni brillos.
"""
from pathlib import Path

from PIL import Image, ImageDraw

SALIDA = Path(__file__).resolve().parent.parent / "client/otclient/data/images/game/actionbar"
BG = (16, 22, 28)          # bg      #10161C
BG2 = (25, 33, 39)         # bg-2    #192127
BORDER = (57, 68, 76)      # border  #39444C
ACCENT = (193, 161, 107)   # accent  #C1A16B
MANA = (52, 124, 205)      # mana    #347CCD


def caja(w, h, fondo, borde, alpha=255, borde_alpha=255, radio=2):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle([0, 0, w - 1, h - 1], radius=radio, fill=fondo + (alpha,),
                                          outline=borde + (borde_alpha,))
    return img


def activa(tam=42):
    """Borde de acento de 2 px para la habilidad activa / recién lista (estado, no adorno)."""
    img = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i, al in enumerate((235, 120)):
        d.rounded_rectangle([i, i, tam - 1 - i, tam - 1 - i], radius=2, outline=ACCENT + (al,))
    return img


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    caja(44, 44, BG, BORDER).save(SALIDA / "otmmo-slot.png")
    caja(44, 44, BG, BORDER, alpha=150, borde_alpha=150).save(SALIDA / "otmmo-slot-empty.png")
    activa().save(SALIDA / "otmmo-activespell.png")
    Image.new("RGBA", (8, 8), MANA + (110,)).save(SALIDA / "otmmo-nomana.png")  # tinte «sin maná»
    caja(32, 32, BG2, BORDER, alpha=246, radio=4).save(SALIDA / "otmmo-bar.png")  # 9-slice, borde 5
    print("Imágenes en", SALIDA)


if __name__ == "__main__":
    main()
