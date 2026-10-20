#!/usr/bin/env bash
# Prepara el editor de mapas (YATME adaptado) para OT-MMO. Idempotente.
#  1. Copia el mapa del servidor a data/maps/ (COPIA de trabajo; nunca se escribe en server/world/).
#  2. Convierte los sprites 15.25 (.bmp.lzma) del cliente a PNG en data/sprites-png/ (solo la 1.ª vez).
#  3. Instala dependencias y compila el frontend.
# Uso: tools/map-editor/preparar.sh [--recopiar-mapa]
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
ASSETS="$RAIZ/client/otclient/data/things/1525"
DATA="$AQUI/data"
YATME="$AQUI/yatme"

mkdir -p "$DATA/maps" "$DATA/original"

# 1. Mapa: copia de trabajo + copia intacta de referencia (para comparar con verificar.sh).
if [[ "${1:-}" == "--recopiar-mapa" || ! -f "$DATA/maps/otmmo.otbm" ]]; then
  cp "$RAIZ"/server/world/otmmo.otbm "$RAIZ"/server/world/otmmo-*.xml "$DATA/maps/"
  cp "$RAIZ"/server/world/otmmo.otbm "$RAIZ"/server/world/otmmo-*.xml "$DATA/original/"
  echo "Mapa copiado a $DATA/maps (original intacto en $DATA/original)"
fi

# 2. Dependencias (las 3 con script de instalación se revisaron: esbuild, lzma-native, sharp).
cd "$YATME"
if [[ ! -d node_modules ]]; then
  npm ci --ignore-scripts
  npm rebuild esbuild lzma-native sharp
fi

# 3. Sprites: ~4900 hojas, unos minutos la primera vez; luego se salta.
if [[ ! -f "$DATA/sprites-png/catalog-content.json" ]]; then
  SPRITES_INPUT_DIR="$ASSETS" SPRITES_OUTPUT_DIR="$DATA/sprites-png" npx tsx scripts/convert-sprites.ts
fi

# 4. Frontend en modo "server" (carga/guarda vía /api/map).
VITE_STORAGE=server npm run build
echo "Listo. Arranca con: $AQUI/arrancar.sh"
