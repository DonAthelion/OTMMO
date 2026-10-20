#!/usr/bin/env python3
"""Genera las imágenes de la barra de habilidades (estilo aprobado en la maqueta del 20-oct-2026).

Salida: client/otclient/data/images/game/actionbar/otmmo-*.png
Paleta (PRODUCT.md / maqueta): hierro #141416, líneas rgba(236,232,225,.12), oro apagado #c7a86b, brasa #d98a4e.
"""
from pathlib import Path
from PIL import Image, ImageDraw

SALIDA = Path(__file__).resolve().parent.parent / "client/otclient/data/images/game/actionbar"
LINEA = (236, 232, 225, 36)
ORO = (199, 168, 107, 150)
BRASA = (217, 138, 78)


def ranura(tam=44, vacia=False):
    img = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    px = img.load()
    c = (tam - 1) / 2
    for y in range(tam):
        for x in range(tam):
            if vacia:
                px[x, y] = (20, 20, 22, 140)
                continue
            # Centro apenas más claro, como el radial de la maqueta.
            d = min(1.0, ((x - c) ** 2 + ((y - c * 0.76) ** 2)) ** 0.5 / (tam * 0.62))
            v = int(29 - 9 * d)
            px[x, y] = (v, v, v + 3, 240)
    dib = ImageDraw.Draw(img)
    dib.rectangle([0, 0, tam - 1, tam - 1], outline=(236, 232, 225, 22 if vacia else 36))
    if not vacia:
        dib.line([1, 1, tam - 2, 1], fill=(255, 255, 255, 13))  # brillo superior de 1 px
    return img


def activa(tam=42):
    """Borde de brasa para la habilidad activa / recién lista."""
    img = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    dib = ImageDraw.Draw(img)
    for i, a in enumerate((230, 120, 60, 25)):
        dib.rectangle([i, i, tam - 1 - i, tam - 1 - i], outline=BRASA + (a,))
    return img


def fondo_barra(ancho=64, alto=56, esquina=14):
    """Fondo de la barra (9-slice, borde 16): hierro translúcido + esquineras doradas en L arriba-izq. y abajo-der."""
    img = Image.new("RGBA", (ancho, alto), (0, 0, 0, 0))
    dib = ImageDraw.Draw(img)
    dib.rectangle([2, 2, ancho - 3, alto - 3], fill=(10, 10, 11, 184), outline=(236, 232, 225, 20))
    dib.line([0, 0, esquina, 0], fill=ORO)
    dib.line([0, 0, 0, esquina], fill=ORO)
    dib.line([ancho - 1 - esquina, alto - 1, ancho - 1, alto - 1], fill=ORO)
    dib.line([ancho - 1, alto - 1 - esquina, ancho - 1, alto - 1], fill=ORO)
    return img


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    ranura().save(SALIDA / "otmmo-slot.png")
    ranura(vacia=True).save(SALIDA / "otmmo-slot-empty.png")
    activa().save(SALIDA / "otmmo-activespell.png")
    Image.new("RGBA", (8, 8), (56, 86, 160, 133)).save(SALIDA / "otmmo-nomana.png")  # tinte «sin maná»
    fondo_barra().save(SALIDA / "otmmo-bar.png")
    print("Imágenes en", SALIDA)


if __name__ == "__main__":
    main()
