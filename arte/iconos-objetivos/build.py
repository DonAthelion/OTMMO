# Íconos de objetivos de misión para el minimapa y el mapa (game_misiones): disco de 13x13 con aro dorado y glifo de 7x7,
# como arte/iconos-mapa; y el círculo de zona (64x64, dorado translúcido) que se estira al radio de la zona.
#   python3 build.py  → ../../client/otclient/modules/game_misiones/images/obj-*.png, zona.png, preview.png
import sys; sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
from pathlib import Path
from pixelstudio import Sprite
from PIL import Image, ImageDraw

FONDO, GLIFO, SOMBRA, ARO = "#17140f", "#f3d68a", "#6b5530", "#c7a86b"
GLIFOS = {
  "caza":     [ "#.....#", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#...#.", "#.....#" ],
  "recoger":  [ "....##.", "...###.", "..####.", ".####..", ".###...", "#+#....", "#......" ],
  "llegar":   [ "#####..", "#####..", "####...", "#......", "#......", "#......", "#......" ],
  "hablar":   [ ".#####.", "#######", "#+#+#+#", "#######", ".#####.", "..#....", ".#....." ],
  "entregar": [ "..###..", ".#...#.", ".....#.", "....#..", "...#...", ".......", "...#..." ],
}
SALIDA = Path(__file__).resolve().parents[2] / "client/otclient/modules/game_misiones/images"
hoja = Sprite(15 * len(GLIFOS), 15)
for n, (nombre, filas) in enumerate(GLIFOS.items()):
    s = Sprite(13, 13)
    s.circle(6, 6, 6, ARO, fill=True)
    s.circle(6, 6, 5, FONDO, fill=True)
    for y, fila in enumerate(filas):
        for x, c in enumerate(fila):
            if c == "#": s.px(3 + x, 3 + y, GLIFO)
            elif c == "+": s.px(3 + x, 3 + y, SOMBRA)
    s.save_png(str(SALIDA / f"obj-{nombre}.png"))
    for y in range(13):
        for x in range(13):
            c = s.get(x, y)
            if c: hoja.px(1 + n * 15 + x, 1 + y, c)
hoja.preview(str(Path(__file__).parent / "preview.png"), scale=8)
# zona: relleno muy suave y aro de 2 px, en alta resolución para que se vea limpio al estirarlo
z = Image.new("RGBA", (128, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(z)
d.ellipse([3, 3, 124, 124], fill=(199, 168, 107, 72), outline=(226, 196, 128, 225), width=9)  # más visible sobre la hierba (22-oct)
z.save(SALIDA / "zona.png")
print("ok")
