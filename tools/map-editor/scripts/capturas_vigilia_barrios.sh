#!/usr/bin/env bash
# Capturas de revisión de Vigilia por barrios, por código (volcar_region.mts + render_region.py): 8 barrios + 1 general.
#   bash tools/map-editor/scripts/capturas_vigilia_barrios.sh MAPA.otbm SALIDA_DIR
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; MAPA="$(realpath "$1")"; OUT="$(realpath -m "$2")"; mkdir -p "$OUT"
cd "$AQUI/../yatme"
toma() { # nombre x0 y0 x1 y1 z escala
  NODE_OPTIONS=--max-old-space-size=8000 npx tsx ../scripts/volcar_region.mts "$MAPA" "$2" "$3" "$4" "$5" "$6" > "$OUT/.$1.json"
  python3 -I ../scripts/render_region.py "$OUT/.$1.json" "$OUT/$1.png" --escala "$7" --rejilla 10 && rm -f "$OUT/.$1.json"
}
if [[ "${3:-}" == "pulido" ]]; then   # solo lo que cambió en el pulido, con zoom de 32 px por casilla
  python3 - "$AQUI/../data/vigilia-b/anclas.json" > "$OUT/.cajas" <<'PY'
import json, sys
A = json.load(open(sys.argv[1])); c = A['casas_nuevas']
def caja(h, m=2): r = h['rect']; return f"{r['x0']-m} {r['y0']-m} {r['x1']+m} {r['y1']+m} {h['z']}"
noble = next(h for h in c if h['noble']); grande = max((h for h in c if not h['noble'] and h['z'] == 7), key=lambda h: h['tamano'])
print('p2-interior-casa-noble', caja(noble)); print('p3-interior-casa-grande', caja(grande))
PY
  toma p1-templo-y-plaza 1497 1377 1529 1423 7 1.0
  toma p4-interior-talleres 1427 1340 1459 1353 7 1.0
  while read n x0 y0 x1 y1 z; do toma "$n" "$x0" "$y0" "$x1" "$y1" "$z" 1.0; done < "$OUT/.cajas"
  exit 0
fi
toma 1-centro-templo-plaza 1488 1374 1546 1426 7 0.6
toma 2-mercado 1494 1418 1546 1462 7 0.6
toma 3-ribera-poniente 1424 1364 1500 1466 7 0.45
toma 4-oficios 1424 1332 1502 1370 7 0.55
toma 5-ciudad-alta 1548 1334 1612 1408 6 0.55
toma 6-puerto 1538 1404 1646 1484 7 0.4
toma 7-arrabal 1374 1398 1418 1482 7 0.55
toma 8-coliseo 1368 1314 1418 1362 7 0.55
