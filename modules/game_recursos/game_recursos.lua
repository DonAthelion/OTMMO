-- OT-MMO: «Buscar recursos» (Roadmap 0.6). El botón del minimapa (game_hud, columna izquierda) llama a toggle(): pide
-- al servidor (opcode 148, server/scripts/recoleccion/recoleccion.lua) los nodos cercanos del material de tu oficio y los
-- marca en el minimapa como banderas temporales. Mientras está encendido se refresca cada 8 s (al caminar aparecen los
-- nuevos). Archivo cp1252.
local OPCODE, CADA = 148, 8000
local ICONO = '/images/game/minimap/recurso_'
local NOMBRE = { veta = 'Veta de hierro', hierba = 'Hierba estrella', tronco = 'Tronco para leña', fibra = 'Fibra para tela',
    forraje = 'Forraje (Cocina)' } -- 16-nov: el forraje de la Cocina llega a todos («BF»)
local encendido, evento, puestas = false, nil, {}

recursosController = Controller:new()

local function minimapa()
    return modules.game_minimap and modules.game_minimap.getMiniMapUi and modules.game_minimap.getMiniMapUi()
end

local function quitar()
    local mm = minimapa()
    if mm then
        for _, f in ipairs(puestas) do mm:removeFlag(f.pos, f.icono, f.texto) end
    end
    puestas = {}
end

local function pedir()
    local protocol = g_game.getProtocolGame()
    if protocol and g_game.isOnline() then protocol:sendExtendedOpcode(OPCODE, 'BF') end -- 'BF': con el forraje
end

local function ciclo()
    evento = nil
    if not encendido then return end
    pedir()
    evento = scheduleEvent(ciclo, CADA)
end

local function onOpcode(protocol, opcode, buffer)
    if buffer:sub(1, 2) ~= 'N|' then return end
    quitar()
    local mm = minimapa()
    if not mm or not encendido then return end
    for clave, x, y, z in buffer:sub(3):gmatch('(%a+),(%d+),(%d+),(%d+)') do
        local f = { pos = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }, icono = ICONO .. clave, texto = NOMBRE[clave] or clave }
        mm:addFlag(f.pos, f.icono, f.texto, true)
        puestas[#puestas + 1] = f
    end
    if #puestas == 0 and modules.game_textmessage then
        modules.game_textmessage.displayStatusMessage(tr('No hay recursos de tu oficio cerca.'))
    end
end

function estaEncendido()
    return encendido
end

function toggle()
    encendido = not encendido
    if evento then removeEvent(evento) evento = nil end
    if encendido then ciclo() else quitar() end
    if modules.game_hud and modules.game_hud.marcarBoton then modules.game_hud.marcarBoton('recursos', encendido) end
end

function recursosController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function recursosController:onGameEnd()
    encendido = false
    if evento then removeEvent(evento) evento = nil end
    puestas = {}
end

function recursosController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if evento then removeEvent(evento) evento = nil end
    quitar()
end
