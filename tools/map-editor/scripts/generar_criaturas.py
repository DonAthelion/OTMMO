#!/usr/bin/env python3
"""Genera el XML de criaturas del editor con los monstruos propios de OT-MMO.

Lee las definiciones Lua (nombre + outfit) de:
  server/scripts/monstruos/*.lua, server/scripts/cripta/monstruos.lua, server/scripts/combate/sala_prueba.lua
y escribe tools/map-editor/data/editor/monsters.xml = monstruos propios + la lista de YATME (yatme/data/creatures).
El servidor del editor lo sirve en /data/creatures/monsters.xml (variable CREATURES_XML de arrancar.sh).

Solo lectura sobre server/. Uso: generar_criaturas.py [--salida RUTA]
"""
import re
import sys
from pathlib import Path
from xml.sax.saxutils import quoteattr

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parents[2]
FUENTES = sorted((RAIZ / "server/scripts/monstruos").glob("*.lua")) + [
    RAIZ / "server/scripts/cripta/monstruos.lua",
    RAIZ / "server/scripts/combate/sala_prueba.lua",
]
BASE = RAIZ / "tools/map-editor/yatme/data/creatures/monsters.xml"
SALIDA = RAIZ / "tools/map-editor/data/editor/monsters.xml"

RE_NOMBRE = re.compile(r'^\s*nombre\s*=\s*"([^"]+)"', re.M)
RE_CREATE_CONST = re.compile(r'createMonsterType\(NOMBRE\)')
RE_CONST = re.compile(r'^local\s+NOMBRE\s*=\s*"([^"]+)"', re.M)
RE_OUTFIT = re.compile(r'\boutfit\s*=\s*\{([^}]*)\}')
CAMPOS = {"lookType": "looktype", "lookHead": "lookhead", "lookBody": "lookbody",
          "lookLegs": "looklegs", "lookFeet": "lookfeet", "lookAddons": "lookaddons", "lookTypeEx": "lookitem"}


def outfit(texto):
    return {CAMPOS[k]: v for k, v in re.findall(r'(\w+)\s*=\s*(\d+)', texto) if k in CAMPOS}


def monstruos_de(ruta: Path):
    src = ruta.read_text(encoding="utf-8")
    nombres = [(m.start(), m.group(1)) for m in RE_NOMBRE.finditer(src)]
    const = RE_CONST.search(src)
    if const:
        nombres += [(m.start(), const.group(1)) for m in RE_CREATE_CONST.finditer(src)]
    nombres.sort()
    for m in RE_OUTFIT.finditer(src):
        previos = [n for pos, n in nombres if pos < m.start()]
        # «outfit = def.outfit» no casa (sin llaves); cada outfit literal pertenece al último «nombre =» anterior,
        # o a la constante NOMBRE si lo más cercano es createMonsterType(NOMBRE) (sala_prueba.lua).
        nombre = previos[-1] if previos else None
        if nombre:
            yield nombre, outfit(m.group(1))


def main(argv):
    salida = Path(argv[argv.index("--salida") + 1]) if "--salida" in argv else SALIDA
    propios = {}
    for f in FUENTES:
        for nombre, attrs in monstruos_de(f):
            propios[nombre] = attrs
    filas = ['<?xml version="1.0" encoding="UTF-8"?>', "<monsters>",
             "  <!-- OT-MMO: generado por tools/map-editor/scripts/generar_criaturas.py; no editar a mano -->"]
    for nombre, attrs in sorted(propios.items()):
        a = " ".join(f'{k}="{v}"' for k, v in attrs.items())
        filas.append(f"  <monster name={quoteattr(nombre)} {a}/>")
    filas.append("  <!-- Lista base de YATME -->")
    for linea in BASE.read_text(encoding="utf-8").splitlines():
        m = re.search(r'name="([^"]+)"', linea)
        if linea.strip().startswith("<monster ") and m and m.group(1) not in propios:
            filas.append(linea)
    filas.append("</monsters>")
    salida.parent.mkdir(parents=True, exist_ok=True)
    salida.write_text("\n".join(filas) + "\n", encoding="utf-8")
    print(f"{salida}: {len(propios)} monstruos propios: {', '.join(sorted(propios))}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
