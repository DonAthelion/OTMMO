# Íconos del mapa del juego (game_mapa): disco oscuro de 13x13 con aro de color por tipo y un glifo de 7x7.
#   python3 build.py  → ../../client/otclient/modules/game_mapa/images/<nombre>.png + preview.png
import sys; sys.path.insert(0, "/root/.claude/skills/pixel-art-studio/scripts")
from pathlib import Path
from pixelstudio import Sprite

FONDO, GLIFO, SOMBRA = "#17140f", "#efe3c2", "#3a3328"
ARO = {"servicio": "#c7a86b", "viaje": "#7fae9f", "peligro": "#c0573e", "lugar": "#b9b1a1"}
GLIFOS = {  # 7x7: '#' glifo, '+' sombra del glifo
  "templo":   ("servicio", ["...#...", "..##...", "..###..", ".#####.", ".##+##.", "..###..", ".#####."]),
  "banco":    ("servicio", [".#####.", "#+++++#", "#######", "#++#++#", "#+++++#", "#######", "......."]),
  "posada":   ("servicio", [".......", "#####..", "#+++###", "#+++#.#", "#+++###", "#####..", "......."]),
  "tienda":   ("servicio", ["..#.#..", "...#...", "..###..", ".#####.", "#######", "##+++##", ".#####."]),
  "taller":   ("servicio", [".......", "######.", ".######", "..###..", "...#...", "..###..", ".#####."]),
  "tablon":   ("servicio", ["#######", "#+++++#", "#.###.#", "#+++++#", "#.##..#", "#######", ".#...#."]),
  "portal":   ("viaje",    ["..###..", ".#+++#.", "#+...+#", "#.....#", "#.....#", "#.....#", "#.....#"]),
  "cueva":    ("peligro",  ["...#...", "..###..", ".##+##.", ".#+++#.", "##+++##", "#++.++#", "#.....#"]),
  "mazmorra": ("peligro",  [".#####.", "#######", "#..#..#", "#######", ".##.##.", "..###..", "..#.#.."]),
  "faro":     ("lugar",    ["#..#..#", "..###..", "#.#+#.#", "..###..", "..#+#..", "..###..", ".#####."]),
  "vigia":    ("lugar",    [".......", "..###..", ".#+++#.", "#+.#.+#", ".#+++#.", "..###..", "......."]),
}
SALIDA = Path(__file__).resolve().parents[2] / "client/otclient/modules/game_mapa/images"
SALIDA.mkdir(parents=True, exist_ok=True)
hoja = Sprite(15 * len(GLIFOS), 15)
for n, (nombre, (tipo, filas)) in enumerate(GLIFOS.items()):
    s = Sprite(13, 13)
    s.circle(6, 6, 6, ARO[tipo], fill=True)
    s.circle(6, 6, 5, FONDO, fill=True)
    for y, fila in enumerate(filas):
        for x, c in enumerate(fila):
            if c == "#": s.px(3 + x, 3 + y, GLIFO)
            elif c == "+": s.px(3 + x, 3 + y, SOMBRA)
    s.save_png(str(SALIDA / f"{nombre}.png"))
    for y in range(13):
        for x in range(13):
            c = s.get(x, y)
            if c: hoja.px(1 + n * 15 + x, 1 + y, c)
hoja.preview(str(Path(__file__).parent / "preview.png"), scale=8)
print("ok", len(GLIFOS), "íconos en", SALIDA)
