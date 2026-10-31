#!/usr/bin/env python3
"""Pinta las fotos de las casas (los JSON de fotos_casas.mts) y escribe .webp para la web.

  python3 -I tools/map-editor/scripts/fotos_casas.py DIR_JSON SALIDA

<id>-fachada.webp: el edificio por fuera, con tejado. <id>-planta-<z>.webp: cada piso de la casa por dentro, con las
casillas de la casa marcadas con un borde dorado fino (el resto, un poco apagado).
"""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

AQUI = Path(__file__).resolve().parent


def main():
    entrada, salida = Path(sys.argv[1]), Path(sys.argv[2])
    salida.mkdir(parents=True, exist_ok=True)
    for js in sorted(entrada.glob("*.json")):
        png = js.with_suffix(".png")
        subprocess.run([sys.executable, "-I", str(AQUI / "render_region.py"), str(js), str(png)], check=True, stdout=subprocess.DEVNULL)
        img = Image.open(png).convert("RGB")
        if "-planta-" in js.stem:
            d = json.load(open(js))
            x0, y0 = d["rect"][0], d["rect"][1]
            casa = {(t[0], t[1]) for t in d["tiles"] if len(t) > 4 and t[4]}
            apagada = ImageEnhance.Brightness(ImageEnhance.Color(img).enhance(0.35)).enhance(0.55)
            masc = Image.new("L", img.size, 0)
            dm = ImageDraw.Draw(masc)
            for (x, y) in casa:
                dm.rectangle([(x - x0) * 32, (y - y0) * 32, (x - x0) * 32 + 31, (y - y0) * 32 + 31], fill=255)
            img = Image.composite(img, apagada, masc)
            dr = ImageDraw.Draw(img)
            oro = (193, 161, 107)
            for (x, y) in casa:
                X, Y = (x - x0) * 32, (y - y0) * 32
                if (x, y - 1) not in casa: dr.line([(X, Y), (X + 31, Y)], fill=oro, width=2)
                if (x, y + 1) not in casa: dr.line([(X, Y + 31), (X + 31, Y + 31)], fill=oro, width=2)
                if (x - 1, y) not in casa: dr.line([(X, Y), (X, Y + 31)], fill=oro, width=2)
                if (x + 1, y) not in casa: dr.line([(X + 31, Y), (X + 31, Y + 31)], fill=oro, width=2)
        img.save(salida / f"{js.stem}.webp", "WEBP", quality=82, method=6)
        png.unlink()
        print(salida / f"{js.stem}.webp", img.size)


if __name__ == "__main__":
    main()
