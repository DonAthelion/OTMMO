-- OT-MMO: bloque central de vitales (etapa 3 del rediseño): vida, clase, nivel y maná encima de la
-- barra de habilidades. Se actualiza por eventos del jugador, no por ciclo (en WebAssembly no hay LuaJIT).
-- El servidor envía el «clientid» de server/xml/vocations.xml, no el id interno:
-- Guardian (id 4) -> 1, Hechicero (id 1) -> 3, Druida (id 2) -> 4.
local CLASES = { [0] = 'Sin clase', [1] = 'Guardián', [3] = 'Hechicero', [4] = 'Druida' }

vitalsController = Controller:new()
vitalsController:setUI('vitals', modules.game_interface.getRootPanel())

local function setBar(bar, value, max)
    local frac = (max and max > 0) and math.max(0, math.min(1, value / max)) or 0
    bar.fill:setWidth(math.max(0, math.floor((bar:getWidth() - 2) * frac)))
    bar.text:setText(string.format('%d / %d', value, max or 0))
end

local function refresh()
    local player = g_game.getLocalPlayer()
    local ui = vitalsController.ui
    if not player or not ui then
        return
    end
    setBar(ui.health, player:getHealth(), player:getMaxHealth())
    setBar(ui.mana, player:getMana(), player:getMaxMana())
    ui.crest.className:setText(CLASES[player:getVocation()] or 'Aventurero')
    ui.crest.level:setText('Nv ' .. player:getLevel())
end

-- Objetivo: se muestra mientras se ataca a algo.
local function refreshTarget()
    local ui = vitalsController.ui and vitalsController.ui.target
    if not ui then
        return
    end
    local creature = g_game.getAttackingCreature()
    if not creature then
        ui:hide()
        return
    end
    local pct = math.max(0, math.min(100, creature:getHealthPercent()))
    ui.name:setText(creature:getName())
    ui.percent:setText(pct .. '%')
    ui.fill:setWidth(math.floor((ui:getWidth() - 2) * pct / 100))
    ui:show()
end

local function onTargetHealth(creature)
    if creature == g_game.getAttackingCreature() then
        refreshTarget()
    end
end

-- Barra de lanzamiento: el servidor (server/scripts/lanzamiento.lua) avisa por el opcode 101
-- «I|nombre|ms» al empezar la carga y «F|ok» o «F|x» al terminar o interrumpirse.
local OPCODE_LANZAMIENTO = 101
local NOMBRES = { Regeneracion = 'Regeneración' } -- el servidor envía los nombres sin acentos
local carga = nil -- { inicio, ms, evento }

local function pintarCarga()
    local ui = vitalsController.ui and vitalsController.ui.cast
    if not ui or not carga then
        return
    end
    local frac = math.min(1, (g_clock.millis() - carga.inicio) / carga.ms)
    ui.fill:setWidth(math.max(1, math.floor((ui:getWidth() - 2) * frac)))
end

local function cerrarCarga(ok)
    local ui = vitalsController.ui and vitalsController.ui.cast
    if carga and carga.evento then
        removeEvent(carga.evento)
    end
    carga = nil
    if not ui then
        return
    end
    if ok then
        ui:hide()
    else -- interrumpida: se queda un momento en rojo
        ui.fill:setBackgroundColor('#a5463b')
        ui.name:setText('Interrumpido')
        scheduleEvent(function()
            if not carga then
                ui:hide()
            end
        end, 600)
    end
end

local function onLanzamiento(protocol, opcode, buffer)
    local partes = buffer:split('|')
    local ui = vitalsController.ui and vitalsController.ui.cast
    if not ui then
        return
    end
    if partes[1] == 'I' then
        cerrarCarga(true)
        carga = { inicio = g_clock.millis(), ms = tonumber(partes[3]) or 1000 }
        ui.fill:setBackgroundColor('#d07a41')
        ui.name:setText(NOMBRES[partes[2]] or partes[2])
        ui:show()
        pintarCarga()
        carga.evento = cycleEvent(pintarCarga, 30)
    elseif partes[1] == 'F' then
        cerrarCarga(partes[2] == 'ok')
    end
end

function vitalsController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE_LANZAMIENTO, onLanzamiento)
end

function vitalsController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE_LANZAMIENTO)
    cerrarCarga(true)
end

function vitalsController:onGameStart()
    local ui = self.ui
    ui:breakAnchors()
    ui:addAnchor(AnchorBottom, 'gameBottomActionPanel', AnchorTop)
    ui:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    ui:setMarginBottom(4)
    ui:raise()

    self:registerEvents(LocalPlayer, {
        onHealthChange = refresh,
        onManaChange = refresh,
        onLevelChange = refresh,
        onVocationChange = refresh
    }):execute()
    self:registerEvents(g_game, { onAttackingCreatureChange = refreshTarget }):execute()
    self:registerEvents(Creature, { onHealthPercentChange = onTargetHealth }):execute()
    refreshTarget()
    -- El ancho de las barras se conoce tras el primer acomodo de la interfaz.
    scheduleEvent(refresh, 100)

    -- La vida y el maná ya están aquí: se oculta la copia del panel derecho.
    scheduleEvent(function()
        local hp = modules.game_healthinfo and modules.game_healthinfo.healthManaController
        if hp and hp.ui then
            hp.ui:hide()
        end
    end, 200)
end
