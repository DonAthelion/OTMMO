#!/usr/bin/env python3
"""Familia de íconos de línea del HUD de OT-MMO (fase 3, 22-oct-2026). Guía de diseño E: «familia propia de íconos de
línea, consistentes» para el micromenú y las columnas del minimapa (sustituyen a los sprites de objetos de Tibia).

Reglas de la familia: rejilla de 18x18, trazo de 1,5 px con puntas y uniones redondeadas, sin relleno (salvo puntos),
dibujados en blanco como máscara: el estilo los tiñe con icon-color (text-2 en reposo, text con hover). Se dibujan a 8
aumentos y se reducen (antialias). Corazón y gota de las vitales van rellenos y en su color (hp, mana), a 12x12.
Salida: client/otclient/data/images/game/hud/iconos/*.png
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

SALIDA = Path(__file__).resolve().parent.parent / "client/otclient/data/images/game/hud/iconos"
K = 8            # supermuestreo
T = 18           # rejilla
TRAZO = 1.5
BLANCO = (255, 255, 255, 255)
HP = (201, 66, 66, 255)       # token hp   #C94242
MANA = (52, 124, 205, 255)    # token mana #347CCD


class Lienzo:
    def __init__(self, tam=T):
        self.tam = tam
        self.img = Image.new("RGBA", (tam * K, tam * K), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def p(self, x, y):
        return (x * K, y * K)

    def linea(self, *pts, color=BLANCO, w=TRAZO):
        pts = [self.p(x, y) for x, y in pts]
        self.d.line(pts, fill=color, width=round(w * K), joint="curve")
        r = w * K / 2  # puntas redondas
        for x, y in (pts[0], pts[-1]):
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=color)

    def poligono(self, *pts, color=BLANCO, w=TRAZO):
        self.linea(*pts, pts[0], color=color, w=w)
        for x, y in pts:  # uniones redondas en todos los vértices
            r = w * K / 2
            self.d.ellipse([x * K - r, y * K - r, x * K + r, y * K + r], fill=color)

    def circulo(self, cx, cy, r, color=BLANCO, w=TRAZO, relleno=False):
        caja = [(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K]
        if relleno:
            self.d.ellipse(caja, fill=color)
        else:
            self.d.ellipse(caja, outline=color, width=round(w * K))

    def arco(self, x0, y0, x1, y1, ini, fin, color=BLANCO, w=TRAZO):
        self.d.arc([x0 * K, y0 * K, x1 * K, y1 * K], ini, fin, fill=color, width=round(w * K))
        r = w * K / 2
        cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
        for ang in (ini, fin):
            a = math.radians(ang)
            px, py = (cx + rx * math.cos(a)) * K, (cy + ry * math.sin(a)) * K
            self.d.ellipse([px - r, py - r, px + r, py + r], fill=color)

    def rect(self, x0, y0, x1, y1, radio=2, color=BLANCO, w=TRAZO):
        self.d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], radius=radio * K, outline=color, width=round(w * K))

    def guardar(self, nombre, tam=None, carpeta=SALIDA):
        tam = tam or self.tam
        self.img.resize((tam, tam), Image.LANCZOS).save(carpeta / f"{nombre}.png", optimize=True)


def personaje(c):
    c.circulo(9, 6, 3)
    c.arco(3.5, 11.5, 14.5, 21, 180, 360)


def bolsas(c):
    c.rect(3.5, 6.5, 14.5, 15.5, radio=2.5)
    c.arco(6, 2.5, 12, 10, 180, 360)
    c.linea((7, 10), (11, 10))


def hechizos(c):  # libro abierto
    c.poligono((9, 5), (2.5, 3.5), (2.5, 14), (9, 15.5))
    c.poligono((9, 5), (15.5, 3.5), (15.5, 14), (9, 15.5))


def talentos(c):  # nodos del árbol
    c.circulo(9, 4, 2)
    c.circulo(4.5, 14, 2)
    c.circulo(13.5, 14, 2)
    c.linea((8, 6), (5.5, 12))
    c.linea((10, 6), (12.5, 12))


def enemigos(c):  # espadas cruzadas
    c.linea((3, 3), (11.5, 11.5))
    c.linea((15, 3), (6.5, 11.5))
    c.linea((9.5, 13.5), (13.5, 9.5))
    c.linea((4.5, 9.5), (8.5, 13.5))
    c.linea((12.5, 12.5), (15, 15))
    c.linea((5.5, 12.5), (3, 15))


def botin(c):  # bolsita con moneda: botín automático
    c.poligono((6.5, 2.5), (11.5, 2.5), (10.5, 6), (7.5, 6))
    c.rect(3.5, 6, 14.5, 16, radio=3.5)
    c.circulo(9, 11, 2.2)


def mas(c):  # menú
    for y in (5, 9, 13):
        c.linea((3.5, y), (14.5, y))


def mas_zoom(c):
    c.linea((9, 4), (9, 14))
    c.linea((4, 9), (14, 9))


def menos_zoom(c):
    c.linea((4, 9), (14, 9))


def centrar(c):
    c.circulo(9, 9, 4.5)
    c.circulo(9, 9, 1.2, relleno=True)
    for a, b in (((9, 1.5), (9, 3.5)), ((9, 14.5), (9, 16.5)), ((1.5, 9), (3.5, 9)), ((14.5, 9), (16.5, 9))):
        c.linea(a, b)


def mapa(c):
    c.poligono((2.5, 4.5), (6.5, 3), (11.5, 4.5), (15.5, 3), (15.5, 13.5), (11.5, 15), (6.5, 13.5), (2.5, 15))
    c.linea((6.5, 3), (6.5, 13.5))
    c.linea((11.5, 4.5), (11.5, 15))


def grupo(c):
    c.circulo(6.5, 6.5, 2.5)
    c.arco(2, 11, 11, 20, 180, 360)
    c.arco(9.5, 3, 14.5, 9, 220, 140 + 360)
    c.arco(9.5, 11, 16.5, 19, 250, 360)


def logros(c):  # copa
    c.poligono((5, 3), (13, 3), (13, 7.5), (11.5, 10), (6.5, 10), (5, 7.5))
    c.linea((9, 10.5), (9, 13.5))
    c.linea((6, 15), (12, 15))
    c.arco(1.5, 3.5, 6, 8.5, 90, 270)
    c.arco(12, 3.5, 16.5, 8.5, 270, 90 + 360)


def misiones(c):  # diario con renglones
    c.rect(4, 2.5, 14, 15.5, radio=2)
    for y in (6.5, 9.5):
        c.linea((7, y), (11, y))
    c.linea((7, 12.5), (9.5, 12.5))


def ajustes(c):  # engranaje
    for i in range(8):
        a = math.radians(i * 45)
        c.linea((9 + 5 * math.cos(a), 9 + 5 * math.sin(a)), (9 + 7 * math.cos(a), 9 + 7 * math.sin(a)), w=2.2)
    c.circulo(9, 9, 5)
    c.circulo(9, 9, 2)


def admin(c):  # escudo con estrella: Admin Panel (solo GM)
    c.poligono((9, 2), (15, 4.5), (15, 9), (9, 16), (3, 9), (3, 4.5))
    pts = []
    for i in range(10):
        a = math.radians(-90 + i * 36)
        r = 3 if i % 2 == 0 else 1.3
        pts.append((9 + r * math.cos(a), 8.5 + r * math.sin(a)))
    c.poligono(*pts, w=1.1)


def articulos(c):  # cofre: Artículos del Admin Panel (menú creativo de objetos)
    c.rect(2.5, 7, 15.5, 15.5, radio=1.5)
    c.arco(2.5, 2.5, 15.5, 11.5, 180, 360)
    c.linea((2.5, 9.5), (15.5, 9.5))
    c.rect(7.5, 8, 10.5, 11.5, radio=0.8, w=1.2)


def anuncios(c):  # megáfono: Anuncios del Admin Panel (banner a todo el servidor)
    c.poligono((3, 7), (6, 7), (13, 3.5), (13, 14.5), (6, 11), (3, 11))
    c.linea((6, 7), (6, 11))
    c.linea((6.5, 11.5), (7.5, 15))
    c.arco(12, 6.5, 17, 11.5, -60, 60, w=1.2)


# Orden del menú creativo (Admin Panel > Artículos): misma familia, 18 px.
def orden_nombre(c):  # «A» y «Z» con flecha
    c.linea((2.5, 9), (4.75, 3), (7, 9))
    c.linea((3.4, 6.8), (6.1, 6.8), w=1.2)
    c.linea((2.5, 10.5), (7, 10.5), (2.5, 15.5), (7, 15.5))
    c.linea((12.5, 3), (12.5, 15))
    c.linea((10, 12.5), (12.5, 15), (15, 12.5))


def orden_nivel(c):  # galones
    for y in (4, 8.5, 13):
        c.linea((3.5, y + 2.5), (9, y), (14.5, y + 2.5))


def orden_ataque(c):  # espada
    c.linea((4, 14), (14, 4))
    c.linea((14, 4), (15, 3))
    c.linea((3.5, 10.5), (7.5, 14.5))
    c.linea((2.5, 15.5), (4, 14))


def orden_defensa(c):  # escudo liso
    c.poligono((9, 2), (15, 4.5), (15, 9), (9, 16), (3, 9), (3, 4.5))


def orden_armadura(c):  # peto
    c.poligono((5.5, 3), (7.5, 3), (9, 5), (10.5, 3), (12.5, 3), (15, 6), (13, 8), (13, 15.5), (5, 15.5), (5, 8), (3, 6))


def orden_vida(c):  # corazón de línea
    c.arco(2.5, 3.5, 9.5, 10, 140, 360)
    c.arco(8.5, 3.5, 15.5, 10, 180, 400)
    c.linea((3.2, 8.5), (9, 15), (14.8, 8.5))


def orden_mana(c):  # gota de línea
    c.arco(4, 6.5, 14, 16, 330, 570)
    c.linea((4.6, 9.2), (9, 2.5), (13.4, 9.2))


def flecha_arriba(c):  # sentido del orden: ascendente
    c.linea((9, 15), (9, 3.5))
    c.linea((4.5, 8), (9, 3.5), (13.5, 8))


def flecha_abajo(c):  # sentido del orden: descendente
    c.linea((9, 3), (9, 14.5))
    c.linea((4.5, 10), (9, 14.5), (13.5, 10))


def flecha_derecha(c):  # bloque de la bolsa plegado (desplegado = flecha_abajo)
    c.linea((3, 9), (14.5, 9))
    c.linea((10, 4.5), (14.5, 9), (10, 13.5))


def oro(c):  # pila de monedas: oro de la cartera (ventana Personaje)
    c.arco(3, 3, 15, 8.5, 0, 360)
    c.arco(3, 6.5, 15, 12, 0, 180)
    c.arco(3, 10, 15, 15.5, 0, 180)
    c.linea((3, 5.75), (3, 12.75))
    c.linea((15, 5.75), (15, 12.75))


def calidad(c):  # gema; el botón la tiñe con el color de cada calidad
    c.poligono((5, 3.5), (13, 3.5), (16, 7), (9, 15.5), (2, 7))
    c.linea((2, 7), (16, 7), w=1.2)
    c.linea((7, 3.5), (6, 7), (9, 15.5), (12, 7), (11, 3.5), w=1.1)


def corazon(c):
    d, k = c.d, K
    d.ellipse([1 * k, 1.5 * k, 6.6 * k, 7 * k], fill=HP)
    d.ellipse([5.4 * k, 1.5 * k, 11 * k, 7 * k], fill=HP)
    d.polygon([(1.2 * k, 5 * k), (10.8 * k, 5 * k), (6 * k, 10.8 * k)], fill=HP)


def gota(c):
    d, k = c.d, K
    d.ellipse([2.2 * k, 4.2 * k, 9.8 * k, 11.2 * k], fill=MANA)
    d.polygon([(6 * k, 0.6 * k), (2.6 * k, 6.4 * k), (9.4 * k, 6.4 * k)], fill=MANA)


# Chat (apertura, 23-oct): cabecera y entrada del chat con la misma familia (sustituyen a los botones de Tibia).
def chat_decir(c):  # globo de diálogo
    c.rect(2.5, 3, 15.5, 12, radio=3)
    c.linea((6, 12), (5, 15.5), (9, 12))


def chat_susurrar(c):  # globo con puntos suspensivos
    chat_decir(c)
    for x in (6, 9, 12):
        c.circulo(x, 7.5, 0.9, relleno=True)


def chat_gritar(c):  # globo con exclamación
    chat_decir(c)
    c.linea((9, 6), (9, 7.8), w=1.6)
    c.circulo(9, 10.1, 0.85, relleno=True)


def chat_cerrar(c):
    c.linea((4.5, 4.5), (13.5, 13.5))
    c.linea((13.5, 4.5), (4.5, 13.5))


def chat_ignorar(c):  # prohibido
    c.circulo(9, 9, 6)
    c.linea((4.8, 13.2), (13.2, 4.8))


def chat_leer(c):  # ojo: canal de solo lectura al lado
    c.arco(2, 3.5, 16, 14.5, 180, 360)
    c.arco(2, 3.5, 16, 14.5, 0, 180)
    c.circulo(9, 9, 2.2)


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    for nombre, fn in [("personaje", personaje), ("bolsas", bolsas), ("hechizos", hechizos), ("talentos", talentos),
                       ("enemigos", enemigos), ("mas", mas), ("zoom-mas", mas_zoom), ("zoom-menos", menos_zoom),
                       ("centrar", centrar), ("mapa", mapa), ("grupo", grupo), ("logros", logros),
                       ("misiones", misiones), ("ajustes", ajustes), ("chat-decir", chat_decir),
                       ("chat-susurrar", chat_susurrar), ("chat-gritar", chat_gritar), ("chat-cerrar", chat_cerrar),
                       ("chat-ignorar", chat_ignorar), ("chat-leer", chat_leer), ("botin", botin),
                       ("admin", admin), ("orden-nombre", orden_nombre), ("orden-nivel", orden_nivel),
                       ("orden-ataque", orden_ataque), ("orden-defensa", orden_defensa),
                       ("orden-armadura", orden_armadura), ("orden-vida", orden_vida), ("orden-mana", orden_mana),
                       ("flecha-arriba", flecha_arriba), ("flecha-abajo", flecha_abajo), ("flecha-derecha", flecha_derecha),
                       ("calidad", calidad), ("oro", oro)]:
        c = Lienzo()
        fn(c)
        c.guardar(nombre)
    # Tarjetas del Admin Panel (game_admin): misma familia dibujada a 24 px (iconos/grande/)
    grande = SALIDA / "grande"
    grande.mkdir(exist_ok=True)
    for nombre, fn in [("personaje", personaje), ("misiones", misiones), ("articulos", articulos),
                       ("hechizos", hechizos), ("talentos", talentos), ("anuncios", anuncios)]:
        c = Lienzo()
        fn(c)
        c.guardar(nombre, 24, grande)
    for nombre, fn in [("corazon", corazon), ("gota", gota)]:
        c = Lienzo(12)
        fn(c)
        c.guardar(nombre)
    # Aro del minimapa redondo (176x176; el minimapa va con margen 12 = 152 px): 2 px de border-hover que tapan el
    # dentado del borde del minimapa; sin dorado
    aro = Image.new("RGBA", (176 * K, 176 * K), (0, 0, 0, 0))
    ImageDraw.Draw(aro).ellipse([11 * K, 11 * K, 165 * K, 165 * K], outline=(82, 96, 106, 255), width=round(2 * K))
    aro.resize((176, 176), Image.LANCZOS).save(SALIDA / "aro.png", optimize=True)
    print("Íconos en", SALIDA)


if __name__ == "__main__":
    main()
