#!/usr/bin/env python3
"""
Genera web/portada/plugin/otmmo/wiki.json (la wiki de la portada) desde los datos REALES del juego:

  clases y hechizos   server/scripts/clases/*.lua (spell:name/level/mana/cooldown y las tablas reg*(spell, {...}))
  dungeons            FICHA de cada dungeon (server/scripts/<id>/<id>.lua) + heroicas/heroicas.lua
  monstruos           definir({...}) de server/scripts/monstruos/*.lua y <dungeon>/monstruos.lua
  regiones            server/scripts/zonas.lua (lo que está en el mapa) + tabla §6 de la Biblia del mundo (vault)
  raids               vault OT-MMO/raids/plan-raids.md (solo diseño: se marcan como «en diseño»)
  bestiario           por dungeon: élites (<id>/plano.lua, dungeon_elite.lua, dungeon_balance.lua), jefes (cabecera y
                      secciones «J1 · …» de <id>/<id>.lua con sus Avisos), heroica (heroicas/mecanicas.lua); raids del
                      vault y la plantilla del cliente (modules/game_raid). Qué se guarda en secreto: SECRETOS, abajo.

No inventa nada: lo que no se encuentra no sale. Volver a correrlo cuando cambien los scripts:
    python3 scripts/generar-wiki.py
"""
import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SCRIPTS = RAIZ / "server" / "scripts"
VAULT = Path("/root/unitx-skymp-vault/OT-MMO")
SALIDA = RAIZ / "web" / "portada" / "plugin" / "otmmo" / "wiki.json"

CLASES = [  # clave, archivo, vocación, nombre visible (lib.php: otmmo_clases)
    ("guardian", "guardian.lua", 4, "Guardián"),
    ("druida", "druida.lua", 2, "Druida"),
    ("hechicero", "hechicero.lua", 1, "Hechicero"),
    ("cazador", "cazador.lua", 3, "Cazador"),
    ("brujo", "brujo.lua", 11, "Brujo"),
    ("bardo", "bardo.lua", 12, "Bardo"),
    ("gunslinger", "gunslinger.lua", 13, "Gunslinger"),
]
# Ramas de talento de cada clase (Biblia §11; server/scripts/talentos).
RAMAS = {
    "guardian": ["Protector", "Verdugo"],
    "druida": ["Sanación", "Amparo", "Tormenta"],
    "hechicero": ["Fuego", "Hielo", "Arcano"],
    "cazador": ["Bestias", "Puntería"],
    "brujo": ["Marchitez", "Vínculo", "Brasa"],
    "bardo": ["Canción de Guerra", "Disonancia", "Himno"],
    "gunslinger": ["Pistolero", "Tirador", "Ráfaga"],
}
# Dungeon -> región (comentarios de buscador.lua; la Cripta está bajo el puerto de Vigilia).
DUNGEONS = [
    ("fortaleza", "Bosque del Tuerto"), ("gorruk", "Tierras Altas"), ("cripta", "Vigilia (bajo el puerto)"),
    ("abadia", "Marismas de Cenagal"), ("bastion", "Costa de las Campanas"), ("fundicion", "Cicatriz de Vidrio"),
    ("santuario", "Isla de la Raíz Antigua"), ("archivo", "Bóvedas de Micelio"), ("bateria", "Mesetas del Viento Roto"),
    ("palacio", "Ruinas de Ardamar"), ("camara", "Umbral de Brasa"),
]
# Archivo de monstruos -> región.
# Bestiario: lo que la wiki NO cuenta todavía (decisión del usuario, 27-oct: «si quieres dejar algunos como desconocidos,
# hazlo»). Único sitio que lo decide; lo secreto no se escribe en wiki.json (que se sirve tal cual), solo su marca.
# Para destaparlo: cambiar aquí y volver a correr este script (y luego scripts/generar-atlas.py).
SECRETOS = {
    "ultima_fase_jefe_final": True,     # la última fase (o lo que pasa al bajarle la vida) del jefe final de cada dungeon
    "heroica_efectos": True,            # en heroica se ven los NOMBRES de las mecánicas nuevas, no qué hacen
    "jefes_enteros": {"El Portaascuas"},  # jefes de los que no se cuenta nada (el final de la campaña)
    "raid_jefes_visibles": {"R1": 1, "R2": 0, "ciudadela": 0},  # cuántos jefes de cada raid se nombran, por orden
}
MONSTRUOS_REGION = {
    "bosque": "Bosque del Tuerto", "tierras_altas": "Tierras Altas", "cenagal": "Marismas de Cenagal",
    "costa": "Costa de las Campanas", "cicatriz": "Cicatriz de Vidrio", "raiz": "Isla de la Raíz Antigua",
    "micelio": "Bóvedas de Micelio", "mesetas": "Mesetas del Viento Roto", "ardamar": "Ruinas de Ardamar",
    "umbral": "Umbral de Brasa", "tierras_grises": "Tierras Grises", "refugio": "Refugio",
}


def lua_texto(s):
    """Escapes de Lua (\\243 decimal en cp1252, \\" ...) a texto."""
    def dec(m):
        return bytes([int(m.group(1))]).decode("cp1252", errors="replace")
    s = re.sub(r"\\(\d{1,3})", dec, s)
    return s.replace('\\"', '"').replace("\\n", " ")


def leer(p):
    return p.read_text(encoding="utf-8", errors="replace")


# --- Hechizos ------------------------------------------------------------------------------------------------------

def norm(t):
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn").lower()


def descripcion(lineas, nombre):
    """Comentario que presenta el hechizo: «-- [Rama · ][id ]Nombre[ (nv N)]: texto» más sus líneas de continuación."""
    n = norm(nombre)
    for i, l in enumerate(lineas):
        if not l.startswith("-- "):
            continue
        m = re.match(r"^-- (?:([^·:]{2,20}) · )?(?:\d{2,3} )?(.+?)(?: \((nv \d+)[^)]*\))?\s*:\s*(.*)$", l)
        if not m or norm(m.group(2)).strip() != n:
            continue
        texto = [m.group(4)]
        for c in lineas[i + 1:]:
            if not c.startswith("--") or re.match(r"^-- ?[─\-=]{3,}", c):
                break
            texto.append(c[2:].strip())
        t = " ".join(x for x in texto if x)
        t = re.sub(r"\s*Uso:.*$", "", t).strip()
        t = limpiar_tecnico(t)
        rama = m.group(1).strip() if m.group(1) else None
        return (t[0:1].upper() + t[1:]) if t else "", rama
    return "", None


TECNICO = re.compile(r"\.lua|Canary|opcode|cliente|pedido de|pedido del|storage|subid|\bid \d|ponytail|EventCallback|needLearn|palabra vieja", re.I)


def limpiar_tecnico(t):
    """Quita de un comentario lo que es nota de programación: paréntesis con archivos y frases sobre el motor."""
    t = re.sub(r"\s*\([^()]*(?:\.lua|Canary|cliente|pedido)[^()]*\)", "", t)
    frases = re.split(r"(?<=[.;])\s+", t)
    t = " ".join(f for f in frases if not TECNICO.search(f)).strip()
    t = t.replace("quedáis", "quedan")  # español neutro (los comentarios del servidor a veces usan vosotros)
    return re.sub(r"[;,:]$", ".", t)


def precios():
    """maestro_precios.lua: { nombre, nivel, precio[, mision] } por hechizo que enseña el maestro de clase."""
    out = {}
    txt = leer(SCRIPTS / "clases" / "maestro_precios.lua")
    for m in re.finditer(r'\{ nombre = "([^"]+)", nivel = (\d+), precio = (\d+)(, mision = true)?', txt):
        out[norm(lua_texto(m.group(1)))] = {"precio": int(m.group(3)), "mision": bool(m.group(4))}
    return out


PRECIOS = None


def hechizos_de(archivo, clave):
    global PRECIOS
    PRECIOS = PRECIOS if PRECIOS is not None else precios()
    txt = leer(SCRIPTS / "clases" / archivo)
    lineas = txt.split("\n")
    res = []
    i = 0
    while i < len(lineas):
        if lineas[i].rstrip() == "do":
            j = i + 1
            while j < len(lineas) and lineas[j].rstrip() != "end":
                j += 1
            bloque = "\n".join(lineas[i:j])
            d = None
            m = re.search(r'(\w+)\(spell, \{(.*?)\}\)\s*$', bloque, re.S | re.M)
            if m:
                cuerpo = m.group(2)
                g = lambda k, pat=r'"([^"]*)"': (re.search(r"\b" + k + r"\s*=\s*" + pat, cuerpo) or [None, None])[1]
                d = {"nombre": g("nombre"), "palabras": g("palabras"), "nivel": g("nivel", r"(\d+)"),
                     "mana": g("mana", r"(\d+)"), "espera": g("espera", r"(\d+)"), "id": g("id", r"(\d+)"),
                     "reg": m.group(1)}
            elif 'spell:name("' in bloque:
                g = lambda pat: (re.search(pat, bloque) or [None, None])[1]
                cd = re.search(r"spell:cooldown\((\d+)(\s*\*\s*1000)?\)", bloque)
                esp = None
                if cd:
                    esp = cd.group(1) if cd.group(2) else str(int(cd.group(1)) // 1000)
                d = {"nombre": g(r'spell:name\("([^"]+)"\)'), "palabras": g(r'spell:words\("([^"]+)"\)'),
                     "nivel": g(r"spell:level\((\d+)\)"), "mana": g(r"spell:mana\((\d+)\)"),
                     "espera": esp, "id": g(r"spell:id\((\d+)\)"), "reg": None}
            if d and d["nombre"]:
                nombre = lua_texto(d["nombre"])
                texto, rama = descripcion(lineas, nombre)
                if rama not in RAMAS[clave]:
                    rama = None
                nivel = int(d["nivel"]) if d["nivel"] else None
                if nivel is None and d["reg"] == "base":
                    nivel = 1
                if rama:
                    fuente = "talento"
                elif nivel is not None and nivel > 1:
                    fuente = "maestro"
                else:
                    fuente = "inicial"
                pr = PRECIOS.get(norm(nombre))
                res.append({
                    "nombre": nombre, "palabras": lua_texto(d["palabras"] or ""), "nivel": nivel if not rama else None,
                    "mana": int(d["mana"]) if d["mana"] else 0, "espera": int(d["espera"]) if d["espera"] else None,
                    "rama": rama, "fuente": fuente, "id": int(d["id"]) if d["id"] else 0,
                    "precio": pr["precio"] if pr and fuente == "maestro" else None,
                    "mision": bool(pr and pr["mision"]) if fuente == "maestro" else False,
                    "texto": texto,
                })
            i = j
        i += 1
    res.sort(key=lambda h: ({"inicial": 0, "maestro": 1, "talento": 2}[h["fuente"]], RAMAS[clave].index(h["rama"]) if h["rama"] else 0, h["nivel"] or 0))
    return res


FLECHA = {"U": "arriba", "R": "derecha", "D": "abajo", "L": "izquierda"}


def hechizos_bardo():
    """bardo.lua: las canciones son una tabla por llamada cancion({ id, nombre, palabras, seq, nivel, mana, espera, ...,
    texto }) y no bloques do/end como las demás clases. Las firmas y activas de rama (firma/talento) las pone talentos()."""
    global PRECIOS
    PRECIOS = PRECIOS if PRECIOS is not None else precios()
    txt = leer(SCRIPTS / "clases" / "bardo.lua")
    res = []
    for m in re.finditer(r"cancion\(\{(.*?)\n\tf = function", txt, re.S):
        c = m.group(1)
        g = lambda k, pat=r'"([^"]*)"': (re.search(r"\b" + k + r"\s*=\s*" + pat, c) or [None, None])[1]
        if "firma = true" in c or "talento =" in c:
            continue
        nombre = lua_texto(g("nombre"))
        nivel = int(g("nivel", r"(\d+)"))
        fuente = "maestro" if "aprende = true" in c else "inicial"
        pr = PRECIOS.get(norm(nombre))
        seq = g("seq")
        res.append({"nombre": nombre, "palabras": lua_texto(g("palabras")), "nivel": nivel, "mana": int(g("mana", r"(\d+)")),
                    "espera": int(g("espera", r"(\d+)")), "rama": None, "fuente": fuente, "id": int(g("id", r"(\d+)")),
                    "precio": pr["precio"] if pr and fuente == "maestro" else None,
                    "mision": bool(pr and pr["mision"]) if fuente == "maestro" else False,
                    "secuencia": [FLECHA[x] for x in seq],
                    "texto": lua_texto(g("texto")) + " Canción (Ctrl + flechas): " + ", ".join(FLECHA[x] for x in seq) + "."})
    res.sort(key=lambda h: ({"inicial": 0, "maestro": 1}[h["fuente"]], h["nivel"]))
    return res


def hechizos_gunslinger():
    """gunslinger.lua: las habilidades son una tabla por llamada habilidad({ id, nombre, palabras, nivel, mana, espera,
    ..., texto }), como las canciones del Bardo. Las firmas y activas de rama las pone talentos()."""
    global PRECIOS
    PRECIOS = PRECIOS if PRECIOS is not None else precios()
    txt = leer(SCRIPTS / "clases" / "gunslinger.lua")
    res = []
    for m in re.finditer(r"habilidad\(\{(.*?)\n\tf = function", txt, re.S):
        c = m.group(1)
        g = lambda k, pat=r'"([^"]*)"': (re.search(r"\b" + k + r"\s*=\s*" + pat, c) or [None, None])[1]
        if "firma = true" in c or "talento =" in c:
            continue
        nombre = lua_texto(g("nombre"))
        fuente = "maestro" if "aprende = true" in c else "inicial"
        pr = PRECIOS.get(norm(nombre))
        res.append({"nombre": nombre, "palabras": lua_texto(g("palabras")), "nivel": int(g("nivel", r"(\d+)")),
                    "mana": int(g("mana", r"(\d+)")), "espera": int(g("espera", r"(\d+)")), "rama": None, "fuente": fuente,
                    "id": int(g("id", r"(\d+)")), "precio": pr["precio"] if pr and fuente == "maestro" else None,
                    "mision": bool(pr and pr["mision"]) if fuente == "maestro" else False, "texto": lua_texto(g("texto"))})
    res.sort(key=lambda h: ({"inicial": 0, "maestro": 1}[h["fuente"]], h["nivel"]))
    return res


def prisa():
    txt = leer(SCRIPTS / "clases" / "prisa.lua")
    out = []
    for m in re.finditer(r'prisa\(\{ nombre = "([^"]+)", palabras = "([^"]+)"[^}]*?voc = \{([^}]*)\}', txt):
        out.append((lua_texto(m.group(1)), lua_texto(m.group(2)), m.group(3)))
    return out


# --- Dungeons ------------------------------------------------------------------------------------------------------

def campo(texto, clave, pat=r'"((?:[^"\\]|\\.)*)"'):
    m = re.search(r"\b" + clave + r"\s*=\s*" + pat, texto)
    return lua_texto(m.group(1)) if m else None


def dungeons(jefes_heroicos):
    out = []
    for did, region in DUNGEONS:
        f = SCRIPTS / did / f"{did}.lua"
        if not f.exists():
            continue
        txt = leer(f)
        m = re.search(r"^local FICHA = \{(.*?)^\}", txt, re.S | re.M)
        if not m:
            continue
        ficha = m.group(1)
        nombre = campo(ficha, "nombre")
        if nombre is None:
            mn = re.search(r'^local NOMBRE = "([^"]+)"', txt, re.M)
            nombre = lua_texto(mn.group(1)) if mn else did
        nivel = re.search(r"nivel = \{ (\d+), (\d+) \}", ficha)
        jefe = re.search(r'jefe = \{ "([^"]+)", \{[^}]*\}, "([^"]*)" \}', ficha)
        enc = re.search(r"encuentros = \{(.*?)\},\n", ficha, re.S)
        encuentros = [lua_texto(x) for x in re.findall(r'"([^"]+)"', enc.group(1))] if enc else []
        out.append({
            "id": did, "nombre": nombre, "region": region,
            "nivel": [int(nivel.group(1)), int(nivel.group(2))] if nivel else None,
            "jugadores": 4, "lema": campo(ficha, "lema") or "",
            "jefe": lua_texto(jefe.group(1)) if jefe else None,
            "mecanicas": lua_texto(jefe.group(2)) if jefe else "",
            "encuentros": encuentros,
            "jefes": jefes_heroicos.get(did, []),
            "heroica": did in jefes_heroicos,
        })
    return out


def heroicas():
    txt = leer(SCRIPTS / "heroicas" / "heroicas.lua")
    jefes = {}
    for m in re.finditer(r"^\t(\w+) = \{ vida = [\d.]+, danio = [\d.]+, jefes = \{(.*?)\} \},$", txt, re.M):
        lista = re.findall(r'\["([^"]+)"\] = \{ [\d.]+, [\d.]+, (\d) \}', m.group(2))
        jefes[m.group(1)] = [n for n, _ in sorted(lista, key=lambda x: int(x[1]))]
    nivel = int(re.search(r"H\.NIVEL = (\d+)", txt).group(1))
    indice = int(re.search(r"H\.INDICE = (\d+)", txt).group(1))
    horas = int(re.search(r"H\.BLOQUEO_S = (\d+) \* 3600", txt).group(1))
    emb = re.search(r"H\.EMBLEMAS = \{ jefe = (\d+), final = (\d+) \}", txt)
    vendedor = re.search(r'^local NOMBRE = "([^"]+)"', leer(SCRIPTS / "heroicas" / "vendedor.lua"), re.M)
    return jefes, {"nivel": nivel, "indice_equipo": indice, "bloqueo_horas": horas,
                   "emblemas_jefe": int(emb.group(1)), "emblemas_final": int(emb.group(2)),
                   "vendedor": vendedor.group(1) if vendedor else None}


def nombres_visibles():
    """server/scripts/nombres.lua: clave ASCII de monstruo o NPC (la del createMonsterType) -> nombre visible con tildes."""
    p = SCRIPTS / "nombres.lua"
    if not p.exists():
        return {}
    return {k: lua_texto(v) for k, v in re.findall(r'^\t\["([^"]+)"\] = "([^"]*)",', leer(p), re.M)}


# --- Monstruos -----------------------------------------------------------------------------------------------------

def monstruos(jefes):
    out = []
    archivos = [(p, MONSTRUOS_REGION.get(p.stem, p.stem), None) for p in sorted((SCRIPTS / "monstruos").glob("*.lua"))]
    nombres_dg = {d: n for d, n in DUNGEONS}
    for did, _ in DUNGEONS:
        p = SCRIPTS / did / "monstruos.lua"
        if p.exists():
            archivos.append((p, nombres_dg[did], did))
    vistos = set()
    for p, region, did in archivos:
        txt = leer(p)
        secciones = [(m.start(), m.group(1).strip()) for m in
                     re.finditer(r"^-- ([^\n]{3,130}?) -{6,}\s*$", txt, re.M)]
        trozos = list(re.finditer(r'\bnombre\s*=\s*"([^"]+)"', txt))
        for k, m in enumerate(trozos):
            fin = trozos[k + 1].start() if k + 1 < len(trozos) else len(txt)
            cuerpo = txt[m.start():fin]
            xp = re.search(r"\bexperiencia\s*=\s*(\d+)", cuerpo)
            vida = re.search(r"\bvida\s*=\s*(\d+)", cuerpo)
            if not (xp and vida):
                continue
            nombre = lua_texto(m.group(1))
            if (nombre, region) in vistos:
                continue
            vistos.add((nombre, region))
            zona = None
            for pos, s in secciones:
                if pos < m.start():
                    zona = s
            dg, mundo = did, False
            if zona:
                zona = re.sub(r"^Encuentro \d+:\s*", "", zona) if did else zona
                zona = re.sub(r"\s*\([^()]*\.lua[^()]*\)", "", zona).split(":")[0].strip()
                if zona.startswith("Dungeon de Gorruk"):
                    dg, zona = "gorruk", None
                elif zona.startswith("Jefe"):
                    mundo, zona = True, "Jefe de mundo"
                elif zona == "Decorado vivo":
                    zona = "Fauna"
            out.append({"nombre": nombre, "region": region, "dungeon": dg, "zona": zona,
                        "vida": int(vida.group(1)), "experiencia": int(xp.group(1)),
                        "jefe": nombre in jefes or mundo})
    return out


# --- Regiones ------------------------------------------------------------------------------------------------------

def regiones():
    zonas = leer(SCRIPTS / "zonas.lua")
    en_mapa = {lua_texto(n): (lua_texto(s), int(p)) for p, n, s in
               re.findall(r'\{ [\d, ]+?, (\d), "([^"]+)", "([^"]*)", \d \}', zonas)}
    biblia = leer(VAULT / "lore" / "biblia-del-mundo-valdren.md")
    filas = re.findall(r"^\| (\d+)–(\d+) \| \*\*([^*]+)\*\* — \w+ \| ([^|]+) \| ([^|]+) \| ([^|]+) \| ([^|]+) \|$", biblia, re.M)
    out = []
    for a, b, nombre, ambiente, cueva, dungeon, proposito in filas:
        nombre = nombre.strip()
        ambiente_txt, _, poblados = ambiente.partition(";")
        out.append({
            "nombre": nombre, "nivel": [int(a), int(b)], "ambiente": ambiente_txt.strip(),
            "poblados": poblados.strip(), "cueva": cueva.strip(),
            "dungeon": re.sub(r"\*\*", "", dungeon.strip()), "proposito": proposito.strip(),
            "en_mapa": nombre in en_mapa, "cueva_en_mapa": cueva.strip() in en_mapa,
            "lugares": sorted(n for n, (s, pr) in en_mapa.items() if s.startswith(nombre) and pr >= 2),
        })
    return out


# --- Oficios y clima (5-nov) -----------------------------------------------------------------------------------------
# Todo sale del código: crafteo/crafteo.lua (oficios, minijuegos, calidades), recoleccion/ (nodos y materiales) y
# clima.lua (tipos y efectos). La página solo pone las frases de unión.

def oficios():
    cr = leer(SCRIPTS / "crafteo" / "crafteo.lua")
    nombres = dict(re.findall(r'^\t(\w+) = \{ nombre = "([^"]+)", storage', cr, re.M))
    juegos = {k: (n, d.strip()) for k, n, d in re.findall(r"^--\s+(\w+) «([^»]+)»\s+(.+?);", cr, re.M) if k in nombres}
    nivel_max = int(re.search(r"local NIVEL_MAX = (\d+)", cr).group(1))
    calidades = [{"nombre": n, "nivel1": int(a), "nivel_max": int(b)} for n, a, b in
                 re.findall(r'\{ nombre = "([^"]+)", n1 = (\d+), n20 = (\d+), bono = \d+ \}', cr)]
    rc = leer(SCRIPTS / "recoleccion" / "recoleccion.lua")
    tipos = [{"clave": c, "material": m, "oficio": nombres.get(o, o)} for c, m, o in
             re.findall(r'clave = "(\w+)", material = \d+, nombre = "([^"]+)", oficio = "(\w+)"', rc)]
    extra = {lua_texto(n): int(v) for n, v in re.findall(r'\["([^"]+)"\] = (\d+)', re.search(r"R\.EXTRA = \{([^}]*)\}", rc).group(1))}
    regional = {}
    m = re.search(r'R\.REGIONAL = \{ \["([^"]+)"\] = \{(.*)\} \}', rc)
    if m:
        regional[lua_texto(m.group(1))] = [{"nodo": k, "material": lua_texto(n)} for k, n in re.findall(r'(\w+) = \{ \d+, "([^"]+)" \}', m.group(2))]
    espera, carga = map(int, re.search(r"local ESPERA, CARGA = (\d+), (\d+)", rc).groups())
    nodos = {}
    for f in sorted((SCRIPTS / "recoleccion").glob("nodos_*.lua")):
        t = leer(f)
        region = re.search(r"Nodos de recolección (?:del |de las |de la |de los |de )?(.+?) \(", t)
        nodos[region.group(1) if region else f.stem] = len(re.findall(r'^\t\{ "\w+", \d+', t, re.M))
    lista = []
    for k, n in nombres.items():
        j = juegos.get(k)
        lista.append({"clave": k, "nombre": n, "minijuego": j[0] if j else None,
                      "como": j[1] if j else None, "libre": k == "cocina"})
    return {"oficios": lista, "nivel_max": nivel_max, "calidades": calidades,
            "recoleccion": {"tipos": tipos, "extra": extra, "regional": regional, "espera_min": espera // 60,
                            "carga_s": carga // 1000, "nodos": nodos}}


def clima():
    t = leer(SCRIPTS / "clima.lua")
    tipos = [lua_texto(n) for n in re.findall(r'^\t\w+ = \{ nombre = "([^"]+)"', t, re.M)]
    efectos = [lua_texto(e.strip()) for e in re.findall(r"^--\s+· (.+?)[;.]?$", t.split("Clima = Clima")[0], re.M)]
    efectos = [re.sub(r"\s*\([^)]*[:/][^)]*\)", "", e) for e in efectos]   # fuera las notas de código «(a/b.lua)»
    return {"tipos": tipos, "efectos": efectos,
            "minutos": [int(x) for x in re.search(r"DUR_MIN, DUR_MAX = (\d+) \* 60, (\d+) \* 60", t).groups()]}


# --- Raids ---------------------------------------------------------------------------------------------------------

def raids():
    p = VAULT / "raids" / "plan-raids.md"
    if not p.exists():
        return []
    txt = leer(p)
    estado = re.search(r"Estado: \*\*([^*]+)\*\*", txt)
    out = []
    for num, nombre, tam, nivel, donde, jefes in re.findall(
            r"^\| (R\d) \| \*\*([^*]+)\*\*(?: \(propuesta\))? \| \*\*?(\d+)\*?\*? \| ([\d-]+) \| ([^|]+) \| (\d+) \|", txt, re.M):
        out.append({"id": num, "nombre": nombre, "jugadores": int(tam), "nivel": nivel, "donde": donde.strip(),
                    "jefes": int(jefes), "canon": num in ("R1", "R2")})
    return {"estado": estado.group(1) if estado else "solo diseño", "lista": out}


# --- Bestiario -----------------------------------------------------------------------------------------------------
# Lo que pinta el cliente (modules/game_avisos) en el aviso grande de cada tipo, y qué hacer cuando el propio aviso no lo
# dice. Solo los tipos de siempre (combate/avisos.lua, Avisos.TIPOS); los nuevos de cada jefe traen su instrucción.
AVISO_TITULO = {
    "MUEVETE": "¡MUÉVETE!", "SEPARENSE": "¡SEPÁRENSE!", "AGRUPENSE": "¡AGRÚPENSE!", "INTERRUMPE": "¡INTERRUMPE!",
    "DEFIENDETE": "¡DEFIÉNDETE!", "ESCONDETE": "¡ESCÓNDETE!", "AL_VERDE": "¡AL VERDE!", "TASACION": "TASACIÓN",
    "LIQUIDACION": "LIQUIDACIÓN", "ENFRIATE": "¡ENFRÍATE!", "AL_PILAR": "¡AL PILAR!", "LIBERALO": "¡LIBÉRALO!",
    "TU_RECIBO": "¡TU RECIBO!", "LAMPARAS": "¡LÁMPARAS!", "APAGUEN": "¡APAGUEN!", "CAMBIAN": "¡CAMBIAN!",
    "JUNTOS": "¡JUNTOS!", "TOCA": "¡TOCA!", "ESCUDO": "¡ESCUDO!", "PALANCAS": "¡PALANCAS!", "VOCES": "¡VOCES!",
    "LUZ": "¡LUZ!", "A_LA_LUZ": "¡A LA LUZ!", "LIBERA": "¡LIBERA!",
}
AVISO_CONTRA = {
    "MUEVETE": "Se marca el suelo: sal de la zona roja antes de que se llene.",
    "SEPARENSE": "Cada uno lleva su marca: sepárense para no sumar golpes.",
    "AGRUPENSE": "Júntense: el golpe se reparte entre los que están cerca.",
    "INTERRUMPE": "Está canalizando: córtalo antes de que se llene la barra.",
    "DEFIENDETE": "Golpe fuerte al marcado: defensa a tiempo o cura por delante.",
    "ESCONDETE": "Cúbrete detrás de algo sólido: lo que no te ve no te alcanza.",
}
# Los avisos del servidor a veces hablan de vosotros; la wiki, en español neutro.
NEUTRO = {"jurad": "juren", "matad": "maten", "matadlas": "mátenlas", "matadlo": "mátenlo", "matadla": "mátenla",
          "apagadlas": "apáguenlas", "repartíos": "repártanse", "bajad": "bajen", "sostened": "sostengan",
          "rompedlas": "rómpanlas", "matadlos": "mátenlos", "apagadla": "apáguenla", "usadla": "úsenla", "usadlos": "úsenlos", "id": "vayan"}
COLGANTES = {"a", "al", "de", "del", "hacia", "sobre", "junto", "en", "con", "y"}


def neutro(t):
    def f(m):
        w = m.group(0)
        r = NEUTRO.get(w.lower())
        if not r:
            return w
        return r[0].upper() + r[1:] if w[0].isupper() else r
    return re.sub(r"\b[\wáéíóúñ]+\b", f, t)


def punto(t):
    t = t.strip().replace(" — ", ": ").replace("—", ", ")  # sin rayas largas en la web
    return t if not t or t[-1] in ".!?»…" or t.endswith(".»") else t.rstrip(".;,") + "."


def mayus(t):
    return t[0:1].upper() + t[1:] if t else t


def cabecera_lua(txt):
    out = []
    for l in txt.split("\n"):
        if not l.startswith("--"):
            break
        out.append(l)
    return out


def bloques_recorrido(txt):
    """«--   1. z7 · …» y sus líneas de continuación (cabecera de cada dungeon): un texto por sección."""
    bloques, actual = {}, None
    for l in cabecera_lua(txt):
        m = re.match(r"^--\s{2,}(\d)\. (.*)$", l)
        if m:
            actual = int(m.group(1))
            bloques[actual] = m.group(2).strip()
        elif actual and re.match(r"^--\s{4,}\S", l):
            bloques[actual] += " " + l[2:].strip()
        else:
            actual = None
    return bloques


def dos_puntos_libres(t, desde):
    """Primer «:» fuera de paréntesis a partir de `desde`."""
    prof = 0
    for i in range(desde, len(t)):
        c = t[i]
        if c == "(":
            prof += 1
        elif c == ")":
            prof = max(0, prof - 1)
        elif c == ":" and prof == 0:
            return i
    return -1


def texto_jefe(bloque, orden, nombres):
    """La pelea de un jefe tal como la cuenta la cabecera: de «J1 Nombre…:» hasta «Al morir»."""
    i = bloque.find(f"J{orden} ")
    if i < 0:
        for n in nombres:
            i = bloque.find(n)
            if i >= 0:
                break
    if i < 0:
        return "", None
    resto = bloque[i:]
    corte = re.search(r"\s(?:Al morir|\[)", resto)
    cuerpo = resto[:corte.start()] if corte else resto
    c = dos_puntos_libres(cuerpo, 0)
    lugar = None
    if c >= 0:
        t = cuerpo[c + 1:]
        m = re.search(r" en (?:su |el |la |los |las )?((?:[A-ZÁÉÍÓÚ]|fosa|isla)[^(:]*?)(?:\s*\([^)]*\))?$", cuerpo[:c])
        lugar = mayus(m.group(1).strip()) if m else None
    else:  # «J3 Rey Hueco (las tres fases de siempre: A; B; C).»
        m = re.search(r"\(([^()]*)\)", cuerpo)
        t = m.group(1) if m else ""
        t = re.sub(r"^[^:]*:\s*", "", t)
    t = re.sub(r"\s*\([^()]*presenta[^()]*\)", "", t)  # notas de diseño («presenta el Golpe del Monarca»)
    t = re.sub(r"\s*→[^)]*$", "", t)
    return t.strip().rstrip(".").strip(), lugar


FASE = re.compile(r"(?:^|(?<=[.;!] ))(?=(?:[Ff]ase \d|Transición|Al \d+ %|Bajo (?:el )?\d+ %|Bajo el \d+ %))")


def fases_de(t):
    """Parte el texto de la pelea en fases: «Fase 2 (65-30 %): …», «Al 50 %: …», «Transición (3 s, inmune): …»."""
    if not t:
        return []
    t = re.sub(r",? y,? al (\d+) %(?: y al (\d+) %)?,\s*",
               lambda m: ". Al " + m.group(1) + " %" + (" y al " + m.group(2) + " %" if m.group(2) else "") + ": ", t)
    t = re.sub(r";\s*al (\d+) %:?\s*", r". Al \1 %: ", t)
    t = re.sub(r";\s*bajo el (\d+) %:?\s*", r". Bajo el \1 %: ", t)
    if ";" in t and "fase" not in t.lower() and t.count(";") >= 2 and len(t) < 160:  # «Golpe y Mazazo; Grito…; Furia…»
        partes = [p.strip() for p in t.split(";")]
        return [{"titulo": f"Fase {k + 1}", "texto": punto(mayus(p))} for k, p in enumerate(partes)]
    out = []
    for trozo in [x.strip() for x in FASE.split(t) if x.strip()]:
        m = re.match(r"^([Ff]ase \d(?: \([^)]*\))?|Transición(?: \([^)]*\))?|Al \d+ %(?: y al \d+ %)?(?: \([^)]*\))?|Bajo (?:el )?\d+ %)[:,]?\s*(.*)$", trozo, re.S)
        if m:
            titulo, texto = mayus(m.group(1)), m.group(2)
        else:
            titulo, texto = ("Desde el primer golpe" if not out else "Después"), trozo
        texto = mayus(texto.strip().rstrip(".;").strip())
        if texto:
            out.append({"titulo": titulo, "texto": punto(texto)})
        if titulo.startswith("Transición") and re.fullmatch(r"¡[^!]+!\.?", texto or ""):
            out[-1]["texto"] = "Se vuelve inmune un momento y en pantalla aparece " + texto.rstrip(".")
        elif not texto and titulo.startswith("Transición"):
            out.append({"titulo": titulo, "texto": "El jefe se vuelve inmune un momento: prepárense para lo que viene."})
    return out


def secciones_codigo(txt):
    """Trozos de código «-- J1 · Nombre (lugar) ----» hasta la siguiente sección: { orden: (lugar, texto) }."""
    out = {}
    marcas = list(re.finditer(r"^-- (?:── )?(?:J(\d) · )?([^\n]*?)\s*[─-]{6,}\s*$", txt, re.M))
    for k, m in enumerate(marcas):
        if not m.group(1):
            continue
        fin = marcas[k + 1].start() if k + 1 < len(marcas) else len(txt)
        lugar = re.search(r"\(([^)]*)\)\s*$", m.group(2))
        out[int(m.group(1))] = (mayus(lugar.group(1)) if lugar and not lugar.group(1).startswith("la de") else None,
                                txt[m.start():fin])
    return out


def avisos_de(codigo):
    """Avisos.anunciar/zona/temporizador con su tipo (tipo("NUEVO", "VIEJO") → el nuevo) y su primer texto literal."""
    out = []
    for m in re.finditer(r"Avisos\.(?:anunciar|zona|temporizador)\(\{([^\n]*)", codigo):
        c = m.group(1)
        tp = re.search(r'tipo = (?:tipo\()?"(\w+)"', c)
        hb = re.search(r'habilidad = "((?:[^"\\]|\\.)*)"', c)
        out.append((tp.group(1) if tp else None, lua_texto(hb.group(1)) if hb else None))
    return out


def aviso_jugador(tipo, texto):
    """(tipo, texto del aviso) → { titulo, habilidad, consejo } en lenguaje de jugador."""
    habilidad, consejo = None, None
    if texto:
        colgante = texto.endswith(" ")
        t = neutro(texto.strip())
        m = re.match(r"^(¡?[^:!]+?!?)(?::\s*|!\s+)(.*)$", t)
        if m:
            habilidad, consejo = m.group(1).strip("¡! "), m.group(2).strip()
        elif len(t.split()) >= 5:  # «¡Vuelve a encender el candelabro!»: es la instrucción, no el nombre
            consejo = t.strip("¡! ")
        else:
            habilidad = t.strip("¡! ")
        if colgante:  # «Burbuja de vidrio hacia » .. nombre: se queda lo que se entiende solo
            if consejo:
                consejo = None
            else:
                palabras = habilidad.split()
                while palabras and palabras[-1].lower() in COLGANTES:
                    palabras.pop()
                habilidad = " ".join(palabras)
        if consejo:
            consejo = punto(mayus(consejo))
    if not consejo:
        consejo = AVISO_CONTRA.get(tipo)
    return {"tipo": tipo, "titulo": AVISO_TITULO.get(tipo, (tipo or "").replace("_", " ")),
            "habilidad": habilidad or None, "consejo": consejo}


def habilidades_hab(codigo):
    """Tablas HAB.x = { -- Nombre: qué hace (la máquina de estados del Rey Hueco)."""
    out = []
    for m in re.finditer(r"^HAB\.\w+ = \{ -- ([^\n]+)\n\s*nombre = \"([^\"]+)\"(?:, tipo = \"(\w+)\")?", codigo, re.M):
        com = m.group(1)
        texto = com.split(":", 1)[1].strip() if ":" in com else ""
        out.append({"nombre": lua_texto(m.group(2)), "tipo": m.group(3), "texto": punto(mayus(neutro(texto)))})
    return out


def elite_info():
    txt = leer(SCRIPTS / "dungeon_elite.lua")
    habil = {}
    for l in cabecera_lua(txt):
        m = re.match(r"^--\s{5,}(cuerpo|distancia|sanador|bestia)\s+([^:]+):\s*(.+)$", l)
        if m:
            t = m.group(3).strip()
            t = re.sub(r"\(aviso (\w+) a su objetivo\)", lambda x: "(su objetivo ve ¡" + x.group(1) + "!)", t)
            habil[m.group(1)] = {"nombre": m.group(2).strip(), "texto": mayus(t).rstrip(".") + "."}
    tipos = {}
    for k, v, com in re.findall(r'\["([^"]+)"\] = "(\w+)",?(?: -- ([^\n]*))?', re.search(r"E\.TIPOS = \{(.*?)\n\}", txt, re.S).group(1)):
        tipos[k] = (v, re.sub(r"^[\w/]+\.lua:\s*", "", com or "").strip())
    bal = leer(SCRIPTS / "dungeon_balance.lua")
    general = re.search(r"DB\.ELITE = \{ vida = ([\d.]+), danio = ([\d.]+) \}", bal)
    por = {d: (float(v), float(x)) for d, v, x in re.findall(r"^\t(\w+) = \{[^\n]*elite = \{ vida = ([\d.]+), danio = ([\d.]+) \}", bal, re.M)}
    return habil, tipos, (float(general.group(1)), float(general.group(2))), por


def fichas_monstruo():
    """Clave ASCII → { vida, distancia } de todas las definiciones (monstruos/*.lua y <dungeon>/monstruos.lua)."""
    out = {}
    archivos = sorted((SCRIPTS / "monstruos").glob("*.lua")) + [SCRIPTS / d / "monstruos.lua" for d, _ in DUNGEONS]
    for p in archivos:
        if not p.exists():
            continue
        txt = leer(p)
        trozos = list(re.finditer(r'\bnombre\s*=\s*"([^"]+)"', txt))
        for k, m in enumerate(trozos):
            cuerpo = txt[m.start():trozos[k + 1].start() if k + 1 < len(trozos) else len(txt)]
            vida = re.search(r"\bvida\s*=\s*(\d+)", cuerpo)
            if not vida:
                continue
            dist = re.search(r"\bdistancia\s*=\s*(\d+)", cuerpo)
            out.setdefault(m.group(1), {"vida": int(vida.group(1)), "distancia": int(dist.group(1)) if dist else 1})
    return out


def mecanicas_heroicas():
    txt = leer(SCRIPTS / "heroicas" / "mecanicas.lua")
    cfg = {}
    for t, cuerpo in re.findall(r"^\t(\w+) = \{ ([^\n]*) \},$", re.search(r"H\.MEC_TIPOS = \{(.*?)\n\}", txt, re.S).group(1), re.M):
        cfg[t] = dict(re.findall(r"(\w+) = ([\d.]+)", cuerpo))
    textos, actual = {}, None
    for l in cabecera_lua(txt):
        m = re.match(r"^--\s{3}(\w+)\s{2,}(.+)$", l)
        if m and m.group(1) in cfg:
            actual = m.group(1)
            textos[actual] = m.group(2).strip()
        elif actual and re.match(r"^--\s{8,}\S", l):
            textos[actual] += " " + l[2:].strip()
        else:
            actual = None
    for t, x in textos.items():  # «cada N s», «pct %», «los N s» → los números de H.MEC_TIPOS
        c = cfg[t]
        x = x.replace("cada N s", f"cada {int(float(c.get('cada', 0)) / 1000)} s").replace("pct %", f"{c.get('pct', '')} %")
        x = x.replace("a los N s", f"a los {c.get('s', '')} s").replace("1-2 jugadores", "uno o dos jugadores")
        x = re.sub(r"\(\d+ con 2 jugadores\)", "", x)
        x = x.replace("pct % de la vida máxima", f"{c.get('pct', '')} % de la vida máxima")
        textos[t] = mayus(x.strip()).rstrip(".") + "."
    ayudantes = {}
    for nombre, params, cuerpo in re.findall(r"local function (\w+)\(([^)]*)\) return \{(.*?)\} end", txt):
        ps = [p.strip() for p in params.split(",")]
        ayudantes[nombre] = [(t, ps.index(v)) for t, v in re.findall(r'\{ "(\w+)", (\w+) \}', cuerpo)]
    jefes = {}
    bloque = re.search(r"H\.MECANICAS = \{(.*?)\n\}", txt, re.S).group(1)
    for jefe, resto in re.findall(r'^\t\["([^"]+)"\] = (.*),$', bloque, re.M):
        m = re.match(r"(\w+)\((.*)\)$", resto)
        if m and m.group(1) in ayudantes:
            args = re.findall(r'"([^"]*)"', m.group(2))
            jefes[jefe] = [(t, lua_texto(args[i])) for t, i in ayudantes[m.group(1)]]
        else:
            jefes[jefe] = [(t, lua_texto(n)) for t, n in re.findall(r'\{ "(\w+)", "([^"]*)" \}', resto)]
    return jefes, textos


def raids_bestiario(lista_raids):
    p = VAULT / "raids" / "plan-raids.md"
    txt = leer(p) if p.exists() else ""
    out = []
    for r in lista_raids:
        if not r.get("canon"):
            continue
        sec = re.search(r"^### 1\.\d " + r["id"] + r" · [^\n]*\((\d+) jugadores, (\d+) jefes, ~([\d-]+) min\)\n(.*?)(?=^### |\Z)", txt, re.S | re.M)
        cuerpo = sec.group(4) if sec else ""
        tema = re.search(r"Tema: \*\*([^*]+)\*\*", cuerpo)
        filas = re.findall(r"^\| \*\*\d · ([^*]+)\*\*[^|]*\|([^|]*)\|", cuerpo, re.M)
        visibles = SECRETOS["raid_jefes_visibles"].get(r["id"], 0)
        jefes = []
        for k, (nombre, segunda) in enumerate(filas):
            if k < visibles:
                pista = re.search(r"«([^»]+)»", segunda)
                jefes.append({"nombre": nombre.strip(), "pista": pista.group(1) if pista else None})
            else:
                jefes.append({"secreto": True, "final": k == len(filas) - 1})
        out.append({"id": r["id"].lower(), "nombre": r["nombre"], "jugadores": r["jugadores"], "nivel": r["nivel"],
                    "donde": re.split(r"(?<=\.)\s", r["donde"])[0], "duracion": sec.group(3) if sec else None,
                    "tema": tema.group(1).replace("tiles", "casillas") if tema else None, "jefes": jefes})
    # La raid final de la expansión: solo la plantilla del cliente (modules/game_raid, «propuesta de diseño»)
    g = RAIZ / "client" / "otclient" / "modules" / "game_raid" / "game_raid.lua"
    if g.exists():
        t = g.read_bytes().decode("cp1252", errors="replace")
        nombre = re.search(r"nombre = '([^']+)'", t)
        alas = re.findall(r"^\s*\{ '([^']+)', \{ (.*?) \} \},$", t, re.M)
        tam = re.search(r"(\d+ o \d+) aventureros", t)
        visibles = SECRETOS["raid_jefes_visibles"].get("ciudadela", 0)
        n = 0
        lista = []
        for ala, js in alas:
            jj = []
            for jn in re.findall(r"\{ '([^']+)', (?:true|false) \}", js):
                jj.append({"nombre": jn} if n < visibles else {"secreto": True})
                n += 1
            lista.append({"nombre": ala, "jefes": jj})
        if nombre:
            out.append({"id": "ciudadela", "nombre": nombre.group(1), "jugadores": tam.group(1) if tam else None, "nivel": "100",
                        "donde": "Más allá del Umbral de Brasa: el cierre de la expansión.", "duracion": None, "tema": None,
                        "alas": lista, "jefes": [j for a in lista for j in a["jefes"]]})
    return out


def bestiario(dg, mons, ver, heroica_jefes, lista_raids):
    habil, tipos, elite_gen, elite_por = elite_info()
    fichas = fichas_monstruo()
    mec_jefes, mec_textos = mecanicas_heroicas()
    vida_vis = {}
    for m in mons:
        vida_vis.setdefault((m["dungeon"], m["nombre"]), m["vida"])
    salida = []
    for d in dg:
        did = d["id"]
        txt = leer(SCRIPTS / did / f"{did}.lua")
        plano = leer(SCRIPTS / did / "plano.lua") if (SCRIPTS / did / "plano.lua").exists() else ""
        ev, ed = elite_por.get(did, elite_gen)
        elites, vistos = [], set()
        for clave in re.findall(r'\bm = "([^"]+)"', plano):
            if clave in vistos:
                continue
            vistos.add(clave)
            f = fichas.get(clave, {"vida": 0, "distancia": 1})
            tipo, nota = tipos.get(clave, ("distancia" if f["distancia"] > 1 else "cuerpo", ""))
            elites.append({"nombre": ver.get(clave, clave), "tipo": tipo,
                           "propia": mayus(nota) if tipo == "ninguna" and nota else None,
                           "vida": int(round(f["vida"] * ev))})
        bloques = bloques_recorrido(txt)
        codigo = secciones_codigo(txt)
        dentro = "".join(c for _, c in codigo.values())
        camino = []
        for tp, hb in avisos_de(txt.replace(dentro, "")):
            if hb and tp:
                a = aviso_jugador(tp, hb)
                if a["habilidad"] and a not in camino:
                    camino.append(a)
        textos_jefes = " ".join(bloques.values()).lower()
        quedan = []
        for a in camino:
            palabras = [w for w in re.findall(r"[\wáéíóúñ]+", (a["habilidad"] or "").lower()) if len(w) >= 5]
            dueño = next((e for e in elites if any(w in e["nombre"].lower() for w in palabras)), None)
            if dueño and not dueño["propia"]:
                dueño["propia"] = a["habilidad"] + ": " + (a["consejo"] or "").rstrip(".").lower() + "."
                dueño["aviso"] = a["titulo"]
            elif not any(w in textos_jefes for w in palabras):
                quedan.append(a)
        camino = quedan
        jefes = []
        claves = heroica_jefes.get(did, [])
        for k, clave in enumerate(claves, start=1):
            nombre = ver.get(clave, clave)
            final = k == len(claves)
            lugar, cod = codigo.get(k, (None, ""))
            nombres = [nombre, re.sub(r"^(El|La) ", "", nombre), clave]
            texto, lugar2 = texto_jefe(bloques.get(k, ""), k, nombres)
            fases = fases_de(texto)
            lugar = lugar or lugar2
            hab = habilidades_hab(cod)
            avisos = []
            for tp, hb in avisos_de(cod):
                if tp in (None, "PELIGRO", "SEGURO"):
                    continue
                a = aviso_jugador(tp, hb)
                if not (a["habilidad"] or a["consejo"]):
                    continue
                if not a["habilidad"] and (hab or any(x["tipo"] == tp for x in avisos)):
                    continue  # el mismo aviso sin nombre: ya lo cuentan las habilidades o el aviso con nombre
                if a not in avisos:
                    avisos.append(a)
            oculto = None
            if nombre in SECRETOS["jefes_enteros"]:
                fases, hab, avisos = [{"titulo": "Todo", "secreto": True}], [], []
            elif final and SECRETOS["ultima_fase_jefe_final"] and len(fases) > 1:
                oculto = fases[-1]["texto"].lower()
                fases[-1] = {"titulo": fases[-1]["titulo"], "secreto": True}
                def sale(n):  # la habilidad se nombra en la fase que se guarda
                    return bool(n) and n.lower().split()[0] in oculto
                hab = [h for h in hab if not sale(h["nombre"])]
                avisos = [a for a in avisos if not sale(a["habilidad"])]
            heroica = []
            for t, n in mec_jefes.get(clave, []):
                x = {"nombre": n}  # el tipo (zonas, pulso…) ya dice lo que hace: solo sale si se cuenta el efecto
                if not SECRETOS["heroica_efectos"] and nombre not in SECRETOS["jefes_enteros"]:
                    x.update({"tipo": t, "texto": mec_textos.get(t)})
                if nombre in SECRETOS["jefes_enteros"]:
                    x = {"secreto": True}
                heroica.append(x)
            jefes.append({"orden": k, "nombre": nombre, "final": final, "lugar": lugar,
                          "vida": vida_vis.get((did, nombre)), "fases": fases, "habilidades": hab,
                          "avisos": avisos, "heroica": heroica, "secreto": nombre in SECRETOS["jefes_enteros"]})
        salida.append({"id": did, "elite": {"vida": ev, "danio": ed}, "elites": elites, "camino": camino, "jefes": jefes})
    return {"_secretos": "scripts/generar-wiki.py, SECRETOS", "elite_habilidades": habil,
            "heroica_secreta": bool(SECRETOS["heroica_efectos"]),
            "dungeons": salida, "raids": raids_bestiario(lista_raids)}


def talentos():
    """Ramas de cada clase desde talentos/datos.lua (Talentos.JSON.<clase>, el mismo JSON que recibe el cliente)."""
    txt = leer(SCRIPTS / "talentos" / "datos.lua")
    nivel_espec = int(re.search(r"Talentos\.NIVEL_ESPEC = (\d+)", leer(SCRIPTS / "talentos" / "talentos.lua")).group(1))
    out = {}
    for m in re.finditer(r'^Talentos\.JSON\.(\w+) = "(.*)"\s*$', txt, re.M):
        crudo = re.sub(r"\\(\d{1,3})", lambda x: bytes([int(x.group(1))]).decode("cp1252"), m.group(2))
        ramas = json.loads(crudo.replace('\\"', '"').replace("\\\\", "\\"))
        lista = []
        for r in ramas:
            f = r["firma"]
            # talentos.lua: 1 punto a nivel 10 y 1 más cada 2 niveles; la fila f pide 5*(f-1) puntos en filas anteriores.
            activas = [{"nombre": t["nombre"], "fila": t["fila"], "nivel": nivel_espec + 10 * (t["fila"] - 1),
                        "mana": t["activa"].get("mana"), "espera": t["activa"].get("espera_s"),
                        "texto": t["activa"].get("efecto", "")} for t in r["talentos"] if t.get("activa")]
            lista.append({"nombre": r["nombre"], "rol": r["rol"], "lema": r["lema"],
                          "firma": {"nombre": f["nombre"], "palabras": f.get("palabras", ""), "mana": f["mana"],
                                    "espera": f["espera_s"], "texto": f.get("efecto", "")},
                          "activas": activas, "talentos": len(r["talentos"])})
        out[m.group(1)] = lista
    return out, nivel_espec


# La web la lee gente de nivel 1: nada de «La verdad secreta» (Biblia §3) ni de lo que se descubre a nivel 50+.
# El juego sí lo cuenta en su momento (misiones, NPC, jefes); aquí se cambia por una frase vaga.
SPOILERS = [
    ("Aquí se votó la Noche de las Cenizas. ", ""),
    ("Conseguir mapas que demuestran la existencia de nueve faros.", "Conseguir mapas de los faros perdidos."),
    ("Recuperar pruebas sobre memoria y el Rey Hueco.", "Recuperar pruebas sobre el Rey Hueco."),
    (", la cámara donde se hizo el primer sacrificio", ""),
    (" Una manifestación del Pozo, no el Pozo entero.", ""),
    ("deuda de memoria, refugios", "refugios"),
    ("custodio del primer sacrificio", "custodio del faro"),
    # no es spoiler: el juego llama «Arrabal del Molino» a la zona (zonas.lua) y la Biblia aún dice «Aldea»
    ("Aldea del Molino", "Arrabal del Molino"),
]


def sin_spoilers(texto):
    for a, b in SPOILERS:
        texto = texto.replace(a, b)
    return texto


def main():
    jefes_h, heroica = heroicas()
    jefes = {j for l in jefes_h.values() for j in l}
    dg = dungeons(jefes_h)
    jefes |= {d["jefe"] for d in dg if d["jefe"]}
    ramas, nivel_espec = talentos()
    for k, l in ramas.items():
        RAMAS[k] = [r["nombre"] for r in l]
    clases = []
    for clave, archivo, voc, nombre in CLASES:
        primera = leer(SCRIPTS / "clases" / archivo).split("\n", 1)[0]
        resumen = re.sub(r"^--\s*[^:]+:\s*", "", primera).split(" (Biblia")[0].strip()
        clases.append({"clave": clave, "nombre": nombre, "vocacion": voc, "resumen": resumen,
                       "ramas": ramas.get(clave, []), "nivel_rama": nivel_espec,
                       "hechizos": [h for h in (hechizos_bardo() if clave == "bardo" else hechizos_gunslinger() if clave == "gunslinger" else hechizos_de(archivo, clave)) if h["fuente"] != "talento"
                                    and h["nombre"] not in {r["firma"]["nombre"] for r in ramas.get(clave, [])}
                                    and h["nombre"] not in {a["nombre"] for r in ramas.get(clave, []) for a in r["activas"]}]})
    # los Lua registran los monstruos con su clave ASCII («Capitan Osario»); la wiki muestra el nombre visible
    ver = nombres_visibles()
    mons = monstruos(jefes)
    for m in mons:
        m["nombre"] = ver.get(m["nombre"], m["nombre"])
    for d in dg:
        d["jefe"] = ver.get(d["jefe"], d["jefe"]) if d["jefe"] else d["jefe"]
        d["jefes"] = [ver.get(j, j) for j in d["jefes"]]
    datos = {
        "_doc": "GENERADO por scripts/generar-wiki.py desde server/scripts y el vault: no editar a mano.",
        "clases": clases, "prisa": [{"nombre": n, "palabras": w, "clases": re.findall(r'"(\w+)"', v)} for n, w, v in prisa()],
        "dungeons": dg, "heroica": heroica, "monstruos": mons,
        "regiones": regiones(), "raids": raids(), "oficios": oficios(), "clima": clima(),
    }
    datos["bestiario"] = bestiario(dg, mons, ver, jefes_h, datos["raids"].get("lista", []))
    SALIDA.write_text(sin_spoilers(json.dumps(datos, ensure_ascii=False, indent=1)) + "\n", encoding="utf-8")
    n = sum(len(c["hechizos"]) for c in clases)
    print(f"{SALIDA.relative_to(RAIZ)}: {len(clases)} clases, {n} hechizos, {len(dg)} dungeons, "
          f"{len(datos['monstruos'])} monstruos, {len(datos['regiones'])} regiones, {len(datos['raids'].get('lista', []))} raids")


if __name__ == "__main__":
    sys.exit(main())
