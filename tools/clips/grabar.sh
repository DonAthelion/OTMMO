#!/usr/bin/env bash
# Graba las tomas de un guion de clips de Ulric con gameplay REAL (ver grabar.mjs para el formato del guion).
#
#   tools/clips/grabar.sh tools/clips/guiones/clip1.json [--solo id1,id2]
#   tools/clips/grabar.sh parar          # apaga el arnés y la web de grabación
#
# Si no están en marcha, arranca el Canary AISLADO (tools/map-editor/probar-juego.sh, PROYECTO=otmmo-juego-clips) con el
# mapa publicado (server/world), crea la cuenta de grabación (qa-99@prueba.local / «grabar», personaje «Maelis»: datos de
# prueba de la BD efímera, no secretos) y levanta la web local (web.sh). Nada toca Producción.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"
export PROYECTO=otmmo-juego-clips
ARNES="$RAIZ/tools/map-editor/probar-juego.sh"
if [[ "${1:-}" == "parar" ]]; then "$AQUI/web.sh" parar || true; "$ARNES" parar || true; exit 0; fi
GUION="$(realpath "${1:?falta el guion .json}")"; shift || true

if ! docker ps --format '{{.Names}}' | grep -q "^${PROYECTO}-server-1$"; then
  "$ARNES" arrancar "$RAIZ/server/world"
  "$ARNES" jugadores >/dev/null
  # Personaje de grabación: nombre normal en pantalla; storage 89001 = 1 le deja usar «!qa» (sonda/prueba_juego.lua) y el
  # correo qa-N@prueba.local le deja pasar el acceso cerrado (acceso.lua). Hechicero; el guion sube el nivel con «!qa nivel».
  "$ARNES" sql "
    INSERT INTO accounts (name, password, email, type, premdays) VALUES ('grabador', SHA1('grabar'), 'qa-99@prueba.local', 1, 30);
    INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience, looktype, lookhead, lookbody, looklegs, lookfeet,
      mana, manamax, town_id, posx, posy, posz, conditions, cap, sex)
      SELECT 'Maelis', 1, id, 1, 1, 150, 150, 0, 138, 78, 69, 58, 76, 50, 50, 1, 1512, 1396, 7, '', 400, 0 FROM accounts WHERE name = 'grabador';
    INSERT INTO player_storage (player_id, \`key\`, value) SELECT id, 89001, 1 FROM players WHERE name = 'Maelis';
    INSERT INTO player_storage (player_id, \`key\`, value) SELECT id, 47100, 500 FROM players WHERE name = 'Maelis';" >/dev/null
fi
docker ps --format '{{.Names}}' | grep -q '^otmmo-clips-web-web-1$' || "$AQUI/web.sh" arrancar
[[ -d "$AQUI/node_modules" ]] || (cd "$AQUI" && npm install --no-audit --no-fund)
cd "$AQUI" && node grabar.mjs "$GUION" "$@"
