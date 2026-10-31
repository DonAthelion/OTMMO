#!/usr/bin/env python3
"""rutas_qa.json + anclas.json (generar_vigilia_barrios.mts) → zz_vigilia_qa_rutas.lua para la sonda de prueba.
  python3 -I tools/map-editor/scripts/rutas_qa_a_lua.py DIR_VIGILIA_B SALIDA.lua"""
import json, sys
from pathlib import Path
d = Path(sys.argv[1]); R = json.loads((d / 'rutas_qa.json').read_text()); A = json.loads((d / 'anclas.json').read_text())
t = lambda p: '{%d,%d,%d}' % tuple(p)
lin = ['-- GENERADO (solo para la prueba aislada): rutas del templo a cada objetivo de Vigilia por barrios', 'VB_RUTAS = {']
for n, pts in R.items(): lin.append(f'\t[{json.dumps(n)}] = {{ {", ".join(t(p) for p in pts)} }},')
lin.append('}')
IT = {'herreria': 3458, 'alquimia': 8995, 'carpinteria': 2743, 'sastreria': 24414, 'cocina': 2535}
lin.append('VB_ESTACIONES = {')
for of, it in IT.items(): p = A['anclas'][f'taller_{of}:estacion:{of}'][0]; lin.append(f'\t{of} = {{ {p[0]}, {p[1]}, {p[2]}, {it} }},')
lin.append('}')
Path(sys.argv[2]).write_text('\n'.join(lin) + '\n'); print(sys.argv[2], len(R), 'rutas')
