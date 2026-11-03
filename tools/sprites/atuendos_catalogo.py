#!/usr/bin/env python3
"""Pixel Studio, paso 1: catálogo de TODOS los atuendos (looktypes) del cliente 15.25 para el visor del panel.

Solo lee: appearances + catalog-content + hojas del cliente activo (client/otclient/data/things/1525, que incluye los
atuendos propios 2100-2103). Para no descomprimir LZMA de más usa el PNG ya decodificado de tools/map-editor cuando
existe con el mismo hash. Nombres: server/xml/outfits.xml y los Game.createMonsterType(...) con lookType.

Escribe en la carpeta de salida (privada: son sprites de CipSoft, NO publicar):
  catalogo.json                 {"atuendos": [{id, n, px, py, pz, capas, g: [cuadros por grupo], h: ["z-y-c" con dibujo]}]}
  a/<id>-z<z>-y<y>-c<c>.png     lámina: filas = direcciones (N, E, S, O), columnas = cuadros de todos los grupos
                                seguidos (normalmente 0 = reposo, 1-8 = caminar); celda 64×64, sprite abajo-derecha.
                                z = 0 a pie / 1 montado · y = 0 base / 1-2 addons · c = 0 imagen / 1 máscara de colores.

Uso:  python3 -I tools/sprites/atuendos_catalogo.py /var/lib/otmmo-panel/atuendos [/root/proyectos/ot-mmo]
Determinista: misma entrada, mismos archivos (PNG sin metadatos de fecha).
"""
import importlib.util
import json
import re
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
# Los assets no están en git: se leen de la instalación (2.º argumento; por defecto, este mismo repo).
DATOS = Path(sys.argv[2]) if len(sys.argv) > 2 else RAIZ
THINGS = DATOS / "client/otclient/data/things/1525"
PNG = DATOS / "tools/map-editor/data/sprites-png"
# Reutiliza el lector de protobuf y de hojas CIP (al importarse busca los assets junto a sí mismo: por eso desde DATOS).
spec = importlib.util.spec_from_file_location("ac", DATOS / "scripts/anadir-criaturas.py")
AC = importlib.util.module_from_spec(spec)
spec.loader.exec_module(AC)
DIMS = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}


def grupos(o):
    """[(px, py, pz, capas, cuadros, [sprite ids])] por grupo de cuadros, en orden."""
    out = []
    for f, _, v, _ in AC.campos(o):
        if f != 2:
            continue
        for f2, _, v2, _ in AC.campos(v):
            if f2 != 3:
                continue
            d, ids, cuadros = {}, [], 1
            for f3, t3, v3, _ in AC.campos(v2):
                if f3 in (1, 2, 3, 4):
                    d[f3] = v3
                elif f3 == 5:
                    if t3 == 2:  # repetido empaquetado
                        j = 0
                        while j < len(v3):
                            x, j = AC.varint(v3, j)
                            ids.append(x)
                    else:
                        ids.append(v3)
                elif f3 == 6:
                    cuadros = sum(1 for a, _, _, _ in AC.campos(v3) if a == 6) or 1
            out.append((d.get(1, 1), d.get(2, 1), d.get(3, 1), d.get(4, 1), cuadros, ids))
    return out


def nombres():
    n = {}
    for m in re.finditer(r'looktype="(\d+)"\s+name="([^"]+)"', (DATOS / "server/xml/outfits.xml").read_text("utf-8")):
        n.setdefault(int(m[1]), set()).add(m[2])
    dirs = [DATOS / "server/scripts", *sorted((DATOS / "server/canary").glob("data*/monster"))]
    for d in dirs:
        for f in sorted(d.rglob("*.lua")):
            t = f.read_text("utf-8", "replace")
            for m in re.finditer(r'createMonsterType\("([^"]+)"\)(.{0,400}?)lookType\s*=\s*(\d+)', t, re.S):
                n.setdefault(int(m[3]), set()).add(m[1])
    # ponytail: hasta 3 nombres por looktype; muchos monstruos comparten aspecto
    return {k: " · ".join(sorted(v)[:3]) + (" …" if len(v) > 3 else "") for k, v in n.items()}


def main():
    salida = Path(sys.argv[1])
    (salida / "a").mkdir(parents=True, exist_ok=True)
    cat = json.load(open(THINGS / "catalog-content.json"))
    datos = (THINGS / next(e["file"] for e in cat if e["type"] == "appearances")).read_bytes()
    hojas = sorted((e["firstspriteid"], e["lastspriteid"], e["file"], e["spritetype"]) for e in cat if e["type"] == "sprite")
    cache = {}

    def hoja(fich):
        if fich not in cache:
            png = PNG / fich.replace(".bmp.lzma", ".png")
            cache[fich] = Image.open(png).convert("RGBA") if png.exists() else AC.leer_cip(THINGS / fich)
        return cache[fich]

    def sprite(sid):
        f, _, fich, st = next(h for h in hojas if h[0] <= sid <= h[1])
        w, h = DIMS[st]
        off, cols = sid - f, 384 // w
        x, y = (off % cols) * w, (off // cols) * h
        return hoja(fich).crop((x, y, x + w, y + h)), w, h

    nom = nombres()
    lista = []
    for oid in sorted(AC.ids_outfit(datos)):
        g = grupos(AC.outfit_de(datos, oid))
        if not g:
            continue
        px, py, pz, capas = g[0][:4]
        cols = sum(gr[4] for gr in g)
        hay = []
        for z in range(pz):
            for y in range(py):
                for c in range(capas):
                    lam = Image.new("RGBA", (64 * cols, 64 * px), (0, 0, 0, 0))
                    col = 0
                    for (gx, gy, gz, gc, cuadros, ids) in g:
                        for a in range(cuadros):
                            for x in range(gx):
                                i = (((a * gz + z) * gy + y) * gx + x) * gc + c
                                if z < gz and y < gy and c < gc and i < len(ids) and ids[i]:
                                    im, w, h = sprite(ids[i])
                                    lam.paste(im, ((col + a) * 64 + 64 - w, x * 64 + 64 - h))
                        col += cuadros
                    if lam.getbbox():
                        hay.append(f"{z}-{y}-{c}")
                        lam.save(salida / "a" / f"{oid}-z{z}-y{y}-c{c}.png", optimize=True)
        lista.append({"id": oid, "n": nom.get(oid, ""), "px": px, "py": py, "pz": pz, "capas": capas,
                      "g": [gr[4] for gr in g], "h": hay})
        if len(cache) > 300:  # ponytail: memoria acotada; las hojas se reabren si hacen falta
            cache.clear()
    (salida / "catalogo.json").write_text(json.dumps({"atuendos": lista}, ensure_ascii=False, separators=(",", ":")))
    print(f"{len(lista)} atuendos -> {salida}")


if __name__ == "__main__":
    main()
