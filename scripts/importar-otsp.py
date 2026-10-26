#!/usr/bin/env python3
"""Sprites del OpenTibia Sprite Pack (OTSP, CC-BY 4.0) en el juego: objetos, efectos y misiles nuevos en los appearances
15.25 del cliente Y del servidor, con su tabla de importados y sus créditos.

  python3 -I scripts/importar-otsp.py              # reconstruye TODO (criaturas propias + OTSP) desde el respaldo
  python3 -I scripts/importar-otsp.py --creditos   # solo regenera importados.json, CREDITOS.md y la página web
  OTSP=/ruta/al/pack python3 -I scripts/importar-otsp.py

Qué se importa lo dice arte/otsp/seleccion.json (id del pack → id nuestro). Bloques reservados: objetos 60000-60999
(50000-54266 ya los usa Tibia), efectos 400-499 (Tibia llega a 349; Canary define hasta 303) y misiles 100-199 (Tibia
llega a 68; el tipo de misil de Canary es uint8, no pasar de 255).

Cómo funciona:
  - Lee el pack con los parsers de tools/sprites/otsp_catalogo.py (solo datos: .dat/.spr 10.41 y las láminas por autor;
    no ejecuta nada del pack). El pack es dato no confiable: correr siempre con -I y desde fuera de él.
  - Cada cuadro × patrón × capa de una cosa del .dat se compone en UNA imagen de ancho×alto casillas (en appearances
    15.x un sprite es la imagen entera, no casillas de 32 px) y va a hojas de CipSoft del tamaño que toque (32×32,
    32×64, 64×32, 64×64; 384×384 por hoja). Las imágenes idénticas comparten sprite.
  - Traduce los flags del .dat 10.41 (la numeración de 10.10+: 16 = sin animación de movimiento, 254 = usable) a los
    AppearanceFlags del protobuf. El mercado del pack no se copia (apunta a ids del pack); se pone el nuestro.
  - Lo escribe anadir-criaturas.py, que parte siempre del respaldo (tools/map-editor/data/respaldos/criaturas/) y añade
    criaturas + OTSP al final del protobuf, igual en cliente y servidor. Por eso este script llama a aquel: hay UN solo
    camino que escribe los appearances. Correr cualquiera de los dos da el mismo resultado.
  - Escribe arte/otsp/importados.json (tabla versionada: id OTSP → id nuestro, tipo, autores, modificado), CREDITOS.md
    y web/portada/plugin/otmmo/creditos.json (la página /creditos de la portada).
  - items.xml: los objetos se dan de alta en scripts/generar-items.py (lee el campo «item» de seleccion.json).
  - Criaturas: no van en seleccion.json sino como criaturas propias (arte/criaturas/<carpeta>/criatura.json con «otsp»,
    convertidas por scripts/criaturas-otsp.py e instaladas por anadir-criaturas.py); aquí solo se acreditan.
Después: generar-items.py, recompilar el cliente web (build-web.sh) y reiniciar el servidor — en ese orden: si el
servidor manda un efecto que el cliente no conoce, el cliente descarta el resto del paquete.
"""
import base64
import hashlib
import importlib.util
import io
import json
import os
import re
import struct
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
PACK = Path(os.environ.get("OTSP", "/root/proyectos/ot-mmo-externos/opentibia_sprite_pack"))
SELECCION = RAIZ / "arte/otsp/seleccion.json"
IMPORTADOS = RAIZ / "arte/otsp/importados.json"
CREDITOS = RAIZ / "CREDITOS.md"
WEB = RAIZ / "web/portada/plugin/otmmo/creditos.json"
MARCA = "otmmo-otsp"  # en catalog-content.json: hojas de este script
RANGOS = {"objeto": (60000, 60999), "efecto": (400, 499), "misil": (100, 199)}
TIPO_DAT = {"objeto": "item", "efecto": "efecto", "misil": "misil"}
CAMPO = {"objeto": 1, "efecto": 3, "misil": 4}  # campo del mensaje Appearances
FUENTE = "https://github.com/peonso/opentibia_sprite_pack"
LICENCIA = ("CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/")
COMUNIDAD = "la comunidad OpenTibia (ver AUTHORS.md del pack)"
LAYOUT = {(32, 32): 0, (32, 64): 1, (64, 32): 2, (64, 64): 3}  # SpriteLayout de CipSoft (ancho, alto)
MS_EFECTO, MS_OBJETO = 100, 500  # el .dat 10.41 del pack no trae duraciones de cuadro
T = 32


def _modulo(nombre, ruta):
    spec = importlib.util.spec_from_file_location(nombre, ruta)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


OC = _modulo("otsp_catalogo", RAIZ / "tools/sprites/otsp_catalogo.py")
AC = _modulo("anadir_criaturas", RAIZ / "scripts/anadir-criaturas.py")
enc, ld = AC.enc, AC.ld


def vi(campo, valor):
    return enc(campo << 3) + enc(int(valor))


# ── lectura del pack ──────────────────────────────────────────────────────────────────────────────────────────────
_pack = None


def pack():
    global _pack
    if _pack is None:
        cf = PACK / "client_files"
        if not (cf / "otsp.dat").exists():
            sys.exit(f"no encuentro el pack en {PACK} (variable OTSP)")
        otfi = (cf / "otsp.otfi").read_text(encoding="latin-1")
        op = lambda k: re.search(k + r":\s*(true|false)", otfi).group(1) == "true"
        ext, transp, dur, grp = op("extended"), op("transparency"), op("frame-durations"), op("frame-groups")
        _, cosas = OC.leer_dat(str(cf / "otsp.dat"), ext, dur, grp)
        _, _, spr = OC.leer_spr(str(cf / "otsp.spr"), ext, transp)
        idx, _ = OC.indexar_autores(str(PACK / "sprites_by_author"))
        _pack = ({(c["tipo"], c["cid"]): c for c in cosas}, spr, idx)
    return _pack


def autores(sids):
    """Autores de una lista de sprites del pack (por coincidencia exacta de píxeles con las láminas por autor)."""
    _, spr, idx = pack()
    votos, con = {}, 0
    for s in set(sids):
        px = spr(s)
        if px is None:
            continue
        r = set()
        for fondo in idx:
            r |= idx[fondo].get(OC.clave(OC.sobre_fondo(px, fondo)), set())
        con += bool(r)
        for a in r:
            votos[a] = votos.get(a, 0) + 1
    usados = sum(1 for s in set(sids) if spr(s) is not None)
    return sorted(votos, key=lambda a: (-votos[a], a.lower())), round(con / usados, 2) if usados else 0


def imagenes(g):
    """Todas las imágenes de una cosa, en el orden de sprite_id de appearances: cuadro, z, y, x, capa."""
    _, spr, _ = pack()
    out = []
    for a in range(g["frames"]):
        for z in range(g["pz"]):
            for y in range(g["py"]):
                for x in range(g["px"]):
                    for l in range(g["layers"]):
                        im = Image.new("RGBA", (g["w"] * T, g["h"] * T), (0, 0, 0, 0))
                        for hy in range(g["h"]):
                            for wx in range(g["w"]):
                                px = spr(g["ids"][OC.indice(g, a, z, y, x, l, hy, wx)])
                                if px is not None:
                                    im.alpha_composite(Image.frombytes("RGBA", (T, T), px), ((g["w"] - 1 - wx) * T, (g["h"] - 1 - hy) * T))
                        out.append(im)
    return out


# ── flags del .dat 10.41 → AppearanceFlags ───────────────────────────────────────────────────────────────────────
def nombre_flag(f):
    return OC.NOMBRE_FLAG.get(f) or {16: "sin animación de movimiento", 254: "usable", 23: "no se oculta", 24: "translúcido",
                                     29: "color en el minimapa", 30: "ayuda de lente", 35: "acción por defecto",
                                     37: "desenvolvible"}.get(f, str(f))


BOOL = {1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 8, 7: 9, 10: 19, 11: 12, 12: 13, 13: 14, 14: 15, 15: 16, 16: 17, 17: 18,
        18: 20, 21: 22, 23: 24, 24: 25, 27: 28, 28: 29, 31: 32, 32: 33, 36: 37, 37: 38, 38: 39, 254: 7}
U16 = {0: (1, 1), 8: (10, 1), 9: (11, 1), 26: (27, 1), 29: (30, 1), 30: (31, 1), 33: (34, 1), 35: (35, 1)}  # flag: (campo, subcampo)


def flags(fl, extra=None):
    """Devuelve (bytes del mensaje AppearanceFlags, lista legible de lo traducido)."""
    campos, leido = {}, []
    u16 = lambda b, o=0: struct.unpack_from("<H", b, o)[0]
    for f, v in fl.items():
        if f in BOOL:
            campos[BOOL[f]] = vi(BOOL[f], 1)
        elif f in U16:
            c, s = U16[f]
            campos[c] = ld(c, vi(s, u16(v)))
        elif f in (19, 20):  # gancho sur / este: AppearanceFlagHook (cliente: south; Canary: direction; los dos son el campo 1)
            campos[21] = ld(21, vi(1, 1 if f == 19 else 2))
        elif f == 22:
            campos[23] = ld(23, vi(1, u16(v)) + vi(2, u16(v, 2)))
        elif f == 25:
            campos[26] = ld(26, vi(1, u16(v)) + vi(2, u16(v, 2)))
        elif f == 34:
            continue  # mercado del pack: ids del pack; se pone el nuestro abajo
        else:
            raise ValueError(f"flag {f} sin traducción")
        leido.append(nombre_flag(f))
    extra = extra or {}
    if extra.get("ropa") is not None:  # ranura del cliente distinta de la del pack (p. ej. arco a dos manos = 0, como Tibia)
        campos[34] = ld(34, vi(1, extra["ropa"]))
    if extra.get("mercado"):
        campos[36] = ld(36, vi(1, extra["mercado"]) + vi(2, extra["id"]) + vi(3, extra["id"]) + ld(4, extra["nombre"].encode()))
    if extra.get("clasificacion"):
        campos[48] = ld(48, vi(1, extra["clasificacion"]))  # tier/calidad (ver parchear-apariencias.py)
    return b"".join(campos[k] for k in sorted(campos)), leido


def apariencia(tipo, nid, g, sprite_ids, fl_bytes, nombre=None):
    fases = g["frames"]
    anim = b""
    if fases > 1:
        ms = MS_EFECTO if tipo == "efecto" else MS_OBJETO
        fase = ld(6, vi(1, ms) + vi(2, ms))
        if tipo == "efecto":  # como los de CipSoft: una pasada (COUNTED, 1)
            anim = vi(1, 0) + vi(2, 0) + vi(4, 1) + vi(5, 1) + fase * fases
        else:  # objetos: bucle infinito sincronizado
            anim = vi(1, 0) + vi(2, 1) + vi(4, 0) + fase * fases
    info = vi(1, g["px"]) + vi(2, g["py"]) + vi(3, g["pz"]) + vi(4, g["layers"])
    info += b"".join(vi(5, s) for s in sprite_ids)
    if anim:
        info += ld(6, anim)
    info += vi(8, 0)
    grupo = vi(1, 2) + vi(2, 2) + ld(3, info)  # mismo grupo fijo que usan los objetos/efectos/misiles de CipSoft
    msg = vi(1, nid) + ld(2, grupo) + ld(3, fl_bytes)
    if nombre:
        msg += ld(4, nombre.encode())
    return ld(CAMPO[tipo], msg)


# ── hojas ─────────────────────────────────────────────────────────────────────────────────────────────────────────
def hoja_bmp(imgs, w, h):
    lienzo = Image.new("RGBA", (384, 384), (255, 0, 255, 0))
    cols = 384 // w
    for k, im in enumerate(imgs):
        lienzo.paste(im, ((k % cols) * w, (k // cols) * h))
    px = bytearray()
    datos = lienzo.load()
    for y in range(383, -1, -1):
        for x in range(384):
            r, g, b, a = datos[x, y]
            px += bytes((255, 0, 255, 0)) if a < 128 else bytes((b, g, r, 255))
    cab = b"BM" + struct.pack("<IHHI", 54 + len(px), 0, 0, 54)
    dib = struct.pack("<IiiHHIIiiII", 40, 384, 384, 1, 32, 0, len(px), 2835, 2835, 0, 0)
    return cab + dib + bytes(px)


def seleccion():
    s = json.loads(SELECCION.read_text(encoding="utf-8"))
    lista = []
    for clave, tipo in (("objetos", "objeto"), ("efectos", "efecto"), ("misiles", "misil")):
        for e in s.get(clave, []):
            lo, hi = RANGOS[tipo]
            if not lo <= e["id"] <= hi:
                sys.exit(f"{tipo} {e['id']}: fuera del bloque {lo}-{hi}")
            lista.append(dict(e, tipo=tipo))
    vistos = set()
    for e in lista:
        if (e["tipo"], e["id"]) in vistos:
            sys.exit(f"{e['tipo']} {e['id']} repetido en seleccion.json")
        vistos.add((e["tipo"], e["id"]))
    return lista


def nombre_de(e):
    return e["item"]["nombre"] if "item" in e else e.get("nombre", "")


def construir(base, siguiente, things):
    """Lo llama anadir-criaturas.py. base = appearances del respaldo (para no pisar ids de Tibia); siguiente = primer
    sprite_id libre. Escribe las hojas en things/ y devuelve (bytes a añadir al protobuf, entradas del catálogo,
    siguiente sprite libre)."""
    cosas, _, _ = pack()
    existentes = {c: set() for c in CAMPO.values()}
    for f, t, v, _ in AC.campos(base):
        if f in existentes:
            for f2, t2, v2, _ in AC.campos(v):
                if f2 == 1:
                    existentes[f].add(v2)
                    break
    por_tam = {}  # (w, h) -> [imagen única]
    unico = {}  # (w, h, bytes) -> (tam, posición)
    planes = []
    for e in seleccion():
        if e["id"] in existentes[CAMPO[e["tipo"]]]:
            sys.exit(f"{e['tipo']} {e['id']} ya existe en los appearances de Tibia")
        c = cosas.get((TIPO_DAT[e["tipo"]], e["otsp"]))
        if c is None:
            sys.exit(f"el pack no tiene {e['tipo']} {e['otsp']}")
        g = c["g"]
        tam = (g["w"] * T, g["h"] * T)
        if tam not in LAYOUT:
            sys.exit(f"{e['tipo']} {e['otsp']}: tamaño {tam} sin hoja (añadir el SpriteLayout)")
        refs = []
        for im in imagenes(g):
            k = (tam, im.tobytes())
            if k not in unico:
                por_tam.setdefault(tam, []).append(im)
                unico[k] = (tam, len(por_tam[tam]) - 1)
            refs.append(unico[k])
        planes.append((e, c, refs))
    entradas, sid = [], {}
    for tam in sorted(por_tam):
        w, h = tam
        cap = (384 // w) * (384 // h)
        lista = por_tam[tam]
        for i in range(0, len(lista), cap):
            trozo = lista[i:i + cap]
            hoja = AC.cip_lzma(hoja_bmp(trozo, w, h))
            fichero = f"sprites-{hashlib.sha256(hoja).hexdigest()}.bmp.lzma"
            (things / fichero).write_bytes(hoja)
            for k in range(len(trozo)):
                sid[(tam, i + k)] = siguiente + k
            entradas.append({"type": "sprite", "file": fichero, "spritetype": LAYOUT[tam], "firstspriteid": siguiente,
                             "lastspriteid": siguiente + len(trozo) - 1, "area": 0, MARCA: f"{w}x{h}"})
            # comprobación: la hoja escrita se lee igual que la imagen
            leida = AC.leer_cip(things / fichero).crop((0, 0, w, h))
            assert leida.getchannel("A").getbbox() == trozo[0].getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox(), fichero
            siguiente += len(trozo)
    extra = b""
    for e, c, refs in planes:
        datos = {"mercado": e.get("mercado"), "clasificacion": e.get("clasificacion"), "ropa": e.get("ropa"), "id": e["id"], "nombre": nombre_de(e)}
        fl, _ = flags(c["flags"], datos)
        extra += apariencia(e["tipo"], e["id"], c["g"], [sid[r] for r in refs], fl, nombre_de(e) if e["tipo"] == "objeto" else None)
    print(f"OTSP: {len(planes)} cosas, {len(sid)} sprites en {len(entradas)} hojas")
    escribir_creditos()
    return extra, entradas, siguiente


# ── tabla de importados y créditos ────────────────────────────────────────────────────────────────────────────────
def miniatura(c):
    """PNG (base64) del cuadro más «lleno» de la cosa, mirando al este si es misil, a tamaño ×2."""
    g = c["g"]
    ims = imagenes(g)
    paso = g["layers"] * g["px"] * g["py"] * g["pz"]
    pat = 0
    if c["tipo"] == "misil" and g["px"] == 3 and g["py"] == 3:
        pat = (1 * 3 + 2) * g["layers"]  # y=1, x=2: hacia el este
    cuadros = [ims[a * paso + pat] for a in range(g["frames"])]
    im = max(cuadros, key=lambda i: sum(1 for a in i.getchannel("A").getdata() if a))
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return base64.b64encode(b.getvalue()).decode()


def commit_pack():
    """Commit del pack leyendo .git como texto (no se ejecuta git dentro del dato externo)."""
    try:
        head = (PACK / ".git/HEAD").read_text().strip()
        if head.startswith("ref: "):
            ref = head[5:]
            p = PACK / ".git" / ref
            if p.exists():
                return p.read_text().strip()
            for linea in (PACK / ".git/packed-refs").read_text().splitlines():
                if linea.endswith(" " + ref):
                    return linea.split()[0]
        return head
    except OSError:
        return None


def criaturas_otsp():
    """Criaturas del pack convertidas en propias: arte/criaturas/<carpeta>/criatura.json con «otsp»."""
    lista = []
    for f in sorted((RAIZ / "arte/criaturas").glob("*/criatura.json")):
        cfg = json.loads(f.read_text(encoding="utf-8"))
        if cfg.get("otsp"):
            o = cfg["otsp"]
            lista.append({"id": cfg["id"], "nombre": cfg["nombre"], "otsp": o["id"], "uso": o.get("uso"),
                          "modificado": o.get("modificado"), "carpeta": f.parent.name})
    return lista


def miniatura_criatura(f):
    """PNG (base64) de la criatura tal como entra en el juego (ya retocada): reposo mirando al sur, recortado a su
    tamaño de casillas y a ×2, como las demás miniaturas."""
    tira = Image.open(RAIZ / "arte/criaturas" / f["carpeta"] / "sprites.png").convert("RGBA")
    w, h = f["casillas"][0] * T, f["casillas"][1] * T
    im = tira.crop((2 * 64 + 64 - w, 64 - h, 3 * 64, 64))
    im = im.resize((w * 2, h * 2), Image.NEAREST)
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return base64.b64encode(b.getvalue()).decode()


def escribir_creditos():
    cosas, _, _ = pack()
    filas = []
    for e in seleccion():
        c = cosas[(TIPO_DAT[e["tipo"]], e["otsp"])]
        g = c["g"]
        aut, cob = autores([s for s in g["ids"]])
        uso = e.get("uso") or ("items.xml; todavía no aparece en el mundo" if e["tipo"] == "objeto" else None)
        filas.append({"tipo": e["tipo"], "id": e["id"], "otsp": e["otsp"], "nombre": nombre_de(e), "uso": uso,
                      "autores": aut, "cobertura_autor": cob, "modificado": e.get("modificado"),
                      "casillas": [g["w"], g["h"]], "cuadros": g["frames"],
                      "flags_dat": [nombre_flag(f) for f in sorted(c["flags"])]})
    for e in criaturas_otsp():  # criaturas del pack convertidas en propias (scripts/criaturas-otsp.py)
        c = cosas[("criatura", e["otsp"])]
        g = c["g"]
        aut, cob = autores([s for s in g["ids"]])
        filas.append({"tipo": "criatura", "id": e["id"], "otsp": e["otsp"], "nombre": e["nombre"], "uso": e.get("uso"),
                      "autores": aut, "cobertura_autor": cob, "modificado": e.get("modificado"),
                      "casillas": [g["w"], g["h"]], "cuadros": g["frames"],
                      "flags_dat": [nombre_flag(f) for f in sorted(c["flags"])], "carpeta": e["carpeta"]})
    tabla = {"_doc": "GENERADO por scripts/importar-otsp.py desde arte/otsp/seleccion.json (y las criaturas de "
                     "arte/criaturas/*/criatura.json con «otsp»): no editar a mano. Sprites del "
                     "OpenTibia Sprite Pack en el juego. autores = deducidos por coincidencia exacta de píxeles con "
                     "sprites_by_author (cobertura_autor = parte de los sprites de la cosa con autor encontrado); "
                     "lista vacía = " + COMUNIDAD + ".",
             "pack": {"nombre": "OpenTibia Sprite Pack", "fuente": FUENTE, "commit": commit_pack(),
                      "licencia": LICENCIA[0], "licencia_url": LICENCIA[1]},
             "importados": filas}
    IMPORTADOS.write_text(json.dumps(tabla, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")

    # CREDITOS.md
    tipo_es = {"objeto": "Objeto", "efecto": "Efecto", "misil": "Proyectil", "criatura": "Criatura"}
    por_autor = {}
    for f in filas:
        for a in f["autores"] or [COMUNIDAD]:
            por_autor.setdefault(a, []).append(f)
    md = ["# Créditos", "",
          "VALDREN usa arte de terceros con licencia libre. Este archivo lo genera `scripts/importar-otsp.py`; "
          "la misma lista se publica en la portada (página «Créditos»).", "",
          "## OpenTibia Sprite Pack", "",
          f"Sprites del [OpenTibia Sprite Pack]({FUENTE}), de la comunidad OpenTibia, con licencia "
          f"[{LICENCIA[0]}]({LICENCIA[1]}). Los autores no respaldan este juego.",
          "El autor de cada sprite se dedujo comparando sus píxeles con las láminas por autor del pack "
          "(`sprites_by_author`); si no aparece, se acredita a " + COMUNIDAD + ".", "",
          "### Por autor", ""]
    for a in sorted(por_autor, key=str.lower):
        md.append(f"- **{a}**: " + ", ".join(f"{f['nombre']} ({tipo_es[f['tipo']].lower()} {f['id']})" for f in por_autor[a]))
    md += ["", "### Sprites usados", "",
           "| Tipo | Id en VALDREN | Id en el pack | Nombre | Autor | Modificado |", "|---|---|---|---|---|---|"]
    for f in filas:
        md.append(f"| {tipo_es[f['tipo']]} | {f['id']} | {f['otsp']} | {f['nombre']} | {', '.join(f['autores']) or COMUNIDAD} | "
                  f"{f['modificado'] or 'no'} |")
    md += ["", "Conversión técnica (no cambia el arte): los cuadros del formato 10.41 se recomponen en hojas de sprites del "
               "formato 15.x, con duraciones de cuadro fijas (100 ms los efectos, 500 ms los objetos). Las criaturas del pack "
               "traen 3 cuadros de caminar y el cliente usa 8: se reparten como 1, 1, 0, 0, 2, 2, 0, 0 (eso sí cuenta como "
               "modificación y se indica en su fila, junto con el recoloreado si lo hay).", "",
           "## Otros", "",
           "- Tipografía Geist (Vercel), licencia SIL Open Font License 1.1 (`client/otclient/data/fonts/ttf/OFL-Geist.txt`).", ""]
    # Lo que va después de MARCA_MANUAL (ilustraciones de la web, etc.) se escribe a mano y se conserva al regenerar.
    MARCA_MANUAL = "<!-- A mano: lo que sigue no lo genera este script. -->"
    previo = CREDITOS.read_text(encoding="utf-8") if CREDITOS.exists() else ""
    if MARCA_MANUAL in previo:
        md.append(previo[previo.index(MARCA_MANUAL):].rstrip("\n") + "\n")
    CREDITOS.write_text("\n".join(md), encoding="utf-8")

    # datos de la página web
    web = {"_doc": "GENERADO por scripts/importar-otsp.py: no editar a mano.",
           "pack": tabla["pack"], "comunidad": COMUNIDAD,
           "sprites": [{"tipo": tipo_es[f["tipo"]], "id": f["id"], "otsp": f["otsp"], "nombre": f["nombre"],
                        "autores": f["autores"], "modificado": f["modificado"],
                        "png": miniatura_criatura(f) if f["tipo"] == "criatura" else
                        miniatura(cosas[(TIPO_DAT[f["tipo"]], f["otsp"])])} for f in filas]}
    WEB.write_text(json.dumps(web, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"créditos: {IMPORTADOS.relative_to(RAIZ)}, {CREDITOS.relative_to(RAIZ)}, {WEB.relative_to(RAIZ)} ({len(filas)} sprites, {len(por_autor)} autores)")


if __name__ == "__main__":
    if "--creditos" in sys.argv:
        escribir_creditos()
    else:
        sys.argv = [sys.argv[0]] + [a for a in sys.argv[1:] if a == "--comprobar"]
        AC.main()
