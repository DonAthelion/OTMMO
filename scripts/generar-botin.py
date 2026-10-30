#!/usr/bin/env python3
"""Auditoría del botín por tramos de nivel y datos de la página «Botín» del panel (/ot-admin/botin).

Carga los scripts del servidor con un Canary falso (scripts/botin-volcar.lua, lua5.1: no arranca nada ni toca la base) y
cruza lo que sueltan las dungeons (cada jefe, a dados; cofres; élites), las heroicas y Aurelia, la raid, las misiones,
el crafteo, los kits y las tiendas con la tabla de equipo (server/scripts/equipo/semilla.lua, la que genera
scripts/generar-items.py). Los valores son los de la semilla: lo que se haya editado a mano en el panel no está aquí.

Escribe:
  docs/botin-por-tramo.csv              una fila por objeto y fuente
  tools/panel/lib/botin-datos.json      tramos, objetos, fuentes, dungeons y desbalances (lo lee la página del panel)
  tools/panel/lib/botin-iconos.json     imagen de cada objeto (PNG en base64, del appearances.dat del cliente)
y saca por pantalla el resumen de desbalances.

Rating (índice de objeto × calidad, como el nivel de objeto de WoW): el de Equipo.puntuacion (equipo.lua). índice = el
nivel para equipar, salvo heroicas y crafteo del Crisol (110) y raid (120). Calidad: común y poco común ×1, rara ×1,25,
épica ×1,5 (otmmo_calidades).
"""
import base64
import csv
import io
import json
import lzma
import random
import re
import struct
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SCRIPTS = RAIZ / "server/scripts"
THINGS = RAIZ / "client/otclient/data/things/1525"
CSV = RAIZ / "docs/botin-por-tramo.csv"
DATOS = RAIZ / "tools/panel/lib/botin-datos.json"
ICONOS = RAIZ / "tools/panel/lib/botin-iconos.json"

CLASES = {1: "Hechicero", 2: "Druida", 3: "Cazador", 4: "Guardián", 11: "Brujo", 12: "Bardo", 13: "Gunslinger"}
ORDEN_CLASES = [4, 3, 12, 13, 1, 11, 2]
MULT = {0: 100, 1: 100, 2: 125, 3: 150}  # otmmo_calidades (común = sin calidad: ×1)
NOMBRE_CAL = {0: "común", 1: "poco común", 2: "rara", 3: "épica"}
DADOS = {1: 70, 2: 25, 3: 5}  # Equipo.tirarCalidad: probabilidades del panel (botín de jefes)
CRAFT_CAL = [(0, 85, 40), (1, 14, 40), (2, 1, 17), (3, 0, 3)]  # crafteo.lua CALIDADES: (n, peso a oficio 1, a oficio 20)
INDICE = {"heroica": 110, "crisol": 110, "raid": 120}

# Tramo → región, dungeon(s) del tramo (id del buscador) y enlace al Atlas público.
TRAMOS = [
    {"id": "1-10", "min": 1, "max": 10, "region": "Bosque del Tuerto", "n": 1, "dungeons": ["fortaleza"]},
    {"id": "10-20", "min": 11, "max": 20, "region": "Tierras Altas", "n": 2, "dungeons": ["gorruk"]},
    {"id": "20-30", "min": 21, "max": 30, "region": "Marismas de Cenagal", "n": 3, "dungeons": ["cripta", "abadia"]},
    {"id": "30-40", "min": 31, "max": 40, "region": "Costa de las Campanas", "n": 4, "dungeons": ["bastion"]},
    {"id": "40-50", "min": 41, "max": 50, "region": "Cicatriz de Vidrio", "n": 5, "dungeons": ["fundicion"]},
    {"id": "50-60", "min": 51, "max": 60, "region": "Isla de la Raíz Antigua", "n": 6, "dungeons": ["santuario"]},
    {"id": "60-70", "min": 61, "max": 70, "region": "Bóvedas de Micelio", "n": 7, "dungeons": ["archivo"]},
    {"id": "70-80", "min": 71, "max": 80, "region": "Mesetas del Viento Roto", "n": 8, "dungeons": ["bateria"]},
    {"id": "80-90", "min": 81, "max": 90, "region": "Ruinas de Ardamar", "n": 9, "dungeons": ["palacio"]},
    {"id": "90-100", "min": 91, "max": 100, "region": "Umbral de Brasa", "n": 10, "dungeons": ["camara"]},
    {"id": "110", "min": 110, "max": 110, "region": "Heroicas y crafteo del Crisol", "n": 0, "dungeons": []},
    {"id": "120", "min": 120, "max": 120, "region": "Raid: El Primer Farero", "n": 0, "dungeons": []},
]
ZONA_TRAMO = {"Vigilia": "1-10", "Bosque del Tuerto": "1-10", "Aldea del Molino": "1-10"}
for t in TRAMOS:
    ZONA_TRAMO.setdefault(t["region"], t["id"])

DUNGEONS = {  # id -> (módulo con FICHA, archivo, región)
    "fortaleza": ("Fortaleza", "fortaleza/fortaleza.lua"), "gorruk": ("Gorruk", "gorruk/gorruk.lua"),
    "cripta": ("Cripta", "cripta/cripta.lua"), "abadia": ("Abadia", "abadia/abadia.lua"),
    "bastion": ("Bastion", "bastion/bastion.lua"), "fundicion": ("Fundicion", "fundicion/fundicion.lua"),
    "santuario": ("Santuario", "santuario/santuario.lua"), "archivo": ("Archivo", "archivo/archivo.lua"),
    "bateria": ("Bateria", "bateria/bateria.lua"), "palacio": ("Palacio", "palacio/palacio.lua"),
    "camara": ("Camara", "camara/camara.lua"),
}
RANURAS = ["cabeza", "cuerpo", "piernas", "pies", "arma", "escudo", "collar", "anillo"]


def tramo_de_nivel(n):
    if n >= 120:
        return "120"
    if n > 100:
        return "110"
    for t in TRAMOS[:10]:
        if n <= t["max"]:
            return t["id"]
    return "90-100"


def idx_tramo(tid):
    return [t["id"] for t in TRAMOS].index(tid)


# ── Volcado de los scripts ───────────────────────────────────────────────────────────────────────────────────────
def volcar():
    r = subprocess.run(["lua5.1", str(RAIZ / "scripts/botin-volcar.lua"), str(SCRIPTS)], capture_output=True, check=True)
    for linea in r.stderr.decode("utf-8", "replace").splitlines():
        if "dungeon_admin.lua" not in linea:  # falla con el Canary falso al cargar y no tiene botín
            print("aviso del volcado:", linea, file=sys.stderr)
    # algunos scripts están en cp1252: cada cadena se arregla por separado
    def arreglar(v):
        if isinstance(v, str):
            b = v.encode("utf-8", "surrogateescape")
            try:
                return b.decode("utf-8")
            except UnicodeDecodeError:
                return b.decode("cp1252", "replace")
        if isinstance(v, list):
            return [arreglar(x) for x in v]
        if isinstance(v, dict):
            return {arreglar(k): arreglar(x) for k, x in v.items()}
        return v
    return arreglar(json.loads(r.stdout.decode("utf-8", "surrogateescape")))


# ── Tabla de equipo (semilla) ────────────────────────────────────────────────────────────────────────────────────
COLS = ["item_id", "nombre", "ranura", "tipo", "clases", "nivel", "nivel_magico", "distancia", "cuerpo", "escudo", "vida",
        "mana", "velocidad", "armadura", "defensa", "ataque", "base_armadura", "base_ataque", "base_defensa"]
BONUS = ["nivel_magico", "distancia", "cuerpo", "escudo", "vida", "mana", "velocidad", "armadura", "defensa", "ataque"]


def tabla_equipo(d):
    eq = {}
    for fila in d["semilla"]:
        f = dict(zip(COLS, fila))
        f["clases"] = [int(c) for c in str(f["clases"]).split(",") if c.strip()]
        eq[f["item_id"]] = f
    return eq


def ranura_de(f):
    if f["ranura"] == "mano":
        return "escudo" if f["tipo"] == "escudo" else "arma"
    return f["ranura"]


def clases_de(f):
    return f["clases"] or ORDEN_CLASES[:]  # sin clases = todas


# ── Iconos (appearances.dat del cliente + hojas de sprites) ──────────────────────────────────────────────────────
def varint(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7F) << s
        s += 7
        if c < 0x80:
            return r, i


def campos(b):
    i = 0
    while i < len(b):
        k, i = varint(b, i)
        f, t = k >> 3, k & 7
        if t == 0:
            v, i = varint(b, i)
        elif t == 2:
            n, i = varint(b, i)
            v, i = b[i:i + n], i + n
        elif t == 5:
            v, i = b[i:i + 4], i + 4
        elif t == 1:
            v, i = b[i:i + 8], i + 8
        else:
            raise ValueError(t)
        yield f, t, v


def primer_sprite(objeto):
    for f, t, v in campos(objeto):
        if f == 2:
            for f2, t2, v2 in campos(v):
                if f2 == 3:
                    for f3, t3, v3 in campos(v2):
                        if f3 == 5:
                            return varint(v3, 0)[0] if t3 == 2 else v3
    return None


def iconos(ids):
    dat = next(THINGS.glob("appearances-*.dat")).read_bytes()
    quiero, sprite = set(ids), {}
    for f, t, v in campos(dat):
        if f != 1:
            continue
        oid = next((v2 for f2, t2, v2 in campos(v) if f2 == 1), None)
        if oid in quiero:
            sprite[oid] = primer_sprite(v)
    cat = json.load(open(THINGS / "catalog-content.json"))
    hojas = sorted((e["firstspriteid"], e["lastspriteid"], e["file"], e["spritetype"]) for e in cat if e["type"] == "sprite")
    dims = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}
    cache, salida = {}, {}
    from PIL import Image

    def hoja(fich):
        if fich not in cache:
            b = (THINGS / fich).read_bytes()
            i = 0
            while b[i] == 0:
                i += 1
            i += 5
            while b[i] & 0x80:
                i += 1
            i += 1
            # LZMA1: 5 bytes de propiedades y 8 de tamaño (en las hojas de CipSoft es el comprimido: no sirve) → en crudo
            props = b[i]
            lc, lp, pb = props % 9, (props // 9) % 5, props // 45
            dic = struct.unpack_from("<I", b, i + 1)[0]
            dec = lzma.LZMADecompressor(lzma.FORMAT_RAW, filters=[{"id": lzma.FILTER_LZMA1, "lc": lc, "lp": lp, "pb": pb, "dict_size": dic}])
            bmp = dec.decompress(b[i + 13:])
            off = struct.unpack_from("<I", bmp, 10)[0]
            cache[fich] = Image.frombytes("RGBA", (384, 384), bmp[off:off + 384 * 384 * 4], "raw", "BGRA", 0, -1)
        return cache[fich]

    for oid, sid in sorted(sprite.items()):
        if not sid:
            continue
        h = next((h for h in hojas if h[0] <= sid <= h[1]), None)
        if not h:
            continue
        w, alto = dims[h[3]]
        cols = 384 // w
        k = sid - h[0]
        im = hoja(h[2]).crop(((k % cols) * w, (k // cols) * alto, (k % cols) * w + w, (k // cols) * alto + alto))
        if im.getbbox() is None:
            continue
        buf = io.BytesIO()
        im.save(buf, "PNG", optimize=True)
        salida[str(oid)] = base64.b64encode(buf.getvalue()).decode()
    return salida


# ── Lectura de los archivos de dungeon (jefes, cofres) ───────────────────────────────────────────────────────────
def constantes(texto):
    c = {}
    for m in re.finditer(r"^local ([A-Z_][A-Z0-9_]*(?:, ?[A-Z_][A-Z0-9_]*)*) = ([\d, ]+)(?:--.*)?$", texto, re.M):
        nombres = [x.strip() for x in m.group(1).split(",")]
        valores = [x.strip() for x in m.group(2).split(",")]
        for n, v in zip(nombres, valores):
            if v.isdigit():
                c[n] = int(v)
    return c


def jefes_de(archivo, ficha_nivel):
    texto = (SCRIPTS / archivo).read_text(encoding="utf-8", errors="replace")
    k = constantes(texto)
    jefes = []
    for m in re.finditer(r'(?:botinJefe|botinMenor)\(inst, "([^"]+)", \{ ?(\d+), ?(\d+) ?\}(.*?)(?:, (\d+|BotinDados\.cuantas\(inst\.tamano\)))\)\s*(?:--.*)?$', texto, re.M):
        nombre, o1, o2, resto, piezas = m.groups()
        mats = []
        for a in re.finditer(r"\{ ?([A-Z_]+), ?(\d+), ?(\d+) ?\}", resto):
            mats.append({"id": k.get(a.group(1)), "clave": a.group(1).lower(), "n": int(a.group(2)), "pct": int(a.group(3))})
        sueltos = re.findall(r"\{ ?(\d+), ?(\d+) ?\}", resto)  # fortaleza (cuero) y gorruk (mineral, hierro): cantidades sin %
        claves = {"fortaleza/fortaleza.lua": ["cuero"], "gorruk/gorruk.lua": ["mineral", "hierro"]}.get(archivo, [])
        for clave, (a, b) in zip(claves, sueltos):
            mats.append({"id": {"cuero": 5878, "mineral": 5880, "hierro": 3110}[clave], "clave": clave, "n": f"{a}-{b}", "pct": 100})
        if archivo == "cripta/cripta.lua":
            mats.append({"id": 3115, "clave": "hueso", "n": "1-3", "pct": 100})
        jefes.append({"nombre": nombre, "oro": [int(o1), int(o2)], "materiales": mats,
                      "piezas": 3 if piezas and not piezas.isdigit() else int(piezas or 0), "final": bool(piezas and not piezas.isdigit())})
    if archivo == "cripta/cripta.lua":
        jefes.append({"nombre": "Rey Hueco", "oro": [0, 0], "materiales": [{"id": 3115, "clave": "hueso", "n": "varios", "pct": 100}],
                      "piezas": 3, "final": True})
    cofres = []
    for m in re.finditer(r"aid == CFG\.AID_COFRE then(.*?)(?:\n\telseif|\nend)", texto, re.S):
        bloque = m.group(1)
        oro = re.search(r"entregar\(player, ORO, math\.random\((\d+), (\d+)\)", bloque)
        mats = [{"id": k.get(a), "clave": a.lower(), "n": int(n), "pct": int(p)} for p, a, n in
                re.findall(r"math\.random\(100\) <= (\d+) then entregar\(player, ([A-Z_]+), (\d+)", bloque)]
        mats += [{"id": k.get(a), "clave": a.lower(), "n": f"{x}-{y}", "pct": 100} for a, x, y in
                 re.findall(r"entregar\(player, ([A-Z_]+), math\.random\((\d+), (\d+)\)", bloque) if a != "ORO"]
        cofres.append({"oro": [int(oro.group(1)), int(oro.group(2))] if oro else None, "materiales": mats})
    return jefes, cofres


# ── Probabilidad de cada pieza a dados (Monte Carlo de botin_dados.lua) ──────────────────────────────────────────
def pool_de(botin):
    if isinstance(botin, dict) and "equipo" in botin:
        botin = botin["equipo"]
    if isinstance(botin, list):  # {[1]=..,[2]=..} serializado como lista
        botin = {str(i + 1): v for i, v in enumerate(botin)}
    return {int(k): [(p[0], p[1]) for p in v] for k, v in botin.items() if str(k).isdigit()}


def es_arma(f):
    return f and f["ranura"] == "mano" and f["tipo"] == "arma"


def simular(pool, eq, n_piezas, glob, rng, vueltas=6000, grupo=4):
    """Probabilidad de que cada objeto salga en una muerte del jefe (grupo de 4 de clases al azar)."""
    cuenta = defaultdict(int)
    for _ in range(vueltas):
        jug = [rng.choice(ORDEN_CLASES) for _ in range(grupo)]
        p = dict(pool)
        if 11 not in p and 1 in p:
            p[11] = p[1]
        for voc, clase in ((12, "Bardo"), (13, "Gunslinger")):
            if voc in p or 3 not in p or voc not in jug:
                continue
            suya, nivel = [], None
            for pid, nom in p[3]:
                f = eq.get(pid)
                if es_arma(f) or (f and f["ranura"] == "municion"):
                    if es_arma(f):
                        nivel = max(nivel or 0, f["nivel"])
                else:
                    suya.append((pid, nom))
            if nivel is not None:
                g = glob[clase]
                i = max(k for k, n in enumerate(g["TRAMOS"]) if n <= max(nivel, 1))
                fam = rng.choice(g["FAMILIAS"])
                suya.append((g["BASE"][fam] + i, "arma de clase"))
            p[voc] = suya
        resto, vistos = [], set()
        for voc in [1, 2, 3, 4, 11, 12, 13]:
            for pz in p.get(voc, []):
                if pz[0] not in vistos:
                    vistos.add(pz[0])
                    resto.append(pz)
        voc = rng.choice(jug)
        elegidas = []
        suyas = [i for i, pz in enumerate(resto) if voc in clases_de(eq.get(pz[0]) or {"clases": []})]
        if suyas:
            elegidas.append(resto.pop(rng.choice(suyas)))
        while len(elegidas) < n_piezas and resto:
            elegidas.append(resto.pop(rng.randrange(len(resto))))
        for pz in elegidas:
            cuenta[pz[0]] += 1
    return {k: v / vueltas for k, v in cuenta.items()}


def calidad_crafteo(oficio, minimo=0):
    t = (oficio - 1) / 19
    pesos = {n: a + (b - a) * t for n, a, b in CRAFT_CAL if n >= minimo}
    tot = sum(pesos.values())
    return {n: round(100 * w / tot, 1) for n, w in pesos.items()}


# ── Principal ────────────────────────────────────────────────────────────────────────────────────────────────────
def main():
    d = volcar()
    eq = tabla_equipo(d)
    glob = d["globales"]
    rng = random.Random(20261030)
    capt = d["capturas"]

    nombres = {}  # nombre en español que usa el juego (de las fuentes); si no, el de Tibia
    fuentes = []

    def indice_de(iid, tipo):
        f = eq.get(iid)
        nivel = f["nivel"] if f else 0
        if str(iid) in (d.get("indice") or {}):  # EquipoIndice (semilla.lua): el que usa Equipo.puntuacion
            return int(d["indice"][str(iid)])
        if tipo in ("heroica", "aurelia") or (tipo == "crafteo" and nivel >= 100 and INDICE.get("crisol")):
            return 110 if nivel >= 100 else nivel
        if tipo == "raid":
            return 120
        return nivel

    def anadir(iid, nombre, tipo, donde, tramo, calidades, prob, detalle="", region="", nivel_fuente=0, extra=None):
        if iid not in eq:
            return
        if nombre and iid not in nombres and not 60100 <= iid <= 60199:  # armas de clase: su nombre de items.xml (las comparten
            nombres[iid] = nombre                                          # dungeon, misiones y crafteo con nombres distintos)
        fuentes.append({"item": iid, "tipo": tipo, "donde": donde, "detalle": detalle, "tramo": tramo, "region": region,
                        "nivelFuente": nivel_fuente, "calidades": calidades, "prob": prob, "indice": indice_de(iid, tipo), **(extra or {})})

    # Dungeons normales: cada jefe a dados
    dungeons = []
    for did, (mod, archivo) in DUNGEONS.items():
        ficha = d["fichas"].get(mod) or {}
        nivel = ficha.get("nivel") or [0, 0]
        tramo = next(t["id"] for t in TRAMOS if did in t["dungeons"])
        region = next(t["region"] for t in TRAMOS if t["id"] == tramo)
        pool = pool_de(capt[archivo]["BOTIN"])
        jefes, cofres = jefes_de(archivo, nivel)
        por_vuelta = defaultdict(lambda: 1.0)
        for j in jefes:
            j["probs"] = simular(pool, eq, j["piezas"], glob, rng) if j["piezas"] else {}
            for iid, p in j["probs"].items():
                por_vuelta[iid] *= (1 - p)
        elites = []
        base = archivo.split("/")[0] + "/monstruos.lua"
        for nom, m in d["monstruos"].items():
            if m.get("archivo") == base:
                elites.append({"nombre": nom, "vida": m.get("vida"), "exp": m.get("exp"),
                               "botin": [{"id": b.get("id"), "pct": round((b.get("chance") or 0) / 1000, 1), "max": b.get("max")}
                                         for b in m.get("botin") or []]})
        nombre = ficha.get("nombre") or capt[archivo].get("NOMBRE") or did
        dungeons.append({"id": did, "nombre": nombre, "nivel": nivel, "tramo": tramo, "region": region,
                         "jefes": [{k: v for k, v in j.items() if k != "probs"} | {"piezasPorClase": None} for j in jefes],
                         "cofres": cofres, "elites": sorted(elites, key=lambda e: e["nombre"]),
                         "pool": {str(k): [p[0] for p in v] for k, v in pool.items()}})
        todos = {pz[0]: pz[1] for v in pool.values() for pz in v}
        for iid in set(todos) | set(por_vuelta):
            p_vuelta = 1 - por_vuelta[iid] if iid in por_vuelta else 0
            if 60100 <= iid <= 60199:  # el arma de clase sale de la familia de la rama del jugador: la simulación la reparte
                p_vuelta = min(1.0, 3 * p_vuelta)  # al azar entre las 3, así que para «su» arma la probabilidad es el triple
            de_jefes = [j["nombre"] for j in jefes if iid in j["probs"]]
            anadir(iid, todos.get(iid), "dungeon", nombre, tramo, DADOS, round(100 * p_vuelta, 1),
                   detalle="a dados: " + ", ".join(de_jefes), region=region, nivel_fuente=nivel[0])

    # Heroicas (pool común de las 11) y Aurelia
    H = glob.get("Heroica", {})
    hpool = pool_de(H.get("POOL") or {})
    hp = simular(hpool, eq, 1, glob, rng)
    hf = simular(hpool, eq, 3, glob, rng)
    for iid in {pz[0] for v in hpool.values() for pz in v} | set(hp) | set(hf):
        p = 1 - (1 - hp.get(iid, 0)) * (1 - hf.get(iid, 0))
        nom = next((pz[1] for v in hpool.values() for pz in v if pz[0] == iid), None)
        anadir(iid, nom, "heroica", "Dungeons heroicas (las 11)", "110", DADOS, round(100 * p, 1),
               detalle="a dados: jefe 2 y jefe final", region="Heroicas (nivel 100)", nivel_fuente=100)
    for pz in H.get("PIEZAS") or []:
        anadir(pz["id"], pz["nombre"], "aurelia", "Aurelia (Vigilia)", "110", {1: 100}, None,
               detalle=f"{pz['precio']} emblemas del Faro", region="Vigilia", nivel_fuente=100, extra={"precio": pz["precio"]})

    # Raid (apagada)
    F = glob.get("Farero", {})
    fpool = pool_de(F.get("POOL") or {})
    rp = [simular(fpool, eq, n, glob, rng) for n in (2, 2, 2, 3)]
    for iid in {pz[0] for v in fpool.values() for pz in v}:
        q = 1.0
        for x in rp:
            q *= 1 - x.get(iid, 0)
        nom = next(pz[1] for v in fpool.values() for pz in v if pz[0] == iid)
        anadir(iid, nom, "raid", "Raid: El Primer Farero (apagada)", "120", DADOS, round(100 * (1 - q), 1),
               detalle="a dados: 4 jefes", region="Raid (nivel 100)", nivel_fuente=100)

    # Misiones
    for m in d["misiones"]:
        r = m.get("recompensa") or {}
        zona = m.get("zona") or "?"
        tramo = ZONA_TRAMO.get(zona) or tramo_de_nivel(m.get("nivel") or 1)
        cal_base = r.get("calidad") or 0
        opciones = []
        e = r.get("elegir")
        if e:
            if e and isinstance(e[0], list) and e[0] and isinstance(e[0][0], list):  # por clase
                for i, lista in enumerate(e):
                    opciones += [(o, len(lista)) for o in lista]
            else:
                opciones += [(o, len(e)) for o in e]
        pc = r.get("porClase")
        if pc:
            vals = pc if isinstance(pc, list) else list(pc.values())
            opciones += [(o, 1) for o in vals if isinstance(o, list)]
        vistos = set()
        for o, n in opciones:
            iid, nom = o[0], o[1]
            cal = o[2] if len(o) > 2 else cal_base
            if iid in vistos:
                continue
            vistos.add(iid)
            anadir(iid, nom, "mision", m.get("nombre") or m["id"], tramo, {cal: 100}, 100.0,
                   detalle=("elige 1 de %d" % n if n > 1 else "garantizada") + (" · diaria" if m.get("repetible") else ""),
                   region=zona, nivel_fuente=m.get("nivel") or 0, extra={"mision": m["id"]})

    # Crafteo
    cr = capt["crafteo/crafteo.lua"]
    profs = cr.get("PROFESIONES") or {}
    for rec in cr.get("RECETAS") or []:
        if not rec.get("equipo"):
            continue
        iid = rec["resultado"]
        pj = rec.get("pj") or 0
        f = eq.get(iid)
        # pj = nivel mínimo de la región del tramo de crafteo (13, 20, 30 … 90): el tramo es el de la región, no el del objeto
        tramo = "110" if rec.get("indice") == 110 else tramo_de_nivel(pj + 1 if pj else max(f["nivel"] if f else 1, 1))
        cal_min = (rec.get("calidadMin") or 1) - 1
        anadir(iid, rec["nombre"], "crafteo", rec["nombre"], tramo, calidad_crafteo(rec["nivel"], cal_min), None,
               detalle=f"{profs.get(rec['prof'], {}).get('nombre', rec['prof'])} {rec['nivel']}" + (f" · personaje {pj}" if pj else ""),
               region="Talleres de Vigilia", nivel_fuente=pj, extra={"profesion": profs.get(rec["prof"], {}).get("nombre", rec["prof"]),
                                                                     "oficio": rec["nivel"], "calidadOficio20": calidad_crafteo(20, cal_min)})

    # Kits, tiendas y el resto de EquipoFuentes que no salió arriba (registro del propio servidor)
    ya = {(x["item"], x["tipo"]) for x in fuentes}
    for nombre_f, ids in d["fuentes"]:
        for iid in ids or []:
            t = nombre_f.lower()
            if t.startswith("kit"):
                anadir(iid, None, "kit", nombre_f, "1-10", {0: 100}, 100.0, region="Al crear el personaje")
            elif "tienda" in t:
                anadir(iid, None, "tienda", nombre_f, "1-10", {0: 100}, 100.0, region="Vigilia")
    for n, npc in d["npcs"].items():
        for t in npc.get("tienda") or []:
            f = eq.get(t.get("id"))
            if f and t.get("compra") and f["ranura"] != "municion":
                anadir(t["id"], None, "tienda", f"Tienda de {n}", tramo_de_nivel(max(f["nivel"], 1)), {0: 100}, 100.0,
                       detalle=f"{t['compra']} de oro", region=npc.get("archivo", ""))
    for n, m in d["monstruos"].items():
        if "/monstruos.lua" in m.get("archivo", "") and not m["archivo"].startswith("monstruos/"):
            continue
        for b in m.get("botin") or []:
            f = eq.get(b.get("id"))
            if f and f["ranura"] not in ("municion",):
                zona = m["archivo"].split("/")[-1].replace(".lua", "")
                anadir(b["id"], None, "monstruo", n, tramo_de_nivel(max(f["nivel"], 1)), {0: 100}, round((b.get("chance") or 0) / 1000, 2),
                       region=zona)

    # ── Objetos y rating ─────────────────────────────────────────────────────────────────────────────────────
    usados = sorted({x["item"] for x in fuentes})
    objetos = {}
    for iid in usados:
        f = eq[iid]
        indices = [x["indice"] for x in fuentes if x["item"] == iid]
        objetos[iid] = {"id": iid, "nombre": nombres.get(iid) or f["nombre"], "tibia": f["nombre"], "ranura": ranura_de(f),
                        "tipo": f["tipo"], "clases": clases_de(f), "nivel": f["nivel"], "indice": max(indices),
                        "bonus": {b: f[b] for b in BONUS if f[b]}}
    for x in fuentes:
        cals = {int(k): v for k, v in x["calidades"].items()}
        x["calidades"] = cals
        i = x["indice"]
        x["ratingMin"] = round(i * MULT[min(cals)] / 100)
        x["ratingMax"] = round(i * MULT[max(k for k, v in cals.items() if v > 0)] / 100)
        x["ratingMedio"] = round(sum(i * MULT[k] / 100 * v for k, v in cals.items()) / max(sum(cals.values()), 1), 1)
        x["tramoObjeto"] = tramo_de_nivel(i if i > 100 else max(objetos[x["item"]]["nivel"], 1))

    desbalances = auditar(objetos, fuentes, dungeons, eq, {"tramosClase": (glob.get("Bardo") or {}).get("TRAMOS") or [],
                                                           "indice": bool(d.get("indice"))})

    # ── Salidas ──────────────────────────────────────────────────────────────────────────────────────────────
    CSV.parent.mkdir(parents=True, exist_ok=True)
    with open(CSV, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["tramo_fuente", "tramo_objeto", "item_id", "objeto", "ranura", "tipo", "clases", "nivel_equipar", "indice",
                    "fuente", "donde", "detalle", "region", "nivel_fuente", "calidades", "rating_min", "rating_medio", "rating_max",
                    "probabilidad_%"])
        for x in sorted(fuentes, key=lambda x: (idx_tramo(x["tramo"]), x["tipo"], x["donde"], x["item"])):
            o = objetos[x["item"]]
            w.writerow([x["tramo"], x["tramoObjeto"], o["id"], o["nombre"], o["ranura"], o["tipo"],
                        " ".join(CLASES[c] for c in o["clases"]), o["nivel"], x["indice"], x["tipo"], x["donde"], x["detalle"],
                        x["region"], x["nivelFuente"], " ".join(f"{NOMBRE_CAL[k]} {v}%" for k, v in sorted(x["calidades"].items())),
                        x["ratingMin"], x["ratingMedio"], x["ratingMax"], "" if x["prob"] is None else x["prob"]])
    resumen = resumen_tramos(objetos, fuentes, dungeons)
    salida = {"generado": "scripts/generar-botin.py", "clases": {str(k): v for k, v in CLASES.items()}, "tramos": TRAMOS,
              "resumen": resumen, "objetos": {str(k): v for k, v in objetos.items()}, "fuentes": fuentes,
              "dungeons": dungeons, "desbalances": desbalances,
              "materiales": materiales(d, eq, dungeons)}
    DATOS.write_text(json.dumps(salida, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    ids_icono = set(usados) | {m["id"] for dg in dungeons for j in dg["jefes"] for m in j["materiales"] if m["id"]} | \
        {m["id"] for dg in dungeons for c in dg["cofres"] for m in c["materiales"] if m["id"]} | \
        {b["id"] for dg in dungeons for e in dg["elites"] for b in e["botin"] if b["id"]}
    ICONOS.write_text(json.dumps(iconos(ids_icono), separators=(",", ":")), encoding="utf-8")
    print(f"{len(objetos)} objetos, {len(fuentes)} fuentes, {len(desbalances)} desbalances")
    for t in TRAMOS:
        r = resumen[t["id"]]
        print(f"  {t['id']:>6}  " + "  ".join(f"{k} {v['n']}·r{v['ratingMax']}" for k, v in r["porFuente"].items()))
    for x in desbalances:
        print(f"  [{x['gravedad']}] {x['tramo']}: {x['texto']}")


def materiales(d, eq, dungeons):
    """Nombre de los materiales que salen en jefes, cofres y élites (para el panel)."""
    nom = {}
    for dg in dungeons:
        for j in dg["jefes"]:
            for m in j["materiales"]:
                if m["id"]:
                    nom[str(m["id"])] = m["clave"]
        for c in dg["cofres"]:
            for m in c["materiales"]:
                if m["id"]:
                    nom[str(m["id"])] = m["clave"]
        for e in dg["elites"]:
            for b in e["botin"]:
                if b["id"]:
                    nom.setdefault(str(b["id"]), None)
    for m in d["monstruos"].values():
        for b in m.get("botin") or []:
            if b.get("nombre") and str(b.get("id")) in nom and not nom[str(b["id"])]:
                nom[str(b["id"])] = b["nombre"]
    for k, v in list(nom.items()):
        if not v:
            nom[k] = {3031: "monedas de oro"}.get(int(k), eq.get(int(k), {}).get("nombre") or f"objeto {k}")
    return nom


def resumen_tramos(objetos, fuentes, dungeons):
    res = {}
    for t in TRAMOS:
        fs = [x for x in fuentes if x["tramo"] == t["id"]]
        por = {}
        for tipo in ("monstruo", "kit", "tienda", "mision", "crafteo", "dungeon", "heroica", "aurelia", "raid"):
            g = [x for x in fs if x["tipo"] == tipo]
            if g:
                por[tipo] = {"n": len({x["item"] for x in g}), "ratingMin": min(x["ratingMin"] for x in g),
                             "ratingMedio": round(sum(x["ratingMedio"] for x in g) / len(g), 1), "ratingMax": max(x["ratingMax"] for x in g),
                             "indiceMax": max(x["indice"] for x in g)}
        # cobertura de la dungeon del tramo: ranura x clase
        cob = {}
        for c in ORDEN_CLASES:
            cob[c] = sorted({objetos[x["item"]]["ranura"] for x in fs if x["tipo"] in ("dungeon", "heroica", "raid")
                             and c in objetos[x["item"]]["clases"]})
        res[t["id"]] = {"porFuente": por, "coberturaDungeon": {str(k): v for k, v in cob.items()}}
    return res


def danio_varitas():
    """Daño medio de cada varita/vara según server/xml/items.xml (fromDamage/toDamage)."""
    x = (RAIZ / "server/xml/items.xml").read_text(encoding="utf-8")
    out = {}
    for m in re.finditer(r'<item id="(\d+)"[^>]*(?<!/)>(.*?)\n\t</item>', x, re.S):
        a = re.search(r'key="fromDamage" value="(\d+)"', m.group(2))
        b = re.search(r'key="toDamage" value="(\d+)"', m.group(2))
        if a and b and 'value="wand"' in m.group(2):
            out[int(m.group(1))] = (int(a.group(1)) + int(b.group(1))) / 2
    return out


def auditar(objetos, fuentes, dungeons, eq, extra):
    out = []

    def d(tramo, grav, texto, items=None, regla=""):
        out.append({"tramo": tramo, "gravedad": grav, "texto": texto, "items": items or [], "regla": regla})

    for t in TRAMOS:
        fs = [x for x in fuentes if x["tramo"] == t["id"]]
        por = defaultdict(list)
        for x in fs:
            por[x["tipo"]].append(x)
        # 1. objetos de otro tramo (agrupados por fuente)
        altos, bajos = defaultdict(list), defaultdict(list)
        for x in fs:
            if x["tipo"] in ("kit", "tienda"):
                continue
            to = x["tramoObjeto"]
            if to != t["id"] and idx_tramo(to) > idx_tramo(t["id"]):
                altos[x["donde"]].append(x)
            elif to != t["id"] and x["tipo"] == "dungeon":
                bajos[x["donde"]].append(x)
        for donde, xs in altos.items():
            d(t["id"], "alta", f"{donde} da piezas de un tramo superior: " + ", ".join(
                f"{objetos[x['item']]['nombre']} (índice {x['indice']})" for x in xs) + ".", [x["item"] for x in xs], "tramo-alto")
        for donde, xs in bajos.items():
            bc = [x for x in xs if objetos[x["item"]]["clases"] in ([12], [13])]
            otros = [x for x in xs if x not in bc]
            if bc:
                d(t["id"], "media", f"{donde} (nivel {xs[0]['nivelFuente']}): el arma del Bardo y del Gunslinger es de nivel "
                  f"{objetos[bc[0]['item']]['nivel']} (escalera {', '.join(str(n) for n in extra['tramosClase'][:6])}…), por debajo del arma del Cazador del mismo botín.",
                  [x["item"] for x in bc], "bardo-gunslinger")
            if otros:
                d(t["id"], "media", f"{donde} (nivel {xs[0]['nivelFuente']}) suelta piezas de nivel " +
                  ", ".join(sorted({str(objetos[x['item']]['nivel']) for x in otros})) + f" (tramo anterior).",
                  [x["item"] for x in otros], "tramo-bajo")
        if t["id"] in ("110", "120"):
            continue
        dun = por.get("dungeon", [])
        mis = por.get("mision", [])
        cra = por.get("crafteo", [])
        # 2. la dungeon debe ser la fuente principal: cubrir ranuras y las 7 clases
        if not dun:
            d(t["id"], "alta", "El tramo no tiene dungeon con botín de equipo.", regla="sin-dungeon")
        else:
            for c in ORDEN_CLASES:
                rans = {objetos[x["item"]]["ranura"] for x in dun if c in objetos[x["item"]]["clases"]}
                faltan = [r for r in ("cabeza", "cuerpo", "piernas", "pies", "arma", "collar", "anillo") + (("escudo",) if c == 4 else ())
                          if r not in rans]
                if c in (12, 13) and "arma" in faltan:
                    faltan.remove("arma")  # su arma la pone botin_dados.lua en lugar del arco (Bardo.instrumento / Gunslinger.arma)
                if faltan:
                    d(t["id"], "media", f"La dungeon no da a {CLASES[c]}: {', '.join(faltan)}.", regla="cobertura")
            # 3. misiones que dan lo mismo que la dungeon y mejor calidad
            ids_dun = {x["item"] for x in dun}
            epicas = defaultdict(list)
            for x in mis:
                if x["item"] in ids_dun and max(x["calidades"]) >= 2:
                    epicas[(x["donde"], max(x["calidades"]))].append(x)
            for (donde, cal), xs in epicas.items():
                d(t["id"], "alta", f"La misión «{donde}» da garantizada, {NOMBRE_CAL[cal]} y a elegir una pieza de la propia dungeon "
                  f"({len(xs)} opciones por clase en total); en la dungeon solo el {DADOS[cal]} % de las piezas sale {NOMBRE_CAL[cal]}.",
                  [x["item"] for x in xs], "mision-pieza-dungeon")
            # 4. escalera: monstruos < misiones ≈ crafteo < dungeon
            mx = lambda g: max((x["ratingMedio"] for x in g), default=0)
            if mis and mx(mis) > mx(dun):
                d(t["id"], "alta", f"Las misiones (rating medio {mx(mis)}) superan a la dungeon ({mx(dun)}).", regla="escalera")
            if cra and mx(cra) > mx(dun):
                d(t["id"], "alta", f"El crafteo (rating medio {mx(cra)}) supera a la dungeon ({mx(dun)}).", regla="escalera")
            if mis and cra and mx(cra) < 0.75 * mx(mis):
                d(t["id"], "media", f"El crafteo (rating medio {mx(cra)}) queda muy por debajo de las misiones ({mx(mis)}).", regla="escalera")
            # 5. probabilidades: piezas que casi nunca salen
            raras = [x for x in dun if x["prob"] is not None and x["prob"] < 4]
            if raras:
                d(t["id"], "baja", "Piezas que salen en menos del 4 % de las vueltas: " + ", ".join(
                    f"{objetos[x['item']]['nombre']} {x['prob']} %" for x in raras) + ".", [x["item"] for x in raras], "probabilidad")
        if not cra and t["id"] not in ("1-10",):
            d(t["id"], "media", "Sin equipo de crafteo en el tramo.", regla="crafteo")
        if not por.get("monstruo"):
            d(t["id"], "baja", "Los monstruos de la zona no sueltan equipo (regla del 21-oct: solo oro, materiales y trofeos).", regla="monstruos")
    # 6. un mismo objeto con dos papeles: la tabla solo tiene UN nivel, así que uno de los dos sale mal
    papeles = defaultdict(set)
    for x in fuentes:
        if x["tipo"] in ("dungeon", "mision") and x["tramo"] not in ("110", "120") and x["item"] < 60100:
            papeles[x["item"]].add(x["tramo"])
    for iid, ts in papeles.items():
        if len(ts) > 1:
            ts = sorted(ts, key=idx_tramo)
            nombres_f = sorted({x["donde"] for x in fuentes if x["item"] == iid and x["tipo"] in ("dungeon", "mision")})
            d(ts[0], "alta", f"El objeto {iid} ({objetos[iid]['tibia']}) se usa en los tramos {', '.join(ts)} "
              f"(fuentes: {', '.join(nombres_f[:4])}{'…' if len(nombres_f) > 4 else ''}); la tabla le da nivel {objetos[iid]['nivel']}: "
              "en el tramo bajo no se puede equipar.", [iid], "id-repetido")
    # 7. heroicas y raid: el índice de objeto no entra en la puntuación (Equipo.puntuacion usa el nivel para equipar, 100)
    # 8. daño de las varitas y varas del dungeon de cada tramo: no debe bajar respecto al tramo anterior
    dv = danio_varitas()
    previo = {}
    for t in TRAMOS[:10]:
        for clase, nombre in ((1, "varita del Hechicero"), (2, "vara del Druida")):
            xs = [x for x in fuentes if x["tramo"] == t["id"] and x["tipo"] == "dungeon" and objetos[x["item"]]["ranura"] == "arma"
                  and clase in objetos[x["item"]]["clases"] and x["item"] in dv]
            if not xs:
                continue
            v = max(dv[x["item"]] for x in xs)
            if clase in previo and v < previo[clase][0]:
                d(t["id"], "media", f"La {nombre} de la dungeon hace {v:g} de daño medio, menos que la del tramo {previo[clase][1]} "
                  f"({previo[clase][0]:g}): el daño de las varitas no sigue la escalera (items.xml de Tibia).", [x["item"] for x in xs], "danio")
            previo[clase] = (v, t["id"])
    if extra["indice"]:
        return out
    d("110", "alta", "Equipo.puntuacion usa el nivel para equipar: una pieza heroica o del Crisol (índice 110, nivel 100) puntúa igual que una de nivel 100 y menos que una épica de la Cámara (98 × 1,5 = 147).", regla="indice")
    return out


if __name__ == "__main__":
    main()
