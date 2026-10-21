-- OT-MMO: bloque central de vitales (etapa 3 del rediseño): vida, clase, nivel y maná encima de la
-- barra de habilidades. Se actualiza por eventos del jugador, no por ciclo (en WebAssembly no hay LuaJIT).
-- El servidor envía el «clientid» de server/xml/vocations.xml, no el id interno:
-- Guardian (id 4) -> 1, Cazador (id 3) -> 2, Hechicero (id 1) -> 3, Druida (id 2) -> 4.
local CLASES = { [0] = 'Sin clase', [1] = 'Guardián', [2] = 'Cazador', [3] = 'Hechicero', [4] = 'Druida' }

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

-- Barra de lanzamiento sobre la cabeza: el servidor (server/scripts/lanzamiento.lua) avisa por el opcode 101
-- a todos los que ven al lanzador: «C|idCriatura|nombre|ms» al empezar y «X|idCriatura|ok» o «|x» al terminar.
-- La barra va en el panel del mapa y se recoloca en cada paso sobre la casilla del lanzador (moverse interrumpe
-- la carga, así que no hace falta seguir el paso). attachWidget daba coordenadas inválidas en la versión web.
local OPCODE_LANZAMIENTO = 101
local NOMBRES = { Regeneracion = 'Regeneración' } -- el servidor envía los nombres sin acentos
local ANCHO, ALTO = 100, 24 -- nombre (14 px) + barra (10 px): los hijos fuera del padre no se dibujan
local cargas = {} -- [idCriatura] = { barra, inicio, ms, evento }

local function crearBarra()
    local barra = g_ui.createWidget('UIWidget', modules.game_interface.getMapPanel())
    barra:setSize({ width = ANCHO, height = ALTO })
    barra:setPhantom(true)
    local nombre = g_ui.createWidget('Label', barra)
    nombre:setId('nombre')
    nombre:addAnchor(AnchorTop, 'parent', AnchorTop)
    nombre:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    nombre:addAnchor(AnchorRight, 'parent', AnchorRight)
    nombre:setHeight(14)
    nombre:setTextAlign(AlignCenter)
    nombre:setFont('verdana-11px-rounded')
    nombre:setColor('#ebe5d8')
    nombre:setPhantom(true)
    local fondo = g_ui.createWidget('UIWidget', barra)
    fondo:setId('fondo')
    fondo:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    fondo:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    fondo:addAnchor(AnchorRight, 'parent', AnchorRight)
    fondo:setHeight(10)
    fondo:setBackgroundColor('#0e0d0bcc')
    fondo:setBorderWidth(1)
    fondo:setBorderColor('#4b4539')
    fondo:setPhantom(true)
    local fill = g_ui.createWidget('UIWidget', fondo)
    fill:setId('fill')
    fill:addAnchor(AnchorTop, 'parent', AnchorTop)
    fill:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    fill:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    fill:setMargin(1)
    fill:setWidth(1)
    fill:setBackgroundColor('#d07a41')
    fill:setPhantom(true)
    barra.fill = fill
    return barra
end

local function cerrarCarga(id, ok)
    local c = cargas[id]
    if not c then
        return
    end
    cargas[id] = nil
    removeEvent(c.evento)
    if ok then
        c.barra:destroy()
        return
    end
    -- interrumpida: se queda un momento en rojo
    c.barra.fill:setBackgroundColor('#a5463b')
    c.barra.fill:setWidth(ANCHO - 2)
    c.barra.nombre:setText('Interrumpido')
    scheduleEvent(function() c.barra:destroy() end, 600)
end

local function onLanzamiento(protocol, opcode, buffer)
    local partes = buffer:split('|')
    local id = tonumber(partes[2])
    if not id then
        return
    end
    if partes[1] == 'C' then
        cerrarCarga(id, true)
        local criatura = g_map.getCreatureById(id)
        if not criatura then
            return
        end
        local c = { barra = crearBarra(), inicio = g_clock.millis(), ms = tonumber(partes[4]) or 1000 }
        c.barra.nombre:setText(NOMBRES[partes[3]] or partes[3])
        local mapa = modules.game_interface.getMapPanel()
        local function paso()
            local r = mapa:getTileRect(criatura:getPosition())
            if r then
                -- el personaje se dibuja desplazado 1/4 de casilla arriba a la izquierda; el nombre va encima
                local d = r.width / 4
                c.barra:setPosition({ x = r.x + r.width / 2 - d - ANCHO / 2, y = r.y - d - ALTO - 16 })
            end
            local frac = math.min(1, (g_clock.millis() - c.inicio) / c.ms)
            c.barra.fill:setWidth(math.max(1, math.floor((ANCHO - 2) * frac)))
        end
        paso()
        c.evento = cycleEvent(paso, 30)
        cargas[id] = c
    elseif partes[1] == 'X' then
        cerrarCarga(id, partes[3] == 'ok')
    end
end

function vitalsController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE_LANZAMIENTO, onLanzamiento)
end

function vitalsController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE_LANZAMIENTO)
    for id in pairs(cargas) do
        cerrarCarga(id, true)
    end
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
