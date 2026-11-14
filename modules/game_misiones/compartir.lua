-- Misión compartida por alguien del grupo (14-nov, como WoW). El servidor (misiones.lua: compartir) manda «I|{id, nombre,
-- nivel, color, zona, cadena, texto, objetivos, recompensa, de, segundos}» solo a quien puede aceptarla; aquí se enseña
-- (una a la vez, en cola) con Aceptar («J|id») y Rechazar («K|id»). Caduca a los «segundos» (60): se cierra sola y el
-- servidor ya no la acepta. Mismo módulo que game_misiones.lua (usa npc2Enviar para mandar).
local ventanaInv = nil
local cola = {} -- invitaciones pendientes, la primera es la que se ve
local reloj = nil
local DIF = { gris = '#9AA7AE', verde = '#52A674', amarillo = '#C8A34B', naranja = '#D99A45', rojo = '#DC6B6B' }

local function vivo(w) return w and not w:isDestroyed() end

local function cerrarVentanaInv()
    removeEvent(reloj)
    reloj = nil
    if vivo(ventanaInv) then ventanaInv:destroy() end
    ventanaInv = nil
end

local function miles(n)
    local s = tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (s:gsub('^%.', ''))
end

local mostrarSiguiente -- (más abajo)

local function caducar()
    -- quitar las vencidas; si la visible venció, pasar a la siguiente
    local ahora = g_clock.seconds()
    local i = 1
    while i <= #cola do
        if cola[i].hasta <= ahora then table.remove(cola, i) else i = i + 1 end
    end
end

local function pintar(inv)
    local w = ventanaInv
    w.quien:setColoredText(string.format('{%s, #C1A16B}{ comparte una misi\243n contigo (nivel %d)., #E2E5E6}', inv.de, inv.nivel or 1))
    w.nombre:setText(inv.nombre)
    w.nombre:setColor(DIF[inv.color] or '#E2E5E6')
    local meta = inv.zona or ''
    if (inv.cadena or '') ~= '' then meta = inv.cadena .. '  \183  ' .. meta end
    w.meta:setText(meta)
    local c = w.cuerpo
    c:destroyChildren()
    local t = g_ui.createWidget('GameParagraph', c)
    t:setColor('#E2E5E6')
    t:setText(inv.texto or '')
    local s = g_ui.createWidget('GameSection', c)
    s:setText('Objetivos')
    s:setMarginTop(8)
    for _, o in ipairs(inv.objetivos or {}) do
        local l = g_ui.createWidget('GameParagraph', c)
        l:setColor('#E2E5E6')
        l:setText('\183  ' .. o.texto .. ((o.total or 1) > 1 and ('  (' .. o.total .. ')') or ''))
    end
    local r = inv.recompensa or {}
    local partes = {}
    if (r.exp or 0) > 0 then partes[#partes + 1] = miles(r.exp) .. ' de experiencia' end
    if (r.oro or 0) > 0 then partes[#partes + 1] = miles(r.oro) .. ' de oro' end
    for _, o in ipairs(r.objetos or {}) do partes[#partes + 1] = ((o.n or 1) > 1 and (o.n .. ' \215 ') or '') .. o.nombre end
    if #(r.elegir or {}) > 0 then partes[#partes + 1] = 'una pieza a elegir' end
    if #partes > 0 then
        local s2 = g_ui.createWidget('GameSection', c)
        s2:setText('Recompensas')
        s2:setMarginTop(8)
        local l = g_ui.createWidget('GameParagraph', c)
        l:setColor('#E2E5E6')
        l:setText(table.concat(partes, '  \183  '))
    end
    if #cola > 1 then
        w.pie.caduca:setText(string.format('Caduca en %d s  \183  %d m\225s en espera', math.max(0, inv.hasta - g_clock.seconds()), #cola - 1))
    end
end

local function tic()
    reloj = nil
    caducar()
    if #cola == 0 then return cerrarVentanaInv() end
    local inv = cola[1]
    if not vivo(ventanaInv) or ventanaInv.invId ~= inv.id then return mostrarSiguiente() end
    local resta = math.max(0, inv.hasta - g_clock.seconds())
    ventanaInv.pie.caduca:setText(string.format('Caduca en %d s', resta) ..
        (#cola > 1 and string.format('  \183  %d m\225s en espera', #cola - 1) or ''))
    reloj = scheduleEvent(tic, 1000)
end

mostrarSiguiente = function()
    cerrarVentanaInv()
    caducar()
    local inv = cola[1]
    if not inv then return end
    ventanaInv = g_ui.displayUI('compartir')
    ventanaInv.invId = inv.id
    pintar(inv)
    ventanaInv:raise()
    tic()
end

function recibirInvitacion(d)
    if type(d) ~= 'table' or not d.id then return end
    for i, inv in ipairs(cola) do -- la misma misión otra vez: se renueva
        if inv.id == d.id then table.remove(cola, i) break end
    end
    d.hasta = g_clock.seconds() + (tonumber(d.segundos) or 60)
    table.insert(cola, d)
    if not vivo(ventanaInv) then mostrarSiguiente() end
end

local function responder(letra)
    local inv = cola[1]
    if inv then
        table.remove(cola, 1)
        npc2Enviar(letra .. '|' .. inv.id)
    end
    mostrarSiguiente()
end

function aceptarInvitacion() responder('J') end
function rechazarInvitacion() responder('K') end

function cerrarInvitaciones()
    cola = {}
    cerrarVentanaInv()
end
