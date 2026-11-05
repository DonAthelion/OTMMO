-- VALDREN: musica de ambiente por region (Roadmap 0.6, "Musica de login y de las zonas"). La region la sabe game_clima
-- (el servidor la manda con el clima, opcode 151: modules.game_clima.actual()). Al cambiar de region baja la pista
-- actual y entra la de la nueva; fuera de toda region (cuevas, dungeons) se calla. Canal de musica: el volumen es el de
-- Opciones > Sonido > Musica (client_options ajusta el canal). Pistas y licencias: data/sounds/musica/CREDITOS.md y la
-- pagina de creditos de la web.
local PISTAS = {
    ['Vigilia'] = 'vigilia',
    ['Bosque del Tuerto'] = 'bosque',
    ['Calzada Vieja'] = 'calzada',
    ['Tierras Altas'] = 'altas',
    ['Marismas de Cenagal'] = 'marismas',
}
local VOLUMEN, FUNDIDO, CADA = 0.3, 2.5, 2000 -- bajita, debajo del juego (pedido 5-nov); segundos de fundido; ms entre comprobaciones

musicaController = Controller:new()

local actual, evento, entrada = nil, nil, nil

local function canal()
    if not g_sounds then return nil end
    local ok, c = pcall(g_sounds.getChannel, SoundChannels.Music)
    return ok and c or nil
end

local function poner(pista)
    if pista == actual then return end
    actual = pista
    local c = canal()
    if not c then return end
    removeEvent(entrada)
    c:stop(FUNDIDO)
    if not pista then return end
    -- play() corta en seco lo que suena: se espera a que acabe el fundido de salida
    entrada = scheduleEvent(function()
        entrada = nil
        if actual ~= pista or not g_game.isOnline() then return end
        local src = c:play('/sounds/musica/' .. pista .. '.ogg', FUNDIDO, VOLUMEN)
        if src then src:setLooping(true) end
    end, math.floor(FUNDIDO * 1000) + 100)
end

local function activa()
    local ok, v = pcall(function() return modules.client_options.getOption('musicaRegiones') end)
    return not ok or v ~= false
end

local function comprobar()
    if not activa() then return poner(nil) end
    local ok, _, region = pcall(function() return modules.game_clima.actual() end)
    poner(ok and PISTAS[region or ''] or nil)
end

-- Opciones > Sonido > "Musica de ambiente en el mundo": se aplica al momento
function refrescar()
    if g_game.isOnline() then comprobar() end
end

function musicaController:onInit()
    if g_game.isOnline() then self:onGameStart() end
end

function musicaController:onGameStart()
    actual = nil
    removeEvent(evento)
    evento = cycleEvent(comprobar, CADA)
end

function musicaController:onGameEnd()
    removeEvent(evento)
    removeEvent(entrada)
    evento, entrada, actual = nil, nil, nil -- client.lua para el canal y vuelve a poner el tema del titulo
end

function musicaController:onTerminate()
    self:onGameEnd()
    local c = canal()
    if c then c:stop(1) end
end
