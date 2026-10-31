#!/usr/bin/env bash
# Prueba de Vigilia por barrios: candidato del panel (publicar-en-seco.sh) + Canary aislado (probar-juego.sh) con la
# sonda vigilia_barrios_qa.lua. No toca server/world, ni el servidor real, ni la BD de producción.
#   bash tools/map-editor/scripts/probar_vigilia_barrios.sh SALIDA_INFORMES
set -uo pipefail
ED="$(cd "$(dirname "$0")/.." && pwd)"; R="$(cd "$ED/../.." && pwd)"; OUT="$(realpath -m "${1:?SALIDA}")"; mkdir -p "$OUT"
[[ "$R" == /root/proyectos/ot-mmo ]] && { echo "no en el checkout en vivo"; exit 2; }
B="$ED/data/vigilia-b"
if [[ -z "${CAND:-}" ]]; then   # CAND=carpeta: reutiliza un candidato ya hecho
  ID="$(date +%Y%m%dT%H%M%S)-$(openssl rand -hex 3)"
  CAND=/root/proyectos/ot-mmo/tools/panel/trabajos/$ID
  echo "== 1. prueba en seco del panel (desde la rama) -> $CAND"
  bash "$R/tools/panel/publicar-en-seco.sh" "$CAND" > "$OUT/en-seco.log" 2>&1; echo "en-seco: exit $?"; grep "== RESULTADO\|PASO" "$OUT/en-seco.log" | tail -8
fi
echo "$CAND" > "$OUT/candidato.txt"
echo "== 2. Canary aislado con la sonda"
python3 -I "$ED/scripts/rutas_qa_a_lua.py" "$B" "$R/server/scripts/zz_vigilia_qa_rutas.lua"
cp "$ED/sonda/vigilia_barrios_qa.lua" "$R/server/scripts/zz_vigilia_qa.lua"
"$ED/probar-juego.sh" arrancar "$CAND" > "$OUT/arrancar.log" 2>&1; echo "arrancar: exit $?"; tail -3 "$OUT/arrancar.log"
rm -f "$R/server/scripts/zz_vigilia_qa.lua" "$R/server/scripts/zz_vigilia_qa_rutas.lua"   # la sonda no se queda en la rama
"$ED/probar-juego.sh" jugadores > /dev/null 2>&1
"$ED/probar-juego.sh" sql "UPDATE players SET posx = 0, posy = 0, posz = 0, town_id = 1 WHERE name = 'Qa Uno';" > /dev/null
cat > "$OUT/escenario.json" <<JSON
{"jugadores": [{"nombre": "Qa Uno", "sesion": "sesion-qa-1"}], "pausa": 0.8, "pasos": [
 ["Qa Uno", "decir", "!vb templo"], ["Qa Uno", "decir", "!vb npcs"], ["Qa Uno", "decir", "!vb estaciones"], ["Qa Uno", "decir", "!vb buzones"],
 ["Qa Uno", "decir", "!vb buzon 2"], ["*", "esperar", 1], ["Qa Uno", "usar_buzon"],
 ["Qa Uno", "decir", "!vb preparar cocina"], ["Qa Uno", "op", 103, "F|41|1"], ["*", "esperar", 6], ["Qa Uno", "decir", "!vb tiene 3582"],
 ["Qa Uno", "decir", "!vb preparar herreria"], ["Qa Uno", "op", 103, "F|1|1"], ["*", "esperar", 6], ["Qa Uno", "decir", "!vb tiene 3110"],
 ["Qa Uno", "decir", "!vb preparar carpinteria"], ["Qa Uno", "op", 103, "F|11|1"], ["*", "esperar", 6], ["Qa Uno", "decir", "!vb tiene 5941"],
 ["Qa Uno", "decir", "!vb preparar alquimia"], ["Qa Uno", "op", 103, "F|21|1"], ["*", "esperar", 6], ["Qa Uno", "decir", "!vb tiene 7876"],
 ["Qa Uno", "decir", "!vb preparar sastreria"], ["Qa Uno", "op", 103, "F|31|1"], ["*", "esperar", 10], ["Qa Uno", "decir", "!vb tiene 3355"],
 ["Qa Uno", "decir", "!vb rutas"], ["*", "esperar", 420], ["*", "esperar", 2]]}
JSON
# usar el buzón: con el cliente de prueba (acción usar x y z id) en la casilla del buzón 2 de la lista
BZ=$(python3 -c "import json;b=json.load(open('$B/anclas.json'))['buzones'][1];print(*b)")
python3 - "$OUT/escenario.json" $BZ <<'PY'
import json, sys
f, x, y, z = sys.argv[1], *map(int, sys.argv[2:5]); e = json.load(open(f))
e['pasos'] = [["Qa Uno", "usar", x, y, z, 3501] if p[1:] == ["usar_buzon"] else p for p in e['pasos']]
json.dump(e, open(f, 'w'))
PY
"$ED/probar-juego.sh" escenario "$OUT/escenario.json" > "$OUT/escenario.log" 2>&1; echo "escenario: exit $?"
"$ED/probar-juego.sh" log "VB|OP150|OP103|Qa Uno|rror|attempt to" > "$OUT/juego.log" 2>&1
grep -E "VB (templo|rutas|buzones|estación|npc|tiene|preparado|junto)|OP150|OP103 .*R\||FALLO|rror" "$OUT/juego.log" | cut -c1-220 | head -60
"$ED/probar-juego.sh" parar > /dev/null 2>&1; echo "== fin"
