-- OT-MMO: el Velador de la Llama (vocación 14, clientid 9). Barra de Llama, faroles encendidos y reparto. Solo dibuja:
-- el servidor (server/scripts/clases/velador.lua) lleva la Llama, los faroles y el reparto. Opcode 180:
--   servidor «L|llama|max|faroles|maxFaroles|repartoMs»      cliente «P» pide el estado
local OPCODE = 180
local VOC = 9 -- clientid de vocations.xml
local C = OtmmoTheme.color
local AMBAR, LLENA = '#C98A2E', '#F2C65A'

veladorController = Controller:new()

local hud = nil
local st = { llama = 0, max = 100, faroles = 0, maxFaroles = 1, reparto = 0, desde = 0 }
local ciclo = nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function esVelador()
    local p = g_game.getLocalPlayer()
    return p and p:getVocation() == VOC
end

local function segundos(ms)
    return (string.format('%.1f', math.max(0, ms) / 1000):gsub('%.', ','))
end

local function pintar()
    if not hud then return end
    if not esVelador() then
        hud:hide()
        return
    end
    hud:show()
    local b = hud.barra
    local frac = st.max > 0 and math.max(0, math.min(1, st.llama / st.max)) or 0
    b.fill:setWidth(math.max(0, math.floor((b:getWidth() - 2) * frac)))
    b.fill:setBackgroundColor(frac >= 1 and LLENA or AMBAR)
    b.text:setText(string.format('%d / %d', st.llama, st.max))
    hud.farol:setOpacity(0.45 + 0.55 * frac)
    local queda = st.reparto - (g_clock.millis() - st.desde)
    local texto, color = string.format('Faroles %d/%d', st.faroles, st.maxFaroles), st.faroles > 0 and C.text or C.text2
    if queda > 0 then
        texto, color = 'Reparto ' .. segundos(queda) .. ' s', C.text
    end
    hud.estado:setText(texto)
    hud.estado:setColor(color)
    local clave = st.llama .. '/' .. st.max .. '/' .. st.faroles .. '/' .. (queda > 0 and 1 or 0)
    if b.fichaClave ~= clave then
        b.fichaClave = clave
        b:setFicha({
            titulo = 'Llama', etiqueta = string.format('%d / %d', st.llama, st.max),
            sub = string.format('Faroles encendidos: %d de %d', st.faroles, st.maxFaroles),
            texto = 'El recurso del Velador (no es maná). Se llena cuando tu grupo recibe daño dentro de la luz de tus '
                .. 'faroles (y cuando lo recibes tú); el daño repartido da el doble. Fuera de combate se apaga poco a poco.',
            extra = queda > 0 and ('Reparto activo: el daño de los de tu luz se reparte entre todos.') or nil,
            meta = 'Avivar 30 · Rescoldo 40 · Noche sin Ceniza 50 · Faro de Vigilia 100.',
        })
    end
end

local function tic()
    if st.reparto > 0 and g_clock.millis() - st.desde <= st.reparto + 200 then
        pintar()
    end
end

local function onOpcode(protocol, opcode, buffer)
    local m = {}
    for x in (buffer .. '|'):gmatch('(.-)|') do m[#m + 1] = x end
    if m[1] == 'L' then
        st.llama, st.max = tonumber(m[2]) or 0, tonumber(m[3]) or 100
        st.faroles, st.maxFaroles = tonumber(m[4]) or 0, tonumber(m[5]) or 1
        st.reparto, st.desde = tonumber(m[6]) or 0, g_clock.millis()
        pintar()
    end
end

-- Para las capturas sin servidor: modules.game_velador.probar('L|72|100|2|2|6000')
function probar(texto)
    onOpcode(nil, OPCODE, texto)
end

function veladorController:onInit()
    g_ui.importStyle('velador')
    hud = g_ui.createWidget('VeladorHud', modules.game_interface.getRootPanel())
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

function veladorController:onGameStart()
    if ciclo then removeEvent(ciclo) end
    ciclo = cycleEvent(tic, 100)
    if esVelador() then
        enviar('P')
        pintar()
    end
end

function veladorController:onGameEnd()
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
    st = { llama = 0, max = 100, faroles = 0, maxFaroles = 1, reparto = 0, desde = 0 }
    if hud then hud:hide() end
end

function veladorController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if hud then hud:destroy() end
    hud = nil
end
