#!/usr/bin/env bash
# Publicar un mapa EN SECO (lo lanza el panel desde /mapas/publicar). NO toca server/world ni el servidor del juego.
#
#   tools/panel/publicar-en-seco.sh CARPETA_CANDIDATO
#
# 1. validar_otbm.py sobre maps/vigilia/vigilia.otbm (la fuente que se edita en YATME).
# 2. combinar_mundo.py en un árbol TEMPORAL: copias de los scripts + enlaces de solo lectura a maps/vigilia,
#    server/world y server/canary, así su salida (maps/staging/) cae en CARPETA_CANDIDATO y no en el repo.
# 3. validar_otbm.py sobre el combinado.
# 4. tools/map-editor/probar-en-canary.sh: Canary AISLADO (proyecto otmmo-mapas, red interna, BD efímera).
# 5. Diferencias contra server/world (lo que está en vivo) y contra maps/staging (lo versionado).
# 6. Jugadores conectados ahora (protocolo de estado).
# El paso real (copiar a server/world y reiniciar) es tools/panel/publicar.sh y está deshabilitado.
set -uo pipefail
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
SALIDA="$(realpath -m "${1:?uso: publicar-en-seco.sh CARPETA_CANDIDATO}")"
ED="$RAIZ/tools/map-editor"
paso() { echo; echo "== PASO $1: $2"; }
fallo() { echo; echo "== RESULTADO: FALLO — $1"; exit 1; }

ARBOL="$(mktemp -d)"
trap 'rm -rf "$ARBOL"' EXIT
mkdir -p "$ARBOL/tools/map-editor/scripts" "$ARBOL/maps" "$ARBOL/server"
cp "$ED/scripts/combinar_mundo.py" "$ED/scripts/validar_otbm.py" "$ARBOL/tools/map-editor/scripts/"
ln -s "$RAIZ/maps/vigilia" "$ARBOL/maps/vigilia"
ln -s "$RAIZ/server/world" "$ARBOL/server/world"
ln -s "$RAIZ/server/canary" "$ARBOL/server/canary"
mkdir -p "$SALIDA"
ln -s "$SALIDA" "$ARBOL/maps/staging"

paso 1 "validar la fuente (maps/vigilia/vigilia.otbm)"
python3 -I "$ED/scripts/validar_otbm.py" "$RAIZ/maps/vigilia/vigilia.otbm" || fallo "la fuente de Vigilia no pasa validar_otbm.py"

paso 2 "combinar el mundo (salida temporal: $SALIDA)"
python3 -I "$ARBOL/tools/map-editor/scripts/combinar_mundo.py" || fallo "combinar_mundo.py falló"
ls -l "$SALIDA"

paso 3 "validar el combinado"
python3 -I "$ED/scripts/validar_otbm.py" "$SALIDA/otmmo.otbm" || fallo "el combinado no pasa validar_otbm.py"

paso 4 "probar en un Canary aislado (otmmo-mapas, sin puertos ni internet)"
"$ED/probar-en-canary.sh" "$SALIDA/otmmo.otbm" 300 || fallo "Canary aislado no aceptó el mapa"

paso 5 "diferencias"
echo "--- contra server/world (lo que está EN VIVO) ---"
python3 -I "$ED/scripts/validar_otbm.py" "$RAIZ/server/world/otmmo.otbm" "$SALIDA/otmmo.otbm" | grep -vE '^\s+-> |^\s+(ERROR|aviso|info)' | sed -n '/Diferencias/,$p'
for x in house zones monster npc; do
  if cmp -s "$RAIZ/server/world/otmmo-$x.xml" "$SALIDA/otmmo-$x.xml"; then echo "otmmo-$x.xml: igual"
  else echo "otmmo-$x.xml: CAMBIA"; diff -u "$RAIZ/server/world/otmmo-$x.xml" "$SALIDA/otmmo-$x.xml" | head -40; fi
done
echo "--- contra maps/staging (lo versionado en git) ---"
if cmp -s "$RAIZ/maps/staging/otmmo.otbm" "$SALIDA/otmmo.otbm"; then echo "otmmo.otbm: idéntico a maps/staging"
else python3 -I "$ED/scripts/validar_otbm.py" "$RAIZ/maps/staging/otmmo.otbm" "$SALIDA/otmmo.otbm" | sed -n '/Diferencias/,$p' | head -20; fi
echo "sha256 en vivo:    $(sha256sum "$RAIZ/server/world/otmmo.otbm" | cut -c1-16)"
echo "sha256 candidato:  $(sha256sum "$SALIDA/otmmo.otbm" | cut -c1-16)"

paso 6 "jugadores conectados ahora (protocolo de estado, puerto 7173)"
IP="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' otmmo-server-1 2>/dev/null | awk '{print $1}')"
if [[ -n "$IP" ]]; then
  python3 -I - "$IP" <<'PY' || echo "(el servidor no respondió; el panel lo muestra aparte)"
import socket, struct, sys
s = socket.create_connection((sys.argv[1], 7173), 5)
s.sendall(b"\x04\x00\xff\x01\x28\x00")
d = b""
while True:
    c = s.recv(4096)
    if not c:
        break
    d += c
i = 2
while i < len(d):
    t = d[i]; i += 1
    if t == 0x20:
        print("contador público de Canary (sin inactivos >15 min, máx. 4 por IP):", struct.unpack_from("<I", d, i)[0]); print("personajes dentro (lista real):"); i += 12
    elif t == 0x21:
        n = struct.unpack_from("<I", d, i)[0]; i += 4
        for _ in range(n):
            l = struct.unpack_from("<H", d, i)[0]; nombre = d[i + 2:i + 2 + l].decode("latin1"); i += 2 + l
            print(f"  - {nombre} (nivel {struct.unpack_from('<I', d, i)[0]})"); i += 4
    else:
        break
PY
fi

echo
echo "== RESULTADO: OK — candidato listo en $SALIDA (NO se ha copiado a server/world ni reiniciado nada)"
