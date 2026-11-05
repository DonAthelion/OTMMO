#!/usr/bin/env python3
"""Clima del cliente (game_clima, 5-nov-2026; diseño: vault OT-MMO/mundo/clima.md). Genera, sin dependencias raras:

  client/otclient/modules/game_clima/clima.otps      partículas (lluvia, tormenta, temporal, nieve, ventisca, ceniza y
                                                     niebla) en tres intensidades: bajo, medio y alto
  client/otclient/modules/game_clima/images/*.png    texturas blancas (las tiñe el color de cada partícula), el velo de
                                                     bordes de la niebla y tres relámpagos
  client/otclient/data/images/game/hud/iconos/clima/*.png   iconos de clima junto al nombre de la zona (16 px)
  client/otclient/data/images/game/hud/iconos/grande/clima.png  tarjeta «Clima» del Admin Panel (24 px)

Densidades y colores = maquetas aprobadas (scratchpad clima/efectos.py): se piensan para una vista de ~1280 × 800 px y
la densidad por superficie se mantiene en pantallas más grandes. Las partículas nacen en FILAS (o columnas, la ventisca)
de 2000 px: ángulo de posición fijo y radio al azar = reparto uniforme a lo largo de la fila; cada partícula recorre
la distancia entre filas durante su vida, así la pantalla queda cubierta sin huecos. Topes de partículas vivas (medio):
lluvia ~1400, tormenta ~1800, ventisca ~2400, nieve ~860, ceniza ~850, niebla ~70; alto, ×1,5 (en 2000 × 1800 px, la mitad fuera).
"""
import importlib.util
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

RAIZ = Path(__file__).resolve().parent.parent
MOD = RAIZ / "client/otclient/modules/game_clima"
IMG = MOD / "images"
ICONOS = RAIZ / "client/otclient/data/images/game/hud/iconos"

# Lienzo de la familia de iconos del HUD (scripts/generar-iconos-hud.py): mismo trazo y mismas reglas
_spec = importlib.util.spec_from_file_location("iconos_hud", RAIZ / "scripts/generar-iconos-hud.py")
_hud = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_hud)
Lienzo = _hud.Lienzo
BLANCO = (255, 255, 255, 255)


# Texturas --------------------------------------------------------------------------------------------------------------
def raya(nombre, w, h, inclinacion, grosor=1.0, K=8):
    """Raya blanca de arriba a abajo con la inclinación de su velocidad (dx por cada px de alto), puntas difuminadas."""
    im = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0 = (w - inclinacion * h) / 2
    n = 24
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        a = int(255 * math.sin(math.pi * (t0 + t1) / 2) ** 0.6)
        d.line([((x0 + inclinacion * h * t0) * K, t0 * h * K), ((x0 + inclinacion * h * t1) * K, t1 * h * K)],
               fill=(255, 255, 255, a), width=max(1, round(grosor * K)))
    im.resize((w, h), Image.LANCZOS).save(IMG / f"{nombre}.png", optimize=True)


def horizontal(nombre, w, h):
    im = Image.new("RGBA", (w * 8, h * 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    n = 24
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        a = int(255 * math.sin(math.pi * (t0 + t1) / 2) ** 0.5)
        d.line([(t0 * w * 8, h * 4), (t1 * w * 8, h * 4)], fill=(255, 255, 255, a), width=h * 8)
    im.resize((w, h), Image.LANCZOS).save(IMG / f"{nombre}.png", optimize=True)


def punto(nombre, tam, suave):
    im = Image.new("RGBA", (tam * 8, tam * 8), (0, 0, 0, 0))
    ImageDraw.Draw(im).ellipse([suave * 8, suave * 8, (tam - suave) * 8 - 1, (tam - suave) * 8 - 1], fill=BLANCO)
    if suave:
        im = im.filter(ImageFilter.GaussianBlur(suave * 6))
    im.resize((tam, tam), Image.LANCZOS).save(IMG / f"{nombre}.png", optimize=True)


def cuadro(nombre, w, h):
    Image.new("RGBA", (w, h), BLANCO).save(IMG / f"{nombre}.png", optimize=True)


def salpicadura(nombre):
    """Salpicadura de una gota en el suelo: anillo achatado y dos gotitas, para la lluvia vista desde dentro."""
    K, w, h = 8, 12, 7
    im = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([1 * K, 3 * K, 11 * K, 7 * K - 1], outline=(255, 255, 255, 200), width=K)
    for x, y in ((3, 1), (8, 0)):
        d.ellipse([x * K, y * K, (x + 1) * K, (y + 1) * K], fill=(255, 255, 255, 170))
    im.resize((w, h), Image.LANCZOS).save(IMG / f"{nombre}.png", optimize=True)


def mancha(nombre):
    """Mancha de niebla: elipse muy difuminada (las de la maqueta: 80-200 × 25-60 con desenfoque 14)."""
    w, h = 256, 112
    im = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    a = Image.new("L", (w, h), 0)
    ImageDraw.Draw(a).ellipse([40, 30, w - 40, h - 30], fill=255)
    a = a.filter(ImageFilter.GaussianBlur(20))
    im.putalpha(a)
    im.save(IMG / f"{nombre}.png", optimize=True)


def bordes(nombre):
    """Velo de bordes (niebla y ventisca: se ve menos lejos): transparente en el centro, opaco hacia los bordes. Mismo
    perfil que la maqueta: alfa = (1 - (1 - r)^0.6) con r = distancia elíptica / 1,4."""
    w, h = 320, 220
    im = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    px = []
    for y in range(h):
        for x in range(w):
            r = math.hypot((x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2)) / 1.4
            r = min(1.0, r)
            px.append((255, 255, 255, int(255 * (1 - (1 - r) ** 0.6))))
    im.putdata(px)
    im.save(IMG / f"{nombre}.png", optimize=True)


def relampago(nombre, semilla):
    """Relámpago vertical 96 × 512: núcleo blanco de 2 px y halo azulado de 6 px (como la maqueta), con una rama."""
    r = random.Random(semilla)
    K = 2
    w, h = 96, 512
    nucleo = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
    halo = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
    x = w / 2
    pts = [(x, 0)]
    for y in range(22, h, 22):
        x = max(14, min(w - 14, x + r.randint(-14, 14)))
        pts.append((x, y))
    pts.append((w / 2, h - 1))  # termina en el centro de abajo: ahí está la casilla
    rama_i = r.randint(6, 12)
    rama = [pts[rama_i]]
    bx, by = pts[rama_i]
    for _ in range(5):
        bx += r.choice([-1, 1]) * r.randint(6, 14)
        by += r.randint(14, 24)
        rama.append((bx, by))
    for capa, ancho, color in ((halo, 6, (170, 190, 255, 140)), (nucleo, 2, (240, 244, 255, 255))):
        d = ImageDraw.Draw(capa)
        d.line([(a * K, b * K) for a, b in pts], fill=color, width=ancho * K, joint="curve")
        d.line([(a * K, b * K) for a, b in rama], fill=color[:3] + (color[3] * 2 // 3,), width=max(1, ancho * K * 2 // 3), joint="curve")
    halo = halo.filter(ImageFilter.GaussianBlur(3 * K))
    Image.alpha_composite(halo, nucleo).resize((w, h), Image.LANCZOS).save(IMG / f"{nombre}.png", optimize=True)


# Iconos (familia del HUD: línea de 1,5 px en rejilla de 18) --------------------------------------------------------
def nube(c, y=0.0):
    c.arco(1.5, 6.5 + y, 7.5, 12.5 + y, 90, 250)
    c.arco(4.5, 2.5 + y, 13.5, 11.5 + y, 195, 340)
    c.arco(10.5, 6.5 + y, 16.5, 12.5 + y, 270, 90)
    c.linea((4.5, 12.5 + y), (13.5, 12.5 + y))


def i_despejado(c):
    c.circulo(9, 9, 3.2)
    for k in range(8):
        a = math.radians(k * 45)
        c.linea((9 + 5.4 * math.cos(a), 9 + 5.4 * math.sin(a)), (9 + 7.2 * math.cos(a), 9 + 7.2 * math.sin(a)))


def i_lluvia(c):
    nube(c, -2)
    for x in (6.5, 9.5, 12.5):
        c.linea((x, 13.5), (x - 1, 16))


def i_tormenta(c):
    nube(c, -2.5)
    c.linea((10, 11.5), (8, 14.2), (10.5, 14.2), (8.5, 17))


def i_temporal(c):
    nube(c, -2.5)
    for x in (6, 9.5, 13):
        c.linea((x + 1, 12.5), (x - 1.5, 16.5))


def i_niebla(c):
    c.linea((2.5, 6), (15.5, 6))
    c.linea((4.5, 9.5), (13.5, 9.5))
    c.linea((2.5, 13), (15.5, 13))


def i_niebla_espesa(c):
    for y in (4, 7, 10, 13):
        c.linea((2.5 + (y % 2), y + 0.5), (15.5 - (y % 2), y + 0.5))


def i_nieve(c):
    for k in range(3):
        a = math.radians(90 + k * 60)
        c.linea((9 - 6.5 * math.cos(a), 9 - 6.5 * math.sin(a)), (9 + 6.5 * math.cos(a), 9 + 6.5 * math.sin(a)))
    for k in range(6):
        a = math.radians(90 + k * 60)
        px, py = 9 + 4.2 * math.cos(a), 9 + 4.2 * math.sin(a)
        for s in (-1, 1):
            b = a + s * math.radians(40)
            c.linea((px, py), (px + 1.8 * math.cos(b), py + 1.8 * math.sin(b)), w=1.2)


def i_ventisca(c):
    c.linea((2.5, 6), (11, 6))
    c.arco(9, 3, 14, 8, 270, 90)
    c.linea((2.5, 10), (14, 10))
    c.arco(12, 7.5, 16, 12.5, 270, 90)
    c.linea((2.5, 14), (9, 14))
    c.circulo(13, 14.5, 0.9, relleno=True)


def i_ceniza(c):
    nube(c, -2.5)
    for x, y in ((6, 13), (10, 14.5), (13.5, 13), (8, 16.5)):
        c.circulo(x, y, 0.9, relleno=True)


def i_clima(c):  # tarjeta del Admin Panel: sol tras una nube
    c.arco(2.5, 2.5, 10.5, 10.5, 150, 330)
    for k in (180, 225, 270):
        a = math.radians(k)
        c.linea((6.5 + 5.5 * math.cos(a), 6.5 + 5.5 * math.sin(a)), (6.5 + 7 * math.cos(a), 6.5 + 7 * math.sin(a)))
    nube(c, 2.5)


# Partículas ------------------------------------------------------------------------------------------------------------
INTENSIDAD = {"bajo": 0.5, "medio": 1.0, "alto": 1.5}
ANCHO = 2000


def particula(nombre, **p):
    lineas = ["Particle", f"  name: {nombre}"]
    for k, v in p.items():
        lineas.append(f"  {k.replace('_', '-')}: {v}")
    return "\n".join(lineas) + "\n"


def efecto(nombre, emisores):
    """emisores: [(x, y, rate, tipo)]"""
    out = [f"Effect\n  name: {nombre}\n  description: game_clima\n\n  System\n    position: 0 0\n"]
    for x, y, rate, tipo in emisores:
        out.append(f"    Emitter\n      position: {x} {y}\n      burst-rate: {rate:.2f}\n      burst-count: 1\n      particle-type: {tipo}\n")
    return "\n".join(out)


def filas(y0, paso, n, rate, tipo, x=-80):
    return [(x, y0 + i * paso, rate, tipo) for i in range(n)]


def columnas(x0, paso, n, rate, tipo, y=-120):
    return [(x0 + i * paso, y, rate, tipo) for i in range(n)]


def otps():
    P = []
    # tipos de partícula (velocity-angle: 270 = hacia abajo; más de 270 = abajo a la derecha)
    P.append(particula("clima_gota", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       velocity=850, velocity_angle=280, duration=0.6, size="4 22",
                       colors="#C8D7E600 #C8D7E68C #C8D7E68C #C8D7E600", colors_stops="0 0.15 0.85 1",
                       texture="/game_clima/images/gota", composition_mode="normal"))
    P.append(particula("clima_gota_tormenta", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       velocity=1150, velocity_angle=290, duration=0.5, size="8 28",
                       colors="#C8D7E600 #C8D7E69C #C8D7E69C #C8D7E600", colors_stops="0 0.12 0.88 1",
                       texture="/game_clima/images/gota-tormenta", composition_mode="normal"))
    P.append(particula("clima_gota_temporal", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       velocity=1150, velocity_angle=300, duration=0.5, size="12 24",
                       colors="#C8D7E600 #C8D7E690 #C8D7E690 #C8D7E600", colors_stops="0 0.12 0.88 1",
                       texture="/game_clima/images/gota-temporal", composition_mode="normal"))
    P.append(particula("clima_copo", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=55, max_velocity=85, min_velocity_angle=255, max_velocity_angle=290,
                       min_duration=4.0, max_duration=4.6, size="4 4", random_size_multiplier="0.6 1.2",
                       colors="#F5F8FF00 #FFFFFFC8 #FFFFFFC8 #F5F8FF00", colors_stops="0 0.1 0.85 1",
                       texture="/game_clima/images/copo", composition_mode="normal"))
    P.append(particula("clima_ventisca", min_position_radius=0, max_position_radius=1400, position_angle=90,
                       min_velocity=380, max_velocity=460, min_velocity_angle=350, max_velocity_angle=356,
                       duration=0.9, size="16 2",
                       colors="#F5F8FF00 #FFFFFFA0 #FFFFFFA0 #F5F8FF00", colors_stops="0 0.15 0.85 1",
                       texture="/game_clima/images/raya", composition_mode="normal"))
    P.append(particula("clima_ceniza", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=40, max_velocity=65, min_velocity_angle=250, max_velocity_angle=295,
                       min_duration=4.2, max_duration=5.2, size="4 3", random_size_multiplier="0.7 1.3",
                       colors="#7A746C00 #7A746CE6 #5E5852DC #5E585200", colors_stops="0 0.1 0.85 1",
                       texture="/game_clima/images/ceniza", composition_mode="normal"))
    P.append(particula("clima_chispa", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=25, max_velocity=55, min_velocity_angle=240, max_velocity_angle=300,
                       min_duration=3.0, max_duration=4.4, size="3 3", random_size_multiplier="0.7 1.3",
                       colors="#E6783200 #FFA046FF #E67832F0 #B4502898 #3C2D2800", colors_stops="0 0.06 0.55 0.85 1",
                       texture="/game_clima/images/chispa", composition_mode="normal"))
    P.append(particula("clima_niebla", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=8, max_velocity=18, min_velocity_angle=-12, max_velocity_angle=12,
                       min_duration=12, max_duration=16, size="420 170", random_size_multiplier="0.7 1.3",
                       colors="#CDD4DA00 #CDD4DA2E #CDD4DA2E #CDD4DA00", colors_stops="0 0.25 0.75 1",
                       texture="/game_clima/images/niebla", composition_mode="normal"))
    P.append(particula("clima_niebla_espesa", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=6, max_velocity=14, min_velocity_angle=-12, max_velocity_angle=12,
                       min_duration=12, max_duration=16, size="460 190", random_size_multiplier="0.7 1.3",
                       colors="#C8D0D600 #C8D0D644 #C8D0D644 #C8D0D600", colors_stops="0 0.25 0.75 1",
                       texture="/game_clima/images/niebla", composition_mode="normal"))
    P.append(particula("clima_niebla_ventisca", min_position_radius=0, max_position_radius=ANCHO, position_angle=0,
                       min_velocity=40, max_velocity=70, min_velocity_angle=-8, max_velocity_angle=4,
                       min_duration=10, max_duration=13, size="420 160", random_size_multiplier="0.7 1.3",
                       colors="#E1E8F000 #E1E8F028 #E1E8F028 #E1E8F000", colors_stops="0 0.25 0.75 1",
                       texture="/game_clima/images/niebla", composition_mode="normal"))

    E = []
    for nivel, k in INTENSIDAD.items():
        # Cada fila de emisores cubre ~2 veces su separación (la caída de una gota es el doble que la distancia entre
        # filas): así los fundidos de entrada y salida se solapan y no quedan franjas horizontales sin lluvia.
        # 5-nov: todo más suave a pedido (≈55 % de densidad y gotas más transparentes).
        # lluvia: filas a 225 px (850 px/s × 0,6 s ≈ 510 px)
        E.append(efecto(f"clima-lluvia-{nivel}", filas(-450, 225, 10, 160 * k, "clima_gota")))
        E.append(efecto(f"clima-tormenta-{nivel}", filas(-480, 240, 10, 250 * k, "clima_gota_tormenta")))
        E.append(efecto(f"clima-temporal-{nivel}", filas(-480, 240, 10, 200 * k, "clima_gota_temporal", x=-400)))
        # nieve: filas a 150 px (70 px/s × 4,3 s ≈ 300 px)
        E.append(efecto(f"clima-nieve-{nivel}", filas(-300, 150, 14, 12 * k, "clima_copo")))
        # ventisca: columnas a 190 px (420 px/s × 0,9 s ≈ 380 px), y su niebla que barre
        E.append(efecto(f"clima-ventisca-{nivel}", columnas(-400, 190, 16, 105 * k, "clima_ventisca")
                        + filas(-150, 260, 5, 0.9 * min(k, 1.3), "clima_niebla_ventisca", x=-500)))
        # ceniza: filas a 125 px; chispas, un tercio
        E.append(efecto(f"clima-ceniza-{nivel}", filas(-250, 125, 16, 7 * k, "clima_ceniza")
                        + filas(-250, 125, 16, 4 * k, "clima_chispa")))
        # niebla: manchas grandes que derivan; pocas
        E.append(efecto(f"clima-niebla-{nivel}", filas(-120, 220, 6, 0.8 * min(k, 1.4), "clima_niebla", x=-300)))
        E.append(efecto(f"clima-niebla_espesa-{nivel}", filas(-120, 200, 7, 1.1 * min(k, 1.4), "clima_niebla_espesa", x=-300)))
    cabecera = "// GENERADO por scripts/generar-clima-cliente.py: no editar a mano.\n\n"
    (MOD / "clima.otps").write_text(cabecera + "\n".join(P) + "\n" + "\n".join(E), encoding="ascii")


def main():
    IMG.mkdir(parents=True, exist_ok=True)
    raya("gota", 4, 22, 0.12, grosor=1.6)
    raya("gota-tormenta", 8, 28, 0.26, grosor=1.8)
    raya("gota-temporal", 12, 24, 0.45, grosor=1.8)
    horizontal("raya", 16, 2)
    cuadro("copo", 4, 4)
    salpicadura("salpicadura")
    cuadro("ceniza", 3, 2)
    cuadro("chispa", 3, 3)
    mancha("niebla")
    bordes("bordes")
    for i in (1, 2, 3):
        relampago(f"rayo{i}", 40 + i)
    carpeta = ICONOS / "clima"
    carpeta.mkdir(parents=True, exist_ok=True)
    for nombre, fn in [("despejado", i_despejado), ("lluvia", i_lluvia), ("tormenta", i_tormenta), ("temporal", i_temporal),
                       ("niebla", i_niebla), ("niebla_espesa", i_niebla_espesa), ("nieve", i_nieve), ("ventisca", i_ventisca),
                       ("ceniza", i_ceniza)]:
        c = Lienzo()
        fn(c)
        c.guardar(nombre, 16, carpeta)
    c = Lienzo()
    i_clima(c)
    c.guardar("clima", 24, ICONOS / "grande")
    otps()
    print("Clima del cliente en", MOD)


if __name__ == "__main__":
    main()
