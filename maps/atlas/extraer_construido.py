#!/usr/bin/env python3
"""Saca de server/world/otmmo.otbm la silueta de lo construido (piso 7, casillas pisables) a maps/atlas/construido.png (1 px = 1 tile, 2304x2304)."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
R = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(R / "tools/map-editor/scripts"))
import validar_otbm as v  # noqa: E402
ob = v.cargar_objetos(v.APPEARANCES)
imp = set()
for f, val in v._campos(v.APPEARANCES.read_bytes()):
    if f != 1:
        continue
    iid, fl = None, set()
    for f2, v2 in v._campos(val):
        if f2 == 1:
            iid = v2
        elif f2 == 3:
            fl = {a for a, _ in v._campos(v2)}
    if iid is not None and 13 in fl:
        imp.add(iid)
m = v.leer_mapa(R / "server/world/otmmo.otbm")
a = np.zeros((2304, 2304), np.uint8)
for (x, y, z), val in m["casillas"].items():
    if z == 7:
        s = [i for i, _, _ in val[2] if ob.get(i)]
        if s and s[-1] not in imp:
            a[y, x] = 255
Image.fromarray(a).convert("1").save(Path(__file__).with_name("construido.png"), optimize=True)
