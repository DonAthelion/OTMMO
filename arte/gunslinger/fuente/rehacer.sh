#!/usr/bin/env bash
# Rehace el Pistolero (2102) y la Pistolera (2103) desde el Ciudadano/Ciudadana de Tibia (128/136) con los parámetros
# del 27-oct (v2: sombrero más pequeño, rifle más corto y casi vertical para que no sobresalga de la silueta).
# Después: python3 -I scripts/anadir-criaturas.py (escribe los appearances del servidor y del cliente).
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../../.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
P='{"sombrero":{"a_ala":7.2,"b_ala":3.0,"a_copa":3.5,"b_copa":1.9,"alto":[-2.3,-4.0],"rizo":1.4},"rifle":{"incl":0.55,"largo":15.0,"centro":[-3.0,0.0,-8.0]}}'
python3 -I "$RAIZ/arte/bardo/exportar_atuendo.py" 128 "$TMP/128" >/dev/null
python3 -I "$RAIZ/arte/bardo/exportar_atuendo.py" 136 "$TMP/136" >/dev/null
python3 -I "$AQUI/pistolero.py" "$TMP/128" "$RAIZ/arte/gunslinger/atuendos/pistolero" "$P"
python3 -I "$AQUI/pistolero.py" "$TMP/136" "$RAIZ/arte/gunslinger/atuendos/pistolera" "$P"
