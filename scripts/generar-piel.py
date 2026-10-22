#!/usr/bin/env python3
"""Piel «Pizarra» para OTClient (fase 2, paso 2.2 del rework de UI, 22-oct-2026).

Antes: «Hierro y ceniza» (etapa 1, 20-oct). La guía de diseño (vault OT-MMO/diseno/guia-de-diseno.md, A.2/A.3)
la sustituye: neutros pizarra fríos, bordes de 1 px, esquinas de 2 a 4 px, sin bisel, sin dorados ni esquineras.

Regenera las imágenes base de client/otclient/data/images/ui/ a partir de las ORIGINALES de OTClient
(commit UPSTREAM), así que se puede correr cuantas veces haga falta:
  - Paneles, ventanas, mini ventanas, botones, campos y casillas: se redibujan con la misma geometría
    (mismo tamaño, mismos recortes por estado, mismos bordes 9-slice) en pizarra con borde fino.
    El radio de esquina nunca supera el borde 9-slice del estilo que usa la imagen (si no, se estira).
  - El resto de imágenes de esa carpeta: se pasan a la paleta (luminancia -> rampa pizarra),
    respetando los colores saturados de los iconos.
Copia además las fuentes OFL (Geist, Geist Mono y Cinzel, que aún usan módulos propios) a data/fonts/ttf/.
Paleta: tokens de DESIGN.md (= data/styles/0-vars.otui, &otmmo-*).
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

# Tokens de la guía (A.2). DEEP y los *_HI son derivados (pozos de sombra y estado hover), no colores nuevos de uso libre.
DEEP = (11, 16, 21)        # sombra de los iconos re-teñidos y línea oscura; nunca #000
BG = (16, 22, 28)          # bg      #10161C
BG2 = (25, 33, 39)         # bg-2    #192127
SURF = (35, 44, 50)        # surface #232C32
SURF_HI = (44, 55, 62)     # surface en hover
BORDER = (57, 68, 76)      # border  #39444C
BORDER_HI = (82, 96, 106)  # border en hover
TEXT2 = (154, 167, 174)    # text-2  #9AA7AE
TEXT = (226, 229, 230)     # text    #E2E5E6
ACCENT = (193, 161, 107)   # accent  #C1A16B
HP = (201, 66, 66)         # hp/error #C94242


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

def caja(w, h, fondo, borde=None, alpha=255, ruido=0, semilla=1, radio=0, borde_alpha=255):
    """Rectángulo relleno con borde de 1 px y esquinas de `radio` px (0 = recto)."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if radio:
        d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radio, fill=a(fondo, alpha),
                            outline=a(borde, borde_alpha) if borde else None)
    else:
        d.rectangle([0, 0, w - 1, h - 1], fill=a(fondo, alpha), outline=a(borde, borde_alpha) if borde else None)
    if ruido:
        rnd = random.Random(semilla)
        px = img.load()
        for y in range(h):
            for x in range(w):
                r, g, b, al = px[x, y]
                if al:
                    n = rnd.randint(-ruido, ruido)
                    px[x, y] = (max(0, r + n), max(0, g + n), max(0, b + n), al)
    return img


def ventana(w, h, cabecera=0, alpha=246, radio=3):
    """Cuerpo bg-2 con borde; cabecera surface separada por una línea de borde (sin dorado, sin esquineras)."""
    img = caja(w, h, BG2, BORDER, alpha, radio=radio)
    if cabecera:
        d = ImageDraw.Draw(img)
        d.rounded_rectangle([1, 1, w - 2, cabecera - 1], radius=max(0, radio - 1), fill=a(SURF, 252))
        d.rectangle([1, radio + 1, w - 2, cabecera - 1], fill=a(SURF, 252))  # solo redondeadas las de arriba
        d.line([(1, cabecera - 1), (w - 2, cabecera - 1)], fill=a(BORDER))
    return img


def estados(w, alto, lista, radio=2):
    """Apila verticalmente estados de un control de alto `alto` cada uno: (fondo, borde, brillo)."""
    img = Image.new("RGBA", (w, alto * len(lista)), (0, 0, 0, 0))
    for i, (fondo, borde, brillo) in enumerate(lista):
        pieza = caja(w, alto, fondo, borde, radio=radio)
        if brillo:  # relieve suave tipo cliente clásico: 1 px algo más claro arriba, casi imperceptible
            # Se compone encima (alpha_composite): ImageDraw.line con alfa REEMPLAZA el píxel y dejaba una
            # línea casi transparente por la que se veía el fondo (costura oscura arriba de cada botón).
            luz = Image.new("RGBA", pieza.size, (0, 0, 0, 0))
            ImageDraw.Draw(luz).line([(radio, 1), (w - 1 - radio, 1)], fill=(255, 255, 255, 12))
            pieza = Image.alpha_composite(pieza, luz)
        img.paste(pieza, (0, i * alto))
    return img


def linea(w, h, color):
    return Image.new("RGBA", (w, h), a(color))


# Estados del botón base (Button, 43x20): normal, hover, pulsado, foco, desactivado. Ver 10-buttons.otui.
ACCENT_SUAVE = tuple(round(BORDER[i] + (ACCENT[i] - BORDER[i]) * 0.75) for i in range(3))
# 6.º estado (y 100): seleccionado + hover (Hombre/Mujer con el ratón encima no pierde el borde de acento).
BOTON_BASE = [(SURF, BORDER, True), (SURF_HI, BORDER_HI, True), (BG2, BORDER, False),
              (SURF, ACCENT_SUAVE, True), (BG2, BORDER, False), (SURF_HI, ACCENT, True)]
# Botón de 3 estados (button.png: QtButton, scrollbars, casillas) y pestaña (tabbutton_rounded: normal, hover, activa)
BOTON = [(SURF, BORDER, True), (SURF_HI, BORDER_HI, True), (BG2, BORDER, False)]
PESTANA = [(BG2, BORDER, False), (SURF, BORDER_HI, False), (SURF, ACCENT_SUAVE, False)]
# Botón principal (button_primary, 43x20): relleno de acento. normal, hover, pulsado, foco, desactivado.
ACCENT_HI = tuple(round(ACCENT[i] + (TEXT[i] - ACCENT[i]) * 0.2) for i in range(3))
ACCENT_LO = tuple(round(ACCENT[i] + (BG[i] - ACCENT[i]) * 0.18) for i in range(3))
PRIMARIO = [(ACCENT, ACCENT, True), (ACCENT_HI, ACCENT_HI, True), (ACCENT_LO, ACCENT_LO, False),
            (ACCENT, TEXT, True), (BG2, BORDER, False), (ACCENT_HI, TEXT, True)]
# Campo de texto (input, 32x24 por estado): normal, hover, foco (acento), error, desactivado. Ver 10-textedits.otui.
CAMPO = [(BG, BORDER, False), (BG, BORDER_HI, False), (BG, ACCENT, False), (BG, HP, False), (BG2, BORDER, False)]
# Botón-ícono del HUD (micromenú, columnas del minimapa), 28x28 por estado: normal, hover, pulsado, activo, desactivado.
BOTON_ICONO = [(SURF, BORDER, True), (SURF_HI, BORDER_HI, True), (BG2, BORDER, False),
               (SURF, ACCENT_SUAVE, True), (BG2, BORDER, False)]


def supermuestreo(w, h, dibujar, k=4):
    """Dibuja a k aumentos y reduce (antialias para curvas y diagonales de piezas pequeñas)."""
    img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    dibujar(ImageDraw.Draw(img), k)
    return img.resize((w, h), Image.LANCZOS)


def desplegable():
    """ComboBox (91x20 por estado: normal, hover, abierto, desactivado) con el chevrón a la derecha (borde 21)."""
    img = Image.new("RGBA", (91, 80), (0, 0, 0, 0))
    for i, (fondo, borde, chev) in enumerate([(BG, BORDER, TEXT2), (BG, BORDER_HI, TEXT),
                                              (BG, ACCENT, TEXT), (BG2, BORDER, BORDER)]):
        pieza = caja(91, 20, fondo, borde, radio=2)
        flecha = supermuestreo(91, 20, lambda d, k: d.line([(74 * k, 8 * k), (78 * k, 12 * k), (82 * k, 8 * k)],
                                                           fill=a(chev), width=int(1.5 * k), joint="curve"))
        img.paste(Image.alpha_composite(pieza, flecha), (0, i * 20))
    return img


def casillas(circulo=False):
    """Casilla de verificación (o radio) 12x12, 6 estados apilados: no, no+hover, sí, sí+hover, no desact., sí desact."""
    img = Image.new("RGBA", (12, 72), (0, 0, 0, 0))
    estados_ = [(BG, BORDER, False), (BG, BORDER_HI, False), (ACCENT, ACCENT, True), (ACCENT_HI, ACCENT_HI, True),
                (BG2, BORDER, False), (BORDER, BORDER, True)]
    for i, (fondo, borde, marcada) in enumerate(estados_):
        def dib(d, k, fondo=fondo, borde=borde, marcada=marcada):
            if circulo:
                if marcada:  # radio: aro de acento y punto central
                    d.ellipse([0, 0, 12 * k - 1, 12 * k - 1], fill=a(BG), outline=a(fondo), width=k)
                    d.ellipse([3 * k, 3 * k, 9 * k - 1, 9 * k - 1], fill=a(fondo))
                else:
                    d.ellipse([0, 0, 12 * k - 1, 12 * k - 1], fill=a(fondo), outline=a(borde), width=k)
            else:
                d.rounded_rectangle([0, 0, 12 * k - 1, 12 * k - 1], radius=2 * k, fill=a(fondo), outline=a(borde), width=k)
                if marcada:
                    d.line([(3 * k, 6 * k), (5 * k, 8.5 * k), (9.2 * k, 3.6 * k)], fill=a(BG), width=int(1.6 * k), joint="curve")
        img.paste(supermuestreo(12, 12, dib), (0, i * 12))
    return img


def barra_scroll():
    """Scroll fino (24x48): columna 0 = deslizador de 4 px (normal, hover, arrastrando; 16 px cada uno, borde 4),
    columna 12 = carril de 4 px (16 px, borde 4). horizontal = la misma pieza girada."""
    img = Image.new("RGBA", (24, 48), (0, 0, 0, 0))
    for i, color in enumerate([BORDER_HI, TEXT2, TEXT]):
        img.paste(supermuestreo(12, 16, lambda d, k, c=color: d.rounded_rectangle([4 * k, 0, 8 * k - 1, 16 * k - 1], radius=2 * k, fill=a(c))), (0, i * 16))
    img.paste(supermuestreo(12, 16, lambda d, k: d.rounded_rectangle([4 * k, 0, 8 * k - 1, 16 * k - 1], radius=2 * k, fill=a(BG, 200))), (12, 0))
    return img


def dibujadas():
    piezas = {
        # Fondos: pizarra lisa (un ruido mínimo evita bandas)
        "background": caja(96, 96, BG, ruido=1),
        "background_dark": caja(96, 96, DEEP, ruido=1, semilla=2),
        "actionbar/background-dark": caja(96, 96, DEEP, ruido=1, semilla=3),
        "panel_map": caja(96, 96, BG, BORDER),
        # Ventanas (radio <= borde 9-slice de su estilo: window 6, window_new/popupwindow 4, headless 5)
        "window": ventana(256, 256, cabecera=27, radio=4),
        "window_new": ventana(256, 256, cabecera=16, radio=3),
        "window_headless": ventana(256, 239, radio=4),
        "window-high": ventana(236, 207, radio=4),
        "popupwindow": ventana(236, 207, cabecera=17, radio=3),
        "3pixel-frame-borderimage": ventana(102, 102, radio=3),
        "3pixel_frame_borderimage": ventana(102, 102, radio=3),
        # Marcos con bisel -> borde fino
        "2pixel_up_frame_borderimage": caja(100, 100, BG2, BORDER),
        "2pixel_up_frame_borderimage_dark": caja(100, 100, BG, BORDER),
        "2pixel_up_frame_borderimage_dark_reversed": caja(100, 100, BG, BORDER),
        # Mini ventanas (panel derecho): cuerpo y cabecera
        "miniwindow_body": caja(256, 239, BG2, BORDER, alpha=240, radio=3),
        "panel_flat": caja(32, 32, BG, BORDER),
        "panel_lightflat": caja(32, 32, BG2, BORDER),
        "textedit": caja(32, 32, BG, BORDER, radio=2),
        "progressbar": caja(80, 16, BG, BORDER),
        "containerslot": caja(32, 33, BG, BORDER),
        "item": caja(34, 34, BG, BORDER),
        # Botones con estados apilados
        "buttons": estados(43, 20, BOTON_BASE, radio=3),
        "button": estados(22, 23, BOTON, radio=2),
        "tabbutton_rounded": estados(22, 23, PESTANA, radio=2),
        "button_primary": estados(43, 20, PRIMARIO, radio=3),
        "input": estados(32, 24, CAMPO, radio=2),
        # Fase 2, paso 2.4: desplegable, casillas, radio, scroll fino, botón-ícono y marco del HUD
        "desplegable": desplegable(),
        "casilla": casillas(),
        "radio": casillas(circulo=True),
        "scroll": barra_scroll(),
        "scroll_h": barra_scroll().transpose(Image.Transpose.TRANSPOSE),
        "boton_icono": estados(28, 28, BOTON_ICONO, radio=3),
        "hud_marco": caja(32, 32, BG2, BORDER, alpha=246, radio=4),
        "contador": caja(14, 14, ACCENT, ACCENT, radio=3),
        # Líneas y separadores
        "horizontal_line_bright": linea(96, 1, BORDER),
        "horizontal_line_dark": linea(96, 1, DEEP),
        "vertical_line_bright": linea(1, 96, BORDER),
        "vertical_line_dark": linea(1, 96, DEEP),
        "panel_top": caja(43, 31, BG),
    }
    # Cabecera de mini ventana: surface, esquinas de arriba redondeadas, línea de borde abajo
    cab = Image.new("RGBA", (256, 17), (0, 0, 0, 0))
    d = ImageDraw.Draw(cab)
    d.rounded_rectangle([0, 0, 255, 16], radius=3, fill=a(SURF), outline=a(BORDER))
    d.rectangle([1, 8, 254, 15], fill=a(SURF))
    d.line([(0, 8), (0, 16)], fill=a(BORDER))
    d.line([(255, 8), (255, 16)], fill=a(BORDER))
    d.line([(0, 16), (255, 16)], fill=a(BORDER))
    piezas["miniwindow_header"] = cab

    # MiniPanel (recuadros con título de crear cuenta y del vestuario): cabecera de 22 px
    mp = caja(174, 103, BG2, BORDER)
    d = ImageDraw.Draw(mp)
    d.rectangle([1, 1, 172, 21], fill=a(SURF))
    d.line([(1, 21), (172, 21)], fill=a(BORDER))
    piezas["outfits/minipanel"] = mp

    # Separadores: la imagen mide 2 px (los estilos fijan height/width 2) pero se ve 1 px fino
    sep_h = Image.new("RGBA", (32, 2), (0, 0, 0, 0))
    ImageDraw.Draw(sep_h).line([(0, 1), (31, 1)], fill=a(BORDER))
    piezas["separator_horizontal"] = sep_h
    sep_v = Image.new("RGBA", (2, 32), (0, 0, 0, 0))
    ImageDraw.Draw(sep_v).line([(1, 0), (1, 31)], fill=a(BORDER))
    piezas["separator_vertical"] = sep_v
    # Ojo de «mostrar contraseña» sin su caja: solo el trazo claro de hide_eye, con alfa por brillo (GamePasswordInput)
    ojo = recolorear(original(f"{UI}/hide_eye.png"))
    px = ojo.load()
    for y in range(ojo.size[1]):
        for x in range(ojo.size[0]):
            r, g, b, al = px[x, y]
            luz = max(0, min(255, round((0.299 * r + 0.587 * g + 0.114 * b - 60) * 255 / (226 - 60))))
            px[x, y] = TEXT2 + (min(al, luz),) if y < ojo.size[1] // 2 else TEXT + (min(al, luz),)
    piezas["ojo"] = ojo

    # Chevrones de «anterior / siguiente» (8x12 cada uno, izquierdo en x 0, derecho en x 8): trazo de 2 px, text
    chev = Image.new("RGBA", (16, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(chev)
    for dx in (0, 1):
        d.line([(5 + dx, 1), (1 + dx, 6), (5 + dx, 11)], fill=a(TEXT))
        d.line([(10 + dx, 1), (14 + dx, 6), (10 + dx, 11)], fill=a(TEXT))
    piezas["chevron"] = chev
    return piezas


# ---------------------------------------------------------------- reasignación de paleta

RAMPA = [(0, DEEP), (50, BG), (90, SURF), (140, BORDER), (200, TEXT2), (255, TEXT)]


def rampa(l):
    for (l0, c0), (l1, c1) in zip(RAMPA, RAMPA[1:]):
        if l <= l1:
            t = (l - l0) / (l1 - l0)
            return tuple(round(c0[i] + (c1[i] - c0[i]) * t) for i in range(3))
    return TEXT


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
    # Geist sans: TTF estáticos oficiales de Vercel (paquete npm «geist» 1.7.0, dist/fonts/geist-sans), OFL.
    # El cargador no sintetiza pesos: cada peso es un archivo y un nombre de ttf-font (geist, geistsemibold).
    for origen, destino in [("Geist-Regular.ttf", "geist.ttf"), ("Geist-SemiBold.ttf", "geistsemibold.ttf"),
                            ("OFL-Geist.txt", "OFL-Geist.txt"),
                            ("Cinzel.ttf", "cinzel.ttf"), ("GeistMono.ttf", "geistmono.ttf"),
                            ("OFL-Cinzel.txt", "OFL-Cinzel.txt"), ("OFL-GeistMono.txt", "OFL-GeistMono.txt")]:
        if (FUENTES_ORIGEN / origen).exists():
            shutil.copy(FUENTES_ORIGEN / origen, ttf / destino)
    print(f"{len(piezas)} piezas dibujadas, {teñidas} imágenes pasadas a la paleta; fuentes en {ttf}")


if __name__ == "__main__":
    main()
