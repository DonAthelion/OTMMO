#!/usr/bin/env python3
"""Criaturas propias de OT-MMO: añade apariencias de criatura (outfit) nuevas al cliente 15.25 y al servidor.

  python3 -I scripts/anadir-criaturas.py              # (re)construye todas las de arte/criaturas/*/criatura.json
  python3 -I scripts/anadir-criaturas.py --comprobar  # dice qué hay instalado sin escribir nada
  python3 -I scripts/anadir-criaturas.py --base 27 --exportar arte/criaturas/lobo/base.png   # tira de una criatura de Tibia

Cada criatura es una carpeta arte/criaturas/<nombre>/ con:
  criatura.json  {"id": 2001, "nombre": "Lobo Compañero", "base": 27}
                 id = outfit nuevo (lookType del monstruo); base = outfit de Tibia del que se copia la estructura
                 (grupos de fotogramas, patrones y animación). Hoy solo bases de 36 imágenes 64×64 (4 en reposo + 4×8
                 caminando), como lobos, osos y la mayoría de criaturas: caben justas en UNA hoja de sprites.
  sprites.png    tira de 36 × 64 px de ancho y 64 de alto, en el mismo orden que la base: reposo N, E, S, O y luego
                 los 8 pasos de caminar, cada uno N, E, S, O. Transparente = alfa 0.

Qué escribe:
  - cliente: una hoja sprites-<sha256>.bmp.lzma por criatura en client/otclient/data/things/1525 (formato de CipSoft:
    cabecera de 32 bytes + LZMA1 de un BMP 384×384 BGRA) y su entrada en catalog-content.json, con ids de sprite
    nuevos detrás del último del catálogo;
  - cliente Y servidor: el outfit nuevo al final del protobuf de appearances (los dos archivos deben ser iguales, como
    en parchear-apariencias.py). El resto del archivo queda byte a byte.
Siempre parte del respaldo que guarda la primera vez (tools/map-editor/data/respaldos/criaturas/), así que se puede
correr las veces que haga falta. Después: reiniciar el servidor y recompilar el cliente web (build-web.sh).
También añade, detrás de las criaturas, los objetos/efectos/misiles del OpenTibia Sprite Pack de arte/otsp/seleccion.json
(scripts/importar-otsp.py) y, detrás, el arte propio (scripts/arte_propio.py: el Bardo): es el único camino que escribe
los appearances, para que ninguno borre lo del otro.
"""
import hashlib
import io
import json
import os
import lzma
import shutil
import struct
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
THINGS = Path(os.environ.get("OTCLIENT") or RAIZ / "client/otclient") / "data/things/1525"  # OTCLIENT=<worktree> para no tocar el checkout de otro
SERVIDOR = RAIZ / "server/canary/data/items/appearances.dat"
CLIENTE = next(THINGS.glob("appearances-*.dat"))
CATALOGO = THINGS / "catalog-content.json"
ARTE = RAIZ / "arte/criaturas"
RESPALDO = RAIZ / "tools/map-editor/data/respaldos/criaturas"
SPRITES_PNG = RAIZ / "tools/map-editor/data/sprites-png"  # hojas de Tibia ya decodificadas (para --exportar)
MARCA = "otmmo-criatura"  # en el catálogo: así se reconocen (y se quitan) las hojas propias al reconstruir
MARCA_OTSP = "otmmo-otsp"  # hojas de importar-otsp.py
MARCA_PROPIO = "otmmo-propio"  # hojas de arte_propio.py (Bardo: instrumentos, efectos, misiles y atuendos)
SELECCION_OTSP = RAIZ / "arte/otsp/seleccion.json"
N, TAM = 36, 64


# ── protobuf mínimo ───────────────────────────────────────────────────────────────────────────────────────────────
def varint(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7F) << s
        s += 7
        if c < 0x80:
            return r, i


def enc(v):
    o = bytearray()
    while True:
        c, v = v & 0x7F, v >> 7
        o.append(c | (0x80 if v else 0))
        if not v:
            return bytes(o)


def campos(b):
    i = 0
    while i < len(b):
        k, j = varint(b, i)
        f, t = k >> 3, k & 7
        if t == 0:
            v, j2 = varint(b, j)
        elif t == 2:
            n, j = varint(b, j)
            v, j2 = b[j:j + n], j + n
        elif t == 5:
            v, j2 = b[j:j + 4], j + 4
        elif t == 1:
            v, j2 = b[j:j + 8], j + 8
        else:
            raise ValueError(f"tipo de cable {t}")
        yield f, t, v, b[i:j2]
        i = j2


def ld(f, payload):
    return enc(f << 3 | 2) + enc(len(payload)) + payload


def outfit_de(data, oid):
    for f, t, v, _ in campos(data):
        if f == 2:
            for f2, t2, v2, _ in campos(v):
                if f2 == 1 and v2 == oid:
                    return v
    return None


def ids_outfit(data):
    out = set()
    for f, t, v, _ in campos(data):
        if f == 2:
            for f2, t2, v2, _ in campos(v):
                if f2 == 1:
                    out.add(v2)
    return out


def sprites_de(outfit):
    """Lista de sprite_id de un outfit en orden (todos los grupos)."""
    lista = []
    for f, t, v, _ in campos(outfit):
        if f == 2:
            for f2, t2, v2, _ in campos(v):
                if f2 == 3:
                    for f3, t3, v3, _ in campos(v2):
                        if f3 == 5:
                            if t3 == 2:
                                j = 0
                                while j < len(v3):
                                    x, j = varint(v3, j)
                                    lista.append(x)
                            else:
                                lista.append(v3)
    return lista


def renumerar(outfit, nuevo_id, nuevos_sprites):
    """Copia del outfit base con otro id y otros sprite_id (mismo orden); nombre propio fuera."""
    it = iter(nuevos_sprites)
    partes = []
    for f, t, v, crudo in campos(outfit):
        if f == 1:
            partes.append(enc(1 << 3) + enc(nuevo_id))
        elif f == 4:
            continue  # nombre del outfit de Tibia: no
        elif f == 2:
            grupo = []
            for f2, t2, v2, c2 in campos(v):
                if f2 != 3:
                    grupo.append(c2)
                    continue
                info = []
                for f3, t3, v3, c3 in campos(v2):
                    if f3 != 5:
                        info.append(c3)
                        continue
                    if t3 == 2:
                        cuenta = 0
                        j = 0
                        while j < len(v3):
                            _, j = varint(v3, j)
                            cuenta += 1
                        info.append(ld(5, b"".join(enc(next(it)) for _ in range(cuenta))))
                    else:
                        info.append(enc(5 << 3) + enc(next(it)))
                grupo.append(ld(3, b"".join(info)))
            partes.append(ld(2, b"".join(grupo)))
        else:
            partes.append(crudo)
    return b"".join(partes)


# ── hojas de sprites de CipSoft ───────────────────────────────────────────────────────────────────────────────────
def hoja_bmp(imagenes):
    """BMP 384×384 BGRA de abajo arriba con 36 imágenes 64×64 en rejilla 6×6 (fila a fila). Transparente = magenta."""
    lienzo = Image.new("RGBA", (384, 384), (255, 0, 255, 0))
    for k, im in enumerate(imagenes):
        lienzo.paste(im, ((k % 6) * TAM, (k // 6) * TAM))
    px = bytearray()
    datos = lienzo.load()
    for y in range(383, -1, -1):
        for x in range(384):
            r, g, b, a = datos[x, y]
            if a < 128:
                px += bytes((255, 0, 255, 0))
            else:
                px += bytes((b, g, r, 255))
    cab = b"BM" + struct.pack("<IHHI", 54 + len(px), 0, 0, 54)
    dib = struct.pack("<IiiHHIIiiII", 40, 384, 384, 1, 32, 0, len(px), 2835, 2835, 0, 0)
    return cab + dib + bytes(px)


def cip_lzma(bmp):
    alone = lzma.compress(bmp, format=lzma.FORMAT_ALONE, filters=[{"id": lzma.FILTER_LZMA1, "dict_size": 1 << 20}])
    v = bytearray()
    n = len(alone)
    while True:
        c, n = n & 0x7F, n >> 7
        v.append(c | (0x80 if n else 0))
        if not n:
            break
    cab = b"\x00" * (32 - 5 - len(v)) + bytes((0x70, 0x0A, 0xFA, 0x80, 0x24)) + bytes(v)
    return cab + alone


def leer_cip(ruta):
    """Hoja .bmp.lzma → Image RGBA 384×384 (para comprobar lo escrito)."""
    b = ruta.read_bytes()
    i = 0
    while b[i] == 0:
        i += 1
    i += 5
    while b[i] & 0x80:
        i += 1
    i += 1
    bmp = lzma.decompress(b[i:], format=lzma.FORMAT_ALONE)
    off = struct.unpack_from("<I", bmp, 10)[0]
    im = Image.frombytes("RGBA", (384, 384), bmp[off:off + 384 * 384 * 4], "raw", "BGRA", 0, -1)
    return im


# ── principal ─────────────────────────────────────────────────────────────────────────────────────────────────────
def respaldar():
    RESPALDO.mkdir(parents=True, exist_ok=True)
    for src, nombre in ((SERVIDOR, "servidor-appearances.dat"), (CLIENTE, "cliente-appearances.dat"), (CATALOGO, "catalog-content.json")):
        if not (RESPALDO / nombre).exists():
            shutil.copy2(src, RESPALDO / nombre)


def exportar(base, salida):
    data = (RESPALDO / "servidor-appearances.dat").read_bytes() if (RESPALDO / "servidor-appearances.dat").exists() else SERVIDOR.read_bytes()
    o = outfit_de(data, base)
    if o is None:
        sys.exit(f"no hay outfit {base}")
    cat = json.load(open(SPRITES_PNG / "catalog-content.json"))
    hojas = sorted((e["firstspriteid"], e["lastspriteid"], e["file"], e["spritetype"]) for e in cat if e["type"] == "sprite")
    dims = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}
    ids = sprites_de(o)
    tira = Image.new("RGBA", (TAM * len(ids), TAM), (0, 0, 0, 0))
    for k, sid in enumerate(ids):
        f, l, fich, st = next(h for h in hojas if h[0] <= sid <= h[1])
        w, h = dims[st]
        cols = 384 // w
        off = sid - f
        im = Image.open(SPRITES_PNG / fich).convert("RGBA").crop(((off % cols) * w, (off // cols) * h, (off % cols) * w + w, (off // cols) * h + h))
        tira.paste(im, (k * TAM + TAM - w, TAM - h))
    Path(salida).parent.mkdir(parents=True, exist_ok=True)
    tira.save(salida)
    print(f"{salida}: {len(ids)} imágenes del outfit {base}")


def main():
    if "--exportar" in sys.argv:
        exportar(int(sys.argv[sys.argv.index("--base") + 1]), sys.argv[sys.argv.index("--exportar") + 1])
        return
    respaldar()
    data_srv = (RESPALDO / "servidor-appearances.dat").read_bytes()
    data_cli = (RESPALDO / "cliente-appearances.dat").read_bytes()
    if data_srv != data_cli:
        sys.exit("los appearances de cliente y servidor del respaldo no son iguales")
    cat = [e for e in json.load(open(RESPALDO / "catalog-content.json")) if e.get(MARCA) is None]
    libres = ids_outfit(data_srv)
    siguiente = max(e["lastspriteid"] for e in cat if e["type"] == "sprite") + 1
    criaturas = sorted(p.parent for p in ARTE.glob("*/criatura.json"))
    if "--comprobar" in sys.argv:
        actual = json.load(open(CATALOGO))
        print(f"instaladas: {[e[MARCA] for e in actual if e.get(MARCA)]}; en arte/criaturas: {[c.name for c in criaturas]}")
        return
    extra = b""
    viejas = {e["file"] for e in json.load(open(CATALOGO)) if e.get(MARCA) or e.get(MARCA_OTSP) or e.get(MARCA_PROPIO)}
    for fich in viejas:
        (THINGS / fich).unlink(missing_ok=True)
    for carpeta in criaturas:
        cfg = json.load(open(carpeta / "criatura.json"))
        if cfg["id"] in libres:
            sys.exit(f"{carpeta.name}: el outfit {cfg['id']} ya existe en Tibia; elige otro id")
        base = outfit_de(data_srv, cfg["base"])
        if base is None or len(sprites_de(base)) != N:
            sys.exit(f"{carpeta.name}: la base {cfg['base']} no es un outfit de {N} imágenes")
        tira = Image.open(carpeta / "sprites.png").convert("RGBA")
        if tira.size != (TAM * N, TAM):
            sys.exit(f"{carpeta.name}: sprites.png debe medir {TAM * N}×{TAM}")
        imagenes = [tira.crop((k * TAM, 0, k * TAM + TAM, TAM)) for k in range(N)]
        hoja = cip_lzma(hoja_bmp(imagenes))
        fichero = f"sprites-{hashlib.sha256(hoja).hexdigest()}.bmp.lzma"
        (THINGS / fichero).write_bytes(hoja)
        ids = list(range(siguiente, siguiente + N))
        cat.append({"type": "sprite", "file": fichero, "spritetype": 3, "firstspriteid": ids[0], "lastspriteid": ids[-1], "area": 0, MARCA: carpeta.name})
        extra += ld(2, renumerar(base, cfg["id"], ids))
        print(f"{carpeta.name}: outfit {cfg['id']} (base {cfg['base']}), sprites {ids[0]}-{ids[-1]}, hoja {fichero[:20]}…")
        siguiente += N
        # comprobación: la hoja escrita se lee igual que la tira
        im = leer_cip(THINGS / fichero)
        assert im.crop((64, 0, 128, 64)).getchannel("A").getbbox() == imagenes[1].getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
    if SELECCION_OTSP.exists():  # sprites del OpenTibia Sprite Pack (scripts/importar-otsp.py)
        import importlib.util
        spec = importlib.util.spec_from_file_location("importar_otsp", RAIZ / "scripts/importar-otsp.py")
        otsp = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(otsp)
        extra_otsp, hojas_otsp, siguiente = otsp.construir(data_srv, siguiente, THINGS)
        extra += extra_otsp
        cat += hojas_otsp
    # arte propio (scripts/arte_propio.py): detrás del OTSP
    import importlib.util as _iu
    _spec = _iu.spec_from_file_location("arte_propio", RAIZ / "scripts/arte_propio.py")
    propio = _iu.module_from_spec(_spec)
    _spec.loader.exec_module(propio)
    extra_p, hojas_p, siguiente = propio.construir(sys.modules[__name__], data_srv, siguiente, THINGS)
    extra += extra_p
    cat += hojas_p
    nuevo = data_srv + extra
    SERVIDOR.write_bytes(nuevo)
    CLIENTE.write_bytes(nuevo)
    # el catálogo se escribe con el mismo formato que el de CipSoft: sin criaturas queda idéntico al respaldo
    texto = (RESPALDO / "catalog-content.json").read_text()
    nuevas = [e for e in cat if e.get(MARCA) or e.get(MARCA_OTSP) or e.get(MARCA_PROPIO)]
    if nuevas:
        cuerpo = ", \n".join("{\n" + ",\n".join(f'  "{k}":{json.dumps(v)}' for k, v in e.items()) + "\n}" for e in nuevas)
        texto = texto.rstrip()[:-1].rstrip() + ", \n" + cuerpo + "\n]\n"
    CATALOGO.write_text(texto)
    print(f"appearances: +{len(extra)} bytes en servidor y cliente ({len(criaturas)} criaturas); catálogo: {len(cat)} entradas")


if __name__ == "__main__":
    main()
