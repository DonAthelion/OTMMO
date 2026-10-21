"""Íconos de habilidad a partir del arte REAL de Tibia que ya trae el cliente (pedido del usuario:
«que parezcan más Tibia»). Toma de spell-icons-32x32.png / spell-icons-20x20.png el ícono de Tibia que mejor
encaja con cada habilidad y arma las tiras otmmo-32x32 / otmmo-20x20 (orden = clientId en spells.lua).
build.py (arte propio) queda como alternativa. Elección: ELEGIDOS (clientId de Tibia)."""
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
SP = AQUI.parent.parent / "client/otclient/data/images/game/spells"
ELEGIDOS = [  # (nuestra habilidad, hechizo de Tibia, clientId de Tibia)
    ("Golpe Aturdidor", "Brutal Strike", 22),
    ("Provocación", "Challenge", 96),
    ("Muro de Escudos", "Protector", 121),
    ("Curación Directa", "Heal Friend", 7),
    ("Regeneración", "Intense Recovery", 15),
    ("Raíces", "Wrath of Nature", 47),
    ("Proyectil Arcano", "Energy Strike", 28),
    ("Nova de Hielo", "Eternal Winter", 49),
    ("Escudo Arcano", "Magic Shield", 123),
    ("Disparo Certero", "Conjure Arrow", 105),
    ("Lluvia de Flechas", "Conjure Explosive Arrow", 108),
    ("Llamar al Lobo", "Summon Creature", 117),
]

if __name__ == "__main__":
    for tam in (32, 20):
        hoja = Image.open(SP / f"spell-icons-{tam}x{tam}.png").convert("RGBA")
        tira = Image.new("RGBA", (tam * len(ELEGIDOS), tam))
        for i, (_, _, c) in enumerate(ELEGIDOS):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), (i * tam, 0))
        tira.save(SP / f"otmmo-{tam}x{tam}.png")
    t = Image.open(SP / "otmmo-32x32.png")
    t.resize((t.width * 4, 128), Image.NEAREST).save(AQUI / "preview-tibia.png")
    print("ok")
