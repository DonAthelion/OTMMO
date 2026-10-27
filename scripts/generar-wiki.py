#!/usr/bin/env python3
"""
Genera web/portada/plugin/otmmo/wiki.json (la wiki de la portada) desde los datos REALES del juego:

  clases y hechizos   server/scripts/clases/*.lua (spell:name/level/mana/cooldown y las tablas reg*(spell, {...}))
  dungeons            FICHA de cada dungeon (server/scripts/<id>/<id>.lua) + heroicas/heroicas.lua
  monstruos           definir({...}) de server/scripts/monstruos/*.lua y <dungeon>/monstruos.lua
  regiones            server/scripts/zonas.lua (lo que está en el mapa) + tabla §6 de la Biblia del mundo (vault)
  raids               vault OT-MMO/raids/plan-raids.md (solo diseño: se marcan como «en diseño»)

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
        "regiones": regiones(), "raids": raids(),
    }
    SALIDA.write_text(json.dumps(datos, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    n = sum(len(c["hechizos"]) for c in clases)
    print(f"{SALIDA.relative_to(RAIZ)}: {len(clases)} clases, {n} hechizos, {len(dg)} dungeons, "
          f"{len(datos['monstruos'])} monstruos, {len(datos['regiones'])} regiones, {len(datos['raids'].get('lista', []))} raids")


if __name__ == "__main__":
    sys.exit(main())
