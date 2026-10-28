#!/usr/bin/env python3
"""Capturas del HUD del Gunslinger sin cliente ni servidor (client/otclient/modules/game_gunslinger).

Ejecuta el game_gunslinger.lua REAL (lupa) sobre widgets construidos desde gunslinger.otui, le manda mensajes del
opcode 138 como lo haría el servidor y dibuja el resultado con las imágenes del módulo y las fuentes del cliente. Los
rectángulos se calculan como UIAnchorLayout de otclient: anclar a «parent» usa su rectángulo CON padding; anclar a un
hermano, su rectángulo entero. Así se ve, por ejemplo, si la aguja y las zonas de la barra de recarga cuadran.

    pip install lupa pillow
    python3 -I arte/gunslinger/maqueta_hud.py [carpeta]      (por defecto, la carpeta temporal del sistema)

Además de las imágenes, comprueba que la aguja cae justo en el borde de las zonas en el instante en que el servidor
las abre y las cierra, y que el rayado del encasquillado no se sale del carril.
"""
import os
import re
import sys
import tempfile

import lupa
from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLI = os.path.join(RAIZ, "client", "otclient")
MOD = os.path.join(CLI, "modules", "game_gunslinger")
FUENTES = {"geist": "geist.ttf", "geistsemibold": "geistsemibold.ttf", "geistmono": "geistmono.ttf"}
VARS = {}
for linea in open(os.path.join(CLI, "data", "styles", "0-vars.otui"), encoding="cp1252"):
    m = re.match(r"\s*&([\w-]+):\s*(\S+)", linea)
    if m:
        VARS[m.group(1)] = m.group(2)


# -- OTUI: solo lo que usa gunslinger.otui ---------------------------------------------------------------------------
def leer_otui(ruta):
    estilos, pila = {}, []
    for bruta in open(ruta, encoding="cp1252"):
        linea = bruta.split("//")[0].rstrip()
        if not linea.strip():
            continue
        sangria = len(linea) - len(linea.lstrip())
        texto = linea.strip()
        while pila and pila[-1][0] >= sangria:
            pila.pop()
        if ":" in texto and not re.match(r"^[A-Z]\w*( < \w+)?$", texto):
            k, v = texto.split(":", 1)
            pila[-1][1]["props"][k.strip()] = v.strip()
            continue
        m = re.match(r"^(\w+)(?: < (\w+))?$", texto)
        nodo = {"tipo": m.group(1), "base": m.group(2), "props": {}, "hijos": []}
        if sangria == 0:
            estilos[m.group(1)] = nodo
        else:
            pila[-1][1]["hijos"].append(nodo)
        pila.append((sangria, nodo))
    return estilos


def valor(v):
    if v and v.startswith("$"):
        return VARS.get(v[1:], v)
    return v


EDGE = {"left": "AnchorLeft", "right": "AnchorRight", "top": "AnchorTop", "bottom": "AnchorBottom",
        "horizontalCenter": "AnchorHorizontalCenter", "verticalCenter": "AnchorVerticalCenter"}


def spec(nodo, estilos):
    """Propiedades ya resueltas de un nodo de la OTUI (con las de su estilo base) y sus hijos."""
    d = {"id": None, "w": 0, "h": 0, "anclas": {}, "m": {"left": 0, "right": 0, "top": 0, "bottom": 0},
         "pad": {"left": 0, "right": 0, "top": 0, "bottom": 0}, "img": None, "clip": None, "borde": 0, "repetida": False,
         "visible": True, "texto": "", "color": "#ffffff", "fuente": "geist", "tam": 11, "hijos": []}
    def aplicar(n):
        if n["tipo"] in estilos and estilos[n["tipo"]] is not n:
            aplicar(estilos[n["tipo"]])
        elif n.get("base") in estilos:
            aplicar(estilos[n["base"]])
        for k, v in n["props"].items():
            v = valor(v)
            if k == "id": d["id"] = v
            elif k == "size": d["w"], d["h"] = map(int, v.split())
            elif k == "width": d["w"] = int(v)
            elif k == "height": d["h"] = int(v)
            elif k.startswith("anchors."): d["anclas"][k[8:]] = v.split(".")
            elif k == "margin": d["m"] = dict.fromkeys(d["m"], int(v))
            elif k.startswith("margin-"): d["m"][k[7:]] = int(v)
            elif k == "padding":
                q = list(map(int, v.split()))
                q = q * 4 if len(q) == 1 else (q * 2 if len(q) == 2 else q)
                d["pad"] = {"top": q[0], "right": q[1], "bottom": q[2], "left": q[3]}
            elif k == "image-source": d["img"] = v
            elif k == "image-clip": d["clip"] = list(map(int, v.split()))
            elif k == "image-border": d["borde"] = int(v)
            elif k == "image-repeated": d["repetida"] = v == "true"
            elif k == "visible": d["visible"] = v == "true"
            elif k == "text": d["texto"] = v
            elif k == "color": d["color"] = v
            elif k == "ttf-font": d["fuente"] = v
            elif k == "ttf-font-size": d["tam"] = int(v)
        for h in n["hijos"]:
            d["hijos"].append(spec(h, estilos))
    aplicar(nodo)
    return d


def a_lua(L, x):
    if isinstance(x, dict):
        return L.table_from({k: a_lua(L, v) for k, v in x.items() if v is not None})
    if isinstance(x, list):
        return L.table_from([a_lua(L, v) for v in x])
    return x


# Widgets de mentira, en Lua (lo que usa el módulo de UIWidget). Se crean desde el spec de la OTUI.
WIDGETS = r"""
W = {}
W.__index = function(t, k)
	local m = rawget(W, k)
	if m then return m end
	for _, h in ipairs(rawget(t, 'hijos')) do
		if h.id == k then return h end
	end
end
local function copia(x)
	if type(x) ~= 'table' then return x end
	local t = {}
	for k, v in pairs(x) do t[k] = copia(v) end
	return t
end
function construir(s, padre)
	local w = copia(s)
	local hijos = w.hijos or {}
	w.hijos = {}
	w.anclas = w.anclas or {}
	w.padre = padre
	setmetatable(w, W)
	if padre then table.insert(padre.hijos, w) end
	for _, h in ipairs(hijos) do construir(h, w) end
	return w
end
local NOMBRE = { AnchorLeft = 'left', AnchorRight = 'right', AnchorTop = 'top', AnchorBottom = 'bottom',
	AnchorHorizontalCenter = 'horizontalCenter', AnchorVerticalCenter = 'verticalCenter' }
function W:getId() return self.id end
function W:addAnchor(e, destino, h) self.anclas[NOMBRE[e]] = { destino, NOMBRE[h] } end
function W:setMarginLeft(v) self.m.left = v end
function W:setMarginBottom(v) self.m.bottom = v end
function W:setMarginTop(v) self.m.top = v end
function W:show() self.visible = true end
function W:hide() self.visible = false end
function W:isVisible() return self.visible end
function W:setVisible(v) self.visible = v and true or false end
function W:setOpacity(v) self.opacidad = v end
function W:raise() end
function W:setImageSource(s) self.img = s end
function W:setImageClip(r) self.clip = { r.x, r.y, r.width, r.height } end
function W:setImageBorder(b) self.borde = b end
function W:setSize(s) self.w, self.h = s.width, s.height end
function W:setWidth(v) self.w = v end
function W:setHeight(v) self.h = v end
function W:getWidth() return self.w end
function W:setText(t) self.texto = t end
function W:setColor(c) self.color = c end
function W:destroyChildren() self.hijos = {} end
"""


def hijos(w):
    return list(w["hijos"].values()) if w["hijos"] else []


def por_id(w, *ids):
    for i in ids:
        w = next(h for h in hijos(w) if h["id"] == i)
    return w


def ancho(w):
    return int(fuente(w).getlength(w["texto"])) if w["texto"] and not w["w"] else w["w"]


def alto(w):
    return w["tam"] + 2 if w["texto"] and not w["h"] else w["h"]


def rect(w, cache):
    """UIAnchorLayout: anclar a «parent» usa su rectángulo con padding; a un hermano, su rectángulo entero."""
    clave = id(w)
    if clave in cache:
        return cache[clave][1]
    padre = w["padre"]
    if padre is None:
        r = (0, 0, w["w"], w["h"])
        cache[clave] = (w, r)
        return r
    def gancho(destino, borde):
        if destino == "parent":
            x0, y0, x1, y1 = rect(padre, cache)
            p = padre["pad"]
            x0, y0, x1, y1 = x0 + p["left"], y0 + p["top"], x1 - p["right"], y1 - p["bottom"]
        else:
            x0, y0, x1, y1 = rect(por_id(padre, destino), cache)
        return {"left": x0, "right": x1, "top": y0, "bottom": y1,
                "horizontalCenter": (x0 + x1) / 2, "verticalCenter": (y0 + y1) / 2}[borde]
    a = {k: tuple(v.values()) for k, v in w["anclas"].items()}
    m = w["m"]
    W_, H_ = ancho(w), alto(w)
    x = y = None
    if "left" in a and "right" in a:
        x = gancho(*a["left"]) + m["left"]
        W_ = gancho(*a["right"]) - m["right"] - x
    elif "left" in a: x = gancho(*a["left"]) + m["left"]
    elif "right" in a: x = gancho(*a["right"]) - m["right"] - W_
    elif "horizontalCenter" in a: x = gancho(*a["horizontalCenter"]) - W_ / 2 + m["left"] - m["right"]
    if "top" in a and "bottom" in a:
        y = gancho(*a["top"]) + m["top"]
        H_ = gancho(*a["bottom"]) - m["bottom"] - y
    elif "top" in a: y = gancho(*a["top"]) + m["top"]
    elif "bottom" in a: y = gancho(*a["bottom"]) - m["bottom"] - H_
    elif "verticalCenter" in a: y = gancho(*a["verticalCenter"]) - H_ / 2 + m["top"] - m["bottom"]
    px, py = rect(padre, cache)[:2]
    x, y = round(x if x is not None else px), round(y if y is not None else py)
    r = (x, y, x + round(W_), y + round(H_))
    cache[clave] = (w, r)
    return r


def fuente(w):
    return ImageFont.truetype(os.path.join(CLI, "data", "fonts", "ttf", FUENTES.get(w["fuente"], "geist.ttf")), w["tam"])


def imagen(ruta):
    ruta = ruta.replace("/modules/", "modules/")
    if not ruta.endswith(".png"):
        ruta += ".png"
    return Image.open(os.path.join(CLI, ruta)).convert("RGBA")


def nueve(img, w, h, b):
    """image-border de otclient: esquinas fijas, bordes y centro estirados."""
    if b <= 0 or w <= 0 or h <= 0:
        return img.resize((max(1, w), max(1, h)), Image.NEAREST)
    W, H = img.size
    out = Image.new("RGBA", (w, h))
    xs, ys = [0, b, W - b, W], [0, b, H - b, H]
    dx, dy = [0, b, w - b, w], [0, b, h - b, h]
    for i in range(3):
        for j in range(3):
            pieza = img.crop((xs[i], ys[j], xs[i + 1], ys[j + 1]))
            tw, th = dx[i + 1] - dx[i], dy[j + 1] - dy[j]
            if tw > 0 and th > 0:
                out.paste(pieza.resize((tw, th), Image.NEAREST), (dx[i], dy[j]))
    return out


def dibujar(lienzo, w, cache):
    if not w["visible"]:
        return
    x0, y0, x1, y1 = rect(w, cache)
    if w["img"] and x1 > x0 and y1 > y0:
        im = imagen(w["img"])
        if w["clip"]:
            cx, cy, cw, ch = list(w["clip"].values())
            im = im.crop((cx, cy, cx + cw, cy + ch))
        if w["repetida"]:
            t = Image.new("RGBA", (x1 - x0, y1 - y0))
            for ty in range(0, y1 - y0, im.size[1]):
                for tx in range(0, x1 - x0, im.size[0]):
                    t.paste(im, (tx, ty))
            im = t
        else:
            im = nueve(im, x1 - x0, y1 - y0, w["borde"])
        lienzo.alpha_composite(im, (x0, y0))
    if w["texto"]:
        ImageDraw.Draw(lienzo).text((x0, y0), w["texto"], font=fuente(w), fill=w["color"])
    for h in hijos(w):
        dibujar(lienzo, h, cache)


MOTOR = r"""
for _, n in ipairs({ "AnchorLeft", "AnchorRight", "AnchorTop", "AnchorBottom", "AnchorHorizontalCenter", "AnchorVerticalCenter" }) do _G[n] = n end
OPCODE_F = nil
ProtocolGame = { registerExtendedOpcode = function(_, f) OPCODE_F = f end, unregisterExtendedOpcode = function() end }
Keybind = { new = function() end, bind = function() end, delete = function() end }
CHAT_MODE = { ON = 1, OFF = 2 }
RELOJ = 0
g_clock = { millis = function() return RELOJ end }
function scheduleEvent() end
function cycleEvent(f) TIC = f return {} end
function removeEvent() end
g_game = { getProtocolGame = function() return nil end, isOnline = function() return false end,
	getLocalPlayer = function() return { getVocation = function() return 8 end } end }
g_keyboard = { escribiendo = function() return false end }
OtmmoTheme = { color = { text = '#E2E5E6', text2 = '#9AA7AE', errorText = '#DC6B6B' } }
Controller = { new = function() return {} end }
unpack = unpack or table.unpack
"""


def main():
    salida = sys.argv[1] if len(sys.argv) > 1 else tempfile.gettempdir()
    estilos = leer_otui(os.path.join(MOD, "gunslinger.otui"))
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    L.execute(MOTOR)
    L.execute(WIDGETS)
    specs = {n: a_lua(L, spec(e, estilos)) for n, e in estilos.items()}
    raiz = L.eval("construir")(a_lua(L, {"w": 360, "h": 400, "visible": True, "m": {}, "pad": {"left": 0, "right": 0, "top": 0, "bottom": 0}, "hijos": []}), None)
    g.SPECS = L.table_from(specs)
    L.execute("g_ui = { importStyle = function() end, createWidget = function(estilo, padre) return construir(SPECS[estilo], padre) end }")
    g.RAIZ = raiz
    L.execute("modules = { game_interface = { getRootPanel = function() return RAIZ end } }")
    L.execute(open(os.path.join(MOD, "game_gunslinger.lua"), "rb").read().decode("cp1252"))
    L.execute("gunslingerController:onInit() gunslingerController:onGameStart()")
    hud, barra = raiz["hijos"][1], raiz["hijos"][2]
    op = lambda t: g.OPCODE_F(None, 138, t)

    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)

    capturas = []
    def captura(nombre, ver_barra=False):
        cache = {}
        lienzo = Image.new("RGBA", (raiz["w"], raiz["h"]), (40, 48, 44, 255))
        dibujar(lienzo, hud, cache)
        if ver_barra:
            dibujar(lienzo, barra, cache)
        # el HUD va a 232 px del borde de abajo (sobre la barra de vida): se recorta su zona
        hx0, hy0, hx1, hy1 = rect(hud, cache)
        capturas.append((nombre, lienzo.crop((hx0 - 30, hy0 - 70, hx1 + 30, hy1 + 12))))
        return cache

    print("1. La recámara en cada estado")
    for nombre, texto in [("pistolas-12", "S|pistolas|12|12|0|L"), ("pistolas-7", "S|pistolas|7|12|0|L"),
                          ("pistolas-18-con-talento", "S|pistolas|18|18|0|L"), ("rifle-dorada", "S|rifle|5|5|1|L"),
                          ("metralleta-30-dorada", "S|metralleta|30|30|1|L"), ("metralleta-17-de-42", "S|metralleta|17|42|0|L"),
                          ("vacia", "S|pistolas|0|12|0|L")]:
        op(texto)
        cache = captura(nombre)
        hx0, _, hx1, _ = rect(hud, cache)
        balas = hijos(por_id(hud, "balas"))
        comprobar(f"{nombre}: las balas caben en la placa", all(hx0 <= rect(b, cache)[0] and rect(b, cache)[2] <= hx1 for b in balas))
        bx1 = max([rect(b, cache)[2] for b in balas] or [0])
        cx0 = rect(por_id(hud, "cuenta"), cache)[0]
        comprobar(f"{nombre}: y no pisan la cuenta", bx1 < cx0, f"{bx1} >= {cx0}")

    print("2. La barra de recarga: aguja y zonas en las mismas coordenadas")
    op("S|metralleta|3|30|0|R")
    dur, ba, bb, da, db = 2400, 1000, 1528, 1200, 1344
    t0 = g.RELOJ
    op(f"Z|metralleta|{dur}|{ba}|{bb}|{da}|{db}")
    aguja = por_id(barra, "aguja")
    def aguja_en(ms):
        g.RELOJ = t0 + ms
        g.TIC()
        cache = {}
        x0, _, x1, _ = rect(aguja, cache)
        return x0 + (x1 - x0) // 2, cache  # columna central de la aguja (7 px: x0 + 3)
    for ms, zona, lado, nombre in ((ba, "blanca", 0, "abre la blanca"), (bb, "blanca", 2, "cierra la blanca"),
                                   (da, "dorada", 0, "abre la dorada"), (db, "dorada", 2, "cierra la dorada")):
        c, cache = aguja_en(ms)
        z = rect(por_id(barra, "pista", zona), cache)
        holgura = 1 if zona == "dorada" else 0  # la dorada se dibuja 1 px más ancha por cada lado
        borde = z[0] + holgura if lado == 0 else z[2] - holgura
        comprobar(f"cuando el servidor {nombre} ({ms} ms), la aguja está en su borde", abs(c - borde) <= 1, f"aguja {c}, borde {borde}")
    aguja_en(da + 60)
    captura("recarga-en-la-dorada", True)
    op("E|D|1260")
    captura("recarga-dorada", True)
    op("S|metralleta|0|30|0|R")
    t0 = g.RELOJ
    op(f"Z|metralleta|{dur}|{ba}|{bb}|{da}|{db}")
    op("E|F|1700")
    cache = {}
    p, r = rect(por_id(barra, "pista"), cache), rect(por_id(barra, "pista", "rayado"), cache)
    comprobar("al encasquillarse, el rayado entero cabe en el carril", p[0] <= r[0] and r[2] <= p[2], f"carril {p}, rayado {r}")
    g.RELOJ = g.RELOJ + 1000
    g.TIC()
    op("S|metralleta|0|30|0|E")
    cache = captura("encasquillada", True)
    p = rect(por_id(barra, "pista"), cache)
    r = rect(por_id(barra, "pista", "rayado"), cache)
    comprobar("el rayado del encasquillado no se sale del carril", p[0] <= r[0] and r[2] <= p[2], f"carril {p}, rayado {r}")
    comprobar("a mitad del encasquillado, el rayado va por la mitad", abs((r[2] - r[0]) - 110) <= 2, r[2] - r[0])

    escala = 2
    alto_hoja = sum(c[1].size[1] for c in capturas) * escala
    hoja = Image.new("RGBA", (max(c[1].size[0] for c in capturas) * escala + 230, alto_hoja), (24, 30, 28, 255))
    d = ImageDraw.Draw(hoja)
    rotulo = ImageFont.truetype(os.path.join(CLI, "data", "fonts", "ttf", "geist.ttf"), 16)
    y = 0
    for nombre, lienzo in capturas:
        hoja.paste(lienzo.resize((lienzo.size[0] * escala, lienzo.size[1] * escala), Image.NEAREST), (230, y))
        d.text((12, y + 12), nombre, font=rotulo, fill="#C7A86B")
        y += lienzo.size[1] * escala
    ruta = os.path.join(salida, "hud-gunslinger.png")
    hoja.save(ruta)
    print(f"\nCapturas en {ruta}")
    if fallos:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
