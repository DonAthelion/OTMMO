#!/usr/bin/env bash
# Carga un OTBM en un Canary AISLADO y dice si lo acepta. No toca el servidor compartido (proyecto «otmmo»).
#
#   tools/map-editor/probar-en-canary.sh RUTA/mapa.otbm [segundos_max=240]
#   INCLUIR="998,998,7;1002,998,7" tools/map-editor/probar-en-canary.sh ...   # casillas que se comprueban sí o sí
#
# - Proyecto Compose propio «otmmo-mapas», red interna (sin salida a internet) y SIN puertos publicados.
# - MariaDB efímera (tmpfs) con schema.sql; contraseña aleatoria generada en cada ejecución (no se guarda).
# - Mismo binario (server/bin/canary), misma imagen (otmmo-server) y los mismos datos que el servidor real, todo en
#   solo lectura. Los scripts de server/scripts se COPIAN a la carpeta temporal y se les añade sonda/prueba_mapa.lua.
# - La sonda compara, ya dentro de Canary, 300 casillas de muestra (suelo + objetos, generadas por validar_otbm.py
#   desde el propio .otbm) y los pueblos con lo que el servidor cargó de verdad.
# - El mapa y sus XML (los del mismo directorio que el .otbm) se copian a una carpeta temporal montada como
#   data-canary/world/otmmo/ con el nombre otmmo.otbm (el que espera mapName = "otmmo/otmmo").
# Éxito = «[PruebaMapa] RESUMEN … fallos=0» + «server online» y ningún «IOMap»/«FailedToInitialize»/«Could not».
# Al terminar se borra todo (down -v). Código de salida 0 = Canary carga el mapa.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
MAPA="$(realpath "${1:?uso: probar-en-canary.sh mapa.otbm [segundos]}")"
MAX="${2:-240}"
PROYECTO=otmmo-mapas
[[ -f "$MAPA" ]] || { echo "No existe $MAPA"; exit 2; }

RUN="$AQUI/data/canary-check/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN/world"
cp "$MAPA" "$RUN/world/otmmo.otbm"
# Los XML laterales se resuelven por el nombre guardado DENTRO del otbm (atributos 11/13/23/24): se copian todos.
find "$(dirname "$MAPA")" -maxdepth 1 -name '*.xml' -exec cp {} "$RUN/world/" \;
# mapas de instancias (server/world/instancias/*.otbm, los carga el script Instancias al arrancar): sin ellos Canary avisa
# «missing or corrupted» y la prueba falla aunque el mapa principal esté bien
[[ -d "$RAIZ/server/world/instancias" ]] && cp -r "$RAIZ/server/world/instancias" "$RUN/world/"
# las plantillas nuevas del candidato (junto al .otbm, en instancias/) y aún sin publicar
[[ -d "$(dirname "$MAPA")/instancias" ]] && mkdir -p "$RUN/world/instancias" && cp "$(dirname "$MAPA")"/instancias/*.otbm "$RUN/world/instancias/"
cp "$RAIZ/deploy/server/config.lua" "$RUN/config.lua"
if [[ -n "${MUESTRA_VALIDADA:-}" ]]; then
  # Repetir pruebas de scripts sin analizar de nuevo un mapa que no ha cambiado.
  [[ -f "$MUESTRA_VALIDADA" ]] && cmp -s "$MAPA" "$(dirname "$MUESTRA_VALIDADA")/otmmo.otbm" || { echo "La muestra reutilizada no corresponde al mapa"; exit 2; }
  cp "$MUESTRA_VALIDADA" "$RUN/world/muestra.lua"
  echo "Muestra validada reutilizada: mapa idéntico byte a byte."
elif [[ -n "${SIN_VALIDAR:-}" ]]; then
  # Solo para comprobar que este script detecta un mapa que Canary rechaza (control negativo).
  printf 'return { casillas = {}, total = 0, pueblos = {} }\n' > "$RUN/world/muestra.lua"
else
  python3 -I "$AQUI/scripts/validar_otbm.py" "$MAPA" --muestra-lua "$RUN/world/muestra.lua" 300 ${INCLUIR:+--incluir "$INCLUIR"} \
    | sed 's/^/validador: /' || { echo "validar_otbm.py rechaza el mapa: no se arranca Canary"; exit 1; }
fi
cp -r "$RAIZ/server/scripts" "$RUN/scripts"
cp "$AQUI/sonda/prueba_mapa.lua" "$RUN/scripts/zz_prueba_mapa.lua"
grep -q '^mapName = "otmmo/otmmo"' "$RUN/config.lua" || { echo "config.lua ya no usa mapName otmmo/otmmo"; exit 2; }

cat > "$RUN/compose.yml" <<EOF
name: $PROYECTO
services:
  db:
    image: mariadb:11.4.13
    environment:
      MARIADB_DATABASE: otmmo
      MARIADB_USER: otmmo
      MARIADB_PASSWORD: \${PRUEBA_DB_PW}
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
      DB_PASSWORD: \${PRUEBA_DB_PW}
      SERVER_IP: 127.0.0.1
      SERVER_NAME: OT-MMO prueba de mapa
    volumes:
      - $RAIZ/server/bin/canary:/canary/canary:ro
      - $RAIZ/server/canary/data:/canary/data:ro
      - $RAIZ/server/canary/data-canary:/canary/data-canary:ro
      - $RAIZ/server/canary/key.pem:/canary/key.pem:ro
      - $RUN/config.lua:/canary/config.lua:ro
      - $RUN/world:/canary/data-canary/world/otmmo:ro
      - $RAIZ/server/xml/vocations.xml:/canary/data/XML/vocations.xml:ro
      - $RAIZ/server/xml/items.xml:/canary/data/items/items.xml:ro
      - $RAIZ/server/vacio:/canary/data/scripts/spells:ro
      - $RAIZ/server/anulados/custom_monster_loot.lua:/canary/data/scripts/systems/custom_monster_loot.lua:ro
      - $RUN/scripts:/canary/data-canary/scripts/otmmo:ro
    depends_on:
      db:
        condition: service_healthy
    networks: [aislada]
networks:
  aislada:
    internal: true
EOF

export PRUEBA_DB_PW="$(head -c 18 /dev/urandom | base64 | tr -d '/+=')"
dc() { docker compose -p "$PROYECTO" -f "$RUN/compose.yml" "$@"; }
limpiar() { dc down -v --remove-orphans >/dev/null 2>&1 || true; }
trap limpiar EXIT
limpiar
echo "Mapa: $MAPA ($(stat -c %s "$MAPA") bytes) -> $RUN"
dc up -d --quiet-pull >/dev/null 2>&1 || { dc up -d; exit 2; }

LOG="$RUN/canary.log"
resultado=2
for ((t = 0; t < MAX; t += 3)); do
  dc logs --no-color server > "$LOG" 2>&1 || true
  if grep -qE 'FailedToInitialize|IOMapException|Could not (read|end) |Unknown OTBM|need to be upgraded|missing or corrupted|Failed to load data-canary/world' "$LOG"; then resultado=1; break; fi
  if ! dc ps --status running --services | grep -qx server && grep -q . "$LOG"; then resultado=1; break; fi
  if grep -q 'server online' "$LOG"; then
    grep -qE '\[PruebaMapa\] RESUMEN .*fallos=0 ' "$LOG" && resultado=0 || resultado=1
    break
  fi
  sleep 3
done

echo "--- Canary (líneas del mapa) ---"
grep -E 'PruebaMapa|corrupted|Failed to load|IOMap|loadMap|Map::|FailedToInitialize|Could not|world/otmmo|server online|Loading map' "$LOG" | head -40 || true
case $resultado in
  0) echo "RESULTADO: OK — Canary cargó el mapa (log completo: $LOG)";;
  1) echo "RESULTADO: FALLO — Canary rechazó el mapa o se detuvo (log: $LOG)"; tail -20 "$LOG";;
  *) echo "RESULTADO: SIN CONCLUSIÓN — no terminó de arrancar en ${MAX}s (log: $LOG)"; tail -20 "$LOG";;
esac
exit $resultado
