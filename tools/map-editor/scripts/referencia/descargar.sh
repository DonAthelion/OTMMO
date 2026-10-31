#!/usr/bin/env bash
# Descarga el mapa global de Tibia que usa Canary (data-otservbr-global) y lo vuelca a registros fijos.
# Solo para ESTUDIO local: el mapa y los sprites son de CipSoft; nada de esto va al repo ni a server/.
#   bash tools/map-editor/scripts/referencia/descargar.sh
set -euo pipefail
AQUI=$(cd "$(dirname "$0")" && pwd); R="$AQUI/../../data/referencia"; mkdir -p "$R/otbm" "$R/dump" "$R/xml"
# Misma URL que Canary (config.lua.dist: mapDownloadUrl)
URL=https://github.com/opentibiabr/canary/releases/download/v3.6.1/otservbr.otbm
[ -s "$R/otbm/otservbr.otbm" ] || curl -L --fail -o "$R/otbm/otservbr.otbm" "$URL"
W="$AQUI/../../../../server/canary/data-otservbr-global/world"
cp "$W"/otservbr-{house,npc,zones,monster}.xml "$R/xml/"
gcc -O2 -o "$R/otbmdump" "$AQUI/otbmdump.c"
[ -s "$R/dump/tiles.bin" ] || "$R/otbmdump" "$R/otbm/otservbr.otbm" "$R/dump"
echo "listo: $R"
