#!/usr/bin/env python3
"""Validador OTBM independiente de YATME, que imita al lector de Canary 3.6.1.

Reproduce byte a byte las reglas de server/canary/src/io/iomap.cpp (IOMap::loadMap / parseTileArea /
parseTowns / parseWaypoints) y de server/canary/src/map/mapcache.cpp (BasicItem::readAttr): si este
script acepta un archivo, la parte de lectura del mapa de Canary también lo aceptaría (no cubre los
XML de monstruos/npc/casas/zonas, que Canary carga aparte).

Además comprueba contra appearances.dat (mismo archivo que usa el servidor) que cada id exista y que
el primer objeto de cada casilla sea un suelo (flag «bank»), como espera Canary para tile.ground.

Uso:
  validar_otbm.py MAPA.otbm [--appearances RUTA.dat]
  validar_otbm.py ORIGINAL.otbm EXPORTADO.otbm      # además, diff semántico casilla a casilla
  validar_otbm.py MAPA.otbm --muestra-lua SALIDA.lua [N]   # tabla Lua con N casillas de muestra (probar-en-canary.sh)
Sale con código 1 si hay errores.
"""
import struct
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
APPEARANCES = RAIZ / "server" / "canary" / "data" / "items" / "appearances.dat"
ITEMS_XML = RAIZ / "server" / "xml" / "items.xml"   # el que monta el servidor real (deploy/docker-compose.yml)


def cargar_floorchange():
    """{id: dirección} de items.xml (floorchange down/north/south/east/west…): escaleras, rampas, agujeros."""
    import xml.etree.ElementTree as ET
    fc = {}
    try:
        raiz = ET.parse(ITEMS_XML).getroot()
    except OSError:
        return fc
    for it in raiz:
        v = next((a.get("value") for a in it.findall("attribute") if a.get("key") == "floorchange"), None)
        if not v:
            continue
        ids = [int(it.get("id"))] if it.get("id") else range(int(it.get("fromid")), int(it.get("toid")) + 1)
        for i in ids:
            fc[i] = v
    return fc

NODE_START, NODE_END, ESCAPE = 0xFE, 0xFF, 0xFD
OTBM_MAP_DATA, OTBM_TILE_AREA, OTBM_TILE, OTBM_ITEM = 2, 4, 5, 6
OTBM_TOWNS, OTBM_TOWN, OTBM_HOUSETILE, OTBM_WAYPOINTS, OTBM_WAYPOINT, OTBM_TILE_ZONE = 12, 13, 14, 15, 16, 19
A_DESC, A_FLAGS, A_AID, A_UID, A_TEXT, A_IDESC, A_TELE, A_ITEM, A_DEPOT = 1, 3, 4, 5, 6, 7, 8, 9, 10
A_MONSTER, A_HOUSE, A_DOOR, A_COUNT, A_CHARGES, A_NPC, A_ZONE = 11, 13, 14, 15, 22, 23, 24


class ErrorMapa(Exception):
    pass


class Stream:
    """Equivalente a FileStream de Canary: los bytes de datos se leen quitando el ESCAPE."""

    def __init__(self, data: bytes, pos: int):
        self.d, self.p = data, pos

    def raw(self):
        if self.p >= len(self.d):
            raise ErrorMapa("fin de archivo inesperado")
        b = self.d[self.p]
        self.p += 1
        return b

    def u8(self):
        b = self.raw()
        if b == ESCAPE:
            return self.raw()
        if b in (NODE_START, NODE_END):
            raise ErrorMapa(f"marca de nodo sin escapar en byte {self.p - 1}")
        return b

    def bytes_(self, n):
        return bytes(self.u8() for _ in range(n))

    def u16(self):
        return struct.unpack("<H", self.bytes_(2))[0]

    def u32(self):
        return struct.unpack("<I", self.bytes_(4))[0]

    def string(self):
        return self.bytes_(self.u16()).decode("latin-1")

    def peek(self):
        return self.d[self.p] if self.p < len(self.d) else None

    def start_node(self, tipo=None):
        if self.peek() != NODE_START:
            return False
        if tipo is not None:
            nxt = self.d[self.p + 1]
            if nxt == ESCAPE:
                nxt = self.d[self.p + 2]
            if nxt != tipo:
                return False
        self.p += 1
        if tipo is not None:
            self.u8()
        return True

    def end_node(self):
        if self.peek() != NODE_END:
            return False
        self.p += 1
        return True

    def is_prop(self, attr):
        """Canary: lee un byte; si no es el atributo, retrocede."""
        if self.peek() in (NODE_START, NODE_END, None):
            return False
        guardado = self.p
        if self.u8() == attr:
            return True
        self.p = guardado
        return False


def leer_atributos_item(s: Stream):
    """BasicItem::readAttr: atributos sueltos (formato OTBM v1-v2/v4). Se detiene en el primero desconocido."""
    attrs = {}
    while True:
        if s.peek() in (NODE_START, NODE_END, None):
            return attrs
        guardado = s.p
        a = s.u8()
        if a == A_DEPOT:
            attrs["depot"] = s.u16()
        elif a == A_DOOR:
            attrs["door"] = s.u8()
        elif a == A_TELE:
            attrs["tele"] = (s.u16(), s.u16(), s.u8())
        elif a == A_COUNT:
            attrs["count"] = s.u8()
        elif a == A_CHARGES:
            attrs["charges"] = s.u16()
        elif a == A_AID:
            attrs["aid"] = s.u16()
        elif a == A_UID:
            attrs["uid"] = s.u16()
        elif a == A_TEXT:
            attrs["text"] = s.string()
        elif a == A_IDESC:
            attrs["desc"] = s.string()
        else:
            s.p = guardado
            return attrs


def leer_item(s: Stream, pos):
    iid = s.u16()
    attrs = leer_atributos_item(s)
    hijos = []
    while s.start_node():
        if s.u8() != OTBM_ITEM:
            raise ErrorMapa(f"{pos}: nodo hijo de objeto que no es OTBM_ITEM")
        hijos.append(leer_item(s, pos))
        if not s.end_node():
            raise ErrorMapa(f"{pos}: no cierra el nodo de objeto contenido")
    # Lo que Canary no entiende (p. ej. el mapa de atributos 128 de OTBM v3/v5) dejaría bytes aquí.
    if s.peek() not in (NODE_START, NODE_END):
        raise ErrorMapa(f"{pos}: objeto {iid} con atributo que Canary no lee (byte {s.peek()})")
    return (iid, tuple(sorted(attrs.items())), tuple(hijos))


def leer_mapa(ruta: Path):
    data = ruta.read_bytes()
    if len(data) < 6:
        raise ErrorMapa("archivo demasiado corto")
    s = Stream(data, 4)  # Canary se salta el identificador de 4 bytes (ceros u «OTBM»)
    if not s.start_node():
        raise ErrorMapa("no hay nodo raíz")
    s.u8()  # tipo de nodo raíz
    version, ancho, alto, mayor, menor = s.u32(), s.u16(), s.u16(), s.u32(), s.u32()
    if version > 5:
        raise ErrorMapa(f"versión OTBM {version} desconocida para Canary (máx. 5)")
    if mayor < 3:
        raise ErrorMapa(f"majorVersionItems={mayor} < 3: Canary pide actualizar el mapa")
    mapa = {"cabecera": dict(version=version, ancho=ancho, alto=alto, items_mayor=mayor, items_menor=menor),
            "atributos": {}, "casillas": {}, "pueblos": [], "waypoints": []}
    if s.start_node(OTBM_MAP_DATA):
        while True:  # parseMapDataAttributes
            if s.peek() in (NODE_START, NODE_END):
                break
            guardado = s.p
            a = s.u8()
            if a in (A_DESC, A_MONSTER, A_NPC, A_HOUSE, A_ZONE):
                mapa["atributos"].setdefault(a, []).append(s.string())
            else:
                s.p = guardado
                break
        while s.start_node(OTBM_TILE_AREA):
            bx, by, bz = s.u16(), s.u16(), s.u8()
            while s.start_node():
                tipo = s.u8()
                if tipo not in (OTBM_TILE, OTBM_HOUSETILE):
                    raise ErrorMapa(f"área {bx},{by},{bz}: tipo de nodo de casilla {tipo}")
                x, y, z = bx + s.u8(), by + s.u8(), bz
                pos = (x, y, z)
                casa = s.u32() if tipo == OTBM_HOUSETILE else None
                flags = s.u32() if s.is_prop(A_FLAGS) else 0
                items, zonas = [], []
                if s.is_prop(A_ITEM):  # Canary solo acepta UN objeto en línea
                    items.append((s.u16(), (), ()))
                while s.start_node():
                    t = s.u8()
                    if t == OTBM_ITEM:
                        items.append(leer_item(s, pos))
                    elif t == OTBM_TILE_ZONE:
                        zonas += [s.u16() for _ in range(s.u16())]
                        if 0 in zonas:
                            raise ErrorMapa(f"{pos}: zona con id 0")
                    else:
                        raise ErrorMapa(f"{pos}: nodo {t} no es objeto ni zona")
                    if not s.end_node():
                        raise ErrorMapa(f"{pos}: no cierra nodo de objeto/zona")
                if not s.end_node():
                    raise ErrorMapa(f"{pos}: no cierra la casilla (¿atributo sobrante?)")
                if pos in mapa["casillas"]:
                    raise ErrorMapa(f"{pos}: casilla duplicada")
                mapa["casillas"][pos] = (flags, casa, tuple(items), tuple(zonas))
            if not s.end_node():
                raise ErrorMapa(f"área {bx},{by},{bz}: no cierra el nodo")
        # Canary: tras las áreas vienen pueblos y waypoints DENTRO de MAP_DATA (son hermanos de las áreas).
    if not s.start_node(OTBM_TOWNS):
        raise ErrorMapa("falta el nodo de pueblos (OTBM_TOWNS): Canary no carga sin él")
    while s.start_node(OTBM_TOWN):
        mapa["pueblos"].append((s.u32(), s.string(), s.u16(), s.u16(), s.u8()))
        if not s.end_node():
            raise ErrorMapa("pueblo sin cerrar")
    if not s.end_node():
        raise ErrorMapa("OTBM_TOWNS sin cerrar")
    if not s.start_node(OTBM_WAYPOINTS):
        raise ErrorMapa("falta el nodo de waypoints (OTBM_WAYPOINTS): Canary no carga sin él")
    while s.start_node(OTBM_WAYPOINT):
        mapa["waypoints"].append((s.string(), s.u16(), s.u16(), s.u8()))
        if not s.end_node():
            raise ErrorMapa("waypoint sin cerrar")
    if not s.end_node():
        raise ErrorMapa("OTBM_WAYPOINTS sin cerrar")
    return mapa


# ── appearances.dat: decodificador protobuf mínimo (solo id y flag «bank») ─────────────────────────

def _varint(b, i):
    r = sh = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7F) << sh
        sh += 7
        if c < 0x80:
            return r, i


def _campos(b):
    i = 0
    while i < len(b):
        k, i = _varint(b, i)
        f, w = k >> 3, k & 7
        if w == 0:
            v, i = _varint(b, i)
        elif w == 2:
            n, i = _varint(b, i)
            v, i = b[i:i + n], i + n
        elif w == 5:
            v, i = b[i:i + 4], i + 4
        elif w == 1:
            v, i = b[i:i + 8], i + 8
        else:
            raise ValueError(f"wire type {w}")
        yield f, v


INAMOVIBLES = set()   # ids con el flag «unmove» (lo rellena cargar_objetos)


def cargar_objetos(ruta: Path):
    """{id: es_suelo} para los «object» (items) de appearances.dat; de paso rellena INAMOVIBLES."""
    objetos = {}
    for f, v in _campos(ruta.read_bytes()):
        if f != 1:
            continue
        iid, suelo, inmovil = None, False, False
        for f2, v2 in _campos(v):
            if f2 == 1:
                iid = v2
            elif f2 == 3:
                fl = {f3 for f3, _ in _campos(v2)}
                suelo = 1 in fl
                inmovil = 14 in fl
        if iid is not None:
            objetos[iid] = suelo
            if inmovil:
                INAMOVIBLES.add(iid)
    return objetos


def validar(ruta: Path, objetos):
    mapa = leer_mapa(ruta)
    errores, avisos = [], []
    for pos, (flags, casa, items, zonas) in mapa["casillas"].items():
        for n, (iid, _, _) in enumerate(items):
            if iid not in objetos:
                errores.append(f"{pos}: id {iid} no existe en appearances.dat")
            elif n == 0 and not objetos[iid]:
                avisos.append(f"{pos}: el primer objeto ({iid}) no es suelo; la casilla queda sin suelo")
        if casa is not None:
            for iid, _, _ in items:
                if iid in objetos and not objetos[iid] and iid not in INAMOVIBLES:
                    errores.append(f"{pos}: objeto movible {iid} en la casa {casa}: Canary lo descarta al cargar")
        n_suelos = sum(1 for iid, _, _ in items if objetos.get(iid))
        if n_suelos > 1:
            mapa.setdefault("multisuelo", 0)
            mapa["multisuelo"] += 1
    return mapa, errores, avisos


def resumen(nombre, mapa):
    c = mapa["cabecera"]
    pisos = sorted({p[2] for p in mapa["casillas"]})
    n_items = sum(len(v[2]) for v in mapa["casillas"].values())
    print(f"[{nombre}] OTBM v{c['version']} {c['ancho']}x{c['alto']} items {c['items_mayor']}.{c['items_menor']} | "
          f"{len(mapa['casillas'])} casillas, {n_items} objetos, pisos {pisos} | "
          f"pueblos {[(t[0], t[1]) for t in mapa['pueblos']]} | waypoints {len(mapa['waypoints'])}")


def diff(a, b):
    difs = []
    ca, cb = a["casillas"], b["casillas"]
    for pos in sorted(set(ca) | set(cb)):
        if ca.get(pos) != cb.get(pos):
            difs.append((pos, ca.get(pos), cb.get(pos)))
    otros = [k for k in ("pueblos", "waypoints") if a[k] != b[k]]
    attrs = {k: (a["atributos"].get(k), b["atributos"].get(k)) for k in set(a["atributos"]) | set(b["atributos"])
             if a["atributos"].get(k) != b["atributos"].get(k)}
    return difs, otros, attrs


def muestra_lua(mapa, ruta: Path, n: int, objetos, incluir=()):
    """N casillas repartidas por todo el mapa (y todos los pueblos) para comprobarlas dentro de Canary."""
    pos = sorted(mapa["casillas"])
    paso = max(1, len(pos) // n)
    filas = ["-- generado por validar_otbm.py --muestra-lua", "return {", "\tcasillas = {"]
    elegidas = pos[::paso][:n] + [p for p in incluir if p in mapa["casillas"]]
    for p in elegidas:
        _, _, items, _ = mapa["casillas"][p]
        ids = [i for i, _, _ in items]
        # Canary (iomap.cpp): cada objeto «suelo» reemplaza a tile.ground; gana el ÚLTIMO.
        suelos = [i for i in ids if objetos.get(i)]
        suelo = suelos[-1] if suelos else 0
        resto = [i for i in ids if not objetos.get(i)]
        fl = mapa["casillas"][p][0]
        filas.append(f"\t\t{{ {p[0]}, {p[1]}, {p[2]}, {suelo}, {{ {', '.join(map(str, resto))} }}, {fl} }},")
    filas.append("\t},")
    filas.append(f"\ttotal = {len(pos)},")
    filas.append(f"\tcasas = {len({v[1] for v in mapa['casillas'].values() if v[1] is not None})},")
    con_puerta = {v[1] for v in mapa["casillas"].values() if v[1] is not None and any(dict(a).get("door") for _, a, _ in v[2])}
    filas.append(f"\tcasas_con_puerta = {len(con_puerta)},")
    # Canary crea las casillas de forma perezosa (MapCache): las puertas y camas de una casa solo se registran
    # cuando su casilla se materializa. La sonda toca estas posiciones antes de contar.
    fc = cargar_floorchange()
    cambios = [(p, fc[i]) for p, v in mapa["casillas"].items() for i, _, _ in v[2] if i in fc]
    filas.append("\tfloorchange = {" + ", ".join(f'{{ {p[0]}, {p[1]}, {p[2]}, "{d}" }}' for p, d in cambios) + "},")
    filas.append("\tcasillas_casa = {" + ", ".join(f"{{ {p[0]}, {p[1]}, {p[2]} }}" for p, v in mapa["casillas"].items() if v[1] is not None) + "},")
    aids = [(p, iid, dict(a)["aid"]) for p, v in mapa["casillas"].items() for iid, a, _ in v[2] if dict(a).get("aid")]
    filas.append("\taids = {" + ", ".join(f"{{ {p[0]}, {p[1]}, {p[2]}, {iid}, {aid} }}" for p, iid, aid in aids) + "},")
    filas.append("\tpueblos = {" + ", ".join(f'{{ {t[0]}, "{t[1]}", {t[2]}, {t[3]}, {t[4]} }}' for t in mapa["pueblos"]) + "},")
    filas.append("}")
    ruta.write_text("\n".join(filas) + "\n", encoding="utf-8")


def main(argv):
    lua = None
    incluir = []
    if "--incluir" in argv:
        i = argv.index("--incluir")
        incluir = [tuple(int(v) for v in t.split(",")) for t in argv[i + 1].split(";") if t]
        argv = argv[:i] + argv[i + 2:]
    if "--muestra-lua" in argv:
        i = argv.index("--muestra-lua")
        lua = Path(argv[i + 1])
        n_muestra = int(argv[i + 2]) if len(argv) > i + 2 and argv[i + 2].isdigit() else 200
        argv = argv[:i] + argv[i + 2 + (1 if len(argv) > i + 2 and argv[i + 2].isdigit() else 0):]
    args = [x for x in argv if not x.startswith("--")]
    app = APPEARANCES
    if "--appearances" in argv:
        app = Path(argv[argv.index("--appearances") + 1])
        args.remove(str(app))
    if not args:
        print(__doc__)
        return 2
    objetos = cargar_objetos(app)
    ok = True
    mapas = []
    for r in args:
        try:
            mapa, errores, avisos = validar(Path(r), objetos)
        except ErrorMapa as e:
            print(f"[{r}] RECHAZADO (Canary no lo cargaría): {e}")
            ok = False
            continue
        resumen(r, mapa)
        for e in errores[:20]:
            print("  ERROR", e)
        for w in avisos[:10]:
            print("  aviso", w)
        if mapa.get("multisuelo"):
            print(f"  info: {mapa['multisuelo']} casillas con 2+ objetos «suelo» (p. ej. orilla sobre arena): Canary se queda con el último")
        print(f"  -> {'OK' if not errores else 'CON ERRORES'}: {len(errores)} errores, {len(avisos)} avisos")
        ok &= not errores
        mapas.append(mapa)
    if lua and mapas:
        muestra_lua(mapas[0], lua, n_muestra, objetos, incluir)
        print(f"Muestra para Canary: {lua}")
    if len(mapas) == 2:
        difs, otros, attrs = diff(*mapas)
        print(f"Diferencias de casillas: {len(difs)}")
        for pos, x, y in difs[:30]:
            print(f"  {pos}: {x} -> {y}")
        if otros:
            print("  Difieren también:", otros)
        for k, (x, y) in attrs.items():
            print(f"  atributo de mapa {k}: {x} -> {y}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
