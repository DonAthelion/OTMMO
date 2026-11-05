#!/usr/bin/env bash
# Web local de grabación (tools/clips) encima del arnés aislado (tools/map-editor/probar-juego.sh, PROYECTO=otmmo-juego-clips):
#   tools/clips/web.sh arrancar   → login + websocket + Caddy en 127.0.0.1:18443 (solo este equipo), unidos a la red aislada
#   tools/clips/web.sh parar
# El login usa la BD efímera del arnés (su contraseña aleatoria sale del compose.yml de esa ejecución): nada de secretos aquí.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"
ARNES=otmmo-juego-clips
ESTADO="$RAIZ/tools/map-editor/data/juego-actual-clips"
PUERTO="${PUERTO_CLIPS:-18443}"
dc() { docker compose -p otmmo-clips-web -f "$AQUI/data/web-compose.yml" "$@"; }
case "${1:-}" in
arrancar)
  [[ -f "$ESTADO" ]] || { echo "Arranca antes el arnés: PROYECTO=$ARNES tools/map-editor/probar-juego.sh arrancar server/world"; exit 2; }
  PW="$(grep -m1 'MARIADB_PASSWORD:' "$(cat "$ESTADO")/compose.yml" | awk '{print $2}')"
  mkdir -p "$AQUI/data"
  cat > "$AQUI/data/web-compose.yml" <<YML
name: otmmo-clips-web
services:
  login:
    image: otmmo-login:latest
    environment:
      MYSQL_HOST: db
      MYSQL_PORT: 3306
      MYSQL_DBNAME: otmmo
      MYSQL_USER: otmmo
      MYSQL_PASS: "$PW"
      LOGIN_HTTP_PORT: 8088
      LOGIN_GRPC_PORT: 9090
      SERVER_NAME: Valdren prueba
      SERVER_IP: play.valdren-online.com
      SERVER_PORT: 7172
      SERVER_LOCATION: MEX
      VOCATIONS: "Sin clase,Hechicero,Druida,Cazador,Guardián,Hechicero,Druida,Cazador,Guardián,Monje,Monje,Brujo,Bardo,Gunslinger"
      RATE_LIMITER_RATE: 50
      RATE_LIMITER_BURST: 50
    networks: [aislada]
  ws:
    image: otmmo-ws:latest
    command: ["websockify", "0.0.0.0:7900", "server:7172"]
    networks: [aislada]
  web:
    image: caddy:2.11.2-alpine
    volumes:
      - $AQUI/Caddyfile:/etc/caddy/Caddyfile:ro
      - $RAIZ/web/dist-release:/srv/web:ro
      - $RAIZ/web/tocadiscos:/srv/tocadiscos:ro
    ports: ["127.0.0.1:$PUERTO:443"]
    networks: [aislada, fuera]
networks:
  aislada:
    external: true
    name: ${ARNES}_aislada
  fuera: {}
YML
  dc up -d --quiet-pull
  echo "web de grabación en https://127.0.0.1:$PUERTO (como play.valdren-online.com vía proxy.cjs)" ;;
parar) dc down --remove-orphans ;;
*) sed -n 2,5p "$0"; exit 2 ;;
esac
