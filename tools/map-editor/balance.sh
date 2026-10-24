#!/usr/bin/env bash
# Balance de dungeons con BOTS en el Canary AISLADO de probar-juego.sh (nunca toca el servidor real).
#
#   tools/map-editor/balance.sh arrancar                 # Canary aislado con server/world + bots (sonda/bot_*.lua)
#   tools/map-editor/balance.sh pasada DUNGEON NIVEL      # 4 Qa (Guardián, Druida, Cazador, Hechicero) de ese nivel,
#                                                         # con su equipo, talentos y habilidades, recorren la dungeon
#   DESDE=N tools/map-editor/balance.sh pasada …          # empieza en el paso N de la ruta (los anteriores, muertos)
#   tools/map-editor/balance.sh recargar                  # vuelve a copiar server/scripts + bots y reinicia el Canary
#   tools/map-editor/balance.sh resultado                 # líneas [BOT] de la última pasada
#
# Los bots están en sonda/bot_balance.lua; la cabecera sonda/bot_cabecera.lua se antepone en la copia temporal a
# los scripts que definen hechizos para que los bots puedan lanzarlos sin cliente. El resultado va al log con «[BOT]».
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
PJ="$AQUI/probar-juego.sh"
ESTADO="$AQUI/data/juego-actual"
dc() { docker compose -p otmmo-juego -f "$(cat "$ESTADO")/compose.yml" "$@"; }

preparar() {
  local RUN; RUN="$(cat "$ESTADO")"
  rm -rf "$RUN/scripts"; cp -r "$RAIZ/server/scripts" "$RUN/scripts"
  cp "$AQUI/sonda/prueba_juego.lua" "$RUN/scripts/zz_prueba_juego.lua"
  cp "$AQUI/sonda/bot_balance.lua" "$RUN/scripts/zz_bot_balance.lua"
  grep -rl 'Spell("instant")' "$RUN/scripts" | while read -r f; do
    { cat "$AQUI/sonda/bot_cabecera.lua"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"
  done
}

reiniciar() {
  local n; n="$(dc logs --no-color server 2>&1 | grep -c 'server online' || true)"
  dc restart server >/dev/null
  for ((t = 0; t < 300; t += 3)); do
    sleep 3
    if (( $(dc logs --no-color server 2>&1 | grep -c 'server online' || true) > n )); then return 0; fi
  done
  echo "No arrancó"; dc logs --no-color server | tail -30; exit 1
}

case "${1:-}" in
arrancar)
  "$PJ" arrancar "$RAIZ/server/world"
  preparar
  reiniciar
  "$PJ" jugadores >/dev/null
  echo "Canary aislado con bots en línea: $(cat "$ESTADO")" ;;
recargar)
  preparar
  reiniciar
  "$PJ" jugadores >/dev/null
  echo "recargado" ;;
pasada)
  D="${2:?dungeon}"; L="${3:?nivel}"; DESDE="${DESDE:-}"
  docker rm -f otmmo-bot-cliente >/dev/null 2>&1 || true
  [[ "${4:-}" == "--sin-reinicio" ]] || { reiniciar; }
  "$PJ" jugadores >/dev/null
  # habilidades de un personaje que llegó jugando a ese nivel (armas y escudo ~ 10 + 2/nivel)
  S=$((10 + 2 * L))
  "$PJ" sql "UPDATE players SET skill_club=$S, skill_sword=$S, skill_axe=$S, skill_dist=$S, skill_shielding=$S, maglevel=0 WHERE name LIKE 'Qa %';" >/dev/null
  ESC="$AQUI/data/balance-$D-$L.json"
  python3 - "$D" "$L" "$DESDE" > "$ESC" <<'EOF'
import json, sys
d, L = sys.argv[1], int(sys.argv[2])
pts = (L - 10) // 2 + 1 if L >= 10 else 0
# rama y orden de talentos (5 + 5 + resto), lo que haría un jugador que lee el árbol
RAMAS = {
    "Qa Uno": ("protector", ["piel_hierro", "robustez", "muro_templado"]),
    "Qa Dos": ("sanacion", ["manos_templadas", "manantial_interior", "pulso_verde"]),
    "Qa Cuatro": ("punteria", ["puntas_afiladas", "flechas_templadas", "ojo_del_depredador"]),
    "Qa Tres": ("fuego", ["brasas_vivas", "mente_ignea", "manos_ardientes"]),
}
ses = {"Qa Uno": 1, "Qa Dos": 2, "Qa Tres": 3, "Qa Cuatro": 4}
pasos = []
for n in ses:
    pasos += [[n, "decir", f"!qa nivel {L}"], [n, "decir", f"!bot equipar {L}"]]
    if pts:
        rama, orden = RAMAS[n]
        plan, resto = [], pts
        for i, t in enumerate(orden):
            k = min(resto, 3 if t in ("muro_templado", "pulso_verde") and False else 5)
            if k > 0:
                plan.append(f"{t}:{k}"); resto -= k
        pasos += [[n, "op", 109, f"S|{rama}"], [n, "op", 109, "A|" + ",".join(plan)]]
desde = sys.argv[3] if len(sys.argv) > 3 else ""
pasos += [["*", "esperar", 6], ["Qa Uno", "decir", f"!bot iniciar {d} {L} {desde}".strip()]]
for _ in range(20):  # Canary echa a quien no hace nada en 15 min: un «!bot ping» cada 4 min a cada uno
    pasos += [["*", "esperar", 240]] + [[n, "decir", "!bot ping"] for n in ses]
print(json.dumps({"jugadores": [{"nombre": n, "sesion": f"sesion-qa-{i}"} for n, i in ses.items()], "pasos": pasos, "pausa": 0.8}))
EOF
  docker rm -f otmmo-bot-cliente >/dev/null 2>&1 || true
  N="$(openssl rsa -in "$RAIZ/server/canary/key.pem" -noout -modulus 2>/dev/null | cut -d= -f2)"
  docker run -d --name otmmo-bot-cliente --network otmmo-juego_aislada -v "$AQUI/scripts/cliente_prueba.py:/c/cliente_prueba.py:ro" \
    -v "$ESC:/c/escenario.json:ro" python:3.12.12-slim python3 -I /c/cliente_prueba.py /c/escenario.json server 7172 "$N" >/dev/null
  date +%s > "$AQUI/data/balance-desde"
  echo "pasada $D nivel $L en marcha (cliente: otmmo-bot-cliente)" ;;
resultado)
  dc logs --no-color --since "$(( $(date +%s) - $(cat "$AQUI/data/balance-desde") + 5 ))s" server 2>&1 | grep -E "\[BOT\]|attempt to|traceback|\[Dungeon\]" | sed 's/^[^|]*| //' ;;
parar)
  docker rm -f otmmo-bot-cliente >/dev/null 2>&1 || true ;;
*)
  sed -n '2,10p' "$0"; exit 2 ;;
esac
