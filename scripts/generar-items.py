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

NOMBRES = {"Sorcerer": "Hechicero", "Druid": "Druida", "Knight": "Guardian"}  # deben coincidir con vocations.xml
KIT_NIVEL_1 = {"3074", "3066"}  # wand of vortex, snakebite rod


def renombrar(m):
    valor = m.group(2)
    for viejo, nuevo in NOMBRES.items():
        # Solo la clase base: «Master Sorcerer», «Elder Druid», «Elite Knight» quedan como están.
        valor = re.sub(rf"(?<!Master )(?<!Elder )(?<!Elite )\b{viejo}\b", nuevo, valor)
    return m.group(1) + valor + m.group(3)


def main():
    xml = ORIGEN.read_text(encoding="utf-8")
    xml, n_voc = re.subn(r'(<attribute key="vocation" value=")([^"]*)(")', renombrar, xml)

    def nivel_1(m):
        bloque = m.group(0)
        return re.sub(r'(<attribute key="level" value=")\d+(")', r"\g<1>1\2", bloque, count=1)

    n_kit = 0
    for item_id in KIT_NIVEL_1:
        xml, n = re.subn(rf'<item id="{item_id}".*?</item>', nivel_1, xml, count=1, flags=re.S)
        n_kit += n
    DESTINO.write_text(xml, encoding="utf-8")
    print(f"{DESTINO}: {n_voc} restricciones de vocación revisadas, {n_kit} armas del kit a nivel 1")


if __name__ == "__main__":
    main()
