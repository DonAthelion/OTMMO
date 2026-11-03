#!/usr/bin/env bash
# Rehace el Pistolero (2102) y la Pistolera (2103) desde el Ciudadano/Ciudadana de Tibia (128/136).
# 28-oct (v3): el cuerpo (guardapolvo, bandolera, funda, rifle corto y casi vertical) lo compone pistolero.py SIN sombrero;
# el sombrero es la variante P4 (vaquero de ante con el ala rizada, PixelLab inpaint_image_pro_flash sobre el reposo real,
# sombreros/P4.json; alternativas P2 tahúr negro y P3 ala caída) pegado en todos los cuadros por capa_sombrero.py.
# Después: python3 -I scripts/anadir-criaturas.py (escribe los appearances del servidor y del cliente).
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../../.." && pwd)"
SOMBRERO="${SOMBRERO:-P4}"
# Ajustes del editor de anclas (/ot-admin/atuendos/anclas), si existen.
AJ=(); [ -f "$RAIZ/arte/anclas/gunslinger-$SOMBRERO.json" ] && AJ=("$RAIZ/arte/anclas/gunslinger-$SOMBRERO.json")
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
P='{"sombrero":false,"rifle":{"incl":0.55,"largo":15.0,"centro":[-3.0,0.0,-8.0]}}'
python3 -I "$RAIZ/arte/bardo/exportar_atuendo.py" 128 "$TMP/128" >/dev/null
python3 -I "$RAIZ/arte/bardo/exportar_atuendo.py" 136 "$TMP/136" >/dev/null
python3 -I "$AQUI/pistolero.py" "$TMP/128" "$TMP/h" "$P"
python3 -I "$AQUI/pistolero.py" "$TMP/136" "$TMP/m" "$P"
python3 -I "$RAIZ/arte/bardo/fuente/capa_sombrero.py" "$TMP/h" "$RAIZ/arte/gunslinger/atuendos/pistolero" "$AQUI/sombreros/$SOMBRERO.json" 0 "${AJ[@]}"
python3 -I "$RAIZ/arte/bardo/fuente/capa_sombrero.py" "$TMP/m" "$RAIZ/arte/gunslinger/atuendos/pistolera" "$AQUI/sombreros/$SOMBRERO.json" 1 "${AJ[@]}"
