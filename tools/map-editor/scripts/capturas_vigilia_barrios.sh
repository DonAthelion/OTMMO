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
toma 1-centro-templo-plaza 1488 1374 1546 1426 7 0.6
toma 2-mercado 1494 1418 1546 1462 7 0.6
toma 3-ribera-poniente 1424 1364 1500 1466 7 0.45
toma 4-oficios 1424 1332 1502 1370 7 0.55
toma 5-ciudad-alta 1548 1334 1612 1408 6 0.55
toma 6-puerto 1538 1404 1646 1484 7 0.4
toma 7-arrabal 1374 1398 1418 1482 7 0.55
toma 8-coliseo 1368 1314 1418 1362 7 0.55
