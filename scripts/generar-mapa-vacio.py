#!/usr/bin/env python3
"""Genera el mapa base vacío de OT-MMO: una isla de pasto con una plaza protegida y el templo al centro.

Salida en server/world/ (montado en el servidor como data-canary/world/otmmo/):
  otmmo.otbm, otmmo-monster.xml (enemigos de prueba) y otmmo-npc/house/zones.xml (vacíos)

Es el lienzo para construir el mundo con un editor de mapas (Remere's Map Editor / Canary Map Editor).
Formato: el mismo que lee server/canary/src/io/iomap.cpp (OTBM v2, items 3.62, como canary.otbm).
ponytail: sin bordes automáticos entre suelos; eso lo hace el editor al pintar.
"""
import struct
import sys
from pathlib import Path

SALIDA = Path(__file__).resolve().parent.parent / "server" / "world"
NOMBRE = "otmmo"

# Coordenadas: lejos de 0,0 para dejar espacio a crecer en todas direcciones.
CENTRO = (1000, 1000, 7)
RADIO_ISLA = 32        # isla de 65x65 casillas
RADIO_PLAZA = 4        # plaza 9x9, zona protegida
CIUDAD = (1, "Refugio")  # id 1: los personajes existentes y nuevos usan town_id = 1

PASTO = 4515           # «grass», el suelo más usado en canary.otbm
MARMOL = 410           # «black marble floor»
AGUA = 622             # «water»: agua profunda, no se puede pisar
MARGEN_MAR = 14        # casillas de mar más allá de lo último que hay en tierra
PIEDRA = 416           # «stone floor»

# La Cripta del Rey Hueco (fase 2): N copias bajo tierra, una por instancia. Las salas y su posición
# relativa deben coincidir con server/scripts/cripta/cripta.lua (Cripta.SALAS / Cripta.origen).
CRIPTA_COPIAS = 4
CRIPTA_ORIGEN = (1100, 900, 8)   # esquina de la copia 1; las siguientes van 40 casillas más al sur
CRIPTA_PASO_Y = 40
CRIPTA_SALAS = [                 # (x0, y0, x1, y1) relativos a la esquina de la copia
    (0, 8, 6, 14),               # entrada
    (7, 10, 10, 12),             # pasillo
    (11, 5, 23, 17),             # 1. la Guardia de Huesos
    (24, 10, 27, 12),            # pasillo
    (28, 8, 50, 14),             # 2. el Osario
    (51, 10, 54, 12),            # pasillo
    (55, 3, 71, 19),             # 3. el trono del Rey Hueco
]
# Las Tierras Grises (fase 3): región de expedición al este de la isla. Debe coincidir con
# server/scripts/expedicion/expedicion.lua (REGION, CAMPAMENTO).
TIERRA = 103           # «dirt»
MADERA = 408           # «wooden floor»
PUENTE = (1033, 999, 1039, 1001)
CAMPAMENTO = (1040, 995, 1048, 1005)   # zona protegida: aquí se asegura la bolsa de expedición
REGION = (1049, 960, 1130, 1040)
# Sala de prueba del Boss Warning System (server/scripts/combate/sala_prueba.lua, CFG.SALA): aislada, fuera
# de la isla y de las Tierras Grises; solo se llega con !sala. Las columnas las pone el script al arrancar.
SALA_PRUEBA = (1200, 1000, 1214, 1010)

# ponytail: las salas no tienen paredes; el vacío negro hace de muro (no se puede pisar). Las paredes y
# la decoración fina se pintan luego con el editor de mapas.

# Constantes de server/canary/src/io/io_definitions.hpp
NODE_START, NODE_END, ESCAPE = 0xFE, 0xFF, 0xFD
OTBM_MAP_DATA, OTBM_TILE_AREA, OTBM_TILE, OTBM_TOWNS, OTBM_TOWN, OTBM_WAYPOINTS = 2, 4, 5, 12, 13, 15
ATTR_DESCRIPTION, ATTR_TILE_FLAGS, ATTR_ITEM = 1, 3, 9
ATTR_MONSTER_FILE, ATTR_HOUSE_FILE, ATTR_NPC_FILE, ATTR_ZONE_FILE = 11, 13, 23, 24
TILEFLAG_PROTECTIONZONE = 1


def esc(data: bytes) -> bytes:
    """Los bytes de datos que coinciden con marcas de nodo van precedidos de ESCAPE."""
    out = bytearray()
    for b in data:
        if b in (NODE_START, NODE_END, ESCAPE):
            out.append(ESCAPE)
        out.append(b)
    return bytes(out)


def s(text: str) -> bytes:
    raw = text.encode("latin-1")
    return struct.pack("<H", len(raw)) + raw


def nodo(tipo: int, datos: bytes, hijos=()) -> bytes:
    return bytes([NODE_START, tipo]) + esc(datos) + b"".join(hijos) + bytes([NODE_END])


def casilla(x, y, z):
    cx, cy, _ = CENTRO
    if max(abs(x - cx), abs(y - cy)) <= RADIO_PLAZA:
        return MARMOL, TILEFLAG_PROTECTIONZONE
    if (x - cx) ** 2 + (y - cy) ** 2 <= RADIO_ISLA ** 2:
        return PASTO, 0
    return None, 0


def casillas_cripta():
    ox, oy, oz = CRIPTA_ORIGEN
    vistas = set()
    for copia in range(CRIPTA_COPIAS):
        for x0, y0, x1, y1 in CRIPTA_SALAS:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    p = (ox + x, oy + copia * CRIPTA_PASO_Y + y, oz)
                    if p not in vistas:
                        vistas.add(p)
                        yield p + (PIEDRA, 0)


def rect(r, suelo, flags=0, z=7):
    x0, y0, x1, y1 = r
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            yield x, y, z, suelo, flags


def todas_las_casillas():
    cx, cy, cz = CENTRO
    vistas = set()
    for x, y, z, suelo, flags in (
        list(rect(CAMPAMENTO, PIEDRA, TILEFLAG_PROTECTIONZONE)) + list(rect(PUENTE, MADERA)) + list(rect(REGION, TIERRA))
        + list(rect(SALA_PRUEBA, PIEDRA))
    ):
        vistas.add((x, y, z))
        yield x, y, z, suelo, flags
    for y in range(cy - RADIO_ISLA, cy + RADIO_ISLA + 1):
        for x in range(cx - RADIO_ISLA, cx + RADIO_ISLA + 1):
            suelo, flags = casilla(x, y, cz)
            if suelo is not None and (x, y, cz) not in vistas:
                vistas.add((x, y, cz))
                yield x, y, cz, suelo, flags
    # Mar alrededor de todo lo del piso 7: sin esto, lo que no tiene casilla se ve azul (vacío del cliente)
    # y «se va dibujando» al caminar cerca de los bordes. MARGEN_MAR cubre la vista del cliente y algo más.
    xs = [x for (x, y, z) in vistas if z == cz]
    ys = [y for (x, y, z) in vistas if z == cz]
    for y in range(min(ys) - MARGEN_MAR, max(ys) + MARGEN_MAR + 1):
        for x in range(min(xs) - MARGEN_MAR, max(xs) + MARGEN_MAR + 1):
            if (x, y, cz) not in vistas:
                yield x, y, cz, AGUA, 0
    yield from casillas_cripta()


def generar() -> bytes:
    cx, cy, cz = CENTRO
    areas = {}
    for x, y, z, suelo, flags in todas_las_casillas():
        base = (x & ~0xFF, y & ~0xFF, z)  # un TILE_AREA cubre 256x256 de un piso; la casilla guarda el desplazamiento
        datos = bytes([x - base[0], y - base[1]])
        if flags:
            datos += bytes([ATTR_TILE_FLAGS]) + struct.pack("<I", flags)
        datos += bytes([ATTR_ITEM]) + struct.pack("<H", suelo)
        areas.setdefault(base, []).append(nodo(OTBM_TILE, datos))

    nodos_area = [nodo(OTBM_TILE_AREA, struct.pack("<HHB", bx, by, bz), tiles) for (bx, by, bz), tiles in sorted(areas.items())]
    pueblo = nodo(OTBM_TOWN, struct.pack("<I", CIUDAD[0]) + s(CIUDAD[1]) + struct.pack("<HHB", cx, cy, cz))
    datos_mapa = (
        bytes([ATTR_DESCRIPTION]) + s("OT-MMO: mapa base vacío (scripts/generar-mapa-vacio.py)")
        + bytes([ATTR_MONSTER_FILE]) + s(f"{NOMBRE}-monster.xml")
        + bytes([ATTR_NPC_FILE]) + s(f"{NOMBRE}-npc.xml")
        + bytes([ATTR_HOUSE_FILE]) + s(f"{NOMBRE}-house.xml")
        + bytes([ATTR_ZONE_FILE]) + s(f"{NOMBRE}-zones.xml")
    )
    mapa = nodo(OTBM_MAP_DATA, datos_mapa, nodos_area + [nodo(OTBM_TOWNS, b"", [pueblo]), nodo(OTBM_WAYPOINTS, b"")])
    # Raíz: versión OTBM 2, ancho/alto 2048, items 3.62 (igual que canary.otbm).
    raiz = nodo(0, struct.pack("<IHHII", 2, 2048, 2048, 3, 62), [mapa])
    return b"\x00\x00\x00\x00" + raiz, sum(len(v) for v in areas.values())


# Enemigos de prueba de la Fase 1 (definidos en server/scripts/monstruos/refugio.lua).
# (centro x, y, radio, [(nombre, dx, dy)], reaparición en segundos)
SPAWNS = [
    (1015, 1000, 3, [("Esqueleto Errante", 0, 0), ("Esqueleto Errante", 2, -1), ("Esqueleto Errante", -1, 2)], 30),
    (1000, 1016, 3, [("Necrofago", 0, 0), ("Necrofago", 2, 1)], 45),
    (1000, 983, 2, [("Caballero Caido", 0, 0)], 120),  # élite: para probar el grupo completo
    # Las Tierras Grises (server/scripts/monstruos/tierras_grises.lua). Borde, medio y fondo según la
    # distancia al campamento.
    (1060, 985, 3, [("Esqueleto Ceniciento", 0, 0), ("Esqueleto Ceniciento", 2, 1)], 40),
    (1062, 1015, 3, [("Esqueleto Ceniciento", 0, 0), ("Esqueleto Ceniciento", -1, 2)], 40),
    (1068, 1000, 2, [("Esqueleto Ceniciento", 0, 0)], 40),
    (1085, 975, 3, [("Lobo Gris", 0, 0), ("Lobo Gris", 1, 2), ("Lobo Gris", -2, 1)], 60),
    (1090, 1005, 3, [("Bandido Gris", 0, 0), ("Bandido Gris", 2, -1)], 60),
    (1088, 1030, 3, [("Lobo Gris", 0, 0), ("Bandido Gris", 2, 1)], 60),
    (1112, 970, 3, [("Bandido Gris", 0, 0), ("Bandido Gris", 1, 1), ("Lobo Gris", -1, 2)], 75),
    (1118, 1000, 2, [("Coloso de Ceniza", 0, 0)], 300),  # élite errante del fondo
    (1110, 1028, 3, [("Lobo Gris", 0, 0), ("Lobo Gris", 2, 0), ("Bandido Gris", 0, 2)], 75),
]


def xml_monstruos():
    filas = ['<?xml version="1.0"?>', "<monsters>"]
    for cx, cy, radio, monstruos, segundos in SPAWNS:
        filas.append(f'\t<monster centerx="{cx}" centery="{cy}" centerz="{CENTRO[2]}" radius="{radio}">')
        for nombre, dx, dy in monstruos:
            filas.append(f'\t\t<monster name="{nombre}" x="{dx}" y="{dy}" z="{CENTRO[2]}" spawntime="{segundos}" />')
        filas.append("\t</monster>")
    filas.append("</monsters>")
    return "\n".join(filas) + "\n"


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    data, n = generar()
    (SALIDA / f"{NOMBRE}.otbm").write_bytes(data)
    vacios = {"npc": "<npcs />", "house": "<houses />", "zones": "<zones />"}
    for sufijo, raiz in vacios.items():
        (SALIDA / f"{NOMBRE}-{sufijo}.xml").write_text(f'<?xml version="1.0"?>\n{raiz}\n')
    (SALIDA / f"{NOMBRE}-monster.xml").write_text(xml_monstruos())
    print(f"{SALIDA / (NOMBRE + '.otbm')}: {n} casillas, templo de «{CIUDAD[1]}» en {CENTRO}")


if __name__ == "__main__":
    # Desde el 21-oct-2026 el mundo es Vigilia + Tierras Grises + Cripta (maps/staging, combinar_mundo.py).
    # Este generador pondría otra vez Refugio y borraría Vigilia: solo con --forzar y nunca sobre server/world.
    import sys as _sys
    if "--forzar" not in _sys.argv:
        _sys.exit("generar-mapa-vacio.py está retirado: el mundo se genera con tools/map-editor/scripts/combinar_mundo.py")
    sys.exit(main())
