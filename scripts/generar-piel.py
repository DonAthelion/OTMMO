#!/usr/bin/env python3
"""Piel «Hierro y ceniza» para OTClient (etapa 1 del estudio de rediseño, 20-oct-2026).

Regenera las imágenes base de client/otclient/data/images/ui/ a partir de las ORIGINALES de OTClient
(commit UPSTREAM), así que se puede correr cuantas veces haga falta:
  - Paneles, ventanas, mini ventanas, botones, campos y casillas: se redibujan con la misma geometría
    (mismo tamaño, mismos recortes por estado, mismos bordes 9-slice) en hierro con borde fino,
    cabecera con línea dorada y esquineras.
  - El resto de imágenes de esa carpeta: se pasan a la paleta (luminancia -> rampa de hierro),
    respetando los colores saturados de los iconos.
Copia además Cinzel y Geist Mono (OFL) a data/fonts/ttf/.
Paleta: la de la maqueta de la barra (PRODUCT.md, barra-habilidades.html).
"""
import io
import random
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parent.parent
CLIENTE = RAIZ / "client/otclient"
UPSTREAM = "53d3a8ac2a091c12a445ec16b7ea8ada613acee0"  # OTClient sin cambios de OT-MMO
UI = "data/images/ui"
FUENTES_ORIGEN = Path("/tmp/claude-0/-root/fb4d51fa-b38f-4993-85d3-adf500eb8070/scratchpad/fuentes")

ASH = (14, 13, 11)
I950 = (19, 17, 14)
I900 = (26, 24, 19)
I800 = (36, 33, 27)
I700 = (48, 44, 36)
I500 = (75, 69, 57)
I300 = (138, 129, 112)
BONE = (235, 229, 216)
GOLD_LINE = (199, 168, 107, 150)
GOLD = (199, 168, 107, 255)


def a(rgb, alpha=255):
    return tuple(rgb) + (alpha,)


def original(rel):
    data = subprocess.run(["git", "-C", str(CLIENTE), "show", f"{UPSTREAM}:{rel}"], capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(data)).convert("RGBA")


def guardar(img, rel):
    destino = CLIENTE / rel
    destino.parent.mkdir(parents=True, exist_ok=True)
    img.save(destino, optimize=True)


# ---------------------------------------------------------------- piezas dibujadas

def caja(w, h, fondo, borde=None, alpha=255, ruido=0, semilla=1):
    img = Image.new("RGBA", (w, h), a(fondo, alpha))
    if ruido:
        rnd = random.Random(semilla)
        px = img.load()
        for y in range(h):
            for x in range(w):
                n = rnd.randint(-ruido, ruido)
                r, g, b, al = px[x, y]
                px[x, y] = (max(0, r + n), max(0, g + n), max(0, b + n), al)
    if borde:
        ImageDraw.Draw(img).rectangle([0, 0, w - 1, h - 1], outline=a(borde))
    return img


def esquineras(img, tam=9, arriba_izq=True, abajo_der=True, margen=1):
    d = ImageDraw.Draw(img)
    w, h = img.size
    m = margen
    if arriba_izq:
        d.line([(m, m), (m + tam - 1, m)], fill=GOLD)
        d.line([(m, m), (m, m + tam - 1)], fill=GOLD)
    if abajo_der:
        d.line([(w - 1 - m - tam + 1, h - 1 - m), (w - 1 - m, h - 1 - m)], fill=GOLD)
        d.line([(w - 1 - m, h - 1 - m - tam + 1), (w - 1 - m, h - 1 - m)], fill=GOLD)
    return img


def ventana(w, h, cabecera=0, alpha=246, borde9=6):
    """borde9: borde 9-slice del estilo; la esquinera no puede ser más larga o se repite por el borde."""
    img = caja(w, h, I900, I500, alpha)
    if cabecera:
        d = ImageDraw.Draw(img)
        d.rectangle([1, 1, w - 2, cabecera - 1], fill=a(I950, 252))
        d.line([(1, cabecera - 1), (w - 2, cabecera - 1)], fill=GOLD_LINE)
    return esquineras(img, tam=borde9 - 1)


def estados(w, alto, lista):
    """Apila verticalmente estados de un control (normal, hover, pulsado...) de alto `alto` cada uno."""
    img = Image.new("RGBA", (w, alto * len(lista)), (0, 0, 0, 0))
    for i, (fondo, borde, brillo) in enumerate(lista):
        pieza = caja(w, alto, fondo, borde)
        if brillo:
            ImageDraw.Draw(pieza).line([(1, 1), (w - 2, 1)], fill=(255, 255, 255, 14))
        img.paste(pieza, (0, i * alto))
    return img


def linea(w, h, color):
    return Image.new("RGBA", (w, h), a(color))


BOTON = [(I800, I500, True), (I700, I300, True), (I950, GOLD_LINE[:3], False)]


def dibujadas():
    piezas = {
        # Fondos de piedra -> hierro liso (un ruido mínimo evita bandas)
        "background": caja(96, 96, I950, ruido=1),
        "background_dark": caja(96, 96, ASH, ruido=1, semilla=2),
        "actionbar/background-dark": caja(96, 96, ASH, ruido=1, semilla=3),
        "panel_map": caja(96, 96, ASH, I700),
        # Ventanas
        "window": ventana(256, 256, cabecera=27, borde9=6),
        "window_new": ventana(256, 256, cabecera=16, borde9=4),
        "window_headless": ventana(256, 239, borde9=5),
        "window-high": ventana(236, 207, borde9=5),
        "popupwindow": ventana(236, 207, cabecera=17, borde9=4),
        "3pixel-frame-borderimage": ventana(102, 102, borde9=5),
        "3pixel_frame_borderimage": ventana(102, 102, borde9=4),
        # Marcos con bisel -> borde fino
        "2pixel_up_frame_borderimage": caja(100, 100, I900, I700),
        "2pixel_up_frame_borderimage_dark": caja(100, 100, I950, I700),
        "2pixel_up_frame_borderimage_dark_reversed": caja(100, 100, I950, I700),
        # Mini ventanas (panel derecho): cuerpo y cabecera
        "miniwindow_body": esquineras(caja(256, 239, I900, I700, alpha=238), tam=3, arriba_izq=False),
        "panel_flat": caja(32, 32, I950, I700),
        "panel_lightflat": caja(32, 32, I900, I700),
        "textedit": caja(32, 32, ASH, I500),
        "progressbar": caja(80, 16, ASH, I500),
        "containerslot": caja(32, 33, I950, I700),
        "item": caja(34, 34, I950, I700),
        # Botones con estados apilados
        "buttons": estados(43, 20, [BOTON[0], BOTON[2]]),
        "button": estados(22, 23, BOTON),
        "tabbutton_rounded": estados(22, 23, BOTON),
        # Líneas y separadores
        "horizontal_line_bright": linea(96, 1, I700),
        "horizontal_line_dark": linea(96, 1, ASH),
        "vertical_line_bright": linea(1, 96, I700),
        "vertical_line_dark": linea(1, 96, ASH),
        "panel_top": caja(43, 31, I950),
    }
    cab = caja(256, 17, I950)
    d = ImageDraw.Draw(cab)
    d.line([(0, 0), (255, 0)], fill=a(I700))
    d.line([(0, 0), (0, 16)], fill=a(I700))
    d.line([(255, 0), (255, 16)], fill=a(I700))
    d.line([(0, 16), (255, 16)], fill=GOLD_LINE)
    piezas["miniwindow_header"] = esquineras(cab, tam=3, abajo_der=False)

    # MiniPanel (recuadros con título de crear cuenta y del vestuario): cabecera de 22 px
    mp = caja(174, 103, I900, I700)
    d = ImageDraw.Draw(mp)
    d.rectangle([1, 1, 172, 21], fill=a(I950))
    d.line([(1, 21), (172, 21)], fill=GOLD_LINE)
    piezas["outfits/minipanel"] = mp

    sep_h = Image.new("RGBA", (32, 2))
    ImageDraw.Draw(sep_h).line([(0, 0), (31, 0)], fill=a(ASH))
    ImageDraw.Draw(sep_h).line([(0, 1), (31, 1)], fill=a(I700))
    piezas["separator_horizontal"] = sep_h
    sep_v = Image.new("RGBA", (2, 32))
    ImageDraw.Draw(sep_v).line([(0, 0), (0, 31)], fill=a(ASH))
    ImageDraw.Draw(sep_v).line([(1, 0), (1, 31)], fill=a(I700))
    piezas["separator_vertical"] = sep_v
    return piezas


# ---------------------------------------------------------------- reasignación de paleta

RAMPA = [(0, ASH), (50, I950), (90, I800), (140, I500), (200, I300), (255, BONE)]


def rampa(l):
    for (l0, c0), (l1, c1) in zip(RAMPA, RAMPA[1:]):
        if l <= l1:
            t = (l - l0) / (l1 - l0)
            return tuple(round(c0[i] + (c1[i] - c0[i]) * t) for i in range(3))
    return BONE


def recolorear(img):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, al = px[x, y]
            if al == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            sat = (mx - mn) / mx if mx else 0
            if sat > 0.35 and mx > 60:
                continue  # iconos con color (cruz roja, visto verde...): se respetan
            px[x, y] = rampa(0.299 * r + 0.587 * g + 0.114 * b) + (al,)
    return img


# Imágenes con color propio o de Tibia que no conviene teñir
NO_TENIR = {"getpremium", "icon_add", "miniStoreIcon", "button-storexp", "button-storexp-noborder-idle", "button-storexp-pressed"}


def main():
    piezas = dibujadas()
    for nombre, img in piezas.items():
        guardar(img, f"{UI}/{nombre}.png")

    listado = subprocess.run(["git", "-C", str(CLIENTE), "ls-tree", "--name-only", f"{UPSTREAM}:{UI}/"],
                             capture_output=True, check=True, text=True).stdout.split()
    teñidas = 0
    for archivo in listado:
        if not archivo.endswith(".png"):
            continue
        nombre = archivo[:-4]
        if nombre in piezas or nombre in NO_TENIR:
            continue
        guardar(recolorear(original(f"{UI}/{archivo}")), f"{UI}/{archivo}")
        teñidas += 1

    # Iconos del menú superior, botones del panel e inventario: el gris y la piedra pasan a hierro
    for carpeta in ("data/images/topbuttons", "data/images/options", "data/images/inventory"):
        nombres = subprocess.run(["git", "-C", str(CLIENTE), "ls-tree", "--name-only", f"{UPSTREAM}:{carpeta}/"],
                                 capture_output=True, check=True, text=True).stdout.split()
        for archivo in nombres:
            if archivo.endswith(".png"):
                guardar(recolorear(original(f"{carpeta}/{archivo}")), f"{carpeta}/{archivo}")
                teñidas += 1

    ttf = CLIENTE / "data/fonts/ttf"
    for origen, destino in [("Cinzel.ttf", "cinzel.ttf"), ("GeistMono.ttf", "geistmono.ttf"),
                            ("OFL-Cinzel.txt", "OFL-Cinzel.txt"), ("OFL-GeistMono.txt", "OFL-GeistMono.txt")]:
        if (FUENTES_ORIGEN / origen).exists():
            shutil.copy(FUENTES_ORIGEN / origen, ttf / destino)
    print(f"{len(piezas)} piezas dibujadas, {teñidas} imágenes pasadas a la paleta; fuentes en {ttf}")


if __name__ == "__main__":
    main()
