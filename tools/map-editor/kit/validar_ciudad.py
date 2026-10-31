#!/usr/bin/env python3
"""Valida una ciudad generada contra las reglas del generador (reglas-generador.json).

  python3 -I tools/map-editor/scripts/referencia/medir_ciudades.py --mapa VOLCADO CASAS.xml MEDIDAS.json --caja x0,y0,x1,y1 Vigilia
  python3 -I tools/map-editor/kit/validar_ciudad.py MEDIDAS.json [Vigilia] [--estricto]

Cada regla con «metrica» se compara con su min/max; sale con 1 si --estricto y alguna falla.
"""
import json, sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent


def valor(d, ruta):
    for k in ruta.split('.'):
        if isinstance(d, list): d = d[int(k)] if len(d) > int(k) else None
        elif isinstance(d, dict): d = d.get(k)
        if d is None: return None
    return d


def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    M = json.loads(Path(a[0]).read_text())['ciudades']
    ciudad = a[1] if len(a) > 1 else next(iter(M))
    d = M[ciudad]
    R = json.loads((AQUI / 'reglas-generador.json').read_text())['reglas']
    fallos = 0
    for r in R:
        if not r.get('metrica'): continue
        v = valor(d, r['metrica'])
        ok = v is not None and ('min' not in r or v >= r['min']) and ('max' not in r or v <= r['max'])
        lim = f"{r.get('min', '')}…{r.get('max', '')}"
        print(f"{'OK  ' if ok else 'FALLA'} {r['id']:5s} {r['metrica']:42s} = {v!s:8} ({lim})  {r['regla'][:70]}")
        fallos += not ok
    print(f'{ciudad}: {fallos} reglas fuera de rango')
    if '--estricto' in sys.argv and fallos: sys.exit(1)


if __name__ == '__main__':
    main()
