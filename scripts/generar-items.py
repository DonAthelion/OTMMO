#!/usr/bin/env python3
"""Genera server/xml/items.xml a partir del de Canary, adaptado a las clases de OT-MMO.

- Las armas piden la vocación por NOMBRE (<attribute key="vocation" value="Sorcerer;true, Master Sorcerer"/>).
  Como las vocaciones se renombraron (server/xml/vocations.xml), sin esto el Hechicero y el Druida no
  podrían usar varitas ni varas.
- Las armas del kit inicial pasan a nivel 1 (en Tibia la varita y la vara piden nivel 6).

Volver a correrlo cada vez que se actualice el submódulo de Canary.
"""
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ORIGEN = RAIZ / "server/canary/data/items/items.xml"
DESTINO = RAIZ / "server/xml/items.xml"

NOMBRES = {"Sorcerer": "Hechicero", "Druid": "Druida", "Knight": "Guardian", "Paladin": "Cazador"}  # deben coincidir con vocations.xml
KIT_NIVEL_1 = {"3074", "3066"}  # wand of vortex, snakebite rod
# Botín de la Fortaleza de los Bandidos (dungeon de nivel 8-12, server/scripts/fortaleza): en Tibia piden nivel 13
NIVEL_8 = {"3070", "3075"}  # moonlight rod, wand of dragonbreath


ESTACIONES = [3458, 27665, 2319, 8995, 2743, 24414, 2535]  # Refugio (yunque, alquimia, carpintero) y talleres de Vigilia

# Materiales de crafteo (server/scripts/crafteo/crafteo.lua) más livianos: con los pesos de Tibia
# (hueso 9,5 oz, carne 13 oz) unas pocas recolecciones llenaban la capacidad de un personaje nuevo.
# Peso en centésimas de oz.
PESOS = {"5880": 50, "5901": 100, "3115": 100, "3577": 100}  # mineral de hierro, madera, hueso, carne


def renombrar(m):
    valor = m.group(2)
    for viejo, nuevo in NOMBRES.items():
        # Solo la clase base: «Master Sorcerer», «Elder Druid», «Elite Knight», «Royal Paladin» quedan como están.
        valor = re.sub(rf"(?<!Master )(?<!Elder )(?<!Elite )(?<!Royal )\b{viejo}\b", nuevo, valor)
    return m.group(1) + valor + m.group(3)


def main():
    xml = ORIGEN.read_text(encoding="utf-8")
    xml, n_voc = re.subn(r'(<attribute key="vocation" value=")([^"]*)(")', renombrar, xml)

    def a_nivel(nuevo):
        return lambda m: re.sub(r'(<attribute key="level" value=")\d+(")', rf"\g<1>{nuevo}\2", m.group(0), count=1)

    n_kit = 0
    for ids, nuevo in ((KIT_NIVEL_1, 1), (NIVEL_8, 8)):
        for item_id in ids:
            xml, n = re.subn(rf'<item id="{item_id}".*?</item>', a_nivel(nuevo), xml, count=1, flags=re.S)
            n_kit += n
    # Estaciones de crafteo (server/scripts/crafteo/crafteo.lua): sin «Rotar» ni «Envolver» de mueble.
    def fija(m):
        return re.sub(r'\s*<attribute key="(wrapableto|rotateto)" value="\d+"/>', "", m.group(0))

    n_est = 0
    for item_id in ESTACIONES:
        xml, n = re.subn(rf'<item id="{item_id}".*?</item>', fija, xml, count=1, flags=re.S)
        n_est += n
    n_peso = 0
    for item_id, peso in PESOS.items():
        xml, n = re.subn(rf'(<item id="{item_id}".*?<attribute key="weight" value=")\d+(")', rf"\g<1>{peso}\2", xml, count=1, flags=re.S)
        n_peso += n
    DESTINO.write_text(xml, encoding="utf-8")
    print(f"{DESTINO}: {n_voc} restricciones de vocación revisadas, {n_kit} armas con nivel bajado (kit a 1, botín de la fortaleza a 8), {n_est} estaciones fijas, {n_peso} pesos")


if __name__ == "__main__":
    main()
