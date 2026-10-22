#!/usr/bin/env python3
"""Genera el catálogo navegable del OpenTibia Sprite Pack (OTSP, CC-BY 4.0) para el panel.

Lee SOLO datos del pack (no ejecuta nada de dentro): client_files/otsp.{dat,spr,otfi}, server_files/items.{otb,xml},
rme_files/{tilesets,creatures}.xml y las láminas de sprites_by_author/*.png (para atribuir autor por coincidencia exacta
de píxeles). Escribe en la carpeta de salida:
  catalogo.json      lista de cosas (ítems, criaturas, efectos, misiles) con id, nombre, categoría, tamaño, autor(es)
  t/<tipo>-<id>.png  tira horizontal con los cuadros de animación (o un solo cuadro)
  autores/<n>.png    copia de cada lámina de autor (para la ficha de crédito)

Uso (siempre con -I y desde fuera del pack, que es dato no confiable):
  python3 -I tools/sprites/otsp_catalogo.py /root/proyectos/ot-mmo-externos/opentibia_sprite_pack /var/lib/otmmo-panel/sprites-otsp
Requiere Pillow. Es determinista: la misma entrada da los mismos archivos.
"""
import hashlib
import json
import os
import re
import shutil
import struct
import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict

from PIL import Image

T = 32  # lado de un sprite


# ---------- .spr (extended, sin transparencia: píxeles RGB, RLE) ----------
def leer_spr(ruta, extended=True, transparencia=False):
    d = open(ruta, "rb").read()
    firma = struct.unpack_from("<I", d, 0)[0]
    if extended:
        n = struct.unpack_from("<I", d, 4)[0]
        off0 = 8
    else:
        n = struct.unpack_from("<H", d, 4)[0]
        off0 = 6
    offs = struct.unpack_from("<%dI" % n, d, off0)
    bpp = 4 if transparencia else 3
    cache = {}

    def sprite(i):
        """RGBA bytes (32x32) del sprite i (1..n); None si vacío."""
        if i in cache:
            return cache[i]
        if i <= 0 or i > n or offs[i - 1] == 0:
            cache[i] = None
            return None
        p = offs[i - 1] + 3  # se salta el color clave
        tam = struct.unpack_from("<H", d, p)[0]
        p += 2
        fin = p + tam
        px = bytearray(T * T * 4)
        k = 0
        while p < fin and k < T * T:
            transp, col = struct.unpack_from("<HH", d, p)
            p += 4
            k += transp
            for _ in range(col):
                if k >= T * T:
                    break
                r, g, b = d[p], d[p + 1], d[p + 2]
                a = d[p + 3] if bpp == 4 else 255
                p += bpp
                px[k * 4:k * 4 + 4] = bytes((r, g, b, a))
                k += 1
        res = bytes(px) if any(px[3::4]) else None
        cache[i] = res
        return res

    return firma, n, sprite


# ---------- .dat 10.41 (flags de la familia 10.10+) ----------
# bytes extra que lleva cada flag
EXTRA = {0: 2, 8: 2, 9: 2, 22: 4, 25: 4, 26: 2, 29: 2, 30: 2, 33: 2, 35: 2}
NOMBRE_FLAG = {0: "suelo", 1: "borde", 2: "abajo", 3: "arriba", 4: "contenedor", 5: "apilable", 6: "uso forzado",
               7: "multiuso", 8: "escribible", 9: "escribible una vez", 10: "recipiente de líquido", 11: "salpicadura",
               12: "no caminable", 13: "no movible", 14: "bloquea proyectiles", 15: "no transitable",
               17: "se recoge", 18: "colgable", 19: "vertical", 20: "horizontal", 21: "rotable", 22: "luz",
               25: "desplazado", 26: "elevación", 27: "yaciente", 28: "animación continua", 31: "suelo completo",
               32: "sin mirar", 33: "ropa", 34: "mercado", 36: "envolvible", 38: "efecto superior"}


def leer_dat(ruta, extended=True, duraciones=False, grupos=False):
    d = open(ruta, "rb").read()
    p = 0
    firma, ni, no, ne, nm = struct.unpack_from("<IHHHH", d, p)
    p += 12
    cosas = []
    rangos = [("item", 100, ni), ("criatura", 1, no), ("efecto", 1, ne), ("misil", 1, nm)]
    for tipo, desde, hasta in rangos:
        for cid in range(desde, hasta + 1):
            flags = {}
            while True:
                f = d[p]
                p += 1
                if f == 0xFF:
                    break
                val = None
                if f == 34:  # mercado: cat, tradeAs, showAs, nombre, vocación, nivel
                    cat, ta, sa, ln = struct.unpack_from("<HHHH", d, p)
                    p += 8
                    nombre = d[p:p + ln].decode("latin-1")
                    p += ln + 4
                    val = {"cat": cat, "nombre": nombre}
                elif f in EXTRA:
                    val = d[p:p + EXTRA[f]]
                    p += EXTRA[f]
                elif f == 0xFE:
                    pass
                elif f > 38:
                    raise ValueError("flag desconocido %d en %s %d (pos %d)" % (f, tipo, cid, p))
                flags[f] = val
            ngrupos = 1
            if grupos and tipo == "criatura":
                ngrupos = d[p]
                p += 1
            gs = []
            for _ in range(ngrupos):
                if grupos and tipo == "criatura":
                    p += 1  # tipo de grupo
                w, h = d[p], d[p + 1]
                p += 2
                if w > 1 or h > 1:
                    p += 1  # exact size
                layers, px, py, pz, frames = d[p:p + 5]
                p += 5
                if duraciones and frames > 1:
                    p += 6 + 8 * frames
                total = w * h * layers * px * py * pz * frames
                fmt = "<%d%s" % (total, "I" if extended else "H")
                ids = struct.unpack_from(fmt, d, p)
                p += total * (4 if extended else 2)
                gs.append(dict(w=w, h=h, layers=layers, px=px, py=py, pz=pz, frames=frames, ids=ids))
            cosas.append(dict(tipo=tipo, cid=cid, flags=flags, g=gs[0]))
    if p != len(d):
        raise ValueError("el .dat no se consumió entero: %d de %d" % (p, len(d)))
    return firma, cosas


def indice(g, frame, z, y, x, layer, hy, wx):
    return ((((((frame * g["pz"] + z) * g["py"] + y) * g["px"] + x) * g["layers"] + layer) * g["h"] + hy) * g["w"] + wx)


def componer(g, spr, frame, x=0, y=0, z=0):
    img = Image.new("RGBA", (g["w"] * T, g["h"] * T), (0, 0, 0, 0))
    usados = []
    for hy in range(g["h"]):
        for wx in range(g["w"]):
            sid = g["ids"][indice(g, frame, z, y, x, 0, hy, wx)]
            px = spr(sid)
            if px is None:
                continue
            usados.append(sid)
            s = Image.frombytes("RGBA", (T, T), px)
            img.alpha_composite(s, ((g["w"] - 1 - wx) * T, (g["h"] - 1 - hy) * T))
    return img, usados


# ---------- items.otb: id de servidor -> id de cliente ----------
def leer_otb(ruta):
    d = open(ruta, "rb").read()
    # quita escapes 0xFD y recorre nodos 0xFE ... 0xFF
    mapa = {}
    i = 4
    pila = []
    buf = None
    while i < len(d):
        b = d[i]
        if b == 0xFD:
            buf.append(d[i + 1])
            i += 2
            continue
        if b == 0xFE:
            if buf is not None:
                pila.append(buf)
            buf = bytearray()
            i += 1
            continue
        if b == 0xFF:
            if len(pila) >= 1:  # nodo hijo de la raíz = ítem
                n = bytes(buf)
                q = 5  # grupo + flags
                sid = cid = None
                while q + 3 <= len(n):
                    at = n[q]
                    ln = struct.unpack_from("<H", n, q + 1)[0]
                    v = n[q + 3:q + 3 + ln]
                    if at == 0x10:
                        sid = struct.unpack("<H", v[:2])[0]
                    elif at == 0x11:
                        cid = struct.unpack("<H", v[:2])[0]
                    q += 3 + ln
                if sid is not None and cid is not None:
                    mapa[sid] = cid
            buf = pila.pop() if pila else None
            i += 1
            continue
        buf.append(b)
        i += 1
    return mapa


# ---------- nombres y categorías ----------
CAT_TILESET = {"Grounds": "Suelo", "Floor Change": "Cambio de piso", "Roofs": "Techo", "Borders": "Borde",
               "Walls": "Muro", "Doors and Windows": "Puerta y ventana", "Mountains": "Montaña", "Stones": "Piedra",
               "Nature": "Naturaleza", "Gear": "Equipo", "Weapons": "Arma", "Equipment": "Equipo",
               "Pools": "Charco y líquido", "Town": "Ciudad", "Corpses": "Cadáver"}
CAT_SECCION = {"grounds": "Suelo", "grounds II": "Montaña", "grounds III": "Suelo", "borders": "Borde",
               "walls": "Muro", "doors": "Puerta y ventana", "archways": "Puerta y ventana", "town": "Ciudad",
               "nature": "Naturaleza", "sword": "Arma", "club": "Arma", "axe": "Arma", "distance weapon": "Arma",
               "magic items": "Arma", "shield": "Equipo", "helmet": "Equipo", "chest": "Equipo", "legs": "Equipo",
               "boots": "Equipo", "equipment": "Equipo", "pools and splashes": "Charco y líquido",
               "liquids": "Charco y líquido", "bodies": "Cadáver"}
SUB_SECCION = {"sword": "espada", "club": "maza", "axe": "hacha", "distance weapon": "distancia",
               "magic items": "mágico", "shield": "escudo", "helmet": "casco", "chest": "pecho", "legs": "piernas",
               "boots": "botas"}


def rangos_xml(nodo):
    if nodo.get("id"):
        return [int(nodo.get("id"))]
    if nodo.get("fromid"):
        return list(range(int(nodo.get("fromid")), int(nodo.get("toid")) + 1))
    return []


def leer_items_xml(ruta):
    txt = open(ruta, "rb").read().decode("latin-1")
    info = {}
    seccion = None
    # recorrido lineal para conservar los comentarios de sección
    for m in re.finditer(r"<!--\s*(.*?)\s*-->|<item\b([^>]*?)(/?)>", txt):
        if m.group(1) is not None:
            seccion = m.group(1)
            continue
        attrs = dict(re.findall(r'(\w+)="([^"]*)"', m.group(2)))
        ids = rangos_xml(attrs)
        # atributos del cuerpo (si no es autocerrado)
        extra = {}
        if not m.group(3):
            fin = txt.find("</item>", m.end())
            cuerpo = txt[m.end():fin]
            extra = dict(re.findall(r'key="(\w+)"\s+value="([^"]*)"', cuerpo))
        for i in ids:
            info[i] = dict(nombre=attrs.get("name", ""), seccion=seccion, attrs=extra)
    return info


def leer_tilesets(ruta):
    t = ET.parse(ruta).getroot()
    cat = {}
    for ts in t.iter("tileset"):
        for it in ts.iter("item"):
            for i in rangos_xml(it):
                cat.setdefault(i, ts.get("name"))
    return cat


def leer_criaturas(ruta):
    t = ET.parse(ruta).getroot()
    return {int(c.get("looktype")): c.get("name") for c in t.iter("creature")}


# ---------- autores por coincidencia exacta de píxeles ----------
def clave(rgb_bytes):
    return hashlib.blake2b(rgb_bytes, digest_size=12).digest()


def sobre_fondo(px, fondo):
    im = Image.new("RGB", (T, T), fondo)
    im.paste(Image.frombytes("RGBA", (T, T), px), (0, 0), Image.frombytes("RGBA", (T, T), px))
    return im.tobytes()


def indexar_autores(carpeta):
    """Devuelve (indice_por_fondo, laminas). indice_por_fondo[fondo][hash] = {autores}."""
    idx = defaultdict(lambda: defaultdict(set))
    laminas = []
    for f in sorted(os.listdir(carpeta)):
        if not f.lower().endswith(".png"):
            continue
        autor = re.sub(r"_\d+$", "", f[:-4])
        im = Image.open(os.path.join(carpeta, f)).convert("RGB")
        w, h = im.size
        fondo = max(im.getcolors(w * h))[1]
        celdas = 0
        for oy in range(0, h - T + 1, T):
            for ox in range(0, w - T + 1, T):
                c = im.crop((ox, oy, ox + T, oy + T)).tobytes()
                if c == bytes(fondo) * (T * T):
                    continue
                idx[fondo][clave(c)].add(autor)
                celdas += 1
        laminas.append(dict(archivo=f, autor=autor, fondo=fondo, celdas=celdas, w=w, h=h))
    return idx, laminas


# ---------- principal ----------
def main(pack, salida):
    cf = os.path.join(pack, "client_files")
    otfi = open(os.path.join(cf, "otsp.otfi"), encoding="latin-1").read()
    op = lambda k: re.search(k + r":\s*(true|false)", otfi).group(1) == "true"
    ext, transp, dur, grp = op("extended"), op("transparency"), op("frame-durations"), op("frame-groups")
    firma_dat, cosas = leer_dat(os.path.join(cf, "otsp.dat"), ext, dur, grp)
    firma_spr, nspr, spr = leer_spr(os.path.join(cf, "otsp.spr"), ext, transp)

    otb = leer_otb(os.path.join(pack, "server_files", "items.otb"))
    cli2srv = {}
    for s, c in otb.items():
        cli2srv.setdefault(c, s)
    items_xml = leer_items_xml(os.path.join(pack, "server_files", "items.xml"))
    tilesets = leer_tilesets(os.path.join(pack, "rme_files", "tilesets.xml"))
    criaturas = leer_criaturas(os.path.join(pack, "rme_files", "creatures.xml"))
    idx, laminas = indexar_autores(os.path.join(pack, "sprites_by_author"))
    fondos = list(idx.keys())

    autor_sprite = {}

    def autores_de(sid):
        if sid in autor_sprite:
            return autor_sprite[sid]
        px = spr(sid)
        res = set()
        if px is not None:
            for fo in fondos:
                res |= idx[fo].get(clave(sobre_fondo(px, fo)), set())
        autor_sprite[sid] = res
        return res

    os.makedirs(os.path.join(salida, "t"), exist_ok=True)
    os.makedirs(os.path.join(salida, "autores"), exist_ok=True)
    lista = []
    ms = {"item": 500, "criatura": 180, "efecto": 100, "misil": 0}
    for c in cosas:
        g, tipo, cid = c["g"], c["tipo"], c["cid"]
        x = y = 0
        if tipo == "criatura" and g["px"] >= 3:
            x = 2  # mirando al sur
        if tipo == "misil" and g["px"] == 3 and g["py"] == 3:
            x, y = 2, 1  # hacia el este
        cuadros, usados_tot = [], []
        for fr in range(g["frames"]):
            im, us = componer(g, spr, fr, x, y)
            cuadros.append(im)
            usados_tot += us
        todos = [s for s in g["ids"] if spr(s) is not None]
        if not todos:
            continue  # cosa vacía (hueco en el .dat)
        # quita cuadros repetidos al final si todos son iguales (no anima de verdad)
        distintos = len({im.tobytes() for im in cuadros})
        if distintos == 1:
            cuadros = cuadros[:1]
        tira = Image.new("RGBA", (g["w"] * T * len(cuadros), g["h"] * T), (0, 0, 0, 0))
        for k, im in enumerate(cuadros):
            tira.paste(im, (k * g["w"] * T, 0))
        nombre_arch = "%s-%d.png" % (tipo, cid)
        tira.save(os.path.join(salida, "t", nombre_arch), optimize=True)

        votos = Counter()
        for s in set(todos):
            for a in autores_de(s):
                votos[a] += 1
        autores = [a for a, _ in votos.most_common()]
        cobertura = round(sum(1 for s in set(todos) if autores_de(s)) / len(set(todos)), 2)

        fl = c["flags"]
        nombre, categoria, sub, srv, attrs = "", None, None, None, {}
        if tipo == "item":
            srv = cli2srv.get(cid, cid)
            xi = items_xml.get(srv, {})
            nombre = xi.get("nombre", "")
            attrs = xi.get("attrs", {})
            sec = xi.get("seccion")
            categoria = CAT_TILESET.get(tilesets.get(srv)) or CAT_SECCION.get(sec)
            sub = SUB_SECCION.get(sec)
            if not categoria:
                if 0 in fl:
                    categoria = "Suelo"
                elif 1 in fl:
                    categoria = "Borde"
                elif 2 in fl:
                    categoria = "Muro"
                elif 4 in fl:
                    categoria = "Contenedor"
                elif 17 in fl:
                    categoria = "Objeto"
                else:
                    categoria = "Sin clasificar"
        elif tipo == "criatura":
            nombre = criaturas.get(cid, "")
            categoria = "Criatura"
        elif tipo == "efecto":
            categoria = "Efecto"
        else:
            categoria = "Misil"
        e = dict(t=tipo, id=cid, n=nombre, c=categoria, w=g["w"], h=g["h"], f=len(cuadros),
                 ms=ms[tipo] if len(cuadros) > 1 else 0, a=autores, cob=cobertura,
                 sp=len(set(todos)), fl=[NOMBRE_FLAG[k] for k in sorted(fl) if k in NOMBRE_FLAG])
        if srv is not None and srv != cid:
            e["srv"] = srv
        if sub:
            e["sub"] = sub
        if attrs:
            e["at"] = attrs
        lista.append(e)

    for l in laminas:
        shutil.copyfile(os.path.join(pack, "sprites_by_author", l["archivo"]),
                        os.path.join(salida, "autores", l["archivo"]))
    meta = dict(
        pack="OpenTibia Sprite Pack", fuente="https://github.com/peonso/opentibia_sprite_pack",
        licencia="CC-BY 4.0", firma_dat="%08X" % firma_dat, firma_spr="%08X" % firma_spr, sprites=nspr,
        protocolo="10.41", extended=ext, transparencia=transp,
        sprites_con_autor=sum(1 for v in autor_sprite.values() if v), sprites_vistos=len(autor_sprite),
        laminas=[{k: l[k] for k in ("archivo", "autor", "celdas", "w", "h")} for l in laminas],
        autores_lista=sorted({l["autor"] for l in laminas}, key=str.lower),
    )
    json.dump(dict(meta=meta, cosas=lista), open(os.path.join(salida, "catalogo.json"), "w", encoding="utf-8"),
              ensure_ascii=False, separators=(",", ":"))
    porcat = Counter(e["c"] for e in lista)
    print("cosas:", len(lista), dict(Counter(e["t"] for e in lista)))
    print("categorías:", dict(porcat))
    print("sprites con autor: %d/%d" % (meta["sprites_con_autor"], meta["sprites_vistos"]))
    print("cosas con autor:", sum(1 for e in lista if e["a"]))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
