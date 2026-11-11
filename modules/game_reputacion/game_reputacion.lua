-- OT-MMO: reputaciones (Shift+Y; también en «Más» del HUD) y el Tablón del Faro (se abre al usar el tablón de Vigilia).
-- Servidor: server/scripts/reputacion/reputacion.lua (opcode 156) y server/scripts/bucle/semana.lua (opcode 157).
-- Dos pestañas: «Facciones» (rango, barra hasta el siguiente, semana y próxima recompensa) y «Esta semana» (heroica
-- destacada, emblemas de la semana, encargos de hoy con Cambiar/Entregar y el Cofre de la Vigía).
local OP_REP, OP_TABLON = 156, 157

reputacionController = Controller:new()

local ventana = nil
-- 11-nov: el contenido (pestañas, tope y lista) es un panel que vive en la ventana de siempre o, mientras su pestaña
-- está abierta, dentro del inventario nuevo (game_hud/inventario.lua lo pide con incrustar(panel)).
local cont, anfitrion = nil, nil
local pestana = 'facciones'
local rep = { facciones = {}, recompensas = {}, rangos = {}, tope = 0, fin = 0 }
local tab = nil -- último «T|…» del tablón

local function enviar(op, texto)
    local protocol = g_game.getProtocolGame()
    if protocol then protocol:sendExtendedOpcode(op, texto) end
end

local function partir(s, sep)
    local l = {}
    for x in (s or ''):gmatch('[^' .. sep .. ']+') do l[#l + 1] = x end
    return l
end

local function miles(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''))
end

local function tiempo(s)
    s = tonumber(s) or 0
    local d, h = math.floor(s / 86400), math.floor(s % 86400 / 3600)
    if d > 0 then return d .. ' d ' .. h .. ' h' end
    return h .. ' h ' .. math.floor(s % 3600 / 60) .. ' min'
end

local function limpiar()
    cont.lista:destroyChildren()
end

-- Con el inventario nuevo en uso, Reputación es una de sus pestañas (true = lo atendió él).
local function enInventario(soloAbrir)
    local h = modules.game_hud and modules.game_hud.InventarioNuevo
    return h and h.alternarPestana and h.alternarPestana('reputacion', soloAbrir) or false
end

local function pintarFacciones()
    limpiar()
    cont.tope:setText('Tope semanal ' .. miles(rep.tope) .. ' por facción · reinicia en ' .. tiempo(rep.fin))
    for _, f in ipairs(rep.facciones) do
        local w = g_ui.createWidget('RepFila', cont.lista)
        w.nombre:setText(f.nombre)
        w.sede:setText(f.sede)
        w.rango:setText(rep.rangos[f.rango] or '')
        local tramo = math.max(1, f.hasta - f.desde)
        local pct = f.hasta > f.desde and math.min(1, (f.puntos - f.desde) / tramo) or 1
        w.barra.relleno:setWidth(math.floor((cont.lista:getWidth() - 12) * pct))
        w.cifras:setText(miles(f.puntos) .. (f.hasta > f.desde and (' / ' .. miles(f.hasta)) or '') .. '   esta semana ' .. miles(f.ganado) .. ' / ' .. miles(rep.tope))
        local prox = nil
        for _, r in ipairs(rep.recompensas) do
            if r.fac == f.id and not r.tengo and not prox then prox = r end
        end
        w.proxima:setText(prox and ((rep.rangos[prox.rango] or '') .. ': ' .. prox.nombre .. ' (' .. miles(prox.precio) .. ' de oro)') or 'Todo conseguido')
        w.proxima:setColor(prox and prox.rango <= f.rango and '#C1A16B' or '#9AA7AE')
    end
end

local function pintarSemana()
    limpiar()
    if not tab then
        cont.tope:setText('')
        local w = g_ui.createWidget('GameTextMuted', cont.lista)
        w:setText('Los encargos están en el Tablón del Faro, junto al templo de Vigilia (nivel 100).')
        enviar(OP_TABLON, 'P')
        return
    end
    cont.tope:setText('Emblemas esta semana ' .. tab.emSemana .. ' / ' .. tab.topeEm)
    local cab = g_ui.createWidget('GameText', cont.lista)
    cab:setText(tab.destacada ~= '' and ('Heroica destacada: ' .. tab.destacada .. ' (emblemas ×2 y una pieza más)') or 'Heroica destacada: —')
    cab:setColor('#C1A16B')
    cab:setHeight(26)
    for _, e in ipairs(tab.encargos) do
        local w = g_ui.createWidget('RepEncargo', cont.lista)
        w.texto:setText(e.texto)
        w.texto:setColor(e.hecho and '#9AA7AE' or '#E2E5E6')
        w.info:setText(e.fac .. '   ' .. e.prog .. ' / ' .. e.meta .. (e.hecho and '   cumplido' or ''))
        if e.hecho then
            w.accion:setVisible(false)
        elseif e.tipo == 'entrega' then
            w.accion:setText('Entregar')
            w.accion.onClick = function() enviar(OP_TABLON, 'E|' .. e.i) end
        else
            w.accion:setText('Cambiar')
            w.accion:setEnabled(tab.cambio == 0)
            w.accion.onClick = function() enviar(OP_TABLON, 'C|' .. e.i) end
        end
    end
    local pie = g_ui.createWidget('RepEncargo', cont.lista)
    pie.texto:setText('Cofre de la Vigía')
    pie.info:setText(tab.hechos .. ' / ' .. tab.meta .. ' encargos esta semana · los de hoy se renuevan en ' .. tiempo(tab.finDia))
    pie.accion:setText(tab.cofre == 1 and 'Abierto' or 'Abrir')
    pie.accion:setEnabled(tab.cofre == 0 and tab.hechos >= tab.meta)
    pie.accion.onClick = function() enviar(OP_TABLON, 'K') end
end

local function pintar()
    if not ventana then return end
    for _, id in ipairs({ 'facciones', 'semana' }) do
        local b = cont.pestanas:getChildById(id)
        if b then b:setOn(id == pestana) end
    end
    if pestana == 'facciones' then pintarFacciones() else pintarSemana() end
end

function irA(id)
    pestana = id
    if id == 'facciones' then enviar(OP_REP, 'P') else enviar(OP_TABLON, 'P') end
    pintar()
end

function toggle()
    if not ventana then return end
    if ventana:isVisible() then
        ventana:hide()
    elseif enInventario() then
        return -- inventario nuevo: abre (o cierra) su pestaña Reputación
    else
        ventana:show()
        ventana:raise()
        ventana:focus()
        irA(pestana)
    end
end

local function abrir(id)
    pestana = id
    if not anfitrion and not ventana:isVisible() and not enInventario(true) then
        ventana:show()
        ventana:raise()
    end
    pintar()
end

--- Muda el contenido a `panel` (del inventario nuevo) o, con nil, lo devuelve a la ventana de siempre.
function incrustar(panel)
    if not ventana or not cont then return end
    anfitrion = panel
    if panel then ventana:hide() end
    cont:setParent(panel or ventana)
    cont:fill('parent')
    if panel then irA(pestana) end -- pide lo último y pinta
    -- el ancho de las barras sale del de la lista: se repinta cuando ya tiene su tamaño nuevo
    scheduleEvent(function() if ventana and (anfitrion or ventana:isVisible()) then pintar() end end, 50)
end

local function alRep(protocol, opcode, buffer)
    local tipo = buffer:sub(1, 1)
    if tipo == 'U' then
        local fac, rango = buffer:match('^U|([^^]*)%^(.*)$')
        if fac and modules.game_textmessage and modules.game_textmessage.displayGameMessage then
            modules.game_textmessage.displayGameMessage(fac .. ': ahora eres ' .. rango .. '.')
        end
        return
    end
    if tipo ~= 'R' then return end
    local fin, tope, filas, rangos, recs = buffer:match('^R|(%d+)|(%d+)~([^|]*)|([^|]*)|(.*)$')
    if not fin then return end
    rep.fin, rep.tope = tonumber(fin), tonumber(tope)
    rep.facciones, rep.rangos, rep.recompensas = {}, {}, {}
    for _, f in ipairs(partir(filas, '~')) do
        local c = partir(f, '^')
        rep.facciones[#rep.facciones + 1] = { id = c[1], nombre = c[2], sede = c[3], puntos = tonumber(c[4]) or 0, rango = tonumber(c[5]) or 1,
            desde = tonumber(c[6]) or 0, hasta = tonumber(c[7]) or 0, ganado = tonumber(c[8]) or 0 }
    end
    for _, r in ipairs(partir(rangos, '~')) do rep.rangos[#rep.rangos + 1] = partir(r, '^')[1] end
    for _, r in ipairs(partir(recs, '~')) do
        local c = partir(r, '^')
        rep.recompensas[#rep.recompensas + 1] = { fac = c[1], rango = tonumber(c[2]) or 0, nombre = c[3], precio = tonumber(c[4]) or 0, tengo = c[5] == '1' }
    end
    if pestana == 'facciones' then pintar() end
end

local function alTablon(protocol, opcode, buffer)
    if buffer == 'A' then return abrir('semana') end
    local c = buffer:match('^T|(.*)$')
    if not c then return end
    local p = {}
    for x in (c .. '|'):gmatch('([^|]*)|') do p[#p + 1] = x end
    tab = { finDia = tonumber(p[1]) or 0, cambio = tonumber(p[2]) or 0, hechos = tonumber(p[3]) or 0, meta = tonumber(p[4]) or 12,
        cofre = tonumber(p[5]) or 0, emSemana = tonumber(p[6]) or 0, topeEm = tonumber(p[7]) or 100, destacada = p[8] or '', encargos = {} }
    for _, f in ipairs(partir(p[9], '~')) do
        local x = partir(f, '^')
        tab.encargos[#tab.encargos + 1] = { i = x[1], texto = x[2], prog = x[3], meta = x[4], hecho = x[5] == '1', fac = x[6] or '', tipo = x[7] }
    end
    if pestana == 'semana' then pintar() end
end

function reputacionController:onInit()
    ventana = g_ui.displayUI('reputacion')
    cont = ventana.contenido
    tab = nil
    if OtmmoVentanas and OtmmoVentanas.recordar then OtmmoVentanas.recordar(ventana, 'reputacion') end
    ventana:hide()
    ProtocolGame.registerExtendedOpcode(OP_REP, alRep)
    ProtocolGame.registerExtendedOpcode(OP_TABLON, alTablon)
    Keybind.new('Ventanas', 'Reputación', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'Shift+Y' }, '')
    Keybind.bind('Ventanas', 'Reputación', { { type = KEY_DOWN, callback = function() toggle() end } })
end

function reputacionController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OP_REP)
    ProtocolGame.unregisterExtendedOpcode(OP_TABLON)
    Keybind.delete('Ventanas', 'Reputación')
    if cont and not cont:isDestroyed() then cont:destroy() end -- si estaba incrustado, no se destruye con la ventana
    cont, anfitrion = nil, nil
    if ventana then ventana:destroy() ventana = nil end
end
