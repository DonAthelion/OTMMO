-- OT-MMO: marcos del grupo (etapa 5 del rediseño). Tibia solo informa de los miembros que están a la
-- vista (escudo de grupo, % de vida y vocación), así que el marco muestra a esos; el maná de los demás
-- no tiene evento en el cliente y no se muestra.
local CLASES = { [1] = 'Guardián', [3] = 'Hechicero', [4] = 'Druida' }

grupoController = Controller:new()
grupoController:setUI('grupo', modules.game_interface.getRootPanel())

-- Escudos 3 a 10: miembro o líder de un grupo (1 y 2 son invitaciones; 11, otro grupo).
local function enGrupo(creature)
    local s = creature:getShield()
    return s >= ShieldBlue and s <= ShieldYellowNoSharedExp
end

local function esLider(creature)
    local s = creature:getShield()
    return s == ShieldYellow or s == ShieldYellowSharedExp or s == ShieldYellowNoSharedExpBlink or s == ShieldYellowNoSharedExp
end

local function refresh()
    local ui = grupoController.ui
    local player = g_game.getLocalPlayer()
    if not ui or not player then
        return
    end
    ui:destroyChildren()
    if not enGrupo(player) then
        return
    end
    local miembros = { player }
    for _, c in ipairs(g_map.getSpectators(player:getPosition(), false) or {}) do
        if c ~= player and c:isPlayer() and enGrupo(c) then
            table.insert(miembros, c)
        end
    end
    for _, c in ipairs(miembros) do
        local marco = g_ui.createWidget('MarcoMiembro', ui)
        local pct = math.max(0, math.min(100, c:getHealthPercent()))
        marco.name:setText(c:getName())
        marco.name:setColor(esLider(c) and '#c7a86b' or '#ebe5d8')
        marco.clase:setText(CLASES[c:getVocation()] or '')
        marco.bar.fill:setWidth(math.floor((marco:getWidth() - 12) * pct / 100))
    end
end

function grupoController:onInit()
end

function grupoController:onGameStart()
    self:registerEvents(Creature, {
        onShieldChange = refresh,
        onHealthPercentChange = refresh,
        onAppear = refresh,
        onDisappear = refresh
    }):execute()
    scheduleEvent(refresh, 200)
end

function grupoController:onGameEnd()
    if self.ui then
        self.ui:destroyChildren()
    end
end
