#!/usr/bin/env python3
"""Arnés del módulo game_tiendas del cliente (client/otclient/modules/game_tiendas) sin cliente.

Carga game_tiendas.lua (Lua real, lupa) con widgets de mentira que se crean solos al pedirlos (ventana.lista,
f.boton...) y le pasa los mensajes del servidor (opcode 141) como los manda server/scripts/tiendas/tiendas.lua.
Comprueba lo que pinta y lo que contesta al servidor.

    pip install lupa
    python3 scripts/probar-tiendas-cliente.py
"""
import os
import sys

import lupa

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(RAIZ, "client", "otclient", "modules", "game_tiendas", "game_tiendas.lua")

MOTOR = r"""
ENVIADOS, CREADOS = {}, {}
local function widget(estilo)
	local w = { _texto = '', _visible = true, _activo = true, _hijos = {}, estilo = estilo }
	local m = {}
	m.__index = function(t, k)
		if m[k] then return m[k] end
		if k:match('^[a-z]') and not k:match('^on') then
			local h = widget(k) rawset(t, k, h) return h
		end
		return m[k]
	end
	function m.setText(s, x) s._texto = x end
	function m.getText(s) return s._texto end
	function m.setVisible(s, v) s._visible = v end
	function m.show(s) s._visible = true end
	function m.hide(s) s._visible = false end
	function m.isVisible(s) return s._visible end
	function m.setEnabled(s, v) s._activo = v end
	function m.isEnabled(s) return s._activo end
	function m.destroyChildren(s) s._hijos = {} end
	function m.getChildren(s) return s._hijos end
	for _, n in ipairs({ 'setColor', 'raise', 'focus', 'setOn', 'setItemId', 'setItemCount', 'addAnchor', 'setMarginTop', 'destroy' }) do
		m[n] = function() end
	end
	return setmetatable(w, m)
end
g_ui = { importStyle = function() end, createWidget = function(estilo, padre)
	local w = widget(estilo)
	CREADOS[estilo] = w
	if padre and padre._hijos then table.insert(padre._hijos, w) end
	return w
end }
rootWidget = widget('root')
Controller = { new = function() return {} end }
ProtocolGame = { registerExtendedOpcode = function(_, f) OPCODE_F = f end, unregisterExtendedOpcode = function() end }
g_game = { getProtocolGame = function() return { sendExtendedOpcode = function(_, op, t) table.insert(ENVIADOS, t) end } end,
	isOnline = function() return true end, getLocalPlayer = function() return YO end }
YO = { getPosition = function() return POS end }
POS = { x = 100, y = 100, z = 7 }
CRIATURAS = {}
TEXTOS = {}
g_map = { getTile = function(p)
	local k = p.x .. ',' .. p.y .. ',' .. p.z
	return { setText = function(_, t) TEXTOS[k] = t end, getText = function() return TEXTOS[k] or '' end,
		getCreatures = function() return CRIATURAS[k] or {} end }
end, getCreatureById = function() return nil end }
function criatura(nombre, x, y, z)
	local c = { nombre = nombre, texto = '' }
	function c:getName() return self.nombre end
	function c:getId() return #nombre end
	function c:getPosition() return { x = x, y = y, z = z } end
	function c:setText(t) self.texto = t end
	CRIATURAS[x .. ',' .. y .. ',' .. z] = { c }
	return c
end
scheduleEvent, cycleEvent, removeEvent = function() return 1 end, function() return 2 end, function() end
AVISOS = {}
modules = { game_textmessage = { displayFailureMessage = function(t) table.insert(AVISOS, t) end } }
AnchorTop, AnchorHorizontalCenter = 1, 2
"""


def main():
    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)

    L = lupa.LuaRuntime(encoding="latin-1")
    L.execute(MOTOR)
    L.execute(open(MOD, encoding="cp1252").read())
    g = L.globals()
    g.tiendasController.onInit(g.tiendasController)
    op = lambda t: g.OPCODE_F(None, 141, t)
    def escribir(w, t):  # como el cliente: primero el texto, luego onTextChange
        w._texto = t
        w.onTextChange(w, t)
    ultimo = lambda: g.ENVIADOS[len(g.ENVIADOS)] if len(g.ENVIADOS) else None

    print("1. Puestos y carteles")
    ana = g.criatura("Ana", 101, 100, 7)
    op("P|1^101^100^7^A^Ana^Hierro barato^V^5~2^103^100^7^L^^^^0")
    comprobar("el nombre de la tienda sobre Ana", ana.texto == "Hierro barato", ana.texto)
    comprobar("«Puesto libre» en el suelo del 2", g.TEXTOS["103,100,7"] == "Puesto libre")
    t = g.tiendaDe(ana)
    comprobar("clic derecho sobre Ana: su tienda 5", t is not None and t.id == 5)
    otro = g.criatura("Bruno", 103, 100, 7)
    comprobar("sobre quien está en un puesto libre, nada", g.tiendaDe(otro) is None)

    print("2. Ver una tienda de venta y comprar")
    g.ver(5)
    comprobar("pide «V|5»", ultimo() == "V|5")
    op("V|5^V^Hierro barato^Ana^23^3^950^0|1^5880^10^10^iron ore^0~2^3264^1^500^espada de Ana^2")
    w = g.CREADOS.TiendaVer
    filas = list(w.lista._hijos.values())
    comprobar("se abre con las dos cosas", w._visible and len(filas) == 2, len(filas))
    comprobar("el detalle de la primera", filas[0].detalle._texto == "10 de oro c/u · quedan 10", filas[0].detalle._texto)
    comprobar("la espada con su nivel y sin poder cambiar cuántas", "nivel 2" in filas[1].nombre._texto and not filas[1].cuantos._activo)
    filas[0].cuantos._texto = "4"
    filas[0].boton.onClick()
    comprobar("comprar 4: «C|5|1|4»", ultimo() == "C|5|1|4", ultimo())
    op("M|No quedan tantos.")
    comprobar("el aviso sale en la ventana", w.mensaje._texto == "No quedan tantos.")

    print("3. Tienda de compra")
    op("V|7^C^Compro hierro^Carla^5^3^200^0|3^5880^6^12^iron ore^20")
    f = list(w.lista._hijos.values())[0]
    comprobar("vender: por defecto lo que pide (6 de 20 que tienes)", f.cuantos._texto == "6" and f.boton._texto == "Vender", f.cuantos._texto)
    f.boton.onClick()
    comprobar("«S|7|3|6»", ultimo() == "S|7|3|6", ultimo())
    op("V|7^C^Compro hierro^Carla^5^3^200^1|3^5880^6^12^iron ore^0")
    f = list(w.lista._hijos.values())[0]
    comprobar("en la tuya no se puede vender", not f.boton._activo)

    print("4. Montar una tienda")
    op("S|2")
    c = g.CREADOS.TiendaCartel
    comprobar("en el puesto libre sale el aviso", c._visible)
    g.montar()
    comprobar("«Montar una tienda»: «E|2»", ultimo() == "E|2")
    op("E|2^1500^1^3^8^6|1:5880^5880^20^iron ore^0~4:3264^3264^1^espada de Ana^0|5880^iron ore~3110^silver")
    e = g.CREADOS.TiendaEditor
    comprobar("se abre el editor de venta con la mochila", e._visible and len(list(e.origen._hijos.values())) == 2)
    o = list(e.origen._hijos.values())
    o[0].onClick()
    comprobar("al ponerlo, sale en la tienda y deja de poder elegirse", len(list(e.lineas._hijos.values())) == 1 and not list(e.origen._hijos.values())[0]._activo)
    comprobar("sin precio no se abre", not e.abrir._activo and "precio" in e.aviso._texto, e.aviso._texto)
    linea = list(e.lineas._hijos.values())[0]
    escribir(linea.precio, "12")
    escribir(linea.cantidad, "15")
    comprobar("con precio, se puede abrir", e.abrir._activo, e.aviso._texto)
    comprobar("el resumen: 180 menos el 3 % (5,4, a la baja)", "al menos 175 de oro" in e.resumen._texto, e.resumen._texto)
    escribir(linea.cantidad, "25")
    comprobar("más de los que tienes, no", not e.abrir._activo)
    escribir(linea.cantidad, "15")
    e.nombreTienda._texto = "Hierro|barato"
    g.abrirTienda()
    comprobar("«O|2|V|Hierrobarato|1:5880^15^12»", ultimo() == "O|2|V|Hierrobarato|1:5880^15^12", ultimo())
    g.elegirTipo("C")
    list(e.origen._hijos.values())[1].onClick()
    linea = list(e.lineas._hijos.values())[0]
    escribir(linea.precio, "200")
    comprobar("de compra: 10 a 200 son 2000, más de lo que tienes", not e.abrir._activo and "oro" in e.aviso._texto, e.aviso._texto)
    escribir(linea.precio, "100")
    g.abrirTienda()
    comprobar("«O|2|C|Hierrobarato|3110^10^100»", ultimo() == "O|2|C|Hierrobarato|3110^10^100", ultimo())
    op("G|9^C^Compro plata^24^0^1000^0")
    m = g.CREADOS.TiendaMia
    comprobar("abierta: el panel de tu tienda, sin editor ni aviso", m._visible and not e._visible and not c._visible)
    comprobar("con el oro reservado", m.cuenta._texto == "Oro reservado: 1 000", m.cuenta._texto)
    g.cerrarMia()
    comprobar("«Cerrar la tienda»: «Q»", ultimo() == "Q")
    op("G|0")
    comprobar("cerrada: fuera el panel", not m._visible)
    op("E|2^1500^0^3^8^6||5880^iron ore")
    comprobar("sin puestos de mercader, dice dónde se compran", "Oren" in e.aviso._texto and not e.abrir._activo, e.aviso._texto)
    op("S|0")
    comprobar("al salir del puesto se cierra el editor", not e._visible and not c._visible)

    print()
    if fallos:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
