-- OT-MMO: el Ladrón (vocación 15, clientid 10). Ventaja (0-5) con cinco rombos, sigilo y robos de la hora. Solo
-- dibuja: el servidor (server/scripts/clases/ladron.lua) lleva todo. Opcode 181:
--   servidor «V|ventaja|max|sigiloMs|robosHora|topeHora»      cliente «P» pide el estado
local OPCODE = 181
local VOC = 10 -- clientid de vocations.xml
local C = OtmmoTheme.color

ladronController = Controller:new()

local hud = nil
local st = { v = 0, max = 5, sigilo = 0, desde = 0, robos = 0, tope = 60 }
local ciclo = nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function esLadron()
    local p = g_game.getLocalPlayer()
    return p and p:getVocation() == VOC
end

local function segundos(ms)
    return (string.format('%.1f', math.max(0, ms) / 1000):gsub('%.', ','))
end

local function pintar()
    if not hud then return end
    if not esLadron() then
        hud:hide()
        return
    end
    hud:show()
    local hijos = hud.rombos:getChildren()
    for i = 1, st.max do
        local r = hijos[i]
        if not r then
            r = g_ui.createWidget('LadronRombo', hud.rombos)
        end
        r:setImageSource(i <= st.v and '/game_ladron/images/rombo_on' or '/game_ladron/images/rombo_off')
    end
    local queda = st.sigilo - (g_clock.millis() - st.desde)
    if queda > 0 then
        hud.estado:setText('Sigilo ' .. segundos(queda) .. ' s')
        hud.estado:setColor(C.text)
    else
        hud.estado:setText(string.format('Robos %d/%d por hora', st.robos, st.tope))
        hud.estado:setColor(C.text2)
    end
    local clave = st.v .. '/' .. st.robos .. '/' .. (queda > 0 and 1 or 0)
    if hud.fichaClave ~= clave and hud.setFicha then
        hud.fichaClave = clave
        hud:setFicha({
            titulo = 'Ventaja', etiqueta = string.format('%d / %d', st.v, st.max),
            sub = string.format('Robos esta hora: %d de %d', st.robos, st.tope),
            texto = 'El recurso del Ladrón. +1 cuando las dos dagas entran, +1 al robar y +2 con la Puñalada. '
                .. 'Los remates (Degüello, Precio de Sangre) la gastan entera. Fuera de combate se pierde poco a poco.',
            meta = 'Rapiña: cada golpe de daga puede robar una vez a cada monstruo.',
        })
    end
end

local function tic()
    if st.sigilo > 0 and g_clock.millis() - st.desde <= st.sigilo + 200 then
        pintar()
    end
end

local function onOpcode(protocol, opcode, buffer)
    local m = {}
    for x in (buffer .. '|'):gmatch('(.-)|') do m[#m + 1] = x end
    if m[1] == 'V' then
        st.v, st.max = tonumber(m[2]) or 0, tonumber(m[3]) or 5
        st.sigilo, st.desde = tonumber(m[4]) or 0, g_clock.millis()
        st.robos, st.tope = tonumber(m[5]) or 0, tonumber(m[6]) or 60
        pintar()
    end
end

-- Para las capturas sin servidor: modules.game_ladron.probar('V|3|5|8000|4|60')
function probar(texto)
    onOpcode(nil, OPCODE, texto)
end

function ladronController:onInit()
    g_ui.importStyle('ladron')
    hud = g_ui.createWidget('LadronHud', modules.game_interface.getRootPanel())
    hud:addAnchor(AnchorBottom, 'vitals', AnchorTop)
    hud:addAnchor(AnchorLeft, 'vitals', AnchorLeft)
    hud:addAnchor(AnchorRight, 'vitals', AnchorRight)
    hud:setMarginBottom(4)
    hud:hide()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function ladronController:onGameStart()
    if ciclo then removeEvent(ciclo) end
    ciclo = cycleEvent(tic, 100)
    if esLadron() then
        enviar('P')
        pintar()
    end
end

function ladronController:onGameEnd()
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
    st = { v = 0, max = 5, sigilo = 0, desde = 0, robos = 0, tope = 60 }
    if hud then hud:hide() end
end

function ladronController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if hud then hud:destroy() end
    hud = nil
end
