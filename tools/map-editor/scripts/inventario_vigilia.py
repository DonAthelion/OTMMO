#!/usr/bin/env python3
"""Inventario de TODO lo que depende de coordenadas dentro de Vigilia (para mover servicios en el rediseño).

  python3 -I tools/map-editor/scripts/inventario_vigilia.py [--caja x0,y0,x1,y1] > salida.json

Busca:
1. En el código y los datos (server/scripts, server/xml, server/world/*.xml, maps/vigilia/*.json|xml, server/canary/data
   propio si lo hay): tríos x,y,z dentro de la caja, en las formas Position(x, y, z), {x = .., y = .., z = ..},
   [x, y, z], x="" y="" z="" (y entryx/entryy/entryz). Devuelve archivo, línea, coordenadas y la línea recortada.
2. En el mapa (volcado de maps/vigilia/vigilia.otbm por otbmdump): objetos con actionid/uniqueid, puertas de casa,
   teleports, textos (carteles) dentro de la caja.
3. Casas (vigilia-house.xml) dentro de la caja.
"""
import json, re, sys, xml.etree.ElementTree as ET
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
CAJA = (1440, 1300, 1665, 1500)
for i, a in enumerate(sys.argv):
    if a == '--caja': CAJA = tuple(int(v) for v in sys.argv[i + 1].split(','))
ZS = range(3, 10)
dentro = lambda x, y, z: CAJA[0] <= x <= CAJA[2] and CAJA[1] <= y <= CAJA[3] and z in ZS

PATS = [
    re.compile(r'Position\s*\(\s*(\d{3,5})\s*,\s*(\d{3,5})\s*,\s*(\d{1,2})\s*\)'),
    re.compile(r'x\s*=\s*(\d{3,5})\s*,\s*y\s*=\s*(\d{3,5})\s*,\s*z\s*=\s*(\d{1,2})'),
    re.compile(r'\[\s*(\d{3,5})\s*,\s*(\d{3,5})\s*,\s*(\d{1,2})\s*\]'),
    re.compile(r'\{\s*(\d{3,5})\s*,\s*(\d{3,5})\s*,\s*(\d{1,2})\s*\}'),
    re.compile(r'\bx="(\d{3,5})"\s+y="(\d{3,5})"\s+z="(\d{1,2})"'),
    re.compile(r'entryx="(\d{3,5})"\s+entryy="(\d{3,5})"\s+entryz="(\d{1,2})"'),
    re.compile(r'"x"\s*:\s*(\d{3,5})\s*,\s*"y"\s*:\s*(\d{3,5})\s*,\s*"z"\s*:\s*(\d{1,2})'),
]
CAJA4 = re.compile(r'\{\s*(1\d{3})\s*,\s*(1\d{3})\s*,\s*(1\d{3})\s*,\s*(1\d{3})\s*[,}]')
# Multilínea (JSON indentado): [\n 1562,\n 1421,\n 7\n ]
MULTI = re.compile(r'\[\s*(\d{3,5}),\s*(\d{3,5}),\s*(\d{1,2})\s*\]', re.S)

RUTAS = ['server/scripts', 'server/xml', 'server/world', 'maps/vigilia', 'server/canary/data/scripts',
         'server/canary/data/npclib', 'server/canary/data-otservbr-global/npc', 'tools/bot', 'web/src', 'database']
EXT = {'.lua', '.xml', '.json', '.ts', '.js', '.sql', '.py', '.mts'}
SALTA = re.compile(r'\.bak|node_modules|/dist|vigilia-interiores\.json$|construccion\.json$|data-otservbr-global/npc')


def codigo():
    out = []
    for r in RUTAS:
        base = RAIZ / r
        if not base.exists(): continue
        for f in base.rglob('*'):
            if not f.is_file() or f.suffix not in EXT or SALTA.search(str(f)) or f.stat().st_size > 8_000_000: continue
            try: s = f.read_text(errors='ignore')
            except Exception: continue
            vistos = set()
            lines = s.split('\n')
            for n, l in enumerate(lines, 1):
                for p in PATS:
                    for m in p.finditer(l):
                        x, y, z = map(int, m.groups())
                        if dentro(x, y, z) and (n, x, y, z) not in vistos:
                            vistos.add((n, x, y, z)); out.append(dict(archivo=str(f.relative_to(RAIZ)), linea=n, pos=[x, y, z], texto=l.strip()[:140]))
                for m in CAJA4.finditer(l):
                    a, b, c, d = map(int, m.groups())
                    if a <= CAJA[2] and c >= CAJA[0] and b <= CAJA[3] and d >= CAJA[1] and a < c and b < d:
                        out.append(dict(archivo=str(f.relative_to(RAIZ)), linea=n, caja=[a, b, c, d], texto=l.strip()[:140]))
            if f.suffix == '.json':
                for m in MULTI.finditer(s):
                    x, y, z = map(int, m.groups())
                    n = s.count('\n', 0, m.start()) + 1
                    if dentro(x, y, z) and not any(v[1:] == (x, y, z) and abs(v[0] - n) < 5 for v in vistos):
                        vistos.add((n, x, y, z)); out.append(dict(archivo=str(f.relative_to(RAIZ)), linea=n, pos=[x, y, z], texto='(json)'))
    return out


def mapa(dump):
    out = []
    p = dump / 'extra.tsv'
    if not p.exists(): return out
    for l in open(p, encoding='latin-1'):
        c = l.rstrip('\n').split('\t')
        if len(c) < 14 or c[3] == '-1': continue
        x, y, z = int(c[0]), int(c[1]), int(c[2])
        if not dentro(x, y, z): continue
        iid, aid, uid, dep, door, tx, ty, tz = (int(v) for v in c[4:12])
        txt = c[14] if len(c) > 14 else ''
        if aid or uid or dep or door or tx or txt:
            out.append(dict(pos=[x, y, z], id=iid, aid=aid, uid=uid, depot=dep, puerta_casa=door, destino=[tx, ty, tz] if tx else None, texto=txt[:80]))
    return out


def zonas_y_spawns(dump):
    import collections
    zc = collections.Counter()
    for l in open(dump / 'extra.tsv', encoding='latin-1'):
        c = l.rstrip('\n').split('\t')
        if len(c) > 4 and c[4] == 'ZONE' and dentro(int(c[0]), int(c[1]), int(c[2])):
            for zid in c[5:]: zc[int(zid)] += 1
    nombres = {int(z.get('zoneid')): z.get('name') for z in ET.parse(RAIZ / 'maps/vigilia/vigilia-zones.xml').getroot()}
    sp = collections.Counter()
    for m in ET.parse(RAIZ / 'maps/vigilia/vigilia-monster.xml').getroot():
        cx, cy, cz = int(m.get('centerx')), int(m.get('centery')), int(m.get('centerz'))
        for c in m:
            x, y = cx + int(c.get('x', 0)), cy + int(c.get('y', 0))
            if dentro(x, y, cz): sp[(c.get('name'), cz)] += 1
    return dict(zonas={nombres.get(k, str(k)): v for k, v in zc.items()}, spawns=[[n, z, v] for (n, z), v in sp.items()])


def casas():
    hs = []
    for h in ET.parse(RAIZ / 'maps/vigilia/vigilia-house.xml').getroot():
        a = h.attrib; x, y, z = int(a['entryx']), int(a['entryy']), int(a['entryz'])
        if dentro(x, y, z): hs.append(dict(id=int(a['houseid']), nombre=a['name'], entrada=[x, y, z], size=int(a['size']), sede=a.get('guildhall') == 'true'))
    return hs


if __name__ == '__main__':
    import os
    dump = Path(os.environ.get('VIGILIA_DUMP', RAIZ / 'tools/map-editor/data/referencia/vigilia-dump'))
    R = dict(caja=CAJA, codigo=codigo(), mapa=mapa(dump), casas=casas(), **zonas_y_spawns(dump))
    json.dump(R, sys.stdout, ensure_ascii=False, indent=0)
