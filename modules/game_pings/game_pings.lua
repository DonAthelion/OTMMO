-- OT-MMO: avisos de grupo (pings). Clic con el botón CENTRAL del ratón sobre el mapa (una casilla o una criatura) y se
-- elige el aviso en un menú radial de 6: Here, Attack, Danger, Defend, Gather, Help (nombres en inglés, como los textos
-- del pack WsT; el resto de la interfaz, en español).
--
--   * Mantener el botón central, ir hacia un sector y soltar: ese aviso.
--   * Clic central rápido (soltar en el centro antes de RAPIDO_MS): «Here» sin abrir nada más.
--   * Soltar en el centro tras RAPIDO_MS: el menú se queda abierto; clic (izquierdo o central) en un sector para
--     elegir, en el centro para «Here». Esc, clic derecho o clic fuera de la rueda: cancelar.
--
-- Antes, el botón central sobre el mapa no hacía nada en OTClient: processMouseAction (game_interface) solo mira el
-- izquierdo y el derecho, y para cualquier otro botón paraba el camino automático y devolvía false. Por eso el aviso se
-- engancha al mapa (connect delante de UIGameMap.onMousePress) solo para el botón central y deja pasar los demás.
--
-- Servidor: server/scripts/pings.lua. Opcode extendido 192:
--   cliente -> servidor  «P|tipo|x|y|z|idCriatura»  (idCriatura 0 = la casilla)
--   servidor -> cliente  «V|tipo|x|y|z|idCriatura|nombre|grupo»  a los del grupo (y a quien lo hizo); grupo = 1 si lo hay
-- Lo que se ve: el efecto del pack (game_attachedeffects/wst.lua, «aviso_*») REPETIR veces en la casilla o pegado a la
-- criatura (la sigue), el ícono en el minimapa MINIMAPA_MS y una línea «Nombre: Danger!» en el canal del grupo.
-- Opciones > Interfaz > «Avisos de otros jugadores» (pingsDeOtros) los oculta todos menos los propios.
-- Archivo en cp1252, como el resto de módulos.

local OPCODE = 192
local CANAL_GRUPO = 1 -- CHANNEL_PARTY de Canary
local RAPIDO_MS = 300
local REPETIR, CADA_MS = 3, 1400 -- el efecto dura 1,3 s: tres pasadas = unos 4 s
local MINIMAPA_MS = 6000
local IMG = '/modules/game_pings/images/'

-- sectores en el sentido de las agujas del reloj desde arriba (los mismos que dibuja scripts/pings_iconos.py)
local TIPOS = { 'aqui', 'atacar', 'peligro', 'defender', 'reunir', 'ayuda' }
local NOMBRE = { aqui = 'Here', atacar = 'Attack', peligro = 'Danger', defender = 'Defend', reunir = 'Gather', ayuda = 'Help' }
local EFECTO = { aqui = 'aviso', atacar = 'aviso_atacar', peligro = 'aviso_peligro', defender = 'aviso_defender',
                 reunir = 'aviso_reunir', ayuda = 'aviso_ayuda' }

-- geometría de la rueda (scripts/pings_iconos.py: LADO, R_FUERA, R_DENTRO)
local LADO, R_FUERA, R_DENTRO = 232, 112, 38
local R_ICONO = 70 -- centro del sector (ícono + nombre)
local R_ALCANCE = R_FUERA + 36 -- más allá de esto el ratón está «fuera» (soltar o clic = cancelar)

pingsController = Controller:new()

local C = OtmmoTheme.color
local mapa = nil
local capa, rueda, sectores = nil, nil, {}
local menu = nil -- { pos, cid, t0, cx, cy, fijo, sel }
local sondeo = nil -- mientras el menú está abierto: dónde está el ratón (ver alMover)
local eventos = {} -- repeticiones y marcas del minimapa pendientes
local marcas = {} -- { w, mm, z, redondo }
local cicloMarcas = nil
local chatPendiente, pidiendoCanal = {}, false

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function programar(f, ms)
    local e
    e = scheduleEvent(function()
        table.removevalue(eventos, e)
        f()
    end, ms)
    table.insert(eventos, e)
end

-- -- Menú radial ---------------------------------------------------------------------------------------------------
local function zona(pos)
    local dx, dy = pos.x - menu.cx, pos.y - menu.cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < R_DENTRO then
        return 'centro'
    elseif d > R_ALCANCE then
        return 'fuera'
    end
    local a = math.deg(math.atan2(dy, dx)) + 90 + 30 -- 0 = borde izquierdo del sector de arriba
    return math.floor((a % 360) / 60) + 1
end

local function pintar()
    if not menu then return end
    local sel = menu.sel
    for k, s in ipairs(sectores) do
        s.nombre:setColor(sel == k and C.accent or C.text)
        s:setOpacity((type(sel) == 'number' and sel ~= k) and 0.7 or 1)
    end
    if type(sel) == 'number' then
        rueda.sel:setImageSource(IMG .. 'rueda_sel_' .. (sel - 1))
        rueda.sel:show()
        rueda.centro:setText(NOMBRE[TIPOS[sel]])
        rueda.centro:setColor(C.accent)
    else
        rueda.sel:hide()
        rueda.centro:setText(sel == 'fuera' and 'Cancelar' or NOMBRE.aqui)
        rueda.centro:setColor(sel == 'centro' and C.text or C.text2)
    end
end

local function cerrar()
    menu = nil
    if sondeo then
        removeEvent(sondeo)
        sondeo = nil
    end
    if capa then
        capa:hide()
    end
    local raiz = modules.game_interface.getRootPanel()
    if raiz and raiz:isVisible() then
        raiz:focus()
    end
end

local function elegir(tipo)
    local m = menu
    cerrar()
    if m and tipo then
        enviar(('P|%s|%d|%d|%d|%d'):format(tipo, m.pos.x, m.pos.y, m.pos.z, m.cid or 0))
    end
end

local function abrir(mousePos, pos, cid)
    local ancho, alto = rootWidget:getWidth(), rootWidget:getHeight()
    local mitad = LADO / 2
    local cx = math.max(mitad + 4, math.min(ancho - mitad - 4, mousePos.x))
    local cy = math.max(mitad + 4, math.min(alto - mitad - 4, mousePos.y))
    menu = { pos = pos, cid = cid, t0 = g_clock.millis(), cx = cx, cy = cy, fijo = false, sel = 'centro' }
    capa:show()
    capa:raise()
    capa:focus()
    rueda:setPosition({ x = cx - mitad, y = cy - mitad })
    for k, s in ipairs(sectores) do
        local a = math.rad(-90 + 60 * (k - 1))
        s:setPosition({ x = math.floor(cx + R_ICONO * math.cos(a) - s:getWidth() / 2),
                        y = math.floor(cy + R_ICONO * math.sin(a) - s:getHeight() / 2) })
    end
    menu.sel = zona(mousePos)
    pintar()
    if sondeo then removeEvent(sondeo) end
    sondeo = cycleEvent(alMover, SONDEO_MS)
end

-- El resaltado sigue al ratón leyendo su posición cada SONDEO_MS: el onMouseMove de la capa no es fiable, porque OTClient
-- reparte el movimiento empezando por los widgets más antiguos (el mapa) y si uno lo da por atendido (game_apuntar, al
-- pasar sobre una criatura) ya no llega a la capa, que es la última.
local SONDEO_MS = 25
local function alMover()
    if menu then
        local sel = zona(g_window.getMousePosition())
        if sel ~= menu.sel then
            menu.sel = sel
            pintar()
        end
    end
    return true
end

local function alSoltar(_, mousePos, boton)
    if not menu then return true end
    local sel = zona(mousePos)
    if not menu.fijo then
        if boton ~= MouseMidButton then return true end
        if type(sel) == 'number' then
            elegir(TIPOS[sel])
        elseif sel == 'centro' then
            if g_clock.millis() - menu.t0 < RAPIDO_MS then
                elegir('aqui')
            else
                menu.fijo = true -- se queda abierto para elegir con un clic
                menu.sel = sel
                pintar()
            end
        else
            cerrar()
        end
        return true
    end
    if boton == MouseRightButton or sel == 'fuera' then
        cerrar()
    elseif type(sel) == 'number' then
        elegir(TIPOS[sel])
    elseif sel == 'centro' then
        elegir('aqui')
    end
    return true
end

-- Clic central en el mapa: la casilla (llevada al piso del jugador, como el clic para andar) o la criatura de encima.
local function alPulsarMapa(widget, mousePos, boton)
    if boton ~= MouseMidButton or menu or not g_game.isOnline() or g_platform.isMobile() then
        return false
    end
    local yo = g_game.getLocalPlayer()
    local pos = widget:getPosition(mousePos)
    if not yo or not pos then
        return false
    end
    local mia = yo:getPosition()
    if pos.z ~= mia.z then
        local dz = pos.z - mia.z
        pos = { x = pos.x + dz, y = pos.y + dz, z = mia.z }
    end
    local cid = 0
    local casilla = widget:getTile(mousePos)
    local criatura = casilla and casilla:getTopCreature()
    if criatura then
        local cp = criatura:getPosition()
        if cp and cp.z == mia.z then
            cid = criatura:getId()
            pos = { x = cp.x, y = cp.y, z = cp.z }
        end
    end
    abrir(mousePos, pos, cid)
    return true
end

-- -- Lo que se ve al llegar un aviso -------------------------------------------------------------------------------
local function minimapas()
    local l = {}
    local m1 = modules.game_minimap and modules.game_minimap.getMiniMapUi and modules.game_minimap.getMiniMapUi()
    if m1 then table.insert(l, { mm = m1, redondo = true }) end
    local m2 = modules.game_mapa and modules.game_mapa.getMapa and modules.game_mapa.getMapa()
    if m2 then table.insert(l, { mm = m2, redondo = false }) end
    return l
end

local function ajustarMarcas()
    for i = #marcas, 1, -1 do
        local m = marcas[i]
        if m.w:isDestroyed() or m.mm:isDestroyed() then
            table.remove(marcas, i)
        else
            local cam = m.mm:getCameraPosition()
            local ver = cam ~= nil and cam.z == m.z
            if ver and m.redondo then -- minimapa de la esquina: redondo, lo de fuera del círculo no se dibuja
                local a, b = m.mm:getRect(), m.w:getRect()
                local dx = (b.x + b.width / 2) - (a.x + a.width / 2)
                local dy = (b.y + b.height / 2) - (a.y + a.height / 2)
                ver = dx * dx + dy * dy <= (a.width / 2) * (a.width / 2)
            end
            m.w:setVisible(ver)
        end
    end
    if #marcas == 0 and cicloMarcas then
        removeEvent(cicloMarcas)
        cicloMarcas = nil
    end
end

local function marcarMinimapa(tipo, pos, nombre)
    for _, d in ipairs(minimapas()) do
        local w = g_ui.createWidget('PingMinimapa', d.mm)
        w:setImageSource(IMG .. 'minimapa_' .. tipo)
        w:setTooltip(nombre .. ': ' .. NOMBRE[tipo])
        d.mm:centerInPosition(w, pos)
        table.insert(marcas, { w = w, mm = d.mm, z = pos.z, redondo = d.redondo })
        programar(function()
            if not w:isDestroyed() then w:destroy() end
        end, MINIMAPA_MS)
    end
    ajustarMarcas()
    if not cicloMarcas then
        cicloMarcas = cycleEvent(ajustarMarcas, 100)
    end
end

local function efecto(tipo, pos, cid)
    local A = modules.game_attachedeffects
    if not A or not A.wstPoner then return end
    for i = 0, REPETIR - 1 do
        programar(function()
            -- la criatura, si se ve (el efecto la sigue); si no, la casilla
            local cosa = cid > 0 and g_map.getCreatureById(cid) or nil
            if cosa and not cosa:isDead() then
                A.wstPoner(cosa, EFECTO[tipo])
            elseif cid == 0 or i == 0 then
                local casilla = g_map.getTile(pos)
                if casilla then A.wstPoner(casilla, EFECTO[tipo]) end
            end
        end, i * CADA_MS)
    end
end

local function volcarChat()
    local K = modules.game_console
    local tab = K and K.getChannelTab and K.getChannelTab(CANAL_GRUPO)
    if tab then
        for _, t in ipairs(chatPendiente) do
            K.addTabText(t, K.SpeakTypesSettings.channelOrange, tab)
        end
    end
    chatPendiente = {}
end

-- La línea va al canal del grupo. Si no está abierto se abre sin quitarle el foco a la pestaña que se esté usando.
-- Canary solo crea el canal del grupo al pedir la lista de canales (Chat::getChannelList), así que primero se pide la
-- lista (y se calla: alListaCanales la consume para que no salga la ventana de canales) y luego se entra en el 1.
local esperandoLista = false

local function alListaCanales()
    if not esperandoLista then
        return false
    end
    esperandoLista = false
    local K = modules.game_console
    local ignorados = K and K.ignoredChannels
    local anadido = ignorados and not table.find(ignorados, CANAL_GRUPO)
    if anadido then table.insert(ignorados, CANAL_GRUPO) end
    g_game.joinChannel(CANAL_GRUPO)
    programar(function()
        pidiendoCanal = false
        if anadido and K.ignoredChannels then table.removevalue(K.ignoredChannels, CANAL_GRUPO) end
        volcarChat()
    end, 700)
    return true
end

local function alCanal(texto)
    local K = modules.game_console
    if not K or not K.getChannelTab then return end
    table.insert(chatPendiente, texto)
    if K.getChannelTab(CANAL_GRUPO) then
        return volcarChat()
    end
    if pidiendoCanal then return end
    pidiendoCanal, esperandoLista = true, true
    g_game.requestChannels()
    programar(function() -- sin respuesta: no se queda esperando para siempre
        if esperandoLista then
            esperandoLista, pidiendoCanal, chatPendiente = false, false, {}
        end
    end, 3000)
end

local function mostrar(tipo, pos, cid, nombre, grupo)
    if not NOMBRE[tipo] then return end
    local yo = g_game.getLocalPlayer()
    local propio = yo and yo:getName() == nombre
    if not propio and modules.client_options and modules.client_options.getOption('pingsDeOtros') == false then
        return
    end
    efecto(tipo, pos, cid)
    marcarMinimapa(tipo, pos, nombre)
    if grupo then
        alCanal(nombre .. ': ' .. NOMBRE[tipo] .. '!')
    end
end

local function onOpcode(protocol, opcode, buffer)
    local f = buffer:split('|')
    if f[1] == 'V' then
        local pos = { x = tonumber(f[3]) or 0, y = tonumber(f[4]) or 0, z = tonumber(f[5]) or 0 }
        mostrar(f[2], pos, tonumber(f[6]) or 0, f[7] or '', f[8] == '1')
    end
end

-- Para probar sin servidor (terminal): modules.game_pings.probar('peligro', 1, 0) pone el aviso a una casilla de ti.
function probar(tipo, dx, dy)
    local yo = g_game.getLocalPlayer()
    if not yo then return end
    local p = yo:getPosition()
    mostrar(tipo or 'aqui', { x = p.x + (dx or 0), y = p.y + (dy or 0), z = p.z }, 0, yo:getName(), true)
end

-- -- Ciclo de vida -------------------------------------------------------------------------------------------------
function pingsController:onInit()
    g_ui.importStyle('pings')
    capa = g_ui.createWidget('PingCapa', rootWidget)
    capa:hide()
    rueda = g_ui.createWidget('PingRueda', capa)
    for k, tipo in ipairs(TIPOS) do
        local s = g_ui.createWidget('PingSector', capa)
        s.icono:setImageSource(IMG .. 'icono_' .. tipo)
        s.nombre:setText(NOMBRE[tipo])
        sectores[k] = s
    end
    capa.onMouseMove = alMover
    capa.onMouseRelease = alSoltar
    capa.onMousePress = function() return true end
    capa.onMouseWheel = function() return true end
    capa.onKeyDown = function(_, tecla)
        if tecla == KeyEscape then
            cerrar()
            return true
        end
        return false
    end
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

-- Controller:init ya llama a onGameStart si se carga con la partida en marcha
function pingsController:onGameStart()
    disconnect(g_game, { onChannelList = alListaCanales })
    connect(g_game, { onChannelList = alListaCanales }, true) -- delante de la consola
    if mapa then
        disconnect(mapa, { onMousePress = alPulsarMapa })
    end
    mapa = modules.game_interface.getMapPanel()
    if mapa then
        connect(mapa, { onMousePress = alPulsarMapa }, true) -- delante de UIGameMap.onMousePress
    end
end

function pingsController:onGameEnd()
    cerrar()
    disconnect(g_game, { onChannelList = alListaCanales })
    esperandoLista = false
    if mapa then
        disconnect(mapa, { onMousePress = alPulsarMapa })
        mapa = nil
    end
    for _, e in ipairs(eventos) do removeEvent(e) end
    eventos = {}
    for _, m in ipairs(marcas) do
        if not m.w:isDestroyed() then m.w:destroy() end
    end
    marcas = {}
    if cicloMarcas then
        removeEvent(cicloMarcas)
        cicloMarcas = nil
    end
    chatPendiente, pidiendoCanal = {}, false
end

function pingsController:onTerminate()
    self:onGameEnd()
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
    if capa then
        capa:destroy()
        capa, rueda, sectores = nil, nil, {}
    end
end
