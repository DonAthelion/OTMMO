#!/usr/bin/env python3
"""Dibuja maps/atlas/isla.png desde isla.json + construido.png + las paradas de la Liga del Puerto (server/scripts/viaje.lua).
Determinista. Uso: python3 -I render_atlas.py

27-oct (v4): las 10 regiones. El encuadre sube hasta la costa continental (regiones 8-10, y ≥ 170) y llega al este hasta
las Bóvedas de Micelio (región 7, x ≤ 2560; encuadre hasta 2700). La tierra es la unión de los polígonos del atlas (regiones 1-6, con biomas)
y la silueta del mapa publicado (construido.png, extraer_construido.py): las regiones 7-10 no tienen polígonos y se pintan
con el color de su bioma dentro de su caja. Ya no se tiñe de rojo lo construido (ahora lo está todo). Encima van las 11
paradas de la Liga del Puerto (el faro de la carta de viaje, client/otclient/modules/game_viaje/images/marca.png).
"""
import json, math, re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parents[1]
D = json.loads((AQUI / "isla.json").read_text(encoding="utf-8"))
S = 0.5                       # px por tile
X0, Y0, X1, Y1 = 60, 170, 2700, 3090   # de la Isla de la Raíz (oeste) a Micelio (este) y de la costa continental al sur
W, H = int((X1 - X0) * S), int((Y1 - Y0) * S)
LEG = 340
TPM = D["meta"]["tiles_por_minuto"]
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f = lambda n, b=False: ImageFont.truetype(FB if b else F, n)
P = lambda p: ((p[0] - X0) * S, (p[1] - Y0) * S)
PL = lambda pts: [P(p) for p in pts]
SEA = (22, 44, 66)
# tierra de las regiones sin polígonos de bioma (7-10): su bioma dominante (planos de cada región en el vault)
TIERRA = {7: (96, 84, 112), 8: (150, 132, 96), 9: (118, 112, 92), 10: (74, 60, 54)}

def mask_poly(pts):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(PL(pts), fill=255)
    return m

img = Image.new("RGB", (W + LEG, H), SEA)
land = mask_poly(D["costa"]["isla_principal"])
tg = mask_poly(D["costa"]["tierras_grises_islote"]["poligono"])
land.paste(255, mask=tg)
if "isla_raiz" in D["costa"]:
    land.paste(255, mask=mask_poly(D["costa"]["isla_raiz"]))
# silueta del mapa publicado (todas las regiones): suavizada para que no se vean las casillas sueltas
cons = Image.open(AQUI / "construido.png").convert("L").crop((X0, Y0, X1, Y1)).resize((W, H), Image.BILINEAR)
cons = cons.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8)).point(lambda v: 255 if v > 96 else 0)
land.paste(255, mask=cons)
col = {b["id"]: tuple(b["color"]) for b in D["biomas"]}
terr = Image.new("RGB", (W, H), col["monte"])
rng = np.random.RandomState(D["ruido"]["semilla"])
def campo(celda):
    lo = rng.uniform(-1, 1, (H // celda + 4, W // celda + 4)).astype(np.float32)
    return np.asarray(Image.fromarray(lo, "F").resize((W + 4 * celda, H + 4 * celda), Image.BICUBIC))[:H, :W]
amp = D["ruido"]["amplitud_tiles"] * S
dx = campo(60) * amp + campo(22) * amp * 0.35
dy = campo(60) * amp + campo(22) * amp * 0.35
YY, XX = np.indices((H, W))
SY = np.clip(YY + dy, 0, H - 1).astype(int); SX = np.clip(XX + dx, 0, W - 1).astype(int)
def irregular(pts):
    a = np.asarray(mask_poly(pts))[SY, SX]
    return Image.fromarray(a).filter(ImageFilter.GaussianBlur(D["feather_tiles"] * S / 3))
for b in D["biomas"]:
    if "poligono" in b:
        terr.paste(col[b["id"]], mask=irregular(b["poligono"]))
for r in D["regiones"]:
    if r["n"] in TIERRA:
        x0, y0, x1, y1 = r["caja"]
        terr.paste(TIERRA[r["n"]], mask=irregular([(x0 - 40, y0 - 60), (x1 + 40, y0 - 60), (x1 + 40, y1 + 60), (x0 - 40, y1 + 60)]))
terr.paste(col["ceniza"], mask=tg)
img.paste(terr, (0, 0), land)
dr = ImageDraw.Draw(img, "RGBA")
dr.line(PL(D["costa"]["isla_principal"] + [D["costa"]["isla_principal"][0]]), fill=(235, 225, 190, 120), width=1)
# lagos y bordes de agua
for l in D["costa"]["lagos"]:
    dr.polygon(PL(l["poligono"]), fill=(40, 90, 140, 255), outline=(150, 190, 220))
    dr.text(P((1500, 1700)), l["nombre"], fill=(190, 220, 240), font=f(10))
# cordillera
mu = D["cordillera"]["muralla_norte"]
dr.line(PL(mu["eje"]), fill=(90, 90, 100, 200), width=max(2, int(mu["grosor"] * S)))
b = mu["brecha"]; dr.ellipse([P(b["pos"])[0] - 5, P(b["pos"])[1] - 5, P(b["pos"])[0] + 5, P(b["pos"])[1] + 5], fill=(255, 220, 0), outline=(0, 0, 0))
es = D["cordillera"]["espinazo"]
dr.line(PL(es["eje"]), fill=(100, 100, 110, 190), width=max(2, int(es["grosor"] * S)), joint="curve")
for k in range(0, len(es["eje"])):
    x, y = P(es["eje"][k]); dr.polygon([(x, y - 6), (x - 5, y + 3), (x + 5, y + 3)], fill=(235, 235, 240, 230))
for pk in D["cordillera"]["picos"]:
    x, y = P(pk["pos"]); dr.polygon([(x, y - 7), (x - 6, y + 4), (x + 6, y + 4)], fill=(250, 250, 255), outline=(60, 60, 70))
# ciénaga honda
for bd in D["bordes"]:
    if bd["tipo"].startswith("ciénaga"):
        dr.polygon(PL(bd["poligono"]), outline=(200, 90, 90, 230))
# ríos
for r in D["rios"]:
    dr.line(PL(r["eje"]), fill=(90, 170, 235), width=max(2, int(r["ancho"] * S)), joint="curve")
    if "delta" in r:
        for q in r["delta"][1:]:
            dr.line([P(r["delta"][0]), P(q)], fill=(90, 170, 235), width=2)
# caminos con minutos
def largo(pts): return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
for c in D["caminos"]:
    dr.line(PL(c["puntos"]), fill=(235, 205, 120) if c["estado"] == "construido" else (255, 255, 255), width=2)
# cajas de regiones y tránsitos
rc = [(255, 120, 120), (120, 200, 255), (130, 230, 150), (255, 200, 90), (220, 150, 255), (120, 255, 200),
      (200, 160, 255), (255, 225, 140), (190, 200, 210), (255, 140, 80)]
for r in D["regiones"]:
    c = rc[(r["n"] - 1) % len(rc)]
    x0, y0, x1, y1 = r["caja"]
    dr.rounded_rectangle([P((x0, y0)), P((x1, y1))], radius=20, outline=c + (255,), width=2)
    for s in r.get("sub", []):
        a = s["caja"]; dr.rounded_rectangle([P((a[0], a[1])), P((a[2], a[3]))], radius=6, outline=c + (150,))
    tx, ty = P((x0, y0))
    txt = f"{r['n']} {r['nombre']} ({r['bandas']})"
    ancho = dr.textlength(txt, font=f(11, True))
    dr.rectangle([tx, ty - 15, tx + ancho + 8, ty - 1], fill=(0, 0, 0, 170))
    dr.text((tx + 4, ty - 14), txt, fill=c, font=f(11, True))
for t in D["transitos"]:
    x0, y0, x1, y1 = t["caja"]
    dr.rounded_rectangle([P((x0, y0)), P((x1, y1))], radius=8, outline=(255, 255, 255, 200))
    cam = next((c for c in D["caminos"] if c["nombre"] == t["nombre"] or t["id"] == "T3" and c["id"] == "faro_caido" or t["id"] == "T2" and c["id"] == "senda_salinero"), None)
    mins = largo(cam["puntos"]) / TPM if cam else (x1 - x0) / TPM
    txt = f"{t['id']} {t['nombre']} ~{mins:.1f} min"
    if t["id"] == "T2":
        mx, my = P((x0, y1 + 22))
    elif t["id"] in ("T7", "T9"):
        mx, my = P((x0 - 20, y1 + 30))
    else:
        mx, my = P((x1 + 8, (y0 + y1) / 2))
    ancho = dr.textlength(txt, font=f(9))
    dr.rectangle([mx, my - 7, mx + ancho + 4, my + 6], fill=(0, 0, 0, 190))
    dr.text((mx + 2, my - 7), txt, fill=(255, 255, 255), font=f(9))
# cruces
for c in D["cruces"]:
    x, y = P(c["pos"]); dr.rectangle([x - 3, y - 3, x + 3, y + 3], fill=(255, 140, 0), outline=(0, 0, 0))
# lugares
KC = {"ciudad": (255, 255, 255), "pueblo": (255, 245, 170), "dungeon": (255, 90, 90), "cueva": (210, 140, 90),
      "portal": (190, 120, 255), "faro": (255, 220, 120)}
for l in D["lugares"]:
    x, y = P(l["p"]); c = KC[l["k"]]
    if l["k"] in ("ciudad", "pueblo"):
        dr.ellipse([x - 4, y - 4, x + 4, y + 4], fill=c, outline=(0, 0, 0))
    elif l["k"] == "faro":
        dr.polygon([(x, y - 6), (x - 3, y + 4), (x + 3, y + 4)], fill=c, outline=(0, 0, 0))
    else:
        dr.rectangle([x - 3, y - 3, x + 3, y + 3], fill=c, outline=(0, 0, 0))
    tx = x - 7 - dr.textlength(l["n"], font=f(9)) if l["k"] == "faro" else x + 7 # el faro, a la izquierda (no pisa a su dungeon)
    dr.text((tx, y - 6), l["n"], fill=(255, 255, 255), font=f(9), stroke_width=2, stroke_fill=(0, 0, 0))
# transporte
for m in D["transporte"]["muelles"]:
    x, y = P(m["pos"]); dr.polygon([(x, y - 6), (x + 6, y), (x, y + 6), (x - 6, y)], fill=(80, 220, 255), outline=(0, 0, 0))
    if "fuera_mapa" in m:
        fx, fy = P(m["fuera_mapa"]); fx = min(max(fx, 8), W - 8); fy = min(max(fy, 8), H - 8)
        dr.line([(x, y), (fx, fy)], fill=(80, 220, 255, 200), width=2)
        dr.text((fx - 40 if fx > W / 2 else fx, fy - 14), m["ruta"].split(":")[0][:30], fill=(150, 235, 255), font=f(9), stroke_width=2, stroke_fill=(0, 0, 0))
for k, p in enumerate(D["transporte"]["portales"]):
    x, y = P(p["pos"]); dr.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(220, 120, 255), width=2)
    ly = 20 + 13 * (k % 3) if p["id"] != "portal1" else -6
    if p["id"] != "portal1": dr.line([(x, y), (x + 14, y + ly)], fill=(220, 120, 255, 200))
    dr.text((x + 16 if p["id"] != "portal1" else x + 8, y + ly), p["id"] + " " + p["destino"], fill=(230, 170, 255), font=f(9), stroke_width=2, stroke_fill=(0, 0, 0))

# paradas de la Liga del Puerto (viaje rápido): el faro de la carta de viaje, encima de todo
def lua_cadena(s):
    return re.sub(r"\\(\d{1,3})", lambda m: bytes([int(m.group(1))]).decode("cp1252"), s)
liga = []
for m in re.finditer(r'\{ id = "(\w+)", nombre = "([^"]+)".*?npc = \{ (\d+), (\d+), (\d+) \}', (RAIZ / "server/scripts/viaje.lua").read_text(encoding="ascii"), re.S):
    liga.append((lua_cadena(m.group(2)), int(m.group(3)), int(m.group(4))))
faro = Image.open(RAIZ / "client/otclient/modules/game_viaje/images/marca.png").convert("RGBA").resize((20, 20), Image.NEAREST)
for _, x, y in liga:
    px, py = P((x, y))
    img.paste(faro, (int(px) - 10, int(py) - 17), faro)

# rejilla con coordenadas (bordes)
dr = ImageDraw.Draw(img, "RGBA")
for y in range(200, 3100, 200):
    py = P((0, y))[1]; dr.line([(0, py), (8, py)], fill=(255, 255, 255)); dr.text((10, py - 6), f"y {y}", fill=(200, 210, 220), font=f(9))
for x in range(200, 2600, 200):
    px = P((x, 0))[0]; dr.line([(px, H - 8), (px, H)], fill=(255, 255, 255)); dr.text((px + 2, H - 20), f"x {x}", fill=(200, 210, 220), font=f(9))
# barra de escala y norte
sx, sy = W - 230, H - 40
dr.line([(sx, sy), (sx + 198 * S, sy)], fill=(255, 255, 255), width=3)
dr.text((sx, sy - 16), "198 tiles = 1 min a pie (3,3 casillas/s)", fill=(255, 255, 255), font=f(9), stroke_width=2, stroke_fill=(0, 0, 0))
dr.text((W - 40, 14), "N", fill=(255, 255, 255), font=f(18, True)); dr.line([(W - 34, 38), (W - 34, 62)], fill=(255, 255, 255), width=2)

# leyenda
lg = ImageDraw.Draw(img)
lg.rectangle([W, 0, W + LEG, H], fill=(14, 18, 26))
y = 14
def linea(t, c=(230, 230, 230), b=False, n=11):
    global y
    lg.text((W + 14, y), t, fill=c, font=f(n, b)); y += n + 6
linea("ATLAS DE VALDREN", (255, 235, 190), True, 15)
linea("Regiones 1-10 · 27-oct-2026", (210, 210, 210), n=10)
linea("Tierra de 7-10 sacada del mapa publicado", (210, 210, 210), n=10); y += 8
linea("LEYENDA", (255, 235, 190), True, 13); y += 2
linea("Biomas (regiones 1-6)", (255, 235, 190), True)
for b in D["biomas"]:
    lg.rectangle([W + 14, y, W + 30, y + 11], fill=tuple(b["color"])); lg.text((W + 38, y - 2), b["nombre"], fill=(220, 220, 220), font=f(10)); y += 15
NOMBRE_T = {7: "Micelio (setas, piedra pálida)", 8: "Mesetas (ocre, viento)", 9: "Ardamar (tierra vieja, ruinas)", 10: "Umbral (basalto y brasa)"}
for n, c in TIERRA.items():
    lg.rectangle([W + 14, y, W + 30, y + 11], fill=c); lg.text((W + 38, y - 2), NOMBRE_T[n], fill=(220, 220, 220), font=f(10)); y += 15
y += 6; linea("Regiones (caja de color)", (255, 235, 190), True)
for r in D["regiones"]:
    lg.rectangle([W + 14, y, W + 30, y + 11], outline=rc[(r["n"] - 1) % len(rc)])
    lg.text((W + 38, y - 2), f"{r['n']} {r['nombre']} ({r['bandas']})", fill=(220, 220, 220), font=f(9)); y += 14
y += 6; linea("Símbolos", (255, 235, 190), True)
def sim(t, fn):
    global y
    fn(W + 22, y + 6); lg.text((W + 38, y - 1), t, fill=(220, 220, 220), font=f(10)); y += 16
sim(f"Parada de la Liga del Puerto ({len(liga)})", lambda x, yy: img.paste(faro.resize((14, 14), Image.NEAREST), (x - 7, yy - 8), faro.resize((14, 14), Image.NEAREST)))
sim("Camino construido", lambda x, yy: lg.line([(x - 8, yy), (x + 8, yy)], fill=(235, 205, 120), width=3))
sim("Camino planeado", lambda x, yy: lg.line([(x - 8, yy), (x + 8, yy)], fill=(255, 255, 255), width=3))
sim("Río / delta / lago", lambda x, yy: lg.line([(x - 8, yy), (x + 8, yy)], fill=(90, 170, 235), width=3))
sim("Montaña infranqueable", lambda x, yy: lg.polygon([(x, yy - 6), (x - 7, yy + 5), (x + 7, yy + 5)], fill=(235, 235, 240)))
sim("Brecha (Paso del Norte)", lambda x, yy: lg.ellipse([x - 5, yy - 5, x + 5, yy + 5], fill=(255, 220, 0)))
sim("Puente / vado / pasarelas", lambda x, yy: lg.rectangle([x - 4, yy - 4, x + 4, yy + 4], fill=(255, 140, 0)))
sim("Muelle / barco (rutas)", lambda x, yy: lg.polygon([(x, yy - 6), (x + 6, yy), (x, yy + 6), (x - 6, yy)], fill=(80, 220, 255)))
sim("Portal de viaje", lambda x, yy: lg.ellipse([x - 5, yy - 5, x + 5, yy + 5], outline=(220, 120, 255), width=3))
sim("Pueblo / ciudad", lambda x, yy: lg.ellipse([x - 5, yy - 5, x + 5, yy + 5], fill=(255, 245, 170)))
sim("Cueva / dungeon", lambda x, yy: lg.rectangle([x - 4, yy - 4, x + 4, yy + 4], fill=(255, 90, 90)))
sim("Faro", lambda x, yy: lg.polygon([(x, yy - 6), (x - 3, yy + 4), (x + 3, yy + 4)], fill=(255, 220, 120)))
sim("Caja blanca: tramo de tránsito", lambda x, yy: lg.rectangle([x - 8, yy - 5, x + 8, yy + 5], outline=(255, 255, 255)))
y += 8; linea("Tamaño", (255, 235, 190), True)
linea(f"Encuadre: x {X0}-{X1}, y {Y0}-{Y1}", n=10)
linea(f"Mapa combinado: TAM {D['meta']['mapa_combinado']['TAM_actual']}", n=10)
linea("Tierra: polígonos del atlas + silueta", n=10)
linea("del mapa publicado (construido.png)", n=10)
img.save(AQUI / "isla.png", optimize=True)
print(f"isla.png: {W + LEG} x {H}; {len(D['regiones'])} regiones; {len(liga)} paradas de la Liga")
