#!/usr/bin/env bash
# Arrancar / parar el panel en LOCAL (127.0.0.1:3020). No usa pkill: solo para el proceso cuyo cwd es esta carpeta
# (en esta máquina corren otros next-server: los paneles de Eldervale).
#   tools/panel/panel.sh start | stop | status | build
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
LOG="$AQUI/trabajos/panel.log"
PUERTO=3020
mio() { ss -ltnpH "sport = :$PUERTO" 2>/dev/null | grep -o 'pid=[0-9]*' | cut -d= -f2 | while read -r p; do [[ "$(readlink "/proc/$p/cwd")" == "$AQUI" ]] && echo "$p"; done; }
case "${1:-status}" in
  build) cd "$AQUI" && NEXT_TELEMETRY_DISABLED=1 pnpm build ;;
  start)
    [[ -n "$(mio)" ]] && { echo "Ya corre (pid $(mio))"; exit 0; }
    mkdir -p "$AQUI/trabajos"
    cd "$AQUI" && NEXT_TELEMETRY_DISABLED=1 nohup pnpm start >"$LOG" 2>&1 &
    for _ in $(seq 1 30); do [[ -n "$(mio)" ]] && { echo "Panel en http://127.0.0.1:$PUERTO (pid $(mio)); log: $LOG"; exit 0; }; sleep 1; done
    echo "No arrancó; mira $LOG"; exit 1 ;;
  stop)
    p="$(mio)"; [[ -z "$p" ]] && { echo "No corre"; exit 0; }
    kill $p; sleep 1; [[ -z "$(mio)" ]] && echo "Parado" || { echo "Sigue vivo: $p"; exit 1; } ;;
  status) p="$(mio)"; [[ -n "$p" ]] && echo "Corre (pid $p) en 127.0.0.1:$PUERTO" || echo "No corre" ;;
esac
