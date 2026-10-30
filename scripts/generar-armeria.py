#!/usr/bin/env python3
"""Datos e iconos de la Armería de la web (web/portada/plugin/otmmo/armeria.php, 31-oct-2026).

Escribe:
  web/portada/plugin/otmmo/armeria.json   índice de objeto (EquipoIndice de semilla.lua: heroicas 110, raid 120), nombres
                                          en español que usa el juego (tools/panel/lib/botin-datos.json), el de items.xml
                                          como último recurso (tibia) y las ramas y talentos de cada clase (tools/talentos).
  web/portada/tema/otmmo/objetos/<id>.png icono de cada pieza de la tabla de equipo, de las mochilas y de la munición
                                          (sprite del appearances.dat del cliente, mismo código que generar-botin.py).
Las estadísticas NO van aquí: la página las lee de otmmo_equipo / otmmo_calidades (las edita el panel).
Volver a correrlo cuando cambien la semilla, los talentos o el botín, y reconstruir la portada.
"""
import importlib.util
import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SEMILLA = RAIZ / "server/scripts/equipo/semilla.lua"
ITEMS_XML = RAIZ / "server/xml/items.xml"
BOTIN = RAIZ / "tools/panel/lib/botin-datos.json"
TALENTOS = RAIZ / "tools/talentos"
SALIDA_JSON = RAIZ / "web/portada/plugin/otmmo/armeria.json"
SALIDA_ICONOS = RAIZ / "web/portada/tema/otmmo/objetos"
CLASES = ["guardian", "cazador", "druida", "hechicero", "brujo", "bardo", "gunslinger"]


def botin():
    spec = importlib.util.spec_from_file_location("generar_botin", RAIZ / "scripts/generar-botin.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def main():
    lua = SEMILLA.read_text(encoding="utf-8")
    ids = {int(i) for i in re.findall(r"^\s*\{ (\d+), \"", lua, re.M)}
    m = re.search(r"EquipoIndice = \{(.*?)\}", lua, re.S)
    indice = {k: int(v) for k, v in re.findall(r"\[(\d+)\] = (\d+)", m.group(1))} if m else {}
    xml = ITEMS_XML.read_text(encoding="utf-8", errors="replace")
    tibia = {}
    for iid, atrs, cuerpo in re.findall(r'<item id="(\d+)"([^>]*)>(.*?)</item>', xml, re.S):
        if 'value="backpack"' in cuerpo or 'value="ammunition"' in cuerpo:
            ids.add(int(iid))
        n = re.search(r'name="([^"]+)"', atrs)
        if n and int(iid) in ids:
            tibia[iid] = n.group(1)

    nombres = {}
    if BOTIN.exists():
        for k, o in json.loads(BOTIN.read_text(encoding="utf-8"))["objetos"].items():
            if o.get("nombre") and o["nombre"] != o.get("tibia"):
                nombres[k] = o["nombre"]

    ramas = {}
    for clase in CLASES:
        f = TALENTOS / f"{clase}.json"
        if not f.exists():
            continue
        for e in json.loads(f.read_text(encoding="utf-8"))["especializaciones"]:
            ramas[e["id"]] = {
                "clase": clase, "nombre": e["nombre"], "rol": e.get("rol", ""), "lema": e.get("lema", ""), "color": e.get("color", ""),
                "firma": {"nombre": e["firma"]["nombre"], "efecto": e["firma"].get("efecto", "")},
                "talentos": [{"id": t["id"], "nombre": t["nombre"], "fila": t["fila"], "col": t.get("col", 1), "rangos": t["rangos"],
                              "tipo": t.get("tipo", ""), "efecto": t.get("efecto", ""), "requiere": t.get("requiere")}
                             for t in e["talentos"]],
            }

    SALIDA_JSON.write_text(json.dumps({"indice": indice, "nombres": nombres, "tibia": tibia, "ramas": ramas}, ensure_ascii=False,
                                      separators=(",", ":")), encoding="utf-8")

    SALIDA_ICONOS.mkdir(parents=True, exist_ok=True)
    import base64
    hechos = 0
    for k, b64 in botin().iconos(ids).items():
        (SALIDA_ICONOS / f"{k}.png").write_bytes(base64.b64decode(b64))
        hechos += 1
    print(f"armeria.json: {len(indice)} índices, {len(nombres)} nombres, {len(ramas)} ramas · {hechos} iconos de {len(ids)} objetos")


if __name__ == "__main__":
    main()
