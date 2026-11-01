#!/usr/bin/env bash
# Fase B de Vigilia por barrios, de punta a punta y reproducible (rama vigilia-barrios; NUNCA en el checkout en vivo).
#   bash tools/map-editor/scripts/fase_b_vigilia.sh SALIDA_INFORMES
# 1. genera desde el mapa de main (git show main:maps/vigilia/vigilia.otbm) a tools/map-editor/data/vigilia-b
# 2. copia el resultado a maps/vigilia (de la rama), pone al día vigilia-interiores.json
# 3. aplica las coordenadas a server/scripts (de la rama) y genera la migración de casas (sin ejecutarla)
# 4. validaciones: kit, validar_interiores, validar_casas, validar_orientacion, validar_otbm, medir + validar_ciudad
# 5. capturas de revisión (8 barrios + general)
set -uo pipefail
R="$(cd "$(dirname "$0")/../../.." && pwd)"; OUT="$(realpath -m "${1:?SALIDA}")"; mkdir -p "$OUT"
[[ "$R" == /root/proyectos/ot-mmo ]] && { echo "no en el checkout en vivo"; exit 2; }
ED="$R/tools/map-editor"; B="$ED/data/vigilia-b"; REF=/root/proyectos/ot-mmo/tools/map-editor/data/referencia
export NODE_OPTIONS=--max-old-space-size=14000
TMP="$(mktemp -d)"; git -C "$R" show main:maps/vigilia/vigilia.otbm > "$TMP/vigilia.otbm"
for f in vigilia-house.xml vigilia-zones.xml vigilia-monster.xml vigilia-npc.xml vigilia-interiores.json construccion.json espinazo-sitios.json reservas.json; do git -C "$R" show main:maps/vigilia/$f > "$TMP/$f"; done
cd "$ED/yatme"
echo "== generar"; npx tsx ../scripts/generar_vigilia_barrios.mts --mapa "$TMP/vigilia.otbm" --salida "$B" > "$OUT/generar.log" 2>&1 || { tail -30 "$OUT/generar.log"; exit 1; }
grep -v '^\[casas\]\|^\[kit' "$OUT/generar.log"
for f in vigilia.otbm vigilia-house.xml vigilia-zones.xml construccion.json; do cp "$B/$f" "$R/maps/vigilia/$f"; done
cp "$TMP/vigilia-interiores.json" "$R/maps/vigilia/vigilia-interiores.json"
python3 -I ../scripts/actualizar_interiores_vigilia.py "$B/anclas.json" "$R/maps/vigilia/vigilia-interiores.json"
echo "== Lua"; git -C "$R" checkout main -- server/scripts && python3 -I ../scripts/aplicar_anclas_vigilia.py "$B/anclas.json" "$R" | tail -1
for f in $(git -C "$R" diff --name-only main -- server/scripts | grep '\.lua$'); do luac -p "$R/$f" || echo "LUA MAL: $f"; done
git -C "$R" diff main -- server/scripts > "$OUT/parche-lua.diff"
python3 -I ../scripts/migracion_casas_vigilia.py "$B/anclas.json" "$R/maps/vigilia/vigilia-house.xml" > "$OUT/migracion_casas.sh"
echo "== validaciones"
npx tsx ../kit/probar_kit.mts --semillas 3 2>&1 | grep -v '^ids' > "$OUT/probar_kit.txt"; head -1 "$OUT/probar_kit.txt"
npx tsx ../scripts/validar_interiores.mts --sin-info > "$OUT/validar_interiores.txt" 2>&1; echo "interiores: $(tail -1 "$OUT/validar_interiores.txt")"
npx tsx ../scripts/validar_casas.mts --sin-info --estricto > "$OUT/validar_casas.txt" 2>&1; echo "casas exit $?: $(grep -m1 -i 'error' "$OUT/validar_casas.txt")"
npx tsx ../scripts/validar_muebles.mts > "$OUT/validar_muebles.txt" 2>&1; echo "muebles exit $?: $(head -1 "$OUT/validar_muebles.txt")"
npx tsx ../scripts/validar_orientacion.mts "$R/maps/vigilia/vigilia.otbm" > "$OUT/validar_orientacion.txt" 2>&1; echo "orientación exit $?: $(tail -1 "$OUT/validar_orientacion.txt")"
cd "$R"; python3 -I tools/map-editor/scripts/validar_otbm.py maps/vigilia/vigilia.otbm > "$OUT/validar_otbm.txt" 2>&1; echo "otbm exit $?: $(grep -c ERROR "$OUT/validar_otbm.txt") ERROR"
mkdir -p "$REF/vigilia-b-dump"; "$REF/otbmdump" "$R/maps/vigilia/vigilia.otbm" "$REF/vigilia-b-dump" >/dev/null 2>&1
python3 /root/proyectos/ot-mmo/tools/map-editor/scripts/referencia/medir_ciudades.py --mapa "$REF/vigilia-b-dump" "$R/maps/vigilia/vigilia-house.xml" "$OUT/medidas-ciudad.json" --caja 1370,1300,1665,1500 Vigilia >/dev/null 2>&1
python3 -I tools/map-editor/kit/validar_ciudad.py "$OUT/medidas-ciudad.json" Vigilia > "$OUT/validar_ciudad.txt"; tail -1 "$OUT/validar_ciudad.txt"
python3 /root/proyectos/ot-mmo/tools/map-editor/scripts/referencia/medir_ciudades.py --mapa "$REF/vigilia-b-dump" "$R/maps/vigilia/vigilia-house.xml" "$OUT/medidas-centro.json" --caja 1426,1336,1542,1464 Vigilia >/dev/null 2>&1
python3 -I tools/map-editor/kit/validar_ciudad.py "$OUT/medidas-centro.json" Vigilia > "$OUT/validar_centro.txt"; tail -1 "$OUT/validar_centro.txt"
echo "== capturas"
VIGILIA_DUMP="$REF/vigilia-b-dump" TITULO="VIGILIA POR BARRIOS (generada) — casa 26 intacta" python3 -I tools/map-editor/scripts/plano_vigilia.py actual "$OUT/0-general.png" >/dev/null
bash tools/map-editor/scripts/capturas_vigilia_barrios.sh "$R/maps/vigilia/vigilia.otbm" "$OUT" ${CAPTURAS:-} 2>&1 | grep -c "casillas"
rm -rf "$TMP"; echo "== fin"
