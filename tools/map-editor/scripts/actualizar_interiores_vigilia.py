#!/usr/bin/env python3
"""Pone al día maps/vigilia/vigilia-interiores.json (lo lee validar_interiores.mts) con el templo y los talleres de
Vigilia por barrios, a partir de anclas.json (generar_vigilia_barrios.mts).

  python3 -I tools/map-editor/scripts/actualizar_interiores_vigilia.py ANCLAS.json INTERIORES.json
"""
import json, sys
from pathlib import Path
A = json.loads(Path(sys.argv[1]).read_text()); F = Path(sys.argv[2]); D = json.loads(F.read_text())
an = A['anclas']; p = lambda q: {'x': q[0], 'y': q[1], 'z': q[2]}
T = A['templo']
nuevos = {
    'templo': {'id': 'templo', 'nombre': 'Templo del Último Faro', 'tipo': 'templo', 'semillas': [p(T)],
               'npc': [{'nombre': 'Hermana Lys', 'pos': p(an['npc:Hermana Lys'][0])}, {'nombre': 'Corvo', 'pos': p(an['npc:Corvo'][0])}],
               'libres': [{'nombre': 'punto del pueblo (templo)', 'pos': p(T)}], 'caja': {'x0': 1501, 'y0': 1381, 'x1': 1523, 'y1': 1399}},
}
ITEM = {'herreria': (3458, 'yunque', 46101), 'alquimia': (8995, 'aparato', 46102), 'carpinteria': (2743, 'tajo', 46103), 'sastreria': (24414, 'mesa de costura', 46104), 'cocina': (2535, 'horno', 46105)}
NOM = {'herreria': 'Herrería', 'alquimia': 'Alquimia', 'carpinteria': 'Carpintería', 'sastreria': 'Sastrería', 'cocina': 'Cocina'}
for of, (item, n, aid) in ITEM.items():
    e = an[f'taller_{of}:estacion:{of}'][0]
    nuevos[of] = {'id': of, 'nombre': f'Barrio de los Oficios: {NOM[of]}', 'tipo': 'taller', 'semillas': [p([e[0], e[1] + 2, e[2]])],
                  'estaciones': [{'nombre': f'{n} ({of}, aid {aid})', 'pos': p(e), 'item': item}]}
D['interiores'] = [nuevos.get(i['id'], i) for i in D['interiores']]
F.write_text(json.dumps(D, ensure_ascii=False, indent=1) + '\n')
print('interiores al día:', ', '.join(nuevos))
