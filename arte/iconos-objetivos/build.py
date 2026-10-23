# Íconos de objetivos de misión para el minimapa y el mapa (game_misiones), en los tokens del Design System.
# 23-oct: más grandes y en positivo para que se vean de reojo («muy notorio»): disco de ACENTO de 19x19 con glifo
# oscuro de 9x9 y contorno bg (los lugares del mapa son discos oscuros: no se confunden). La misión con la ruta marcada
# usa la variante «-sel» de 23x23 con un aro claro alrededor. Además: zona (círculo translúcido que se estira al
# radio), flecha del borde del minimapa (apunta al este; el cliente la gira) y las flechas de piso (sube / baja).
#   python3 build.py  → ../../client/otclient/modules/game_misiones/images/*.png y preview.png
from pathlib import Path
from PIL import Image, ImageDraw

BG = (16, 22, 28, 255)        # bg  #10161C
TEXT = (226, 229, 230, 255)   # text #E2E5E6
ACCENT = (193, 161, 107, 255) # accent #C1A16B
ACCENT_HI = (222, 196, 146, 255)

GLIFOS = {  # 9x9: '#' glifo (bg)
  "caza":     ["#.......#", "##.....##", ".##...##.", "..##.##..", "...###...", "..##.##..", ".##...##.", "##.....##", "#.......#"],
  "recoger":  [".....###.", "....#####", "...######", "..######.", "..#####..", ".####....", ".#.#.....", "#........", "#........"],
  "llegar":   ["#######..", "########.", "#######..", "######...", "#........", "#........", "#........", "#........", "##......."],
  "hablar":   [".#######.", "#########", "#########", "##.#.#.##", "#########", ".#######.", "..##.....", ".##......", "#........"],
  "entregar": ["..#####..", ".###.###.", ".##...##.", "......##.", ".....##..", "....##...", "....##...", ".........", "....##..."],
}
SALIDA = Path(__file__).resolve().parents[2] / "client/otclient/modules/game_misiones/images"


def disco(tam, glifo, aro_claro):
    im = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    px = im.load()
    c = (tam - 1) / 2
    r_ext = tam / 2
    for y in range(tam):
        for x in range(tam):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if aro_claro:
                if d <= r_ext - 0.2:
                    px[x, y] = TEXT
                if d <= r_ext - 2.2:
                    px[x, y] = BG
                if d <= r_ext - 3.2:
                    px[x, y] = ACCENT_HI
            else:
                if d <= r_ext - 0.2:
                    px[x, y] = BG
                if d <= r_ext - 1.2:
                    px[x, y] = ACCENT
    o = (tam - 9) // 2
    for y, fila in enumerate(glifo):
        for x, ch in enumerate(fila):
            if ch == "#":
                px[o + x, o + y] = BG
    return im


hoja = Image.new("RGBA", (26 * len(GLIFOS), 52), (40, 90, 40, 255))  # sobre verde, como el mapa
for n, (nombre, filas) in enumerate(GLIFOS.items()):
    a = disco(19, filas, False)
    b = disco(23, filas, True)
    a.save(SALIDA / f"obj-{nombre}.png")
    b.save(SALIDA / f"obj-{nombre}-sel.png")
    hoja.alpha_composite(a, (n * 26 + 3, 3))
    hoja.alpha_composite(b, (n * 26 + 1, 27))

# zona: relleno suave de acento y aro de 2 px (alta resolución: se estira limpio)
z = Image.new("RGBA", (128, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(z)
d.ellipse([3, 3, 124, 124], fill=(193, 161, 107, 70), outline=(222, 196, 146, 235), width=9)
z.save(SALIDA / "zona.png")

# flecha del borde (16x16, apunta al este): triángulo de acento con contorno bg
f = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(f)
d.polygon([(2, 1), (15, 8), (2, 15), (5, 8)], fill=ACCENT_HI, outline=BG)
f.save(SALIDA / "ruta-flecha.png")

# piso: flecha arriba / abajo sobre disco claro (13x13)
for nombre, arriba in (("piso-arriba", True), ("piso-abajo", False)):
    p = Image.new("RGBA", (13, 13), (0, 0, 0, 0)); d = ImageDraw.Draw(p)
    d.ellipse([0, 0, 12, 12], fill=TEXT, outline=BG)
    if arriba:
        d.polygon([(6, 2), (10, 7), (7, 7), (7, 10), (5, 10), (5, 7), (2, 7)], fill=BG)
    else:
        d.polygon([(6, 10), (10, 5), (7, 5), (7, 2), (5, 2), (5, 5), (2, 5)], fill=BG)
    p.save(SALIDA / f"{nombre}.png")
    hoja.alpha_composite(p, (26 * len(GLIFOS) - 16 if arriba else 26 * len(GLIFOS) - 32, 3))
hoja.alpha_composite(f, (26 * len(GLIFOS) - 24, 30))
hoja.resize((hoja.width * 6, hoja.height * 6), Image.NEAREST).save(Path(__file__).parent / "preview.png")
print("ok")
