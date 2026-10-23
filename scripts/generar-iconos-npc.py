#!/usr/bin/env python3
"""Iconos de las respuestas rapidas del dialogo con NPC (23-oct-2026): palomita verde (Si), X roja (No), bolsa de
monedas (Comerciar) y mano saludando (Adios). Pixel art limpio de 16x16 con contorno oscuro, ampliado x2 sin suavizar
a 32x32. Salida: client/otclient/data/images/game/npc/*.png"""
from pathlib import Path
from PIL import Image

SALIDA = Path(__file__).resolve().parent.parent / "client/otclient/data/images/game/npc"
E = 2  # ampliacion entera

PAL = {
    '.': None,
    'o': (30, 26, 22, 255),      # contorno
    'g': (88, 196, 96, 255), 'G': (46, 142, 62, 255), 'h': (170, 238, 160, 255),
    'r': (222, 80, 74, 255), 'R': (160, 44, 44, 255), 'q': (255, 154, 140, 255),
    'b': (176, 120, 66, 255), 'B': (122, 80, 44, 255), 'c': (214, 168, 108, 255),
    'y': (246, 204, 70, 255), 'Y': (190, 146, 38, 255), 'w': (255, 240, 170, 255),
    's': (236, 186, 140, 255), 'S': (190, 134, 96, 255), 'p': (255, 222, 190, 255),
}

PALOMITA = [
    "................",
    "................",
    "............oo..",
    "...........ogGo.",
    "..........ogggGo",
    ".........ogghgGo",
    "........oggohGo.",
    "..oo....oggoGo..",
    ".oggo..oggoGo...",
    ".oghgo.oggoo....",
    "..oghgoggGo.....",
    "...oghggGGo.....",
    "....oggGGo......",
    ".....ogGo.......",
    "......oo........",
    "................",
]
EQUIS = [
    "................",
    "................",
    "..ooo......ooo..",
    ".orrro....orrro.",
    ".oqrrro..orrrRo.",
    "..orrrroorrrRo..",
    "...orrrrrrrRo...",
    "....orrrrrRo....",
    ".....orrrRo.....",
    "....orrrrrRo....",
    "...orrrRRrrRo...",
    "..orrrRoorrRRo..",
    ".orrrRo..orrRRo.",
    ".orrRo....orRRo.",
    "..ooo......ooo..",
    "................",
]
BOLSA = [
    "................",
    "................",
    "......oooo......",
    ".....obbbbo.....",
    "......oBBo......",
    ".....oooooo.....",
    "....obccccbo....",
    "...obcccccccbo..",
    "..obccccyyccbo..",
    "..obcccyYYycbo..",
    "..obcccyYwycbo..",
    "..obcccyYYycbo..",
    "..obbcccyyccBo..",
    "...oBbbccccBBo..",
    "....ooBBBBBoo...",
    ".....oooooo.....",
]
MANO = [
    "................",
    "......oo.oo.....",
    ".....opsooso....",
    ".....opsospo.oo.",
    "..oo.opsospoopso",
    ".ospoopsospopspo",
    ".ospopspspopsSo.",
    ".ospopsppsosSo..",
    "..ospoppppssSo..",
    "..osppppppsSo...",
    "...ospppppsSo...",
    "...osppppsSSo...",
    "....osssssSo....",
    ".....oSSSSo.....",
    "......oooo......",
    "................",
]

def dibujar(filas, nombre):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, fila in enumerate(filas):
        assert len(fila) == 16, (nombre, y, len(fila))
        for x, ch in enumerate(fila):
            c = PAL[ch]
            if c:
                img.putpixel((x, y), c)
    img.resize((16 * E, 16 * E), Image.NEAREST).save(SALIDA / f"{nombre}.png", optimize=True)

if __name__ == "__main__":
    SALIDA.mkdir(parents=True, exist_ok=True)
    for f, n in ((PALOMITA, "si"), (EQUIS, "no"), (BOLSA, "comerciar"), (MANO, "adios")):
        dibujar(f, n)
    # hoja de contacto para revisar
    hoja = Image.new("RGBA", (4 * 40 * 3, 40 * 3), (40, 36, 34, 255))
    for i, n in enumerate(("si", "no", "comerciar", "adios")):
        ic = Image.open(SALIDA / f"{n}.png").resize((96, 96), Image.NEAREST)
        hoja.alpha_composite(ic, (i * 120 + 12, 12))
    hoja.save("/tmp/claude-0/-root/fb4d51fa-b38f-4993-85d3-adf500eb8070/scratchpad/npc-iconos-hoja.png")
