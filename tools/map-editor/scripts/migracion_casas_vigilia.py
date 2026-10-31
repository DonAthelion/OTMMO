#!/usr/bin/env python3
"""Genera la migración de la BD para publicar Vigilia por barrios (casas). NO la ejecuta.

  python3 -I tools/map-editor/scripts/migracion_casas_vigilia.py ANCLAS.json CASAS_NUEVAS.xml > migracion.sh

La salida es un script de shell para el host de producción (otmmo-db-1) que:
  0. Se niega a seguir si alguna casa que desaparece o cambia (todas menos 1-3, 26, 30-40 y 56-64) tiene dueño,
     subasta abierta, pujas pendientes o lista de acceso; o si la 26 ya no es de quien era (se pasa como argumento).
  1. Copia de seguridad (mysqldump) de houses, house_lists, tile_store y otmmo_casas* en /root/respaldos/.
  2. En UNA transacción: lleva al templo nuevo a los personajes desconectados que quedaron dentro de lo reconstruido; borra de tile_store y house_lists lo de las casas que cambian (blobs de 12 bytes con la puerta
     vieja: si se quedaran, Canary pondría esos objetos en las coordenadas VIEJAS, que ahora son calle u otra casa);
     borra de houses las filas de ids que ya no existen; cierra en otmmo_casas (abierta = 0) las que salen de la lista.
  3. Comprueba la 26: mismo dueño, mismo pagado_hasta y sus filas de tile_store intactas (recuento y bytes).
Sin --go solo hace el paso 0 y enseña lo que haría (paso en seco).
"""
import json, re, sys
from pathlib import Path

A = json.loads(Path(sys.argv[1]).read_text())
nuevas_xml = Path(sys.argv[2]).read_text()
ids_nuevos = sorted(int(m) for m in re.findall(r'houseid="(\d+)"', nuevas_xml))
QUEDAN = {1, 2, 3, 26, *range(30, 41), *range(56, 65)}
cambian = sorted(set(A['casas_quitadas']) | {c['id'] for c in A['casas_nuevas']})
cambian = [i for i in cambian if i not in QUEDAN]
T = A['templo']
desaparecen = sorted(set(A['casas_quitadas']) - set(ids_nuevos))
assert 26 not in cambian
L = lambda l: ','.join(map(str, l)) or '0'
print(f'''#!/usr/bin/env bash
# MIGRACIÓN DE CASAS — Vigilia por barrios (generada por migracion_casas_vigilia.py; no editar a mano).
# Uso en el host:  bash migracion.sh DUENO_ESPERADO_DE_LA_26 [--go]      (sin --go: paso en seco)
# Ejecutar con el servidor del juego PARADO (o justo antes de arrancar con el mapa nuevo), nunca con él en marcha:
# Canary guarda las casas al cerrar y pisaría lo que se borre.
set -euo pipefail
DUENO26="${{1:?falta el id de personaje dueño de la casa 26 (hoy: 54, Popo)}}"; GO="${{2:-}}"
sql() {{ docker exec -i otmmo-db-1 sh -c 'mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" otmmo -N -B'; }}
CAMBIAN="{L(cambian)}"
DESAPARECEN="{L(desaparecen)}"
echo "casas que cambian: $(echo $CAMBIAN | tr ',' ' ' | wc -w); desaparecen del XML: $(echo $DESAPARECEN | tr ',' ' ' | wc -w)"
# ── 0. comprobaciones (si algo falla, no se toca nada) ───────────────────────────────────────────────────────────
problemas=$(sql <<SQL
SELECT CONCAT('houses ', id, ' dueño ', owner) FROM houses WHERE id IN ($CAMBIAN) AND (owner <> 0 OR highest_bid <> 0 OR bidder <> 0);
SELECT CONCAT('otmmo_casas ', id, ' dueño ', dueno) FROM otmmo_casas WHERE id IN ($CAMBIAN) AND dueno <> 0;
SELECT CONCAT('subasta abierta en ', casa_id) FROM otmmo_casas_subastas WHERE casa_id IN ($CAMBIAN);
SELECT CONCAT('puja pendiente ', id, ' en ', casa_id) FROM otmmo_casas_pujas WHERE casa_id IN ($CAMBIAN) AND estado IN (0, 1);
SELECT CONCAT('lista de acceso en ', house_id) FROM house_lists WHERE house_id IN ($CAMBIAN);
SELECT CONCAT('la 26 ya no es de ', $DUENO26, ' sino de ', owner) FROM houses WHERE id = 26 AND owner <> $DUENO26;
SQL
)
if [[ -n "$problemas" ]]; then echo "NO SE MIGRA:"; echo "$problemas"; exit 1; fi
echo "comprobaciones OK"
antes26=$(echo "SELECT COUNT(*), COALESCE(SUM(LENGTH(data)),0), COALESCE(MD5(GROUP_CONCAT(HEX(data) ORDER BY HEX(data))),'') FROM tile_store WHERE house_id = 26; SELECT owner, paid FROM houses WHERE id = 26; SELECT dueno, pagado_hasta FROM otmmo_casas WHERE id = 26;" | sql | tr '\\n' ' ')
echo "casa 26 antes: $antes26"
# personajes desconectados que se quedaron dentro de lo reconstruido (podrían aparecer dentro de un muro): al templo nuevo
ZONA="(posz BETWEEN 4 AND 7 AND ((posx BETWEEN 1426 AND 1542 AND posy BETWEEN 1336 AND 1466) OR (posx BETWEEN 1372 AND 1414 AND posy BETWEEN 1318 AND 1478) OR (posx BETWEEN 1548 AND 1612 AND posy BETWEEN 1334 AND 1406 AND posz <= 6)))"
echo "personajes dentro de lo reconstruido: $(echo "SELECT COUNT(*) FROM players WHERE $ZONA;" | sql)"
echo "se borrarían: tile_store $(echo "SELECT COUNT(*) FROM tile_store WHERE house_id IN ($CAMBIAN);" | sql) filas · houses $(echo "SELECT COUNT(*) FROM houses WHERE id IN ($DESAPARECEN);" | sql) filas"
[[ "$GO" == "--go" ]] || {{ echo "(paso en seco: añade --go para migrar)"; exit 0; }}
# ── 1. copia de seguridad ────────────────────────────────────────────────────────────────────────────────────────
mkdir -p /root/respaldos; f=/root/respaldos/casas-antes-barrios-$(date +%Y%m%d-%H%M%S).sql
docker exec otmmo-db-1 sh -c 'mariadb-dump -uroot -p"$MARIADB_ROOT_PASSWORD" otmmo houses house_lists tile_store otmmo_casas otmmo_casas_subastas otmmo_casas_pujas otmmo_casas_historial' > "$f"
echo "respaldo: $f"
# ── 2. migración en una transacción ──────────────────────────────────────────────────────────────────────────────
sql <<SQL
START TRANSACTION;
DELETE FROM tile_store WHERE house_id IN ($CAMBIAN);
DELETE FROM house_lists WHERE house_id IN ($CAMBIAN);
DELETE FROM houses WHERE id IN ($DESAPARECEN);
UPDATE otmmo_casas SET abierta = 0 WHERE id IN ($CAMBIAN);
UPDATE players SET posx = {T[0]}, posy = {T[1]}, posz = {T[2]} WHERE $ZONA AND id NOT IN (SELECT player_id FROM players_online);
INSERT INTO otmmo_casas_historial (casa_id, tipo, player_id, cantidad, fecha, detalle)
  SELECT id, 'migracion', 0, 0, UNIX_TIMESTAMP(), 'Vigilia por barrios: casa rehecha (nuevo trazado)' FROM otmmo_casas WHERE id IN ($CAMBIAN);
COMMIT;
SQL
# ── 3. la 26 sigue igual ─────────────────────────────────────────────────────────────────────────────────────────
despues26=$(echo "SELECT COUNT(*), COALESCE(SUM(LENGTH(data)),0), COALESCE(MD5(GROUP_CONCAT(HEX(data) ORDER BY HEX(data))),'') FROM tile_store WHERE house_id = 26; SELECT owner, paid FROM houses WHERE id = 26; SELECT dueno, pagado_hasta FROM otmmo_casas WHERE id = 26;" | sql | tr '\\n' ' ')
[[ "$antes26" == "$despues26" ]] && echo "casa 26 intacta: $despues26" || {{ echo "¡LA 26 CAMBIÓ! antes: $antes26 / después: $despues26 — restaura $f"; exit 1; }}
echo "migración hecha"
''')
