#!/usr/bin/env bash
# Rehace trovador/trovadora desde los atuendos 128/136 de Tibia (27-oct, v3 variante B elegida: sombrero de fieltro sin teñir con pluma y sin laúd;
# antes componer.py con sombrero grande y laúd). Uso: arte/bardo/fuente/rehacer.sh
set -euo pipefail
R="$(cd "$(dirname "$0")/../../.." && pwd)"
T="$(mktemp -d)"
python3 -I "$R/arte/bardo/exportar_atuendo.py" 128 "$T/128" >/dev/null
python3 -I "$R/arte/bardo/exportar_atuendo.py" 136 "$T/136" >/dev/null
cd "$R/arte/bardo/fuente"
python3 v3/pixel.py "$T/128" "$R/arte/bardo/atuendos/trovador" b
python3 v3/pixel.py "$T/136" "$R/arte/bardo/atuendos/trovadora" b
rm -rf "$T"
