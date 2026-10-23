#!/usr/bin/env bash
# Ejecutor del host para el panel (lo lanza otmmo-panel-ejecutor.path/.service como root). El contenedor del panel NO
# tiene docker: deja peticiones JSON en trabajos/peticiones/ y este script las valida y corre SOLO lo de la lista blanca:
#   en-seco   -> tools/panel/publicar-en-seco.sh trabajos/<id>
#   publicar  -> tools/panel/publicar.sh --go trabajos/<candidato>   (candidato = ensayo en seco terminado en 0)
#   reiniciar -> docker compose ... restart server  (+ espera «server online»)
#   reiniciar-aviso -> reinicio-programado.py --ahora N (N = 0-10 min, validado): avisos en el juego + restart
# Escribe trabajos/<id>.log y trabajos/<id>.fin (código de salida) y lo apunta en otmmo_panel_log.
# Nada de la petición llega a una shell sin validar: accion, id, usuario y candidato pasan por expresiones fijas.
set -uo pipefail
RAIZ="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
T="$RAIZ/tools/panel/trabajos"
P="$T/peticiones"
H="$T/peticiones-hechas"
ID_RE='^[0-9]{8}T[0-9]{6}-[0-9a-f]{6}$'
mkdir -p "$P" "$H"
exec 9>/run/otmmo-panel-ejecutor.lock
flock -n 9 || exit 0

dc() { docker compose -f "$RAIZ/deploy/docker-compose.yml" --env-file "$RAIZ/deploy/.env" "$@"; }

registrar() { # usuario accion id resultado codigo  (todo ya validado)
  docker exec -i otmmo-db-1 sh -c 'mariadb -uotmmo -p"$MARIADB_PASSWORD" otmmo' >/dev/null 2>&1 <<SQL || true
INSERT INTO otmmo_panel_log (creado, usuario, usuario_nombre, proveedor, rol, accion, objetivo, detalle, ip, resultado)
VALUES (UTC_TIMESTAMP(3), '$1', 'ejecutor del host', 'host', 'root', 'ejecutor.$2', '$3', 'codigo=$5', 'host', '$4');
SQL
}

reiniciar() {
  local desde; desde="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Reiniciando el servidor del juego (docker compose restart server) a las $desde"
  dc restart server || return 1
  for ((t = 0; t < 400; t += 5)); do
    if dc logs --since "$desde" --no-color server 2>/dev/null | grep -q 'server online'; then echo "Servidor en línea tras ${t} s"; return 0; fi
    sleep 5
  done
  echo "El servidor no dijo «server online» en 400 s"; return 1
}

for f in "$P"/*.json; do
  [[ -e "$f" ]] || continue
  base="$(basename "$f" .json)"
  if ! [[ "$base" =~ $ID_RE ]]; then mv -f "$f" "$H/rechazada-$(date +%s%N).json"; continue; fi
  mv -f "$f" "$H/$base.json"
  read -r accion usuario candidato minutos < <(python3 -I - "$H/$base.json" <<'PY'
import json, re, sys
try:
    d = json.load(open(sys.argv[1]))
except Exception:
    print("invalida - - -"); sys.exit()
a, u, c = str(d.get("accion", "")), str(d.get("usuario", "")), str(d.get("candidato", "") or "-")
m = str(d.get("minutos", "0"))
ok = (re.fullmatch(r"[a-z-]{1,16}", a) and re.fullmatch(r"[A-Za-z0-9_-]{1,64}", u)
      and (c == "-" or re.fullmatch(r"[0-9]{8}T[0-9]{6}-[0-9a-f]{6}", c)) and re.fullmatch(r"[0-9]{1,2}", m) and int(m) <= 10)
print(f"{a} {u} {c} {m}" if ok else "invalida - - 0")
PY
)
  LOG="$T/$base.log"
  case "$accion" in
    en-seco)
      bash "$RAIZ/tools/panel/publicar-en-seco.sh" "$T/$base" >"$LOG" 2>&1; c=$? ;;
    publicar)
      if [[ "$candidato" =~ $ID_RE && -f "$T/$candidato.fin" && "$(cat "$T/$candidato.fin")" == "0" && -d "$T/$candidato" ]]; then
        { bash "$RAIZ/tools/panel/publicar.sh" --go "$T/$candidato" && echo "Publicado el candidato $candidato"; } >"$LOG" 2>&1; c=$?
      else echo "Candidato no válido: hace falta un ensayo en seco terminado en OK" >"$LOG"; c=2; fi ;;
    reiniciar)
      reiniciar >"$LOG" 2>&1; c=$? ;;
    reiniciar-aviso)
      python3 -I "$RAIZ/tools/panel/reinicio-programado.py" --ahora "$minutos" >"$LOG" 2>&1; c=$? ;;
    *)
      echo "Acción no permitida: $accion" >"$LOG"; c=3 ;;
  esac
  echo "$c" >"$T/$base.fin"
  chmod 644 "$LOG" "$T/$base.fin"
  [[ "$usuario" == "-" ]] && usuario=desconocido
  registrar "$usuario" "${accion//[^a-z-]/}" "$base" "$([[ $c == 0 ]] && echo ok || echo error)" "$c"
done
