-- OT-MMO (14-nov): ventana Monturas (U o el botón de la herradura del micromenú), como la colección de monturas de WoW.
-- A la izquierda todas las monturas de Valdren (las que no tienes, apagadas, con cómo se consiguen); a la derecha la
-- elegida sobre sus baldosas, «Elegir como favorita» y «Montar». La favorita es la que llama la habilidad «Montar» (la
-- tecla de montar, Ctrl+R, y el botón Montar lanzan esa habilidad: carga de 1,5 s; montado, baja al instante).
-- Solo dibuja y pide: el servidor (server/scripts/monturas/monturas.lua) dice cuáles tienes y valida la elección.
-- Opcode 208: cliente «L» lista · «E|id» favorita; servidor «L|{elegida, montado, nivel, nivelMin, raza, lista}» ·
-- «R|{ok, texto}».

local OPCODE = 208
local SUELO = 410 -- la piedra oscura del paso Apariencia (client_entergame)
local ventana, datos, vista, ciclo = nil, nil, nil, nil
local aviso = nil -- { texto, color }

local C = { texto = '#E2E5E6', texto2 = '#9AA7AE', acento = '#C1A16B', ok = '#52A674', error = '#DC6B6B' }

local function vivo(w) return w and not w:isDestroyed() end

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then protocol:sendExtendedOpcode(OPCODE, texto) end
end

local function escribiendo()
    local w = rootWidget
    while w:getFocusedChild() do w = w:getFocusedChild() end
    return w:getClassName() == 'UITextEdit' and w:isVisible()
end

local function montado()
    local p = g_game.getLocalPlayer()
    return p and p:isMounted() or false
end

local function porId(id)
    for _, m in ipairs(datos and datos.lista or {}) do
        if m.id == id then return m end
    end
end

local function teclaMontar()
    local ok, k = pcall(Keybind.getKeybindKeys, 'Movement', 'Mount/dismount')
    return ok and k and k.primary ~= '' and k.primary or nil
end

function abierta()
    return vivo(ventana) and ventana:isVisible()
end

-- Pintado --------------------------------------------------------------------------------------------------------------
local function pintarDetalle()
    local m = porId(vista)
    for _, k in ipairs({ 'escena', 'nombre', 'rara', 'como', 'estado', 'nota', 'elegir', 'montar' }) do
        ventana[k]:setVisible(m ~= nil)
    end
    if not m then return end
    ventana.escena.figura:setOutfit({ type = m.cid })
    ventana.escena.figura:setDirection(2)
    ventana.escena.figura:setOpacity(m.tiene and 1 or 0.45)
    ventana.nombre:setText(m.nombre:sub(1, 1):upper() .. m.nombre:sub(2))
    ventana.rara:setVisible(m.rara)
    ventana.como:setText(m.como)
    local fav = datos.elegida == m.id
    local puede = datos.raza == '' and datos.nivel
    if not m.tiene then
        ventana.estado:setText('A\250n no la tienes.')
        ventana.estado:setColor(C.texto2)
    elseif fav then
        ventana.estado:setText('Tu favorita: la que llama Montar.')
        ventana.estado:setColor(C.acento)
    else
        ventana.estado:setText('Es tuya.')
        ventana.estado:setColor(C.ok)
    end
    if datos.raza ~= '' then
        ventana.nota:setText(datos.raza)
    elseif not datos.nivel then
        ventana.nota:setText(string.format('Se monta desde el nivel %d.', datos.nivelMin or 10))
    else
        ventana.nota:setText('Montado vas un 20 % m\225s r\225pido (40 % desde el nivel 50). No puedes atacar ni lanzar hechizos, y un golpe te tira.')
    end
    ventana.elegir:setEnabled(m.tiene and not fav)
    ventana.elegir:setText(fav and 'Es tu favorita' or 'Elegir como favorita')
    local arriba = montado()
    ventana.montar:setText(arriba and 'Desmontar' or 'Montar')
    ventana.montar:setEnabled(arriba or (m.tiene and puede))
    ventana.resultado:setText(aviso and aviso.texto or '')
    ventana.resultado:setColor(aviso and aviso.color or C.texto2)
end

local function pintarLista()
    local l = ventana.lista
    l:destroyChildren()
    local tengo = 0
    for _, m in ipairs(datos.lista) do
        if m.tiene then tengo = tengo + 1 end
        local f = g_ui.createWidget('MonturaFila', l)
        f.figura:setCreatureSize(40)
        f.figura:setOutfit({ type = m.cid })
        f.figura:setDirection(2)
        f.figura:setOpacity(m.tiene and 1 or 0.4)
        f.nombre:setText(m.nombre:sub(1, 1):upper() .. m.nombre:sub(2))
        f.nombre:setColor(m.tiene and C.texto or C.texto2)
        f.sub:setText(m.tiene and (m.rara and 'Rara' or 'Del establo') or m.como)
        f.favorita:setVisible(datos.elegida == m.id)
        f:setChecked(m.id == vista)
        f.onClick = function()
            vista = m.id
            aviso = nil
            for _, x in ipairs(l:getChildren()) do x:setChecked(x == f) end
            pintarDetalle()
        end
    end
    ventana.resumen:setText(string.format('Tienes %d de %d monturas', tengo, #datos.lista))
    local t = teclaMontar()
    ventana.tecla:setText(t and ('Montar y desmontar: ' .. t) or 'Montar y desmontar: habilidad Montar')
    scheduleEvent(function()
        if vivo(ventana) then ventana.listaBarra:setVisible(ventana.listaBarra:getMaximum() > 0) end
    end, 40)
end

local function pintar()
    if not abierta() then return end
    if not datos then
        ventana.resumen:setText('Consultando tus monturas...')
        ventana.lista:destroyChildren()
        vista = nil
        pintarDetalle()
        return
    end
    if not porId(vista) then -- la favorita; si no hay, la primera que tengas; si no, la primera
        vista = porId(datos.elegida) and datos.elegida or nil
        for _, m in ipairs(datos.lista) do
            if not vista and m.tiene then vista = m.id end
        end
        vista = vista or (datos.lista[1] and datos.lista[1].id)
    end
    pintarLista()
    pintarDetalle()
end

-- Acciones --------------------------------------------------------------------------------------------------------------
function elegir()
    local m = porId(vista)
    if not m or not m.tiene then return end
    enviar('E|' .. m.id)
end

function montar()
    if montado() then
        g_game.talk('montar')
        return
    end
    local m = porId(vista)
    if not m or not m.tiene then return end
    if datos.elegida ~= m.id then enviar('E|' .. m.id) end -- se elige y se llama: el servidor los atiende en orden
    g_game.talk('montar')
    cerrar()
end

-- Esc la cierra aunque el foco esté en el juego (como la conversación con NPC)
local function escGlobal()
    if abierta() then
        cerrar()
        return true
    end
    return false
end

function toggle()
    if not vivo(ventana) then return end
    if ventana:isVisible() then return cerrar() end
    aviso = nil
    g_keyboard.bindKeyDown('Escape', escGlobal, rootWidget)
    ventana:show()
    ventana:raise()
    ventana:focus()
    pintar()
    enviar('L')
    removeEvent(ciclo)
    ciclo = cycleEvent(function() -- Montar / Desmontar sigue al personaje
        if abierta() and datos then
            local arriba = montado()
            if ventana.montar:getText() ~= (arriba and 'Desmontar' or 'Montar') then pintarDetalle() end
        end
    end, 400)
    if modules.game_hud and modules.game_hud.refrescarEstados then modules.game_hud.refrescarEstados() end
end

function cerrar()
    if vivo(ventana) and ventana:isVisible() then g_keyboard.unbindKeyDown('Escape', escGlobal, rootWidget) end
    if vivo(ventana) then ventana:hide() end
    removeEvent(ciclo)
    ciclo = nil
    if modules.game_hud and modules.game_hud.refrescarEstados then modules.game_hud.refrescarEstados() end
end

local function alOpcode(protocol, opcode, buffer)
    local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
    local ok, d = pcall(json.decode, resto)
    if not ok or type(d) ~= 'table' then return end
    if tipo == 'L' then
        datos = d
        datos.lista = d.lista or {}
        pintar()
    elseif tipo == 'R' then
        aviso = (not d.ok) and { texto = d.texto, color = C.error } or nil
        if abierta() then pintarDetalle() end
    end
end

function alSalir()
    cerrar()
    datos, vista = nil, nil
end

function init()
    g_ui.importStyle('monturas')
    ventana = g_ui.createWidget('VentanaMonturas', rootWidget)
    ventana:hide()
    for _ = 1, 9 do
        local b = g_ui.createWidget('UIItem', ventana.escena.suelo)
        b:setVirtual(true)
        b:setPhantom(true)
        b:setSize({ width = 64, height = 64 })
        b:setItemId(SUELO)
    end
    ventana.elegir.onClick = elegir
    ventana.montar.onClick = montar
    if OtmmoVentanas then OtmmoVentanas.moverCon(ventana, ventana.cartela, 'monturas') end
    ProtocolGame.registerExtendedOpcode(OPCODE, alOpcode)
    Keybind.new('Ventanas', 'Monturas', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'U' }, '')
    Keybind.bind('Ventanas', 'Monturas', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggle() end end } })
    connect(g_game, { onGameEnd = alSalir })
end

function terminate()
    disconnect(g_game, { onGameEnd = alSalir })
    cerrar()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    Keybind.delete('Ventanas', 'Monturas')
    if vivo(ventana) then ventana:destroy() end
    ventana, datos = nil, nil
end
