#!/usr/bin/env python3
"""Mapa combinado candidato para activar Vigilia: Vigilia + lo que sigue vivo del mundo actual.

Escribe maps/staging/otmmo.otbm y otmmo-{house,zones,monster,npc}.xml (los mismos nombres que usa el servidor:
mapName = "otmmo/otmmo" en deploy/server/config.lua; el .otbm referencia sus XML por nombre).

  python3 -I tools/map-editor/scripts/combinar_mundo.py

Entradas (SOLO LECTURA):
  maps/vigilia/vigilia.otbm + vigilia-*.xml   → todo tal cual (casas, zonas, pueblo 1 «Vigilia»)
  server/world/otmmo.otbm + otmmo-monster.xml → Tierras Grises, Campamento, las 4 Criptas (z8; no con [SIN-COPIAS-CRIPTA]) y la sala
Se descarta: la isla de Refugio, el puente al Campamento, el mar viejo (se regenera) y todo lo de Vigilia que ya
estaba publicado (sale de maps/vigilia). Spawns: los de las Tierras Grises del mundo + vigilia-monster.xml.
Se puede correr las veces que haga falta sobre un mundo que ya es un combinado.
Mar: agua del pincel «sea» en todo el piso 7 a menos de MARGEN_MAR casillas de cualquier casilla pisable (como
scripts/generar-mapa-vacio.py), también entre las zonas.
"""
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validar_otbm as v  # noqa: E402  (lector independiente que imita a Canary)

RAIZ = Path(__file__).resolve().parents[3]
VIGILIA = RAIZ / "maps" / "vigilia"
MUNDO = RAIZ / "server" / "world"
SALIDA = RAIZ / "maps" / "staging"
NOMBRE = "otmmo"

# Del mundo actual (scripts/generar-mapa-vacio.py): lo que se conserva
REGION = (1049, 960, 1130, 1040)        # Tierras Grises (z7)
CAMPAMENTO = (1040, 995, 1048, 1005)    # Campamento (z7, PZ)
SALA_PRUEBA = (1200, 1000, 1214, 1010)  # sala del Boss Warning System (z7)
CRIPTA_Z = 8                            # las 4 copias de la Cripta (piso 8): ORIGEN 1100,900 y PASO_Y 40 en cripta.lua
CRIPTA = (1095, 895, 1180, 1065)        # recuadro de las copias; el resto del piso 8 es de Vigilia (Cueva de los Contrabandistas)
# Agua de relleno: las mismas piezas del pincel «sea» que usa el mapa de Vigilia (grounds.xml de YATME), elegidas por la
# posición para que no se repita el dibujo. Antes era 622 («clear water», otro azul): se veía una costura recta y
# escalonada donde el mar de relleno tocaba el agua del mapa (auditoría visual del 22-oct).
AGUA_SEA = [4597, 4597, 4597, 4598, 4599, 4600, 4601, 4602, 4609, 4610, 4611, 4612, 4613, 4614]


def agua(x, y):
    return AGUA_SEA[(x * 7349 + y * 1543 + (x * y) % 97) % len(AGUA_SEA)]
MARGEN_MAR = 14
TAM = 3072   # lado del mapa: la isla del atlas llega a y ≈ 3010 (Cicatriz) + margen de mar; antes 2304 (y 2048)

# Reservas nuevas (zonas) para los portales que creará el servidor
RESERVAS = [
    (203, "Portal sala de prueba (reserva)", (1560, 1432, 7)),
    (204, "Salida de reserva (reserva)", (1564, 1432, 7)),
    (205, "Portal de vuelta a Vigilia (reserva)", (1041, 1000, 7)),
]

NODE_START, NODE_END, ESCAPE = 0xFE, 0xFF, 0xFD


def dentro(r, x, y):
    return r[0] <= x <= r[2] and r[1] <= y <= r[3]


# ── Escritura OTBM (formato v2 con atributos sueltos, el que lee Canary 3.6.1) ────────────────────────────────
def esc(b: bytes) -> bytes:
    o = bytearray()
    for c in b:
        if c in (NODE_START, NODE_END, ESCAPE):
            o.append(ESCAPE)
        o.append(c)
    return bytes(o)


def cadena(t: str) -> bytes:
    r = t.encode("utf-8")
    return struct.pack("<H", len(r)) + r


ATRIB = {  # clave del lector → (código OTBM, empaquetado)
    "aid": (4, lambda v: struct.pack("<H", v)), "uid": (5, lambda v: struct.pack("<H", v)),
    "text": (6, cadena), "desc": (7, cadena),
    "tele": (8, lambda v: struct.pack("<HHB", *v)), "depot": (10, lambda v: struct.pack("<H", v)),
    "door": (14, lambda v: struct.pack("<B", v)), "count": (15, lambda v: struct.pack("<B", v)),
    "charges": (22, lambda v: struct.pack("<H", v)),
}


def nodo_item(item) -> bytes:
    iid, attrs, hijos = item
    datos = struct.pack("<H", iid)
    for k, val in attrs:
        cod, emp = ATRIB[k]
        datos += bytes([cod]) + emp(val)
    return bytes([NODE_START, 6]) + esc(datos) + b"".join(nodo_item(h) for h in hijos) + bytes([NODE_END])


def nodo_casilla(pos, flags, casa, items, zonas) -> bytes:
    x, y, _ = pos
    datos = bytes([x & 0xFF, y & 0xFF])
    tipo = 5
    if casa is not None:
        tipo = 14
        datos += struct.pack("<I", casa)
    if flags:
        datos += bytes([3]) + struct.pack("<I", flags)
    resto = list(items)
    if resto and not resto[0][1] and not resto[0][2]:   # un objeto simple en línea (como RME/YATME)
        datos += bytes([9]) + struct.pack("<H", resto[0][0])
        resto = resto[1:]
    cuerpo = b"".join(nodo_item(i) for i in resto)
    if zonas:
        cuerpo += bytes([NODE_START, 19]) + esc(struct.pack("<H", len(zonas)) + b"".join(struct.pack("<H", z) for z in zonas)) + bytes([NODE_END])
    return bytes([NODE_START, tipo]) + esc(datos) + cuerpo + bytes([NODE_END])


def escribir_otbm(ruta: Path, casillas: dict, pueblos, descripcion: str):
    areas = {}
    for pos in sorted(casillas, key=lambda p: (p[2], p[1] & 0xFF00, p[0] & 0xFF00, p[1], p[0])):
        base = (pos[0] & 0xFF00, pos[1] & 0xFF00, pos[2])
        areas.setdefault(base, []).append(nodo_casilla(pos, *casillas[pos]))
    nodos = [bytes([NODE_START, 4]) + esc(struct.pack("<HHB", *b)) + b"".join(t) + bytes([NODE_END]) for b, t in areas.items()]
    attrs = bytes([1]) + cadena(descripcion)
    for cod, suf in ((11, "monster"), (23, "npc"), (13, "house"), (24, "zones")):
        attrs += bytes([cod]) + cadena(f"{NOMBRE}-{suf}.xml")
    towns = bytes([NODE_START, 12]) + b"".join(
        bytes([NODE_START, 13]) + esc(struct.pack("<I", t[0]) + cadena(t[1]) + struct.pack("<HHB", *t[2:])) + bytes([NODE_END]) for t in pueblos
    ) + bytes([NODE_END])
    waypoints = bytes([NODE_START, 15, NODE_END])
    map_data = bytes([NODE_START, 2]) + esc(attrs) + b"".join(nodos) + towns + waypoints + bytes([NODE_END])
    raiz = bytes([NODE_START, 0]) + esc(struct.pack("<IHHII", 2, TAM, TAM, 4, 4)) + map_data + bytes([NODE_END])
    ruta.write_bytes(b"\x00\x00\x00\x00" + raiz)


# ── Composición ──────────────────────────────────────────────────────────────────────────────────────────────
def main():
    objetos = v.cargar_objetos(v.APPEARANCES)
    impasables = set()
    for f, val in v._campos(v.APPEARANCES.read_bytes()):
        if f != 1:
            continue
        iid, fl = None, set()
        for f2, v2 in v._campos(val):
            if f2 == 1:
                iid = v2
            elif f2 == 3:
                fl = {f3 for f3, _ in v._campos(v2)}
        if iid is not None and 13 in fl:
            impasables.add(iid)

    vig = v.leer_mapa(VIGILIA / "vigilia.otbm")
    mundo = v.leer_mapa(MUNDO / f"{NOMBRE}.otbm")
    # quitar_copias_dungeons.mts o quitar_copias_cripta.mts (27-oct): con la marca [SIN-COPIAS-DUNGEONS] o
    # [SIN-COPIAS-CRIPTA] en vigilia.otbm la Cripta ya es instancia (server/world/instancias/cripta.otbm) y sus 4 copias
    # viejas del piso 8 dejan de copiarse al combinado.
    sin_copias = any(m in d for d in vig["atributos"].get(1, []) for m in ("[SIN-COPIAS-DUNGEONS]", "[SIN-COPIAS-CRIPTA]"))
    casillas = dict(vig["casillas"])
    copiadas = {"tierras_grises": 0, "campamento": 0, "cripta": 0, "sala": 0}
    for pos, val in mundo["casillas"].items():
        x, y, z = pos
        clave = ("cripta" if z == CRIPTA_Z and dentro(CRIPTA, x, y) else "tierras_grises" if z == 7 and dentro(REGION, x, y)
                 else "campamento" if z == 7 and dentro(CAMPAMENTO, x, y) else "sala" if z == 7 and dentro(SALA_PRUEBA, x, y) else None)
        if clave is None or (clave == "cripta" and sin_copias):
            continue   # Refugio, puente, mar viejo (y la Cripta vieja si ya es instancia)
        if pos in casillas:
            raise SystemExit(f"choque de casillas en {pos}")
        casillas[pos] = val
        copiadas[clave] += 1

    # Mar: agua «sea» a menos de MARGEN_MAR de cualquier casilla pisable del piso 7 (dilatación con sumas acumuladas)
    def pisable(val):
        suelos = [i for i, _, _ in val[2] if objetos.get(i)]
        return bool(suelos) and suelos[-1] not in impasables
    tierra = np.zeros((TAM, TAM), dtype=np.int32)
    for (x, y, z), val in casillas.items():
        if z == 7 and pisable(val):
            tierra[y, x] = 1
    m = MARGEN_MAR
    s = np.pad(tierra, ((1, 0), (1, 0))).cumsum(0).cumsum(1)
    ys, xs = np.indices((TAM, TAM))
    y0, y1 = np.clip(ys - m, 0, TAM - 1), np.clip(ys + m, 0, TAM - 1) + 1
    x0, x1 = np.clip(xs - m, 0, TAM - 1), np.clip(xs + m, 0, TAM - 1) + 1
    cerca = (s[y1, x1] - s[y0, x1] - s[y1, x0] + s[y0, x0]) > 0
    mar = 0
    for y, x in zip(*np.nonzero(cerca)):
        p = (int(x), int(y), 7)
        if p not in casillas:
            casillas[p] = (0, None, ((agua(p[0], p[1]), (), ()),), ())
            mar += 1

    # Reservas de portales: deben ser pisables y libres (solo suelo)
    zonas_nuevas = []
    for zid, nombre, pos in RESERVAS:
        val = casillas.get(pos)
        if not val or not pisable(val) or any(not objetos.get(i) for i, _, _ in val[2]):
            raise SystemExit(f"la reserva {nombre} {pos} no está libre: {val}")
        casillas[pos] = (val[0], val[1], val[2], tuple(sorted(set(val[3]) | {zid})))
        zonas_nuevas.append((zid, nombre))

    SALIDA.mkdir(parents=True, exist_ok=True)
    escribir_otbm(SALIDA / f"{NOMBRE}.otbm", casillas, vig["pueblos"],
                  "OT-MMO: Vigilia + Tierras Grises + " + ("" if sin_copias else "Cripta + ") + "sala (tools/map-editor/scripts/combinar_mundo.py)")

    # XML laterales
    (SALIDA / f"{NOMBRE}-house.xml").write_bytes((VIGILIA / "vigilia-house.xml").read_bytes())
    (SALIDA / f"{NOMBRE}-npc.xml").write_bytes((VIGILIA / "vigilia-npc.xml").read_bytes())
    zx = ET.parse(VIGILIA / "vigilia-zones.xml")
    for zid, nombre in zonas_nuevas:
        ET.SubElement(zx.getroot(), "zone", {"name": nombre, "zoneid": str(zid)})
    ET.indent(zx, "\t")
    zx.write(SALIDA / f"{NOMBRE}-zones.xml", encoding="UTF-8", xml_declaration=True)
    mx = ET.parse(MUNDO / f"{NOMBRE}-monster.xml")
    raiz = mx.getroot()
    quitados = 0
    for sp in list(raiz):   # del mundo solo siguen los de las Tierras Grises (fuera Refugio y lo ya publicado de Vigilia)
        cx, cy = int(sp.get("centerx")), int(sp.get("centery"))
        if not (dentro(REGION, cx, cy) or dentro(CAMPAMENTO, cx, cy)):
            raiz.remove(sp)
            quitados += 1
    propios = ET.parse(VIGILIA / "vigilia-monster.xml").getroot()
    for sp in propios:
        raiz.append(sp)
    ET.indent(mx, "\t")
    mx.write(SALIDA / f"{NOMBRE}-monster.xml", encoding="UTF-8", xml_declaration=True)

    print(f"{SALIDA / (NOMBRE + '.otbm')}: {len(casillas)} casillas "
          f"(Vigilia {len(vig['casillas'])}, {copiadas}, mar nuevo {mar}); "
          f"spawns: {len(raiz)} ({len(propios)} de Vigilia), {quitados} del mundo quitados; reservas {[(z, p) for z, _, p in RESERVAS]}")


if __name__ == "__main__":
    sys.exit(main())
