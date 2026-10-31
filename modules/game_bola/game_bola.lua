-- OT-MMO: bola de cristal, PRUEBA TÉCNICA (vault OT-MMO/premium/plan-portador-y-casas.md, parte 6). Lo decide todo el
-- servidor (server/scripts/bola_cristal/bola_cristal.lua, opcode 166): privacidad, invitación y RETRASO (el cliente no
-- retrasa nada; los paquetes ya le llegan tarde).
--   «V|nombre^invitación^retraso»: sale de su personaje, entra como espectador («@livestream\n<invitación>» como sesión y
--   el nombre del que transmite) y, al salir (botón Volver, o el otro deja de transmitir), vuelve a entrar con el suyo.
local OPCODE = 166

bolaController = Controller:new()

local ultimo = nil       -- lo que se usó en el último login NORMAL (para volver)
local loginOriginal = nil
local estado = 'nada'    -- 'nada' | 'saliendo' | 'esperando' | 'mirando' | 'volviendo'
local mira = nil         -- { nombre, ticket, retraso, desde }
local barra = nil
local relojEv = nil

local function textoBarra(t)
    if barra then barra.texto:setText(t) barra:show() barra:raise() end
end

local function ocultar()
    if barra then barra:hide() end
    if relojEv then removeEvent(relojEv) relojEv = nil end
end

local function reloj()
    relojEv = nil
    if not mira then return end
    if estado == 'esperando' then
        local quedan = math.max(0, mira.retraso - math.floor((g_clock.millis() - mira.desde) / 1000))
        textoBarra(('La bola de cristal se aclara... %d s  (%s)'):format(quedan, mira.nombre))
    elseif estado == 'mirando' then
        textoBarra(('Bola de cristal: %s  ·  %d s de retraso'):format(mira.nombre, mira.retraso))
    end
    relojEv = scheduleEvent(reloj, 500)
end

local function entrar(nombre, sesion, intentos)
    intentos = intentos or 1
    if g_game.isOnline() or g_game.getProtocolGame() then
        if intentos < 40 then scheduleEvent(function() entrar(nombre, sesion, intentos + 1) end, 150) end
        return
    end
    if CharacterList and CharacterList.hide then pcall(CharacterList.hide) end
    if EnterGame and EnterGame.hide then pcall(EnterGame.hide) end
    local u = ultimo
    loginOriginal(u.account, u.password, u.worldName, u.worldHost, u.worldPort, nombre, u.authenticatorToken, sesion)
end

local function volver()
    if not ultimo then return end
    estado = 'volviendo'
    textoBarra('Volviendo a tu personaje...')
    scheduleEvent(function() entrar(ultimo.characterName, ultimo.sessionKey) end, 300)
end

local function onOpcode(protocol, opcode, buffer)
    local c, resto = buffer:match('^(%a)|?(.*)$')
    if c == 'V' then
        local nombre, ticket, retraso = resto:match('^(.-)%^(%x+)%^(%d+)$')
        if not nombre or not ultimo then return end
        mira = { nombre = nombre, ticket = ticket, retraso = tonumber(retraso) }
        estado = 'saliendo'
        g_game.safeLogout()
    end
end

function bolaController:onInit()
    g_ui.importStyle('bola')
    barra = g_ui.createWidget('BolaBarra', rootWidget)
    barra:hide()
    barra.salir.onClick = function()
        if estado == 'mirando' or estado == 'esperando' then
            if g_game.isOnline() then g_game.safeLogout() else g_game.cancelLogin() volver() end
        end
    end
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    loginOriginal = g_game.loginWorld
    g_game.loginWorld = function(account, password, worldName, worldHost, worldPort, characterName, authenticatorToken, sessionKey, ...)
        if not (sessionKey or ''):find('^@livestream') then
            ultimo = { account = account, password = password, worldName = worldName, worldHost = worldHost, worldPort = worldPort,
                       characterName = characterName, authenticatorToken = authenticatorToken, sessionKey = sessionKey }
        end
        return loginOriginal(account, password, worldName, worldHost, worldPort, characterName, authenticatorToken, sessionKey, ...)
    end
    local function fallo()
        if estado == 'esperando' or estado == 'mirando' then volver() end
    end
    connect(g_game, { onLoginError = fallo, onConnectionError = fallo })
end

function bolaController:onGameStart()
    if estado == 'esperando' then
        estado = 'mirando'
        reloj()
    elseif estado == 'volviendo' then
        estado = 'nada'
        mira = nil
        ocultar()
    end
end

function bolaController:onGameEnd()
    if estado == 'saliendo' and mira then
        estado = 'esperando'
        mira.desde = g_clock.millis()
        reloj()
        scheduleEvent(function() entrar(mira.nombre, '@livestream\n' .. mira.ticket) end, 300)
    elseif estado == 'mirando' then
        volver()
    end
end

function bolaController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if loginOriginal then g_game.loginWorld = loginOriginal end
    ocultar()
    if barra then barra:destroy() end
    barra = nil
end

--- Para el arnés de pruebas
function depurar()
    return ('estado=%s mira=%s ultimo=%s'):format(estado, mira and mira.nombre or '-', ultimo and ultimo.characterName or '-')
end
