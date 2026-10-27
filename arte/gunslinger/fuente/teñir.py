from PIL import Image

COLS = {(255, 255, 0): (229, 180, 0), (255, 0, 0): (133, 32, 32), (0, 255, 0): (64, 64, 128), (0, 0, 255): (96, 64, 32)}


def teñir(base, masc, cols=COLS):
    b = base.convert('RGBA').copy()
    m = masc.convert('RGBA')
    px, pm = b.load(), m.load()
    for y in range(b.height):
        for x in range(b.width):
            q = pm[x, y]
            if q[3] and q[:3] in cols:
                c = cols[q[:3]]
                p = px[x, y]
                px[x, y] = (p[0] * c[0] // 255, p[1] * c[1] // 255, p[2] * c[2] // 255, p[3])
    return b


def celda(im, r, c):
    return im.crop((c * 64, r * 64, c * 64 + 64, r * 64 + 64))


def lamina(columnas, filas, esc=3, fondo=(60, 90, 60)):
    """columnas: lista de imágenes de lámina teñidas; filas: lista de (fila, col)."""
    W, H = 64 * len(columnas), 64 * len(filas)
    out = Image.new('RGBA', (W, H), fondo + (255,))
    for i, im in enumerate(columnas):
        for j, (r, c) in enumerate(filas):
            out.alpha_composite(celda(im, r, c), (i * 64, j * 64))
    return out.resize((W * esc, H * esc), Image.NEAREST)
