#!/usr/bin/env python3
"""Mide la decoración de un mapa con los criterios de la guía de mapping (vault OT-MMO/mapas/guia-mapping-tibia.md).

  python3 -I tools/map-editor/scripts/medir_deco.py maps/vigilia/vigilia.otbm [--caja x0,y0,x1,y1] [--semilla N]

Cifras (piso 7, dentro de la caja; por defecto la isla de Vigilia):
- densidad de decoración sobre hierba y sobre calle (objetos que no son suelo, borde, muro ni puerta);
- matas, arbustos/árboles, flores, piedras por cada 100 casillas de hierba;
- bordes de hierba encima del pavimento (por casilla de calle);
- bancos: piezas sueltas (2370 sin 2371 al E, 2371 sin 2370 al W, 2372 sin 2373 al S, 2373 sin 2372 al N) y pares;
- farolas 2109: cuántas y distancia Manhattan a la farola más cercana (mínimo, mediana, máximo);
- «prueba del vacío» (§3.1): en 200 pantallas de 15×11 al azar con ≥ 50 % de hierba, % que tiene ≥ 1 árbol o
  arbusto, ≥ 3 matas y ≥ 1 objeto no vegetal.
"""
import random
import re
import statistics
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validar_otbm as v  # noqa: E402

NOMBRES = {}
for it in ET.parse(v.ITEMS_XML).getroot():
    ids = [int(it.get("id"))] if it.get("id") else range(int(it.get("fromid")), int(it.get("toid")) + 1)
    for i in ids:
        NOMBRES[i] = it.get("name", "")

TUFTS = {6215, 6216, 6217, 6218, 21935}
VEG = re.compile(r"\b(tree|bush|fir|beech|willow|poplar|sycamore|pine|maple|birch|dwarf tree)\b", re.I)
FLOR = re.compile(r"flower|blossom", re.I)
PIEDRA = {1854, 1855, 1856, 1857, 1858} | set(range(1100, 1112))
NO_VEG = re.compile(r"street lamp|bench|stone|rocks|sign|barrel|dustbin|crate|fence|statue|fountain|chopped wood|bollard|hawser|lamp|basin|boat", re.I)
SUELO_HIERBA = {"grass", "lush grass"}
CALLE = {870}   # cobbled pavement (el «cobblestone» de los pinceles)


def es_estructura(i, objetos):
    n = NOMBRES.get(i, "")
    return objetos.get(i) or n in ("grass", "sand", "earth", "dirt", "shallow water", "stone floor", "wooden floor") and i not in TUFTS \
        or n.endswith(" wall") or n.endswith("window") or "door" in n or n.endswith("roof") or n == "archway"


def main(argv):
    ruta = Path(argv[0])
    caja = (1288, 1298, 1512, 1500)
    if "--caja" in argv:
        caja = tuple(int(c) for c in argv[argv.index("--caja") + 1].split(","))
    rnd = random.Random(int(argv[argv.index("--semilla") + 1]) if "--semilla" in argv else 7)
    objetos = v.cargar_objetos(v.APPEARANCES)
    m = v.leer_mapa(ruta)["casillas"]
    dentro = lambda x, y: caja[0] <= x <= caja[2] and caja[1] <= y <= caja[3]
    hierba, calle = {}, {}
    for (x, y, z), (_, casa, items, _) in m.items():
        if z != 7 or not dentro(x, y) or not items:
            continue
        suelos = [i for i, _, _ in items if objetos.get(i)]
        if not suelos:
            continue
        g = suelos[0]
        deco = [i for i, _, _ in items if not es_estructura(i, objetos) or i in TUFTS]
        if NOMBRES.get(g) in SUELO_HIERBA and casa is None:
            hierba[(x, y)] = (deco, [i for i, _, _ in items])
        elif g in CALLE:
            calle[(x, y)] = (deco, [i for i, _, _ in items])
    n_h = len(hierba)
    cuenta = lambda f, d: sum(1 for de, _ in d.values() for i in de if f(i))
    tufts = cuenta(lambda i: i in TUFTS, hierba)
    veg = cuenta(lambda i: bool(VEG.search(NOMBRES.get(i, ""))), hierba)
    flor = cuenta(lambda i: bool(FLOR.search(NOMBRES.get(i, ""))), hierba)
    piedra = cuenta(lambda i: i in PIEDRA, hierba)
    dens_h = sum(len(de) for de, _ in hierba.values()) / max(1, n_h)
    dens_c = sum(len(de) for de, _ in calle.values()) / max(1, len(calle))
    bordes_calle = sum(1 for _, todos in calle.values() for i in todos[1:] if NOMBRES.get(i) == "grass" and i not in TUFTS) / max(1, len(calle))
    # bancos
    tiene = lambda x, y, i: (x, y, 7) in m and any(it[0] == i for it in m[(x, y, 7)][2])
    sueltos = pares = 0
    for (x, y, z), (_, _, items, _) in m.items():
        if z != 7 or not dentro(x, y):
            continue
        for i, _, _ in items:
            if i == 2370:
                pares += tiene(x + 1, y, 2371); sueltos += not tiene(x + 1, y, 2371)
            elif i == 2371:
                sueltos += not tiene(x - 1, y, 2370)
            elif i == 2372:
                pares += tiene(x, y + 1, 2373); sueltos += not tiene(x, y + 1, 2373)
            elif i == 2373:
                sueltos += not tiene(x, y - 1, 2372)
    farolas = [(x, y) for (x, y, z), (_, _, items, _) in m.items() if z == 7 and dentro(x, y) and any(i == 2109 for i, _, _ in items)]
    dist = [min(abs(a - c) + abs(b - d) for (c, d) in farolas if (c, d) != (a, b)) for (a, b) in farolas] if len(farolas) > 1 else [0]
    # prueba del vacío
    xs = [p[0] for p in hierba]; ys = [p[1] for p in hierba]
    probadas = ok = 0
    intentos = 0
    while probadas < 200 and intentos < 20000:
        intentos += 1
        x0, y0 = rnd.randint(min(xs), max(xs) - 14), rnd.randint(min(ys), max(ys) - 10)
        celdas = [(x, y) for x in range(x0, x0 + 15) for y in range(y0, y0 + 11)]
        h = [c for c in celdas if c in hierba]
        if len(h) < 0.5 * len(celdas):
            continue
        probadas += 1
        objs = [i for c in celdas for i in (hierba.get(c) or calle.get(c) or ([], []))[0]]
        objs += [i for c in celdas if (c[0], c[1], 7) in m and c not in hierba and c not in calle
                 for i, _, _ in m[(c[0], c[1], 7)][2] if NO_VEG.search(NOMBRES.get(i, ""))]
        a = sum(1 for i in objs if VEG.search(NOMBRES.get(i, "")))
        t = sum(1 for i in objs if i in TUFTS)
        nv = sum(1 for i in objs if NO_VEG.search(NOMBRES.get(i, "")) or i in PIEDRA)
        ok += a >= 1 and t >= 3 and nv >= 1
    print(f"[{ruta}] caja {caja}")
    print(f"  hierba {n_h} casillas: densidad deco {dens_h:.2f}/casilla | por 100: matas {100 * tufts / max(1, n_h):.1f}, "
          f"árboles+arbustos {100 * veg / max(1, n_h):.1f}, flores {100 * flor / max(1, n_h):.1f}, piedras {100 * piedra / max(1, n_h):.1f}")
    print(f"  calle {len(calle)} casillas: densidad deco {dens_c:.2f}/casilla, bordes de hierba encima {bordes_calle:.2f}/casilla")
    print(f"  bancos: {pares} pares, {sueltos} piezas sueltas")
    print(f"  farolas: {len(farolas)}; distancia a la más cercana min {min(dist)} mediana {statistics.median(dist)} max {max(dist)}")
    print(f"  prueba del vacío: {ok}/{probadas} pantallas pasan ({100 * ok / max(1, probadas):.0f} %)")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
