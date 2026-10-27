#!/usr/bin/env python3
"""Saca de server/world/otmmo.otbm la silueta de lo construido a maps/atlas/construido.png (1 px = 1 tile, 3072x3072:
TAM del mapa combinado desde el 23-oct). Uso: python3 -I extraer_construido.py

Tierra = casilla de los pisos 5-7 con suelo que no es agua ni lava (ciénaga, montañas, acantilados y mesetas del piso 6 cuentan
como tierra: antes solo se miraba lo pisable del piso 7 y las cordilleras y la Meseta del Umbral salían como mar). Lo
lee render_atlas.py para dibujar la tierra de las regiones que el atlas no trae como polígono (7-10).
27-oct: TAM 3072 (antes 2304) y regiones 7-10.
"""
import re
import sys
from pathlib import Path
import numpy as np
from PIL import Image
R = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(R / "tools/map-editor/scripts"))
import validar_otbm as v  # noqa: E402
TAM = 3072
ob = v.cargar_objetos(v.APPEARANCES)
# agua y lava por nombre (server/xml/items.xml): no son tierra
xml = (R / "server/xml/items.xml").read_text(encoding="utf-8", errors="replace")
agua = set()
for m in re.finditer(r'<item (?:id="(\d+)"|fromid="(\d+)" toid="(\d+)")[^>]*name="([^"]*)"', xml):
    if re.search(r"water|lava", m.group(4).lower()):
        agua.update([int(m.group(1))] if m.group(1) else range(int(m.group(2)), int(m.group(3)) + 1))
m = v.leer_mapa(R / "server/world/otmmo.otbm")
a = np.zeros((TAM, TAM), np.uint8)
for (x, y, z), val in m["casillas"].items():
    if 5 <= z <= 7 and x < TAM and y < TAM:
        suelos = [i for i, _, _ in val[2] if ob.get(i)]
        if suelos and suelos[0] not in agua:
            a[y, x] = 255
Image.fromarray(a).convert("1").save(Path(__file__).with_name("construido.png"), optimize=True)
print(f"construido.png: {int((a > 0).sum())} casillas de tierra; caja {Image.fromarray(a).getbbox()}")
