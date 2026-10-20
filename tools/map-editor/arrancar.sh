#!/usr/bin/env bash
# Arranca el editor SOLO en 127.0.0.1 (por defecto puerto 5180). Los assets de Tibia son propietarios:
# no exponer este puerto. Para usarlo desde otra máquina: túnel SSH (ssh -L 5180:127.0.0.1:5180 ...).
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
cd "$AQUI/yatme"
export HOST="${HOST:-127.0.0.1}"
export PORT="${PORT:-5180}"
export MAP_DIR="${MAP_DIR:-$AQUI/data/maps}"
export MAP_FILE="${MAP_FILE:-otmmo.otbm}"
export ASSETS_DIR="$AQUI/data/sprites-png"
export ITEMS_XML="$RAIZ/server/canary/data/items/items.xml"
python3 -I "$AQUI/scripts/generar_criaturas.py" >/dev/null   # monstruos propios, siempre al día
export CREATURES_XML="$AQUI/data/editor/monsters.xml"
case "$MAP_DIR" in "$RAIZ"/server/*) echo "MAP_DIR no puede estar dentro de server/ (trabajar sobre copias)"; exit 1;; esac
exec npx tsx server/index.ts
