#!/usr/bin/env python3
"""Paletas de estilo por ciudad de Tibia, POR CÓDIGO, a partir de kit/reglas-tibia.json (medir_ciudades.py).

  python3 -I tools/map-editor/scripts/referencia/generar_paletas.py

Cada id medido (muro, suelo, tejado) se traduce a la BROCHA de YATME que lo contiene (walls.xml / grounds.xml /
doodads.xml), que es lo que usa nuestro generador; la decoración queda como ids sueltos. Solo entran ids que existen en
las appearances del CLIENTE VALDREN (client/otclient/data/things/1525). Escribe tools/map-editor/kit/paletas.json.
"""
import collections, json, re, sys, xml.etree.ElementTree as ET
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import tibia

RAIZ = Path(__file__).resolve().parents[4]
KIT = RAIZ / 'tools/map-editor/kit'
MAT = RAIZ / 'tools/map-editor/yatme/data/materials/brushs'
CLI = tibia.appearances(next((RAIZ / 'client/otclient/data/things/1525').glob('appearances-*.dat')))


def indice(f, tipo):
    # los xml de RME no siempre son XML válido: se leen con expresiones regulares
    idx = {}
    txt = (MAT / f).read_text(errors='ignore')
    for m in re.finditer(r'<brush\s+name="([^"]+)"\s+type="([^"]+)"[^>]*?(?:/>|>(.*?)</brush>)', txt, re.S):
        if m.group(2) not in tipo or not m.group(3): continue
        for i in re.findall(r'<(?:item|door)\s+id="(\d+)"', m.group(3)):
            idx.setdefault(int(i), m.group(1))
    return idx


MUROS = indice('walls.xml', {'wall'}); MUROS.update({k: v for k, v in indice('doodads.xml', {'wall'}).items() if k not in MUROS})
SUELOS = indice('grounds.xml', {'ground'})
DOOD = indice('doodads.xml', {'doodad'}); DOOD.update(indice('trees.xml', {'doodad'}))


def a_brochas(lista, idx, n=3):
    c = collections.Counter()
    for i, nombre, k in lista:
        if i in idx and i in CLI: c[idx[i]] += k
    return [b for b, _ in c.most_common(n)]


def ids(lista, n=6):
    return [i for i, nombre, k in lista if i in CLI][:n]


def main():
    R = json.loads((KIT / 'reglas-tibia.json').read_text())
    out = {}
    for nom, d in R['ciudades'].items():
        p = d['paleta']; u = d.get('urbano', {})
        if not p.get('muros'): continue
        pal = dict(
            muro=a_brochas(p['muros'], MUROS, 4),
            suelo_calle=a_brochas([x for x in p['suelo_calle'] if not re.search('grass', x[1])], SUELOS, 3) or a_brochas(p['suelo_calle'], SUELOS, 2),
            suelo_interior=a_brochas(p['suelo_interior'], SUELOS, 3),
            tejado=a_brochas(p['tejados'], SUELOS, 3), tejado_ids=ids([x for x in p['tejados'] if 'roof' in x[1]], 4),
            vegetacion=ids(p['vegetacion'], 8), vegetacion_brochas=a_brochas(p['vegetacion'], DOOD, 4),
            urbano={c: ids(v['ids'], 4) for c, v in u.items()},
            cifras=dict(ancho_calle_p50=d['calle']['ancho'].get('p50'), construido=d['ocupacion']['construido_sobre_urbano'],
                        casa_p50=d['casas']['tam'].get('p50'), manzana_p50=d['manzanas']['area'].get('p50'),
                        por_100_calle={c: v['por_100_calle'] for c, v in u.items()}, buzones=d['buzones'].get('n'),
                        luz_desde_calle_p90=d.get('luz_exterior', {}).get('desde_calle', {}).get('p90'),
                        terreno=d['terreno_exterior'], piso_principal=d.get('piso_principal'),
                        subsuelo_vs_superficie=d['subsuelo_vs_superficie']))
        out[nom] = pal
    # muebles por tipo de sala (globales): ids medidos y presentes en el cliente
    muebles = {t: {c: [i[0] for i in x['ids'] if i[0] in CLI][:4] for c, x in v['categorias'].items()} for t, v in R['salas_global'].items()}
    (KIT / 'paletas.json').write_text(json.dumps(dict(fuente='generar_paletas.py sobre reglas-tibia.json', ciudades=out, muebles=muebles),
                                                 ensure_ascii=False, indent=1))
    for nom, pal in out.items():
        print(f"{nom:14s} muro {pal['muro'][:3]} | calle {pal['suelo_calle'][:2]} | int {pal['suelo_interior'][:2]} | tejado {pal['tejado'][:2]}")


if __name__ == '__main__':
    main()
