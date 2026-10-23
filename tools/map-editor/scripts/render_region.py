#!/usr/bin/env python3
"""Render de una región del mapa a PNG, sin navegador (para capturas de revisión; los PNG NO van al repo).

  cd tools/map-editor/yatme && npx tsx ../scripts/volcar_region.mts MAPA.otbm x0 y0 x1 y1 > /tmp/r.json
  python3 -I tools/map-editor/scripts/render_region.py /tmp/r.json salida.png [--escala 0.25] [--rejilla 50]

Dibuja cada casilla con el primer frame de sus objetos (suelo, bordes, abajo, comunes, arriba), con el desplazamiento
y la elevación de cada objeto, como el cliente. Sprites: tools/map-editor/data/sprites-png (catálogo del cliente).
--rejilla N: marca cada N casillas con una línea fina y su coordenada (para ubicar lo que se ve).
"""
import bisect
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[3]
SPR = RAIZ / "tools/map-editor/data/sprites-png"
TAM = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}


def main():
    args = sys.argv[1:]
    entrada, salida = args[0], args[1]
    escala = float(args[args.index("--escala") + 1]) if "--escala" in args else 1.0
    rejilla = int(args[args.index("--rejilla") + 1]) if "--rejilla" in args else 0
    d = json.load(open(entrada))
    x0, y0, x1, y1 = d["rect"]
    aps = {int(k): v for k, v in d["aps"].items()}
    cat = sorted((s for s in json.load(open(SPR / "catalog-content.json")) if s["type"] == "sprite"), key=lambda s: s["firstspriteid"])
    inicios = [s["firstspriteid"] for s in cat]
    hojas, cache = {}, {}

    def sprite(sid):
        if sid in cache:
            return cache[sid]
        i = bisect.bisect_right(inicios, sid) - 1
        s = cat[i]
        if not (s["firstspriteid"] <= sid <= s["lastspriteid"]):
            cache[sid] = None
            return None
        if s["file"] not in hojas:
            hojas[s["file"]] = Image.open(SPR / s["file"]).convert("RGBA")
        w, h = TAM[s["spritetype"]]
        n = sid - s["firstspriteid"]
        cols = 384 // w
        im = hojas[s["file"]].crop(((n % cols) * w, (n // cols) * h, (n % cols) * w + w, (n // cols) * h + h))
        if escala != 1:
            im = im.resize((max(1, round(w * escala)), max(1, round(h * escala))), Image.BOX)
        cache[sid] = (im, w, h)
        return cache[sid]

    T = 32 * escala
    W, H = round((x1 - x0 + 1) * T), round((y1 - y0 + 1) * T)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    # pisos: del más bajo (número mayor) al más alto; cada piso de arriba se dibuja 32 px más arriba y a la izquierda
    tiles = sorted(d["tiles"], key=lambda t: (-(t[3] if len(t) > 3 else 7), t[1], t[0]))
    zbase = max((t[3] if len(t) > 3 else 7) for t in tiles) if tiles else 7

    def orden(ids):
        a = aps
        suelo = [i for i in ids if a.get(i, {}).get("bank")]
        clip = [i for i in ids if a.get(i, {}).get("clip") and i not in suelo]
        abajo = [i for i in ids if a.get(i, {}).get("bottom") and i not in suelo + clip]
        arriba = [i for i in ids if a.get(i, {}).get("top") and i not in suelo + clip + abajo]
        resto = [i for i in ids if i not in suelo + clip + abajo + arriba]
        return suelo + clip + abajo + resto[::-1] + arriba

    for t in tiles:
        x, y, ids = t[0], t[1], t[2]
        dz = zbase - (t[3] if len(t) > 3 else 7)
        px, py = (x - x0) * 32 - dz * 32, (y - y0) * 32 - dz * 32
        elev = 0
        for iid in orden(ids):
            a = aps.get(iid)
            if not a or not a["spr"]:
                continue
            pw, ph = a["pw"], a["ph"]
            idx = a["layers"] * ((x % pw) + pw * (y % ph))
            sid = a["spr"][idx if idx < len(a["spr"]) else 0]
            s = sprite(sid)
            if not s:
                continue
            im, w, h = s
            dx = px - (w - 32) - a["sx"] - elev
            dy = py - (h - 32) - a["sy"] - elev
            X, Y = round(dx * escala), round(dy * escala)
            if X < 0 or Y < 0:
                if X <= -im.width or Y <= -im.height:
                    continue
                im = im.crop((max(0, -X), max(0, -Y), im.width, im.height))
                X, Y = max(0, X), max(0, Y)
            img.alpha_composite(im, (X, Y))
            elev = min(24, elev + a["elev"])
    if rejilla:
        dr = ImageDraw.Draw(img)
        for gx in range((x0 // rejilla + 1) * rejilla, x1 + 1, rejilla):
            X = round((gx - x0) * T)
            dr.line([(X, 0), (X, H)], fill=(255, 255, 0, 90))
            dr.text((X + 2, 2), str(gx), fill=(255, 255, 0, 255))
        for gy in range((y0 // rejilla + 1) * rejilla, y1 + 1, rejilla):
            Y = round((gy - y0) * T)
            dr.line([(0, Y), (W, Y)], fill=(255, 255, 0, 90))
            dr.text((2, Y + 2), str(gy), fill=(255, 255, 0, 255))
    img.convert("RGB").save(salida)
    print(f"{salida}: {W}x{H}, {len(tiles)} casillas")


if __name__ == "__main__":
    main()
