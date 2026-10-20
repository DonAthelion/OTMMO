-- OT-MMO: marcos del grupo (etapa 5 del rediseño). Tibia solo informa de los miembros que están a la
-- vista (escudo de grupo, % de vida y vocación), así que el marco muestra a esos; el maná de los demás
-- no tiene evento en el cliente y no se muestra.
local CLASES = { [1] = 'Guardián', [3] = 'Hechicero', [4] = 'Druida' }
-- Clic en un marco = ese aliado queda elegido para las curaciones (como en WoW). La barra de habilidades
-- añade su nombre a los hechizos de CON_ALIADO; el servidor valida alcance y objetivo como siempre.
local CON_ALIADO = { curar = true }
local aliado = nil -- nombre del aliado elegido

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

local refresh

local function elegir(nombre)
    aliado = aliado ~= nombre and nombre or nil
    refresh()
end

-- Lo llama la barra de habilidades: «curar» pasa a «curar "Nombre» si hay aliado elegido.
function conAliado(palabras)
    if aliado and CON_ALIADO[palabras] then
        return string.format('%s "%s', palabras, aliado)
    end
    return palabras
end

refresh = function()
    local ui = grupoController.ui
    local player = g_game.getLocalPlayer()
    if not ui or not player then
        return
    end
    ui:destroyChildren()
    if not enGrupo(player) then
        aliado = nil
        return
    end
    local miembros = { player }
    for _, c in ipairs(g_map.getSpectators(player:getPosition(), false) or {}) do
        if c ~= player and c:isPlayer() and enGrupo(c) then
            table.insert(miembros, c)
        end
    end
    local sigue = false
    for _, c in ipairs(miembros) do
        local marco = g_ui.createWidget('MarcoMiembro', ui)
        local nombre = c:getName()
        if nombre == aliado then
            sigue = true
            marco:setBorderColor('#c7a86b')
            marco:setBorderWidth(2)
        end
        marco.onClick = function() elegir(nombre) end
        local pct = math.max(0, math.min(100, c:getHealthPercent()))
        marco.name:setText(c:getName())
        marco.name:setColor(esLider(c) and '#c7a86b' or '#ebe5d8')
        marco.clase:setText(CLASES[c:getVocation()] or '')
        marco.bar.fill:setWidth(math.floor((marco:getWidth() - 12) * pct / 100))
    end
    if not sigue then -- salió del grupo o de la vista
        aliado = nil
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
