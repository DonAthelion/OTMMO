#!/usr/bin/env bash
# Canary AISLADO para probar en el JUEGO (misiones, NPC, dungeons, botín) sin tocar el servidor compartido.
#
#   tools/map-editor/probar-juego.sh arrancar CARPETA_MAPA     # carpeta con otmmo.otbm y sus XML (p. ej. un candidato
#                                                              # de tools/panel/trabajos/<id>); deja el servidor en marcha
#   tools/map-editor/probar-juego.sh jugadores                 # crea las cuentas y personajes «Qa …» (ver JUGADORES)
#   tools/map-editor/probar-juego.sh escenario ESCENARIO.json  # corre tools/map-editor/scripts/cliente_prueba.py
#   tools/map-editor/probar-juego.sh log [patron]              # líneas «[QA]» del servidor (o lo que se busque)
#   tools/map-editor/probar-juego.sh sql "SELECT …"            # consulta a la BD efímera
#   tools/map-editor/probar-juego.sh parar                     # borra todo (down -v)
#   (BINARIO=/ruta/canary usa otro binario en vez de server/bin/canary)
#
# Como probar-en-canary.sh: proyecto Compose propio («otmmo-juego»), red interna (sin internet ni puertos publicados),
# MariaDB en tmpfs con schema.sql y contraseña aleatoria, el mismo binario e imagen que el servidor real, todo en solo
# lectura. Los scripts se COPIAN a la carpeta temporal y se les añade sonda/prueba_juego.lua (registro «[QA]» y «!qa»).
# El cliente de prueba corre en un contenedor python:3.12 en la misma red interna.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
# PROYECTO=otmmo-juego-<algo> permite dos arneses a la vez (cada uno con su estado)
PROYECTO="${PROYECTO:-otmmo-juego}"
ESTADO="$AQUI/data/juego-actual${PROYECTO#otmmo-juego}"
dc() { docker compose -p "$PROYECTO" -f "$(cat "$ESTADO")/compose.yml" "$@"; }
sql() { dc exec -T db sh -c 'mariadb -uotmmo -p"$MARIADB_PASSWORD" otmmo' ; }

case "${1:-}" in
arrancar)
  ORIGEN="$(realpath "${2:?falta la carpeta del mapa}")"
  [[ -f "$ORIGEN/otmmo.otbm" ]] || { echo "No hay $ORIGEN/otmmo.otbm"; exit 2; }
  RUN="$AQUI/data/juego/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$RUN/world"
  cp "$ORIGEN"/otmmo.otbm "$ORIGEN"/*.xml "$RUN/world/"
  # plantillas de las dungeons instanciadas (como probar-en-canary.sh): sin ellas no hay copias que cargar
  [[ -d "$RAIZ/server/world/instancias" ]] && cp -r "$RAIZ/server/world/instancias" "$RUN/world/"
  # plantillas nuevas que viajan con el candidato (maps/staging/instancias, p. ej. bastion.otbm) y aún no están publicadas
  [[ -d "$ORIGEN/instancias" ]] && mkdir -p "$RUN/world/instancias" && cp "$ORIGEN"/instancias/*.otbm "$RUN/world/instancias/"
  cp "$RAIZ/deploy/server/config.lua" "$RUN/config.lua"
  cp -r "$RAIZ/server/scripts" "$RUN/scripts"
  cp "$AQUI/sonda/prueba_juego.lua" "$RUN/scripts/zz_prueba_juego.lua"
  PW="$(head -c 18 /dev/urandom | base64 | tr -d '/+=')"
  cat > "$RUN/compose.yml" <<EOF
name: $PROYECTO
services:
  db:
    image: mariadb:11.4.13
    environment:
      MARIADB_DATABASE: otmmo
      MARIADB_USER: otmmo
      MARIADB_PASSWORD: $PW
      MARIADB_RANDOM_ROOT_PASSWORD: "1"
    tmpfs: [/var/lib/mysql]
    volumes:
      - $RAIZ/server/canary/schema.sql:/docker-entrypoint-initdb.d/01-schema.sql:ro
    healthcheck:
      test: ["CMD", "healthcheck.sh", "--connect", "--innodb_initialized"]
      interval: 3s
      timeout: 5s
      retries: 40
    networks: [aislada]
  server:
    image: otmmo-server:latest
    cpus: 2
    environment:
      DB_HOST: db
      DB_NAME: otmmo
      DB_USER: otmmo
      DB_PASSWORD: $PW
      SERVER_IP: server
      SERVER_NAME: Valdren prueba
    volumes:
      - ${BINARIO:-$RAIZ/server/bin/canary}:/canary/canary:ro
      - $RAIZ/server/canary/data:/canary/data:ro
      - $RAIZ/server/canary/data-canary:/canary/data-canary:ro
      - $RAIZ/server/canary/key.pem:/canary/key.pem:ro
      - $RUN/config.lua:/canary/config.lua:ro
      - $RUN/world:/canary/data-canary/world/otmmo:ro
      - $RAIZ/server/xml/vocations.xml:/canary/data/XML/vocations.xml:ro
      - $RAIZ/server/xml/outfits.xml:/canary/data/XML/outfits.xml:ro
      - $RAIZ/server/xml/items.xml:/canary/data/items/items.xml:ro
      - $RAIZ/server/vacio:/canary/data/scripts/spells:ro
      - $RAIZ/server/anulados/custom_monster_loot.lua:/canary/data/scripts/systems/custom_monster_loot.lua:ro
      - $RAIZ/server/anulados/livestream_system.lua:/canary/data/scripts/talkactions/player/livestream_system.lua:ro
      - $RUN/scripts:/canary/data-canary/scripts/otmmo:ro
    depends_on:
      db:
        condition: service_healthy
    networks: [aislada]
networks:
  aislada:
    internal: true
EOF
  echo "$RUN" > "$ESTADO"
  dc down -v --remove-orphans >/dev/null 2>&1 || true
  dc up -d --quiet-pull >/dev/null 2>&1 || { dc up -d; exit 2; }
  for ((t = 0; t < 300; t += 3)); do
    if dc logs --no-color server 2>&1 | grep -q 'server online'; then echo "Canary aislado en línea: $RUN"; exit 0; fi
    sleep 3
  done
  echo "No arrancó en 300 s"; dc logs --no-color server | tail -30; exit 1 ;;
jugadores)
  # Qa Uno … Qa Siete: Guardián, Druida, Hechicero, Cazador, Brujo, Bardo y Gunslinger (vocaciones base 4, 2, 1, 3, 11, 12, 13), cuenta qa-N.
  {
    echo "DELETE FROM account_sessions; DELETE FROM players WHERE name LIKE 'Qa %'; DELETE FROM accounts WHERE name LIKE 'qa-%';"
    n=0
    for v in "Uno 4" "Dos 2" "Tres 1" "Cuatro 3" "Cinco 11" "Seis 12" "Siete 13"; do
      n=$((n + 1)); set -- $v
      echo "INSERT INTO accounts (name, password, email, type, premdays) VALUES ('qa-$n', SHA1('qa'), 'qa-$n@prueba.local', 1, 30);"
      echo "INSERT INTO account_sessions (id, account_id, expires) SELECT SHA2('sesion-qa-$n', 256), id, UNIX_TIMESTAMP() + 86400 FROM accounts WHERE name = 'qa-$n';"
      echo "INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience, looktype, mana, manamax, town_id, posx, posy, posz, conditions, cap, sex)
            SELECT 'Qa $1', 1, id, 1, $2, 150, 150, 0, 128, 50, 50, 1, 1512, 1396, 7, '', 400, 1 FROM accounts WHERE name = 'qa-$n';"
    done
  } | sql
  echo "SELECT p.name, p.vocation, a.name FROM players p JOIN accounts a ON a.id = p.account_id WHERE p.name LIKE 'Qa %';" | sql ;;
escenario)
  ESC="$(realpath "${2:?falta el escenario}")"
  N="$(openssl rsa -in "$RAIZ/server/canary/key.pem" -noout -modulus 2>/dev/null | cut -d= -f2)"
  RED="${PROYECTO}_aislada"
  docker run --rm --network "$RED" -v "$AQUI/scripts/cliente_prueba.py:/c/cliente_prueba.py:ro" -v "$ESC:/c/escenario.json:ro" \
    python:3.12.12-slim python3 -I /c/cliente_prueba.py /c/escenario.json server 7172 "$N" ;;
log)
  dc logs --no-color server 2>&1 | grep -E "${2:-\[QA\]|error|Error|attempt to|traceback}" ;;
sql)
  echo "${2:?falta la consulta}" | sql ;;
parar)
  dc down -v --remove-orphans; rm -f "$ESTADO" ;;
*)
  sed -n '2,13p' "$0"; exit 2 ;;
esac
