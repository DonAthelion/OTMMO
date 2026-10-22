# Mascotas del Cazador: el lobo y el oso de Tibia con un retoque sutil para distinguirlos de los salvajes: collar fino
# de cuero (1 px) con una correa de pecho y un pañuelo pequeño y apagado. Solo colores de la paleta de los propios
# sprites de Tibia (cuero = marrones oscuros del oso; pañuelo rojo terroso en el lobo, azul grisáceo en el oso),
# luz arriba-izquierda y el borde de abajo/derecha en el tono más oscuro, como lo dibuja CipSoft.
#   python3 arte/criaturas/mascotas.py   → arte/criaturas/{lobo,oso}/sprites.png (+ preview.png y comparacion.png)
# Parte de base.png (scripts/anadir-criaturas.py --exportar). Orden: 4 en reposo (N, E, S, O) + 8 pasos × (N, E, S, O).
# Solo uso privado (base de Tibia; los PNG de lobo/ y oso/ están en .gitignore).
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
CUEROS = {"lobo": [(39, 22, 11), (75, 44, 19), (110, 64, 30)],   # oscuro, medio, luz (marrones del oso de Tibia)
          "oso": [(4, 2, 1), (29, 13, 2), (53, 28, 12)]}       # en el oso, los más oscuros: si no, no se ve sobre el pelaje
CUERO = CUEROS["lobo"]
PANUELO = {"lobo": [(74, 26, 20), (124, 44, 30)],              # rojo terroso (oscuro, medio)
           "oso": [(52, 60, 72), (84, 96, 112)]}               # azul grisáceo


def tramo(a, y, x0, x1):
    mejor, ini = None, None
    for x in range(x0, x1 + 2):
        if a(x, y) and ini is None:
            ini = x
        elif not a(x, y) and ini is not None:
            if not mejor or x - 1 - ini > mejor[1] - mejor[0]:
                mejor = (ini, x - 1)
            ini = None
    return mejor


def pintar(fr, dir_, pan, cuero):
    global CUERO
    CUERO = cuero
    px = fr.load()
    a = lambda x, y: 0 <= x < 64 and 0 <= y < 64 and px[x, y][3] > 0
    put = lambda x, y, c: a(x, y) and px.__setitem__((x, y), c + (255,))
    bb = fr.getchannel("A").getbbox()
    if not bb:
        return fr
    x0, y0, x1, y1 = bb
    w, h = x1 - x0, y1 - y0
    if dir_ in (1, 3):                           # de lado
        der = dir_ == 1
        nx = x0 + int(w * 0.64) if der else x1 - 1 - int(w * 0.64)   # cuello
        cx = x0 + int(w * 0.46) if der else x1 - 1 - int(w * 0.46)   # pecho, tras las patas delanteras
        lomo = min((y for y in range(64) if a(cx, y)), default=None)
        if lomo is None:
            return fr
        # collar: una columna de cuero desde el lomo hasta la garganta
        ys = [y for y in range(lomo - 2, lomo + 9) if a(nx, y)]
        for y in ys:
            put(nx, y, CUERO[2] if y == ys[0] else CUERO[1])
        if ys:
            put(nx, ys[-1], CUERO[0])
            # pañuelo: triángulo de 3+2+1 bajo la garganta, más oscuro hacia la derecha/abajo
            g = ys[-1]
            for dy, xs in ((1, (-1, 0, 1)), (2, (0, 1) if der else (-1, 0)), (3, (0,))):
                for dx in xs:
                    x, y = nx + dx, g + dy
                    oscuro = (dx > 0) if der else (dx < 0)
                    if 0 <= x < 64 and y < 64:
                        px[x, y] = (pan[0] if oscuro or dy == 3 else pan[1]) + (255,)
        # correa de pecho: columna fina del lomo hasta medio tronco, borde inferior oscuro
        fin = lomo + int(h * 0.42)
        for y in range(lomo + 1, fin):
            put(cx, y, CUERO[1] if y > lomo + 1 else CUERO[2])
        put(cx, fin, CUERO[0])
    else:                                        # N: cabeza arriba · S: cabeza abajo
        ny = y0 + int(h * 0.30) if dir_ == 0 else y1 - 1 - int(h * 0.36)
        t = tramo(a, ny, x0, x1)
        if t:
            l, r = t
            for x in range(l, r + 1):
                put(x, ny, CUERO[0] if x in (l, r) else (CUERO[2] if x < (l + r) // 2 else CUERO[1]))
            mid = (l + r) // 2
            if dir_ == 2:                        # de frente: el pañuelo cuelga hacia el hocico
                for dy, xs in ((1, (-1, 0, 1)), (2, (0,))):
                    for dx in xs:
                        if 0 <= ny + dy < 64:
                            px[mid + dx, ny + dy] = (pan[0] if dx > 0 or dy == 2 else pan[1]) + (255,)
            else:                                # de espaldas: el nudo
                px[mid, ny] = pan[1] + (255,)
                put(mid + 1, ny, pan[0])
        cy = y0 + int(h * 0.52)
        t = tramo(a, cy, x0, x1)
        if t and dir_ == 0:                      # de espaldas se ve la correa del lomo cruzando
            l, r = t
            for x in range(l + 1, r):
                put(x, cy, CUERO[1] if x > l + 1 else CUERO[2])
            put(r, cy, CUERO[0])
    return fr


for nombre in ("lobo", "oso"):
    base = Image.open(AQUI / nombre / "base.png").convert("RGBA")
    tira = Image.new("RGBA", base.size, (0, 0, 0, 0))
    for k in range(36):
        tira.paste(pintar(base.crop((k * 64, 0, k * 64 + 64, 64)), k % 4, PANUELO[nombre], CUEROS[nombre]), (k * 64, 0))
    tira.save(AQUI / nombre / "sprites.png")
    vista = Image.new("RGBA", (64 * 12, 64), (70, 92, 60, 255))
    vista.alpha_composite(tira.crop((0, 0, 64 * 12, 64)))
    vista.resize((64 * 12 * 3, 64 * 3), Image.NEAREST).save(AQUI / nombre / "preview.png")
    # comparación: original arriba, retocado abajo, a 1x y a 4x
    comp = Image.new("RGBA", (256 + 1024 + 16, 256 + 8), (70, 92, 60, 255))
    for fila, src in enumerate((base, tira)):
        f = src.crop((0, 0, 256, 64))
        comp.alpha_composite(f, (0, fila * 70))
        comp.alpha_composite(f.resize((1024, 256 // 2 * 1), Image.NEAREST) if False else f.resize((512, 128), Image.NEAREST), (272, fila * 132))
    comp.save(AQUI / nombre / "comparacion.png")
    print(nombre, "ok")
