#!/usr/bin/env python3
"""Genera server/scripts/talentos/datos.lua a partir de tools/talentos/<clase>.json (diseño de los árboles).

  python3 -I scripts/generar-talentos.py

Cada JSON se valida con tools/talentos/validar.py. Salen dos cosas por clase:
- Talentos.RAMAS[clase]: lo que el servidor necesita para validar (fila, rangos, requisito) y la firma.
- Talentos.JSON[clase]: las ramas tal como las dibuja el cliente (game_talentos), ya en cp1252 y sin las notas de
  implementación, para mandarlas por el opcode 109 sin convertir nada en tiempo de juego.
"""
import json
import unicodedata
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ORIGEN = RAIZ / "tools/talentos"
DESTINO = RAIZ / "server/scripts/talentos/datos.lua"
CLASES = ["guardian", "cazador", "druida", "hechicero", "brujo", "bardo", "gunslinger"]  # bardo y gunslinger: firmas con spellId fijo (354-356, 386-388)
SPELL_ID_CLASE = {"brujo": 213}  # 211 Crear Flechas y 212 Montar ya estaban: el Brujo empieza en 213
SPELL_ID = 201  # ids de hechizo de las firmas: 201.. (libres en Canary; el cliente los usa para la recarga)
# Una rama nueva lleva su id fijo en firma.spellId (Centinela 222, Trampero 223, 23-oct): si se numerara en orden, las
# firmas de las clases de detrás cambiarían de id y el cliente perdería su ícono y su recarga.


def lua_str(s: str) -> str:
    """Literal Lua en cp1252 con escapes decimales (el archivo queda ASCII)."""
    out = []
    for b in s.encode("cp1252"):
        if b in (34, 92):
            out.append("\\" + chr(b))
        elif 32 <= b < 127:
            out.append(chr(b))
        else:
            out.append(f"\\{b}")
    return '"' + "".join(out) + '"'


def limpia(o):
    if isinstance(o, dict):
        return {k: limpia(v) for k, v in o.items() if k != "implementacion"}
    if isinstance(o, list):
        return [limpia(v) for v in o]
    return o


def main():
    lineas = ["-- GENERADO por scripts/generar-talentos.py desde tools/talentos/*.json: no editar a mano.",
              "Talentos = Talentos or {}", "Talentos.RAMAS, Talentos.JSON, Talentos.FIRMAS = {}, {}, {}", ""]
    sid = SPELL_ID
    for clase in CLASES:
        sid = SPELL_ID_CLASE.get(clase, sid)
        archivo = ORIGEN / f"{clase}.json"
        r = subprocess.run([sys.executable, "-I", str(ORIGEN / "validar.py"), str(archivo)], capture_output=True, text=True)
        if r.returncode != 0 or "OK" not in r.stdout:
            sys.exit(f"{archivo} no pasa la validación:\n{r.stdout}{r.stderr}")
        d = json.load(open(archivo, encoding="utf-8"))
        lineas.append(f"Talentos.RAMAS.{clase} = {{")
        for e in d["especializaciones"]:
            f = e["firma"]
            fijo = f.get("spellId")
            sid_e = fijo or sid
            e["firma"]["spellId"] = sid_e
            # palabras del hechizo = nombre en minúsculas y sin acentos (firmas.lua); el cliente las pone en la barra
            e["firma"]["palabras"] = unicodedata.normalize("NFD", f["nombre"].lower()).encode("ascii", "ignore").decode()
            lineas.append(f"\t{{ id = {lua_str(e['id'])}, nombre = {lua_str(e['nombre'])}, firma = {{ nombre = {lua_str(f['nombre'])}, "
                          f"spellId = {sid_e}, mana = {f.get('mana') or 0}, espera = {f.get('espera_s') or 0}, carga = {f.get('carga_ms') or 0}, alcance = {f.get('alcance') or 0} }},")
            lineas.append("\t\ttalentos = {")
            for t in e["talentos"]:
                req = lua_str(t["requiere"]) if t.get("requiere") else "nil"
                lineas.append(f"\t\t\t{{ id = {lua_str(t['id'])}, nombre = {lua_str(t['nombre'])}, fila = {t['fila']}, rangos = {t['rangos']}, requiere = {req}, tipo = {lua_str(t['tipo'])} }},")
            lineas.append("\t\t},\n\t},")
            if not fijo:
                sid += 1
        lineas.append("}")
        lineas.append(f"Talentos.JSON.{clase} = {lua_str(json.dumps(limpia(d['especializaciones']), ensure_ascii=False, separators=(',', ':')))}")
        lineas.append("")
    DESTINO.write_text("\n".join(lineas) + "\n", encoding="ascii")
    print(f"{DESTINO}: ramas generadas (último hechizo de firma {sid - 1})")


if __name__ == "__main__":
    main()
