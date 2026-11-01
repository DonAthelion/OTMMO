#!/usr/bin/env python3
"""Reglas de colocación de muebles medidas en el mapa global de Tibia (todas las apariciones):
- de pared (estanterías, armarios, cómodas, chimeneas, hornos…): en qué lado tienen el muro (N/S/E/O);
- colgados (flag «hang» o en la casilla del muro): si el muro es horizontal (vecinos E/O) o vertical (N/S);
- camas: con qué pieza y en qué desplazamiento va cada mitad;
- sillas: en qué lado tienen la mesa.
  python3 -I tools/map-editor/scripts/referencia/medir_muebles.py SALIDA.json"""
import sys, re, json, collections
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np, tibia, render
T = tibia.tiles(); APP = render.load_app(); N, FC, EX = tibia.items_xml()
nm = lambda i: N.get(int(i), '') or ''
its = np.asarray(T['it']); ns = np.asarray(T['n'])
key = (T['z'].astype(np.int64) << 32) | (T['y'].astype(np.int64) << 16) | T['x'].astype(np.int64)
orden = np.argsort(key); ks = key[orden]


def fila(x, y, z):
    k = (z << 32) | (y << 16) | x; i = np.searchsorted(ks, k)
    return orden[i] if i < len(ks) and ks[i] == k else -1


def items(r): return [int(i) for i in its[r][:ns[r]]] if r >= 0 else []


ESMURO = np.zeros(65536, bool); MESA = np.zeros(65536, bool)
for i, n in N.items():
    if i < 65536:
        if (('wall' in n and not re.search('lamp|torch|fountain|shelf', n)) or 'pillar' in n or 'window' in n) and not APP.get(i, {}).get('ground'): ESMURO[i] = True
        if re.search(r'\btable\b|counter', n): MESA[i] = True
PARED = re.compile(r'bookcase|wardrobe|drawers|dresser|cupboard|cabinet|fireplace|^oven$|chimney|shelf|trunk|locker|harp|piano|organ|clock|sink|wash', re.I)
CAMA = re.compile(r'(^| )bed$|^bed |bunk', re.I); SILLA = re.compile(r'chair|stool|throne|sofa', re.I)
D4 = {'N': (0, -1), 'S': (0, 1), 'E': (1, 0), 'O': (-1, 0)}
cand = set(i for i, n in N.items() if i < 65536 and (PARED.search(n) or CAMA.search(n) or SILLA.search(n) or APP.get(i, {}).get('hang')))
pres = np.isin(its, list(cand)) & (np.arange(tibia.NMAX)[None, :] < ns[:, None])
filas = np.nonzero(pres.any(1))[0]
lado = collections.defaultdict(collections.Counter); orient = collections.defaultdict(collections.Counter)
cama = collections.defaultdict(collections.Counter); silla = collections.defaultdict(collections.Counter)
for r in filas:
    x, y, z = int(T['x'][r]), int(T['y'][r]), int(T['z'][r]); aqui = items(r)
    vec = {d: items(fila(x + dx, y + dy, z)) for d, (dx, dy) in D4.items()}
    muro = {d: any(ESMURO[i] for i in v) for d, v in vec.items()}
    enmuro = any(ESMURO[i] for i in aqui)
    for i in aqui:
        if i not in cand: continue
        n = nm(i)
        if APP.get(i, {}).get('hang') or (enmuro and not CAMA.search(n) and not SILLA.search(n)):
            h, v = muro['E'] or muro['O'], muro['N'] or muro['S']
            orient[i]['H' if h and not v else 'V' if v and not h else 'esquina' if h and v else 'sin_muro'] += 1
        elif CAMA.search(n):
            for d, v in vec.items():
                for j in v:
                    if CAMA.search(nm(j)): cama[i][f'{d}:{j}'] += 1
        elif SILLA.search(n):
            for d, v in vec.items():
                if any(MESA[j] for j in v): silla[i][d] += 1
        else:
            for d in D4:
                if muro[d]: lado[i][d] += 1


def regla(c, minimo=8):
    out = {}
    for i, cnt in c.items():
        tot = sum(cnt.values())
        if tot >= minimo:
            out[str(i)] = {'nombre': nm(i), 'n': tot, 'reparto': dict(cnt.most_common(4)), 'manda': cnt.most_common(1)[0][0], 'cuota': round(cnt.most_common(1)[0][1] / tot, 2)}
    return out


R = {'fuente': 'otservbr.otbm (Canary v3.6.1), medir_muebles.py', 'pared': regla(lado), 'colgado': regla(orient), 'cama': regla(cama, 4), 'silla': regla(silla)}
Path(sys.argv[1]).write_text(json.dumps(R, ensure_ascii=False, indent=1))
for k in ('pared', 'colgado', 'cama', 'silla'): print(k, len(R[k]), list(R[k].items())[:2])
