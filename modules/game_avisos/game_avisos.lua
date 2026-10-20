-- OT-MMO: avisos de jefe (Boss Warning System). Solo pinta: el servidor (server/scripts/combate/avisos.lua)
-- decide qué, a quién y cuándo, y resuelve el golpe con su propio reloj. Opcode extendido 106:
--   «A|id|tipo|habilidad|msRestantes»  aviso principal con cuenta atrás
--   «T|id|habilidad|msRestantes»       barra de «próximas habilidades» (se ordenan por tiempo restante)
--   «S|id|texto|msRestantes»           alerta secundaria, una línea (quien no es el afectado)
--   «C|id»                             quitar (cancelado o resuelto)
-- Llegan milisegundos RESTANTES: el fin se calcula con el reloj local al recibir, así no importa que el
-- reloj del navegador y el del servidor no coincidan.
local OPCODE = 106
local PASO = 50
local GRACIA = 1500 -- ms que el aviso sigue en pantalla tras llegar a 0 si el servidor no lo quitó

-- Títulos por tipo (§18 del diseño) y color del texto.
local TIPOS = {
    ESCONDETE = { '¡ESCÓNDETE!', '#d9b44a' },
    DEFIENDETE = { '¡DEFIÉNDETE!', '#d07a41' },
    INTERRUMPE = { '¡INTERRUMPE!', '#b06ad0' },
    MUEVETE = { '¡SAL DEL ÁREA!', '#d04a3b' },
    SEPARENSE = { '¡ALÉJATE DE TUS COMPAÑEROS!', '#5aa0d0' },
    AGRUPENSE = { '¡AGRÚPENSE!', '#6ac08a' },
}

avisosController = Controller:new()

local panel = nil
local evento = nil
local principal = nil -- { id, tipo, habilidad, fin, total }
local secundario = nil -- { id, texto, fin }
local barras = {} -- [id] = { widget, fin, total }
local ALTO_PRINCIPAL = 76

local function segundos(ms)
    return string.format('%.1f s', math.max(0, ms) / 1000)
end

-- El aviso principal oculto no debe dejar hueco: la alerta secundaria y las barras suben.
local function verPrincipal(si)
    panel.principal:setVisible(si)
    panel.principal:setHeight(si and ALTO_PRINCIPAL or 0)
end

-- Las barras se ordenan por lo que les falta: la primera es la próxima habilidad.
local function ordenarBarras()
    local lista = {}
    for _, b in pairs(barras) do
        lista[#lista + 1] = b
    end
    table.sort(lista, function(a, b) return a.fin < b.fin end)
    for i, b in ipairs(lista) do
        panel.proximas:moveChildToIndex(b.widget, i)
    end
end

local function pintar()
    if not panel then
        return
    end
    local t = g_clock.millis()
    if principal then
        local resta = principal.fin - t
        if resta < -GRACIA then
            principal = nil
            verPrincipal(false)
        else
            panel.principal.habilidad:setText(principal.habilidad .. ' · ' .. (resta > 0 and segundos(resta) or '¡ya!'))
            local frac = math.max(0, math.min(1, resta / principal.total))
            panel.principal.barra.fill:setWidth(math.max(1, math.floor((panel.principal.barra:getWidth() - 2) * frac)))
        end
    end
    if secundario then
        local resta = secundario.fin - t
        if resta < -GRACIA then
            secundario = nil
            panel.secundario:hide()
        else
            panel.secundario:setText(secundario.texto .. ' · ' .. segundos(resta))
        end
    end
    for id, b in pairs(barras) do
        local resta = b.fin - t
        if resta < -GRACIA then
            b.widget:destroy()
            barras[id] = nil
        else
            b.widget.tiempo:setText(segundos(resta))
            local frac = math.max(0, math.min(1, resta / b.total))
            b.widget.fill:setWidth(math.max(1, math.floor((b.widget:getWidth() - 2) * frac)))
        end
    end
    if not principal and not secundario and next(barras) == nil then
        removeEvent(evento)
        evento = nil
    end
end

local function arrancar()
    if not evento then
        evento = cycleEvent(pintar, PASO)
    end
    pintar()
end

local function onOpcode(protocol, opcode, buffer)
    if not panel then
        return
    end
    local p = buffer:split('|')
    local id = tonumber(p[2])
    if not id then
        return
    end
    if p[1] == 'A' then
        local tipo = TIPOS[p[3]] or { p[3], '#ebe5d8' }
        local ms = tonumber(p[5]) or 0
        principal = { id = id, habilidad = p[4] or '', fin = g_clock.millis() + ms, total = math.max(1, ms) }
        panel.principal.titulo:setText(tipo[1])
        panel.principal.titulo:setColor(tipo[2])
        panel.principal.barra.fill:setBackgroundColor(tipo[2])
        verPrincipal(true)
        arrancar()
    elseif p[1] == 'S' then
        secundario = { id = id, texto = p[3] or '', fin = g_clock.millis() + (tonumber(p[4]) or 0) }
        panel.secundario:show()
        arrancar()
    elseif p[1] == 'T' then
        if barras[id] then
            barras[id].widget:destroy()
        end
        local ms = tonumber(p[4]) or 0
        local w = g_ui.createWidget('BarraAviso', panel.proximas)
        w.nombre:setText(p[3] or '')
        barras[id] = { widget = w, fin = g_clock.millis() + ms, total = math.max(1, ms) }
        ordenarBarras()
        arrancar()
    elseif p[1] == 'C' then
        if principal and principal.id == id then
            principal = nil
            verPrincipal(false)
        end
        if secundario and secundario.id == id then
            secundario = nil
            panel.secundario:hide()
        end
        if barras[id] then
            barras[id].widget:destroy()
            barras[id] = nil
        end
    end
end

local function limpiar()
    principal, secundario = nil, nil
    for id, b in pairs(barras) do
        b.widget:destroy()
        barras[id] = nil
    end
    if panel then
        verPrincipal(false)
        panel.secundario:hide()
    end
    removeEvent(evento)
    evento = nil
end

function avisosController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function avisosController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    limpiar()
    if panel then
        panel:destroy()
        panel = nil
    end
end

function avisosController:onGameStart()
    if not panel then
        -- debajo del seguimiento del contrato (game_tablon: margen 40, alto 40)
        panel = g_ui.loadUI('avisos', modules.game_interface.getRootPanel())
        panel:addAnchor(AnchorTop, 'parent', AnchorTop)
        panel:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        panel:setMarginTop(90)
        verPrincipal(false)
    end
end

function avisosController:onGameEnd()
    limpiar()
end
