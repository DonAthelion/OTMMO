#!/usr/bin/env python3
"""Arnés de pruebas de los consejos del tutorial del cliente (client/otclient/modules/game_consejos) sin cliente.

Ejecuta catalogo.lua y game_consejos.lua reales (lupa) con la API de otclient simulada: widgets de mentira que aceptan
cualquier método, el jugador, los espectadores del mapa, el reloj y el opcode 171. Comprueba qué consejos se piden y
en qué orden con cada situación, y que lo ya visto no vuelve a salir.

    pip install lupa
    python3 scripts/probar-consejos.py
"""
import os
import sys

import lupa

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(RAIZ, "client", "otclient", "modules", "game_consejos")

OTCLIENT = r"""
-- Widget de mentira: cualquier método vale; los hijos se crean al pedirlos (ventana.titulo, libro.pie.activos...).
local W = {}
local function widget(id)
	local w = setmetatable({ _id = id, _hijos = {}, _visible = false }, W)
	return w
end
W.__index = function(w, k)
	if k == 'isVisible' then return function(self) return self._visible end end
	if k == 'show' then return function(self) self._visible = true end end
	if k == 'hide' then return function(self) self._visible = false end end
	if k == 'getChildren' then return function() return {} end end
	if k == 'getWidth' or k == 'getHeight' or k == 'getY' then return function() return 10 end end
	if k == 'getParent' then return function() return nil end end
	if k == 'getRect' then return function() return { x = 0, y = 0, width = 10, height = 10 } end end
	if k == 'recursiveGetChildById' then return function(self, id) return VISIBLES[id] end end
	if type(k) == 'string' and k:match('^%l') and not k:match('^%l+%u') then -- un hijo (o un método de una palabra: W.__call)
		local h = rawget(w, '_hijos')[k] or widget(k)
		rawget(w, '_hijos')[k] = h
		return h
	end
	return function() return nil end
end
W.__call = function() return nil end
VISIBLES = {}
rootWidget = widget('root')
g_ui = { importStyle = function() end, createWidget = function() return widget('w') end, displayUI = function() return widget('ui') end }
modules = { game_interface = { getRootPanel = function() return rootWidget end }, game_misiones = {
	getMarcas = function() return MARCAS end, getActivas = function() return ACTIVAS end } }
MARCAS, ACTIVAS = {}, {}

RELOJ = 0
g_clock = { millis = function() return RELOJ end }
EVENTOS = {}
function scheduleEvent(f, ms) local e = { f = f, t = RELOJ + (ms or 0) } EVENTOS[#EVENTOS + 1] = e return e end
CICLOS = {}
function cycleEvent(f, ms) CICLOS[#CICLOS + 1] = f return { ciclo = f } end
function removeEvent(e) if e then e.quitado = true end end
function avanzar(ms) -- corre los eventos que vencen
	RELOJ = RELOJ + ms
	local hecho = true
	while hecho do
		hecho = false
		for i, e in ipairs(EVENTOS) do
			if not e.quitado and e.t <= RELOJ then table.remove(EVENTOS, i) e.f() hecho = true break end
		end
	end
end

ENVIADO = {}
local proto = { sendExtendedOpcode = function(_, op, t) ENVIADO[#ENVIADO + 1] = t end }
YO = { nivel = 1, voc = 1, vida = 100, max = 100, pos = { x = 100, y = 100, z = 7 } }
local yo = {}
function yo:getLevel() return YO.nivel end
function yo:getVocation() return YO.voc end
function yo:getHealth() return YO.vida end
function yo:getMaxHealth() return YO.max end
function yo:getPosition() return YO.pos end
function yo:isPartyMember() return false end
ATACANDO = false
g_game = { getProtocolGame = function() return proto end, isOnline = function() return true end,
	getLocalPlayer = function() return yo end, isAttacking = function() return ATACANDO end }
CERCA = {}
g_map = { getSpectators = function() return CERCA end }
function monstruo(dx, dy)
	local c = { pos = { x = YO.pos.x + dx, y = YO.pos.y + dy, z = 7 } }
	function c:getPosition() return self.pos end
	function c:isMonster() return true end
	function c:isNpc() return false end
	function c:getHealthPercent() return 100 end
	function c:getName() return 'lobo' end
	return c
end
OPCODE = nil
ProtocolGame = { registerExtendedOpcode = function(_, f) OPCODE = f end, unregisterExtendedOpcode = function() end }
Keybind = { new = function() end, bind = function() end, delete = function() end }
CHAT_MODE = { ON = 1, OFF = 2 }
g_logger = { warning = function(t) ERRORES[#ERRORES + 1] = t end }
ERRORES = {}
Controller = { new = function() return {} end }
"""


def main():
    L = lupa.LuaRuntime(encoding="latin-1")
    L.execute(OTCLIENT)
    L.execute(open(os.path.join(MOD, "catalogo.lua"), "rb").read().decode("latin-1"))
    L.execute(open(os.path.join(MOD, "game_consejos.lua"), "rb").read().decode("latin-1"))
    g = L.globals()
    # el módulo es «sandboxed»: sus funciones globales quedan en modules.game_consejos
    g.modules.game_consejos = g
    g.consejosController.onInit(g.consejosController)

    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)
    def cola():
        d = L.eval("depurar")()
        return d.split("cola=")[1].split(" ")[0].split(",") if "cola=" in d else []
    def actual():
        return L.eval("depurar")().split("actual=")[1].split(" ")[0]
    print("1. Sin respuesta del servidor no sale nada; con «E» sale la bienvenida")
    L.execute("avanzar(5000)")
    comprobar("nada antes del «E»", actual() == "-")
    comprobar("se presenta con «H»", list(g.ENVIADO.values()) == ["H"])
    g.OPCODE(None, 171, "E|1^")
    L.execute("avanzar(4000)")
    comprobar("bienvenida", actual() == "bienvenida", actual())
    comprobar("y la marca como vista en el servidor", "V|bienvenida" in g.ENVIADO.values())
    L.execute("modules.game_consejos.cerrar()")

    print("2. Detectores nuevos")
    # la revisión del cliente corre en el ciclo de 1 s que arma onInit (el primero; luego están los de la animación)
    revisar_f = g.CICLOS[1]
    comprobar("se encuentra la revisión (el primer ciclo, el de onInit)", revisar_f is not None)
    g.YO.voc = 8  # Gunslinger
    g.ATACANDO = True
    L.execute("CERCA = { monstruo(1, 0), monstruo(2, 2) }")
    revisar_f()
    c = cola()
    comprobar("en combate: atacar, habilidades, la de su clase y cambiar de objetivo", all(x in c for x in ("atacar", "habilidades", "gunslinger", "objetivo")), c)
    comprobar("lo de delante primero (prioridad 2) y la de clase después", c.index("atacar") < c.index("gunslinger"), c)
    L.execute("CERCA = { monstruo(1, 0) }")
    g.YO.voc = 7
    revisar_f()
    comprobar("un Bardo pide «bardo»", "bardo" in cola(), cola())
    g.YO.nivel = 20
    revisar_f()
    c = cola()
    comprobar("nivel 20: gremio y hogar (nivel 4), sin heroicas", "gremio" in c and "hogar" in c and "heroicas" not in c, c)
    L.execute("VISIBLES.ventanaIntercambio = { isVisible = function() return true end }")
    revisar_f()
    comprobar("ventana de intercambio abierta", "intercambio" in cola(), cola())
    g.OPCODE(None, 171, "T|correo")
    comprobar("el servidor pide «correo»", "correo" in cola(), cola())
    g.OPCODE(None, 171, "T|tienda")
    comprobar("el servidor pide «tienda»", "tienda" in cola(), cola())

    print("3. Uno a uno y sin repetir")
    vistos = []
    for _ in range(40):
        L.execute("avanzar(4000)")
        a = actual()
        if a != "-":
            vistos.append(a)
            L.execute("modules.game_consejos.cerrar()")
    comprobar("salen todos los pedidos, cada uno una vez", len(vistos) == len(set(vistos)) and {"gunslinger", "bardo", "gremio", "correo", "tienda", "intercambio", "objetivo"} <= set(vistos), vistos)
    revisar_f()
    L.execute("avanzar(8000)")
    comprobar("lo visto no vuelve", actual() == "-" or actual() not in vistos, actual())
    comprobar("sin errores en la revisión", len(list(g.ERRORES.values())) == 0, list(g.ERRORES.values()))

    print("4. Apagados no sale nada")
    L.execute("modules.game_consejos.reiniciar()")
    g.OPCODE(None, 171, "E|0^")
    revisar_f()
    L.execute("avanzar(8000)")
    comprobar("con los consejos apagados", actual() == "-" and cola() in ([], [""]), cola())

    print()
    if fallos:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
