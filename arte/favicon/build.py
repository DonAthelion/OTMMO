"""Favicon de la web de VALDREN: el Último Faro.

- 16 px: dibujado a mano aquí (pixel a pixel): a ese tamaño el icono del cliente se queda en una mancha gris.
- 32 y 48 px: los del icono del cliente (client/otclient/cmake/icon/otcicon.ico), que ya se leen bien.
- 180, 192 y 512 px: el medallón de arte/logo-discord (64 px de base, escala entera sin suavizar; 180 se reduce desde 192).
Salida: web/portada/tema/otmmo/icono/. Uso: python3 arte/favicon/build.py
"""
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
SAL = RAIZ / "web/portada/tema/otmmo/icono"
SAL.mkdir(parents=True, exist_ok=True)

# Paleta: noche, marco de hierro con filo dorado, piedra, luz.
C = {
    ".": (0, 0, 0, 0),
    "o": (0x6b, 0x52, 0x30, 255),  # filo dorado oscuro
    "b": (0x14, 0x1a, 0x2a, 255),  # noche
    "n": (0x1f, 0x26, 0x3b, 255),  # noche clara (halo)
    "h": (0x8a, 0x6d, 0x3e, 255),  # haz tenue
    "g": (0xc7, 0xa8, 0x6b, 255),  # oro
    "y": (0xff, 0xe3, 0x9a, 255),  # llama
    "w": (0xff, 0xf6, 0xd8, 255),  # centro de la llama
    "k": (0x0b, 0x0d, 0x12, 255),  # contorno
    "r": (0x3d, 0x3a, 0x40, 255),  # cúpula / balcón (hierro)
    "s": (0xd6, 0xcf, 0xc0, 255),  # piedra clara
    "d": (0x8f, 0x88, 0x7b, 255),  # piedra en sombra
    "c": (0x2a, 0x27, 0x26, 255),  # roca
    "m": (0x1d, 0x3a, 0x5c, 255),  # mar
}
F16 = [
    ".oooooooooooooo.",
    "obbbbbbggbbbbbbo",
    "obbbbbkrrkbbbbbo",
    "ohnbbbkyykbbbnho",
    "ohhhhkywwykhhhho",
    "obnbbkkyykkbbnbo",
    "obbbkrrrrrrkbbbo",
    "obbbbksssdkbbbbo",
    "obbbbksssdkbbbbo",
    "obbbbkddddkbbbbo",
    "obbbbksgsdkbbbbo",
    "obbbksssssdkbbbo",
    "obbbksssssdkbbbo",
    "obbkccccccccckbo",
    "ommmmmmmmmmmmmmo",
    ".oooooooooooooo.",
]


def dibujar(filas):
    im = Image.new("RGBA", (len(filas[0]), len(filas)))
    for y, fila in enumerate(filas):
        assert len(fila) == len(filas[0]), (y, fila)
        for x, ch in enumerate(fila):
            im.putpixel((x, y), C[ch])
    return im


i16 = dibujar(F16)
ico = RAIZ / "client/otclient/cmake/icon/otcicon.ico"


def del_ico(t):
    im = Image.open(ico)
    im.size = (t, t)
    return im.copy().convert("RGBA")


i32, i48 = del_ico(32), del_ico(48)
logo = Image.open(RAIZ / "arte/logo-discord/logo-64.png").convert("RGBA")
i192 = logo.resize((192, 192), Image.NEAREST)
i512 = logo.resize((512, 512), Image.NEAREST)
i180 = i192.resize((180, 180), Image.LANCZOS)

i16.save(SAL / "favicon-16.png")
i32.save(SAL / "favicon-32.png")
i180.save(SAL / "apple-touch-icon.png")
i192.save(SAL / "icono-192.png")
i512.save(SAL / "icono-512.png")
i48.save(SAL / "favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)], append_images=[i16, i32])
# Vista previa a 8x (no se publica)
prev = Image.new("RGBA", (16 * 8 + 32 * 4 + 48 * 3 + 40, 192), (40, 40, 40, 255))
x = 0
for im, e in [(i16, 8), (i32, 4), (i48, 3)]:
    prev.alpha_composite(im.resize((im.width * e, im.height * e), Image.NEAREST), (x, 0))
    x += im.width * e + 20
prev.save(Path(__file__).with_name("preview.png"))
print("listo:", sorted(p.name for p in SAL.iterdir()))
