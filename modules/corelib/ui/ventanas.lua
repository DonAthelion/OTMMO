-- OT-MMO: las ventanas propias recuerdan posición (y tamaño si se pide) entre sesiones (guía A.9, auditoría §6).
-- Uso, una vez creada la ventana: OtmmoVentanas.recordar(ventana, 'libro')  (o { tamano = true } si es redimensionable).
-- Solo se guarda lo que el jugador movió a mano: si nunca la arrastró, sigue saliendo donde la pone su módulo.
-- Al abrirse se recoloca y se encaja en su padre (bindRectToParent): si la resolución bajó, no queda fuera de pantalla.
-- Al cambiar el tamaño de la pantalla, las abiertas se vuelven a encajar.
OtmmoVentanas = {}

local NODO = 'otmmo-ventanas'
local registradas = {} -- [clave] = ventana

local function datos()
    local t = g_settings.getNode(NODO)
    return type(t) == 'table' and t or {}
end

function OtmmoVentanas.guardar(w)
    local clave = w and w.otmmoClave
    if not clave or w:isDestroyed() then return end
    local t = datos()
    t[clave] = { x = w:getX(), y = w:getY(), w = w:getWidth(), h = w:getHeight() }
    g_settings.setNode(NODO, t)
end

function OtmmoVentanas.aplicar(w)
    local d = w and w.otmmoClave and datos()[w.otmmoClave]
    if type(d) ~= 'table' or not tonumber(d.x) or not tonumber(d.y) then return false end
    w:breakAnchors()
    if w.otmmoTamano and tonumber(d.w) and tonumber(d.h) then
        w:resize(tonumber(d.w), tonumber(d.h))
    end
    w:setPosition({ x = tonumber(d.x), y = tonumber(d.y) })
    w:bindRectToParent()
    w.movida = true -- game_hud: la bolsa deja de pegarse al micromenú
    return true
end

function OtmmoVentanas.olvidar(clave)
    local t = datos()
    t[clave] = nil
    g_settings.setNode(NODO, t)
end

function OtmmoVentanas.recordar(w, clave, opciones)
    if not w or w.otmmoClave then return w end
    w.otmmoClave = clave
    w.otmmoTamano = opciones and opciones.tamano or false
    registradas[clave] = w
    connect(w, {
        onVisibilityChange = function(self, visible)
            if visible then OtmmoVentanas.aplicar(self) end
        end,
        onDragLeave = function(self) OtmmoVentanas.guardar(self) end,
        onDestroy = function(self)
            if registradas[clave] == self then registradas[clave] = nil end
        end,
    })
    if w:isVisible() then OtmmoVentanas.aplicar(w) end
    return w
end

-- Cambio de resolución: las ventanas abiertas vuelven dentro de su padre.
connect(rootWidget, {
    onGeometryChange = function()
        for _, w in pairs(registradas) do
            if not w:isDestroyed() and w:isVisible() then w:bindRectToParent() end
        end
    end,
})
