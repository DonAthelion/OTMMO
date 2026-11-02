#!/usr/bin/env bash
# PASO REAL de publicación de mapa: copia un candidato (salida de publicar-en-seco.sh) a server/world y REINICIA el
# servidor del juego. Los jugadores conectados se caen. PENDIENTE DE AUTORIZACIÓN: el panel solo lo llama con
# PANEL_PUBLICAR_HABILITADO=1, y este script sin --go solo dice lo que haría.
#
#   tools/panel/publicar.sh CARPETA_CANDIDATO          # en seco: enseña lo que haría
#   tools/panel/publicar.sh --go CARPETA_CANDIDATO     # de verdad
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
GO=0
[[ "${1:-}" == "--go" ]] && { GO=1; shift; }
CAND="$(realpath "${1:?uso: publicar.sh [--go] CARPETA_CANDIDATO}")"
WORLD="$RAIZ/server/world"
ARCHIVOS=(otmmo.otbm otmmo-house.xml otmmo-zones.xml otmmo-monster.xml otmmo-npc.xml)
for a in "${ARCHIVOS[@]}"; do [[ -f "$CAND/$a" ]] || { echo "Falta $CAND/$a"; exit 2; }; done
RESPALDO="$RAIZ/tools/map-editor/data/respaldos/world-$(date +%Y%m%d-%H%M%S)"
dc() { docker compose -f "$RAIZ/deploy/docker-compose.yml" --env-file "$RAIZ/deploy/.env" "$@"; }

echo "Candidato: $CAND"
echo "Respaldo de server/world en: $RESPALDO"
echo "Se copiarán: ${ARCHIVOS[*]} -> $WORLD"
echo "Después: docker compose ... restart server (los jugadores conectados se caen)"
if [[ $GO -eq 0 ]]; then echo "EN SECO: no se ha hecho nada (añade --go)."; exit 0; fi

mkdir -p "$RESPALDO"
cp -a "$WORLD"/. "$RESPALDO"/
for a in "${ARCHIVOS[@]}"; do cp "$CAND/$a" "$WORLD/$a.nuevo" && mv -f "$WORLD/$a.nuevo" "$WORLD/$a"; done
# Respawn mínimo de 2 min (decisión del usuario, 2-nov: 60-90 s se sentía muy rápido). El editor y los generadores
# siguen escribiendo sus tiempos; aquí se suben los menores de 120 s. ponytail: piso fijo; por zona si hace falta.
sed -i -E 's/spawntime="([0-9]|[1-9][0-9]|1[01][0-9])"/spawntime="120"/g' "$WORLD/otmmo-monster.xml"
dc restart server
for ((t = 0; t < 300; t += 5)); do
  if dc logs --since 6m --no-color server 2>/dev/null | grep -q 'server online'; then
    echo "Servidor en línea con el mapa nuevo. Recuerda versionarlo: git add server/world && git commit"
    exit 0
  fi
  sleep 5
done
echo "El servidor no dijo «server online» en 300 s. Para volver atrás: cp -a $RESPALDO/. $WORLD/ && restart server"
exit 1
