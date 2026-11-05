#!/usr/bin/env python3
"""Atlas público de la web (ruta /atlas): datos y guía del arte. Determinista. Uso:

  python3 -I scripts/generar-atlas.py           → web/portada/plugin/otmmo/atlas.json (lo lee plugin/otmmo/atlas.php)
  python3 -I scripts/generar-atlas.py --guia F  → F: boceto en colores de pergamino con la forma REAL de las islas, que
                                                  PixelLab convierte en la ilustración (arte/atlas/fuente/, CREDITOS.md)

Fuentes (nada del mapa se escribe a mano):
  maps/atlas/isla.json + construido.png   silueta de la tierra, cordilleras, ríos, lagos, regiones y lugares
  server/scripts/viaje.lua                paradas de la Liga del Puerto (posición del agente, barquero o carretero)
  web/portada/plugin/otmmo/wiki.json      nombre, niveles, ambiente e historia de cada región, dungeons y raids

PÚBLICO a propósito: solo lo que ya sale en la Wiki y el Lore. No salen jefes, encuentros, tesoros, coordenadas del
juego (las posiciones se guardan en % del dibujo), portales ni requisitos de los tramos (storages, «tras T12…»).
"""
import json, math, re, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
ATLAS = RAIZ / "maps/atlas"
D = json.loads((ATLAS / "isla.json").read_text(encoding="utf-8"))
WIKI = json.loads((RAIZ / "web/portada/plugin/otmmo/wiki.json").read_text(encoding="utf-8"))
SALIDA = RAIZ / "web/portada/plugin/otmmo/atlas.json"

# Encuadre en casillas del juego: de la Isla de la Raíz (oeste) a las Bóvedas de Micelio (este), de la costa
# continental (norte) al sur de la Cicatriz. El dibujo y las marcas usan el mismo, así que las % casan.
X0, Y0, X1, Y1 = 60, 200, 2660, 3080
AN, AL = X1 - X0, Y1 - Y0

def pct(p):
    return [round((p[0] - X0) / AN * 100, 2), round((p[1] - Y0) / AL * 100, 2)]

def lua_cadena(s):
    return re.sub(r"\\(\d{1,3})", lambda m: bytes([int(m.group(1))]).decode("cp1252"), s)

def slug(t):
    t = t.lower()
    for a, b in zip("áéíóúüñ", "aeiouun"):
        t = t.replace(a, b)
    return re.sub(r"[^a-z0-9]+", "-", t).strip("-")

def sin_articulo(t):
    return re.sub(r"^(la|el|los|las)\s+", "", t.strip(), flags=re.I)

# --------------------------------------------------------------------------------------------------------------------
# Tierra: unión de los polígonos del atlas y la silueta del mapa publicado (igual que maps/atlas/render_atlas.py)

def mascara_tierra(S):
    from PIL import Image, ImageDraw, ImageFilter
    W, H = round(AN * S), round(AL * S)
    P = lambda p: ((p[0] - X0) * S, (p[1] - Y0) * S)
    def poly(pts):
        m = Image.new("L", (W, H), 0)
        ImageDraw.Draw(m).polygon([P(p) for p in pts], fill=255)
        return m
    land = poly(D["costa"]["isla_principal"])
    land.paste(255, mask=poly(D["costa"]["tierras_grises_islote"]["poligono"]))
    if "isla_raiz" in D["costa"]:
        land.paste(255, mask=poly(D["costa"]["isla_raiz"]))
    cons = Image.open(ATLAS / "construido.png").convert("L").crop((X0, Y0, X1, Y1)).resize((W, H), Image.BILINEAR)
    cons = cons.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8)).point(lambda v: 255 if v > 96 else 0)
    land.paste(255, mask=cons)
    return land, W, H, P, poly

# --------------------------------------------------------------------------------------------------------------------
# Guía del arte: pergamino envejecido, mar en tinta más oscura con ondas, tierra con los biomas apagados, cordilleras y
# ríos a tinta, rosa de los vientos en el mar vacío del sureste. Sin texto: los nombres los pone la página.

PERGAMINO = {  # biomas de isla.json → tono de pergamino
    "monte": (176, 158, 108), "brezal": (184, 156, 100), "bosque": (104, 120, 70), "pinar_mixto": (132, 140, 100),
    "pinar": (226, 216, 188), "cumbres": (168, 158, 140), "ribera": (112, 126, 80), "aliso": (120, 126, 84),
    "carrizal": (150, 142, 94), "marisma": (106, 120, 92), "costa": (204, 178, 120), "salinas": (226, 212, 168),
    "cienaga": (84, 96, 74), "ceniza": (150, 138, 120), "paramo": (156, 128, 140), "raiz_selva": (92, 124, 62),
    "raiz_calvas": (170, 160, 138), "raiz_canada": (92, 124, 96),
}
PERGAMINO_REGION = {7: (138, 108, 126), 8: (198, 160, 100), 9: (164, 142, 104), 10: (104, 72, 58)}
MAR = (58, 64, 60)
TINTA = (43, 33, 24)

def guia(ruta):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    from scipy import ndimage
    S = 0.36
    land, W, H, P, poly = mascara_tierra(S)
    rng = np.random.RandomState(D["ruido"]["semilla"])

    def campo(celda, amp=1.0):
        lo = rng.uniform(-1, 1, (H // celda + 4, W // celda + 4)).astype(np.float32)
        return np.asarray(Image.fromarray(lo, "F").resize((W + 4 * celda, H + 4 * celda), Image.BICUBIC))[:H, :W] * amp

    # el continente sigue al norte de las regiones 8-10: tierra hasta el borde del dibujo (más allá, sin explorar)
    norte = poly([(560, Y0 - 10), (2400, Y0 - 10), (2400, 600), (560, 600)])
    land.paste(255, mask=norte)
    # costa menos recta que las casillas del mapa (unas 12 casillas de ondulación; las marcas siguen cayendo en tierra)
    YY, XX = np.indices((H, W))
    wx = campo(28, 4.5) + campo(9, 1.8); wy = campo(28, 4.5) + campo(9, 1.8)
    a = np.asarray(land)[np.clip(YY + wy, 0, H - 1).astype(int), np.clip(XX + wx, 0, W - 1).astype(int)]
    land = Image.fromarray(a).filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: 255 if v > 127 else 0)
    tierra = np.asarray(land) > 127

    # tierra: biomas con borde irregular y difuminado
    terr = Image.new("RGB", (W, H), PERGAMINO["monte"])
    amp = D["ruido"]["amplitud_tiles"] * S
    dx = campo(40, amp) + campo(15, amp * 0.35)
    dy = campo(40, amp) + campo(15, amp * 0.35)
    YY, XX = np.indices((H, W))
    SY = np.clip(YY + dy, 0, H - 1).astype(int); SX = np.clip(XX + dx, 0, W - 1).astype(int)
    def irregular(pts):
        a = np.asarray(poly(pts))[SY, SX]
        return Image.fromarray(a).filter(ImageFilter.GaussianBlur(D["feather_tiles"] * S / 3))
    for b in D["biomas"]:
        if "poligono" in b:
            terr.paste(PERGAMINO.get(b["id"], PERGAMINO["monte"]), mask=irregular(b["poligono"]))
    for r in D["regiones"]:
        if r["n"] in PERGAMINO_REGION:
            x0, y0, x1, y1 = r["caja"]
            terr.paste(PERGAMINO_REGION[r["n"]], mask=irregular([(x0 - 40, y0 - 60), (x1 + 40, y0 - 60), (x1 + 40, y1 + 60), (x0 - 40, y1 + 60)]))
    terr.paste(PERGAMINO["ceniza"], mask=poly(D["costa"]["tierras_grises_islote"]["poligono"]))
    terr.paste((66, 56, 46), mask=irregular([(500, Y0 - 80), (2460, Y0 - 80), (2460, 262), (500, 262)]))  # sin explorar

    # mar: tinta oscura con anillos de costa (como en las cartas viejas) y ondas sueltas
    dist = ndimage.distance_transform_edt(~tierra)
    mar = np.zeros((H, W, 3), np.float32) + MAR
    lejos = np.clip(dist / 120, 0, 1)[..., None]
    mar = mar * (1 - 0.35 * lejos) + np.array((34, 40, 40)) * 0.35 * lejos
    for k, d in enumerate((5, 10, 16)):
        anillo = (np.abs(dist - d) < 0.9)
        mar[anillo] = mar[anillo] * 0.55 + np.array((130, 124, 96)) * 0.45 * (1 - k * 0.25) + mar[anillo] * 0.45 * k * 0.25
    img = np.where(tierra[..., None], np.asarray(terr, np.float32), mar)

    # grano del pergamino
    img *= (1 + campo(6, 0.05) + campo(2, 0.03))[..., None]
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    dr = ImageDraw.Draw(out, "RGBA")

    # costa a tinta
    borde = tierra & ~ndimage.binary_erosion(tierra, iterations=1)
    arr = np.asarray(out).copy(); arr[borde] = TINTA; out = Image.fromarray(arr); dr = ImageDraw.Draw(out, "RGBA")

    # ondas del mar abierto
    for _ in range(260):
        x, y = rng.randint(8, W - 8), rng.randint(8, H - 8)
        if dist[y, x] > 22:
            dr.arc([x - 6, y - 3, x, y + 3], 200, 340, fill=(40, 36, 28, 150))
            dr.arc([x, y - 3, x + 6, y + 3], 200, 340, fill=(40, 36, 28, 150))

    # lagos y ríos
    for l in D["costa"]["lagos"]:
        dr.polygon([P(p) for p in l["poligono"]], fill=(84, 98, 92, 255), outline=TINTA)
    for r in D["rios"]:
        dr.line([P(p) for p in r["eje"]], fill=(70, 88, 88, 255), width=max(2, round(r["ancho"] * S)), joint="curve")
        for q in r.get("delta", [])[1:]:
            dr.line([P(r["delta"][0]), P(q)], fill=(70, 88, 88, 255), width=2)

    # cordilleras: montañas a tinta a lo largo de los ejes
    def monte(x, y, h):
        dr.polygon([(x, y - h), (x - h * 0.9, y + h * 0.35), (x + h * 0.9, y + h * 0.35)], fill=(176, 164, 140, 255), outline=TINTA)
        dr.polygon([(x, y - h), (x + h * 0.9, y + h * 0.35), (x + 1, y + h * 0.35)], fill=(110, 98, 80, 255))
    def cadena(eje, paso, h):
        pts = [P(p) for p in eje]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max(1, int(math.dist((ax, ay), (bx, by)) / paso))
            for i in range(n):
                t = i / n
                monte(ax + (bx - ax) * t + rng.uniform(-3, 3), ay + (by - ay) * t + rng.uniform(-3, 3), h + rng.uniform(-1.5, 2))
    cadena(D["cordillera"]["muralla_norte"]["eje"], 11, 8)
    cadena(D["cordillera"]["espinazo"]["eje"], 12, 9)
    for pk in D["cordillera"]["picos"]:
        x, y = P(pk["pos"]); monte(x, y, 13)
    # escarpas del continente (borde norte de las regiones 8-10) y la Grieta de lava del Umbral
    cadena([(600, 285), (1100, 278), (1600, 285), (2380, 300)], 15, 9)
    grieta = [(2125, 330), (2118, 420), (2132, 520), (2120, 620), (2135, 720), (2126, 830)]
    dr.line([P(p) for p in grieta], fill=(200, 92, 40, 255), width=3, joint="curve")
    dr.line([P(p) for p in grieta], fill=(250, 170, 70, 255), width=1)

    # bosques: copas a tinta donde el bioma es bosque o selva
    bos = [b for b in D["biomas"] if b["id"] in ("bosque", "raiz_selva", "ribera", "pinar_mixto") and "poligono" in b]
    for b in bos:
        m = np.asarray(poly(b["poligono"])) > 127
        ys, xs = np.nonzero(m & tierra)
        for i in rng.choice(len(xs), size=min(len(xs) // 160, 120), replace=False) if len(xs) else []:
            x, y = xs[i], ys[i]
            dr.ellipse([x - 3, y - 4, x + 3, y + 2], fill=(70, 84, 52, 255), outline=(43, 40, 26, 255))

    # rosa de los vientos en el mar del sureste (x ≈ 2250, y ≈ 2500)
    cx, cy = P((2280, 2480)); R = 52
    for a in range(0, 360, 45):
        L = R if a % 90 == 0 else R * 0.55
        ang = math.radians(a - 90)
        tip = (cx + math.cos(ang) * L, cy + math.sin(ang) * L)
        izq = (cx + math.cos(ang - 0.35) * L * 0.25, cy + math.sin(ang - 0.35) * L * 0.25)
        der = (cx + math.cos(ang + 0.35) * L * 0.25, cy + math.sin(ang + 0.35) * L * 0.25)
        dr.polygon([tip, izq, (cx, cy)], fill=(199, 168, 107, 255), outline=TINTA)
        dr.polygon([tip, der, (cx, cy)], fill=(120, 92, 52, 255), outline=TINTA)
    dr.ellipse([cx - R * 0.7, cy - R * 0.7, cx + R * 0.7, cy + R * 0.7], outline=(199, 168, 107, 200), width=2)

    # bordes quemados del pergamino
    a = np.asarray(out, np.float32)
    yy, xx = np.indices((H, W))
    e = np.minimum.reduce([xx, yy, W - 1 - xx, H - 1 - yy]).astype(np.float32) + campo(30, 10) + campo(8, 4)
    oscuro = np.clip(1 - e / 46, 0, 1) ** 1.6
    a = a * (1 - 0.85 * oscuro[..., None]) + np.array((20, 14, 10)) * 0.85 * oscuro[..., None]
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(ruta)
    print(f"guía: {ruta} ({W} x {H})")

# --------------------------------------------------------------------------------------------------------------------
# Datos públicos

def region_de(p):
    """Región (n) cuya caja está más cerca del punto, dentro de la misma masa de tierra que reconoce el atlas."""
    mejor, dmin = None, 1e9
    for r in D["regiones"]:
        x0, y0, x1, y1 = r["caja"]
        dx = max(x0 - p[0], 0, p[0] - x1); dy = max(y0 - p[1], 0, p[1] - y1)
        d = math.hypot(dx, dy)
        if d < dmin:
            mejor, dmin = r["n"], d
    return mejor

def forma_regiones():
    """Celdas de tierra (rejilla de 20 casillas) asignadas a la región más cercana → contornos en escalera (SVG) y
    relleno por filas. En coordenadas del encuadre /20, para el viewBox."""
    import numpy as np
    C = 20
    S = 1 / C
    land, W, H, P, poly = mascara_tierra(S)
    t = np.asarray(land) > 127
    islote = np.asarray(poly(D["costa"]["tierras_grises_islote"]["poligono"])) > 127
    lab = np.zeros((H, W), int)
    for y in range(H):
        for x in range(W):
            if t[y, x] and not islote[y, x]:
                lab[y, x] = region_de((X0 + (x + 0.5) * C, Y0 + (y + 0.5) * C))
    formas = {}
    for n in range(1, 11):
        m = lab == n
        relleno = []
        for y in range(H):
            x = 0
            while x < W:
                if m[y, x]:
                    x2 = x
                    while x2 < W and m[y, x2]:
                        x2 += 1
                    relleno.append(f"M{x} {y}h{x2 - x}v1h-{x2 - x}z")
                    x = x2
                else:
                    x += 1
        # contorno: aristas entre celdas de dentro y de fuera, unidas en tramos horizontales y verticales
        segs = []
        for y in range(H + 1):
            x = 0
            while x < W:
                def borde_h(xx):
                    a = m[y - 1, xx] if y > 0 else False
                    b = m[y, xx] if y < H else False
                    return a != b
                if borde_h(x):
                    x2 = x
                    while x2 < W and borde_h(x2):
                        x2 += 1
                    segs.append(f"M{x} {y}h{x2 - x}")
                    x = x2
                else:
                    x += 1
        for x in range(W + 1):
            y = 0
            while y < H:
                def borde_v(yy):
                    a = m[yy, x - 1] if x > 0 else False
                    b = m[yy, x] if x < W else False
                    return a != b
                if borde_v(y):
                    y2 = y
                    while y2 < H and borde_v(y2):
                        y2 += 1
                    segs.append(f"M{x} {y}v{y2 - y}")
                    y = y2
                else:
                    y += 1
        # ancla del rótulo: centro de la tierra de la región que cae dentro de su caja del atlas
        x0, y0, x1, y1 = next(r["caja"] for r in D["regiones"] if r["n"] == n)
        caja = np.zeros_like(m)
        caja[max(0, int((y0 - Y0) / C)):int((y1 - Y0) / C) + 1, max(0, int((x0 - X0) / C)):int((x1 - X0) / C) + 1] = True
        ys, xs = np.nonzero(m & caja) if (m & caja).any() else np.nonzero(m)
        celdas = [((x + 0.5) / W * 100, (y + 0.5) / H * 100) for x, y in zip(xs, ys)]
        formas[n] = {"relleno": "".join(relleno), "contorno": "".join(segs), "celdas": celdas}
    return formas, W, H

def datos():
    viaje = (RAIZ / "server/scripts/viaje.lua").read_text(encoding="utf-8")
    paradas = []
    for m in re.finditer(r'\{ id = "(\w+)", nombre = "([^"]+)", region = "([^"]+)", niveles = "([^"]+)"(.*?)npc = \{ (\d+), (\d+), \d+ \}.*?agente = "([^"]+)"', viaje, re.S):
        puerto = "puerto = true" in m.group(5)
        paradas.append({"id": m.group(1), "nombre": lua_cadena(m.group(2)), "region": lua_cadena(m.group(3)),
                        "niveles": m.group(4), "medio": "barco" if puerto else "camino",
                        "agente": lua_cadena(m.group(8)), "p": pct((int(m.group(6)), int(m.group(7))))})

    wreg = {r["nombre"]: r for r in WIKI["regiones"]}
    lugares = D["lugares"]
    regiones = []
    formas, FW, FH = forma_regiones()
    for r in D["regiones"]:
        nombre = r["nombre"].split(" + ")[0]
        w = wreg.get(nombre, {})
        x0, y0, x1, y1 = r["caja"]
        # ancla de la etiqueta: arriba a la izquierda de la caja, dentro de la tierra
        regiones.append({
            "n": r["n"], "id": slug(nombre), "nombre": nombre, "nivel": w.get("nivel"),
            "ambiente": w.get("ambiente", ""), "historia": w.get("proposito", ""),
            "poblados": w.get("poblados", ""), "cueva": w.get("cueva", ""),
            "lugares": w.get("lugares", []), "celdas": formas[r["n"]].pop("celdas"),
            "forma": formas[r["n"]],
        })
    nreg = {r["n"]: r for r in regiones}

    def marca(l, tipo, **extra):
        n = region_de(l["p"])
        return {"nombre": l["n"], "tipo": tipo, "region": nreg[n]["id"], "p": pct(l["p"]), **extra}

    asentamientos = [marca(l, l["k"]) for l in lugares if l["k"] in ("ciudad", "pueblo")]
    asentamientos = [dict(a, nombre=a["nombre"].replace("Ardamar (Puerta Vieja)", "Puerta Vieja")) for a in asentamientos]
    faros = [marca(l, "faro") for l in lugares if l["k"] == "faro"]
    vig = next(l for l in lugares if l["n"] == "Vigilia")
    faros.insert(0, {"nombre": "El Último Faro (Vigilia)", "tipo": "faro", "region": nreg[1]["id"], "p": pct((vig["p"][0] + 70, vig["p"][1] + 30)), "encendido": True})

    # dungeons de la wiki ↔ entrada del atlas (la del lugar «dungeon» de su región; si no hay, su cueva)
    dungeons = []
    for d in WIKI["dungeons"]:
        reg = next((r for r in regiones if r["nombre"] == d["region"]), None)
        if reg is None and d["region"].startswith("Vigilia"):
            reg, pos = nreg[1], (vig["p"][0] + 22, vig["p"][1] + 22)
        else:
            cands = [l for l in lugares if l["k"] == "dungeon" and region_de(l["p"]) == reg["n"]]
            cands = cands or [l for l in lugares if l["k"] == "cueva" and region_de(l["p"]) == reg["n"]]
            pos = cands[0]["p"]
            if cands[0]["k"] == "cueva":
                pos = (pos[0] + 26, pos[1] + 18)
        dungeons.append({"id": d["id"], "nombre": d["nombre"], "tipo": "dungeon", "region": reg["id"],
                         "nivel": d["nivel"], "jugadores": d["jugadores"], "heroica": bool(d.get("heroica")), "p": pct(pos)})
    cuevas = [marca(l, "cueva") for l in lugares if l["k"] == "cueva"]
    # lugares que se ven desde el camino (pase de pisos y cosas que hacer de 0.6): montañas, campamentos, ríos
    sitios = [marca(l, "lugar") for l in lugares if l["k"] == "lugar"]

    # raids (en diseño): el lugar dice dónde están, sin contar más que la wiki
    raids = []
    sitio = {"R1": ("Vigilia", (vig["p"][0] + 40, vig["p"][1] - 30), 1),
             "R2": ("Umbral de Brasa", next(l["p"] for l in lugares if l["n"] == "Faro del Umbral"), 10)}
    for r in WIKI["raids"]["lista"]:
        if r["id"] in sitio:
            donde, pos, n = sitio[r["id"]]
            raids.append({"id": r["id"].lower(), "nombre": r["nombre"], "tipo": "raid", "region": nreg[n]["id"],
                          "nivel": r["nivel"], "jugadores": r["jugadores"], "donde": donde, "p": pct((pos[0] + 18, pos[1] - 24))})

    # rutas de barco de la Liga entre regiones (solo el trazo y el nombre del barco; sin requisitos)
    muelle = {m["id"]: m["pos"] for m in D["transporte"]["muelles"]}
    rutas = [
        {"nombre": "La Perseverante", "de": "Hollín Alto", "a": "Raízpuerto", "puntos": [pct(muelle["hollin"]), pct((800, 3020)), pct(muelle["raiz_embarcadero"])]},
        {"nombre": "La Perseverante", "de": "Vigilia", "a": "Candela Baja", "puntos": [pct(muelle["vigilia_faro"]), pct((1850, 1520)), pct(muelle["micelio_fondeadero"])]},
        {"nombre": "Barco de la Liga", "de": "Salmuera", "a": "Puerta Vieja", "puntos": [pct(muelle["salmuera"]), pct((520, 1600)), pct((560, 1000)), pct(muelle["ardamar_muelle"])]},
    ]

    # marcas que caerían encima de otra (p. ej. la Cámara bajo el Faro del Umbral): se corren un poco al este
    puestas = []
    for grupo in (asentamientos, faros, dungeons, cuevas, raids, sitios):
        for m in grupo:
            while any(math.dist(m["p"], q) < 1.6 for q in puestas):
                m["p"] = [round(m["p"][0] + 1.4, 2), round(m["p"][1] + 0.6, 2)]
            puestas.append(m["p"])

    # rótulo de cada región: cerca del centro de su tierra pero sin pisar las marcas (el rótulo mide ~2 líneas)
    puestas += [p["p"] for p in paradas]
    for r in regiones:
        cel = r.pop("celdas")
        cx = sum(c[0] for c in cel) / len(cel); cy = sum(c[1] for c in cel) / len(cel)
        def nota(c):
            libre = min(min((abs(c[0] - q[0]) / 4.0) ** 2 + (abs(c[1] - q[1]) / 2.2) ** 2 for q in puestas), 1.0)
            return libre * 3 - math.dist(c, (cx, cy)) / 6
        mejor = max(cel, key=nota)
        r["centro"] = [round(mejor[0], 2), round(mejor[1], 2)]

    for r in regiones:
        r["contiene"] = {
            "asentamientos": [a["nombre"] for a in asentamientos if a["region"] == r["id"]],
            "paradas": [p["nombre"] for p in paradas if p["region"] == r["nombre"]],
            "dungeons": [d["id"] for d in dungeons if d["region"] == r["id"]],
            "faros": [f["nombre"] for f in faros if f["region"] == r["id"]],
            "raids": [x["id"] for x in raids if x["region"] == r["id"]],
            "sitios": [x["nombre"] for x in sitios if x["region"] == r["id"]],
            "cuevas": [x["nombre"] for x in cuevas if x["region"] == r["id"]],
        }

    return {
        "_doc": "GENERADO por scripts/generar-atlas.py desde maps/atlas/isla.json, server/scripts/viaje.lua y wiki.json: no editar a mano.",
        "lienzo": {"ancho": AN, "alto": AL, "rejilla": [FW, FH]},
        "regiones": regiones, "asentamientos": asentamientos, "paradas": paradas, "faros": faros,
        "dungeons": dungeons, "cuevas": cuevas, "raids": raids, "rutas": rutas, "sitios": sitios,
    }

if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--guia":
        guia(sys.argv[2])
    else:
        d = datos()
        SALIDA.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
        print(f"{SALIDA.relative_to(RAIZ)}: {len(d['regiones'])} regiones, {len(d['paradas'])} paradas, "
              f"{len(d['dungeons'])} dungeons, {len(d['cuevas'])} cuevas, {len(d['sitios'])} lugares, {len(d['faros'])} faros, {len(d['raids'])} raids")
