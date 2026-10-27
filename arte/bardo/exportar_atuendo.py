#!/usr/bin/env python3
"""Exporta un atuendo de jugador de Tibia (appearances 15.25) a láminas PNG para compararlo con los propios.

  python3 -I arte/bardo/exportar_atuendo.py 128 /ruta/salida     # Ciudadano
  python3 -I arte/bardo/exportar_atuendo.py --objeto 2950 /ruta/salida   # objeto (laúd): una PNG por sprite
  python3 -I arte/bardo/exportar_atuendo.py --efecto 13 /ruta/salida     # efecto / --misil 5: idem

Escribe en la carpeta de salida (rejilla de 64×64; filas = N, E, S, O; columna 0 = reposo, 1-8 = pasos de caminar):
  base.png / mascara.png            sin montar, sin addons (z=0, y=0)
  montado.png / montado_mascara.png montado (z=1, y=0), si el atuendo lo tiene
  addon1*.png / addon2*.png         addons (y=1, y=2)
Orden de los sprites en el protobuf: cuadro, z, y, x (dirección), capa (0 = base, 1 = máscara de colores).
"""
import importlib.util
import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("ac", RAIZ / "scripts/anadir-criaturas.py")
AC = importlib.util.module_from_spec(spec)
spec.loader.exec_module(AC)
PNG = RAIZ / "tools/map-editor/data/sprites-png"
DIMS = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}


def grupos(o):
    """[(px, py, pz, capas, cuadros, [sprite ids])] por grupo (0 = reposo, 1 = caminar)."""
    out = []
    for f, t, v, _ in AC.campos(o):
        if f != 2:
            continue
        for f2, t2, v2, _ in AC.campos(v):
            if f2 != 3:
                continue
            d, ids, cuadros = {}, [], 1
            for f3, t3, v3, _ in AC.campos(v2):
                if f3 in (1, 2, 3, 4):
                    d[f3] = v3
                elif f3 == 5:
                    ids.append(v3)
                elif f3 == 6:
                    cuadros = sum(1 for a, _, _, _ in AC.campos(v3) if a == 6) or 1
            out.append((d.get(1, 1), d.get(2, 1), d.get(3, 1), d.get(4, 1), cuadros, ids))
    return out


CAMPO = {"--objeto": 1, "--efecto": 3, "--misil": 4}


def cosa_de(datos, campo, cid):
    for f, t, v, _ in AC.campos(datos):
        if f == campo:
            for f2, t2, v2, _ in AC.campos(v):
                if f2 == 1:
                    if v2 == cid:
                        return v
                    break
    return None


def main():
    modo = sys.argv[1] if sys.argv[1] in CAMPO else None
    args = sys.argv[2:] if modo else sys.argv[1:]
    oid, salida = int(args[0]), Path(args[1])
    datos = (RAIZ / "server/canary/data/items/appearances.dat").read_bytes()
    o = cosa_de(datos, CAMPO[modo], oid) if modo else AC.outfit_de(datos, oid)
    if o is None:
        sys.exit(f"no hay atuendo {oid}")
    cat = json.load(open(PNG / "catalog-content.json"))
    hojas = sorted((e["firstspriteid"], e["lastspriteid"], e["file"], e["spritetype"]) for e in cat if e["type"] == "sprite")
    cache = {}

    def sprite(sid):
        f, l, fich, st = next(h for h in hojas if h[0] <= sid <= h[1])
        w, h = DIMS[st]
        if fich not in cache:
            cache[fich] = Image.open(PNG / fich).convert("RGBA")
        off, cols = sid - f, 384 // w
        im = cache[fich].crop(((off % cols) * w, (off // cols) * h, (off % cols) * w + w, (off // cols) * h + h))
        lienzo = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        lienzo.paste(im, (64 - w, 64 - h))
        return lienzo

    g = grupos(o)
    salida.mkdir(parents=True, exist_ok=True)
    if modo:
        for k, sid in enumerate(g[0][5]):
            sprite(sid).save(salida / f"{oid}_{k:02d}.png")
        print(f"{modo[2:]} {oid}: {len(g[0][5])} sprites (px, py, pz, capas, cuadros = {g[0][:5]}) -> {salida}")
        return
    px, py, pz, capas = g[0][:4]
    for z in range(pz):
        for y in range(py):
            for capa in range(capas):
                lam = Image.new("RGBA", (64 * 9, 64 * px), (0, 0, 0, 0))
                col = 0
                for (gx, gy, gz, gc, cuadros, ids) in g:
                    for a in range(cuadros):
                        for x in range(px):
                            i = (((a * gz + z) * gy + y) * gx + x) * gc + capa
                            if i < len(ids):
                                lam.paste(sprite(ids[i]), ((col + a) * 64, x * 64))
                    col += cuadros
                pref = ("montado" if z else "base") if y == 0 else f"addon{y}" + ("_montado" if z else "")
                nombre = pref + ("_mascara" if capa else "") + ".png"
                if pref == "base" and capa:
                    nombre = "mascara.png"
                lam.save(salida / nombre)
    print(f"{oid}: grupos {[(a[:5]) for a in g]} -> {salida}")


if __name__ == "__main__":
    main()
