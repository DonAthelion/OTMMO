-- OT-MMO: viaje rápido de la Liga del Puerto (servidor: server/scripts/viaje.lua, opcode 132). Solo dibuja y pide: el
-- servidor decide qué está descubierto, el coste y si se puede viajar ahora.
--   servidor -> «A|agente^origen^oro^descubiertos^total|nombre^region^niveles^coste^estado^medio~...»  abre la ventana
--               (estado A aquí / D descubierto / S sin descubrir; medio M mar / C camino / X camino y mar)
--               «M|texto» · «T|destino^ms^medio» fundido · «L|destino^region» llegada · «C» cancela · «D|nombre^region»
--               destino descubierto · «X» cierra la ventana
--   cliente  -> «V|n» viajar al destino n · «P» pedir la lista
-- Sin la ventana el viaje también va por palabras clave con el agente («destinos», el nombre del sitio, «sí»).
local OPCODE = 132
local C = OtmmoTheme.color
local ORO = '#C7A86B'
local MEDIO = { M = 'Por mar', C = 'Por camino', X = 'Camino y mar' }
-- Tierras en el orden de la lista (índices de V.DESTINOS del servidor): la isla 1-6, islas exteriores 7-8, continente 9-11.
local GRUPOS = { { 1, 'La isla del Último Faro' }, { 7, 'Islas exteriores' }, { 9, 'El continente' } }

viajeController = Controller:new()

local ventana, fundido, cartel = nil, nil, nil
local datos = nil       -- último «A»
local elegido = nil     -- índice del destino elegido
local mensaje, mensajeHasta = nil, 0
local seguro = nil      -- evento que quita el fundido si la llegada no llega
local animCartel = nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function partir(s, sep)
    local t = {}
    for x in ((s or '') .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        t[#t + 1] = x
    end
    return t
end

local function miles(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''))
end

-- Fundido con salida exponencial (ease-out quart). Solo opacidad.
local function fundir(w, desde, hasta, ms, alTerminar)
    if not w then return end
    if w.fundido then removeEvent(w.fundido) end
    local t0 = g_clock.millis()
    w:setOpacity(desde)
    local function paso()
        if w:isDestroyed() then return end
        local t = math.min(1, (g_clock.millis() - t0) / ms)
        local e = 1 - (1 - t) ^ 4
        w:setOpacity(desde + (hasta - desde) * e)
        if t < 1 then
            w.fundido = scheduleEvent(paso, 16)
        else
            w.fundido = nil
            if alTerminar then alTerminar() end
        end
    end
    paso()
end

local function ocultar(w, ms)
    if w and w:isVisible() and not w.saliendo then
        w.saliendo = true
        fundir(w, w:getOpacity(), 0, ms or 160, function()
            w.saliendo = nil
            w:hide()
            w:setOpacity(1)
        end)
    end
end

-- Ventana -------------------------------------------------------------------------------------------------------------
function pintarPie()
    if not ventana or not datos then return end
    local d = elegido and datos.destinos[elegido]
    local aviso = mensaje and g_clock.seconds() < mensajeHasta
    local puede = d and d.estado == 'D' and d.coste <= datos.oro
    ventana.viajar:setEnabled(puede == true)
    ventana.estado:setColor(C.text)
    ventana.detalle:setColor(C.text2)
    if aviso then
        ventana.estado:setText(mensaje)
        ventana.estado:setColor(C.errorText)
        ventana.detalle:setText(d and string.format('%s  ·  %s de oro  ·  llevas %s', MEDIO[d.medio] or '', miles(d.coste), miles(datos.oro)) or '')
    elseif d and d.estado == 'D' then
        ventana.estado:setText('Rumbo a ' .. d.nombre)
        if d.coste > datos.oro then
            ventana.detalle:setText(string.format('Cuesta %s de oro y llevas %s: te faltan %s.', miles(d.coste), miles(datos.oro), miles(d.coste - datos.oro)))
            ventana.detalle:setColor(C.errorText)
        else
            ventana.detalle:setText(string.format('%s  ·  %s de oro, se cobra al llegar  ·  llevas %s', MEDIO[d.medio] or '', miles(d.coste), miles(datos.oro)))
        end
    elseif datos.descubiertos <= 1 then
        ventana.estado:setText('Aún no conoces otro destino')
        ventana.detalle:setText('Llega a pie a una ciudad o poblado con posada y la Liga podrá llevarte allí.')
    else
        ventana.estado:setText('Elige un destino')
        ventana.detalle:setText('Solo a sitios que ya hayas pisado. Doble clic para viajar.')
    end
end

local function fila(i, d)
    local w = g_ui.createWidget('ViajeFila', ventana.lista)
    w.indice = i
    w.nombre:setText(d.nombre)
    w.region:setText(d.region)
    w.niveles:setText(d.niveles)
    if d.estado == 'A' then
        w.marca:show()
        w.nombre:setColor(ORO)
        w.coste:setText('Estás aquí')
        pcall(function() w.coste:setTTFFont(OtmmoTheme.font.text, 12, 0, '#00000000') end)
        w.coste:setColor(ORO)
        w:setPhantom(true) -- ni hover ni clic, pero sin el gris de desactivado: el oro tiene que verse
    elseif d.estado == 'S' then
        w.nombre:setColor(C.textDisabled)
        w.region:setColor(C.textDisabled)
        w.niveles:setColor(C.textDisabled)
        w.coste:setText('Sin descubrir')
        pcall(function() w.coste:setTTFFont(OtmmoTheme.font.text, 12, 0, '#00000000') end)
        w.coste:setColor(C.textDisabled)
        w:setEnabled(false)
        w:setTooltip(string.format('Llega a %s a pie (%s) para que la Liga pueda llevarte.', d.nombre, d.region))
    else
        w.medio:setText(MEDIO[d.medio] or '')
        w.coste:setText(miles(d.coste))
        w.coste:setColor(d.coste > datos.oro and C.errorText or C.text)
        w:setTooltip(string.format('%s  ·  %s de oro', MEDIO[d.medio] or '', miles(d.coste)))
    end
    w:setChecked(elegido == i)
    w.onClick = function()
        if d.estado ~= 'D' then return end
        elegido = i
        mensaje = nil
        for _, x in ipairs(ventana.lista:getChildren()) do
            if x.indice then x:setChecked(x.indice == elegido) end
        end
        pintarPie()
    end
    w.onDoubleClick = function()
        if d.estado == 'D' then
            elegido = i
            viajar()
        end
    end
    return w
end

local function pintar()
    if not ventana or not datos then return end
    local origen = datos.destinos[datos.origen]
    ventana.desde:setText('Desde ' .. (origen and origen.nombre or '?'))
    ventana.agente:setText(datos.agente .. ', de la Liga del Puerto')
    ventana.descubiertos:setText(string.format('%d / %d', datos.descubiertos, datos.total))
    ventana.raya.fill:setWidth(math.floor(ventana.raya:getWidth() * datos.descubiertos / math.max(1, datos.total)))
    if elegido and not (datos.destinos[elegido] and datos.destinos[elegido].estado == 'D') then
        elegido = nil
    end
    ventana.lista:destroyChildren()
    local g, n = 1, 0
    for i, d in ipairs(datos.destinos) do
        if GRUPOS[g] and GRUPOS[g][1] == i then
            local l = g_ui.createWidget('ViajeGrupo', ventana.lista)
            l:setText(GRUPOS[g][2])
            if g == 1 then l:setMarginTop(2) end
            g = g + 1
        end
        local w = fila(i, d)
        n = n + 1
        w:setOpacity(0)
        local objetivo = d.estado == 'S' and 0.9 or 1
        scheduleEvent(function() if not w:isDestroyed() then fundir(w, 0, objetivo, 180) end end, (n - 1) * 25)
    end
    pintarPie()
end

local function leer(buffer)
    local p = partir(buffer:sub(3), '|')
    local cab = partir(p[1], '^')
    local e = { agente = cab[1] or '', origen = tonumber(cab[2]) or 0, oro = tonumber(cab[3]) or 0, descubiertos = tonumber(cab[4]) or 0,
        total = tonumber(cab[5]) or 0, destinos = {} }
    for _, l in ipairs(partir(p[2], '~')) do
        local m = partir(l, '^')
        if m[1] ~= '' then
            e.destinos[#e.destinos + 1] = { nombre = m[1], region = m[2] or '', niveles = m[3] or '', coste = tonumber(m[4]) or 0,
                estado = m[5] or 'S', medio = m[6] or '' }
        end
    end
    return e
end

local function abrir()
    if not ventana:isVisible() then
        ventana:show()
        fundir(ventana, 0, 1, 200)
    end
    ventana:raise()
    ventana:focus()
end

function cerrar()
    ocultar(ventana)
end

function viajar()
    if not datos or not elegido then return end
    local d = datos.destinos[elegido]
    if d and d.estado == 'D' then
        enviar('V|' .. elegido)
    end
end

-- Fundido de viaje y aviso de destino ---------------------------------------------------------------------------------
local function quitarFundido(ms)
    if seguro then removeEvent(seguro) seguro = nil end
    ocultar(fundido, ms or 450)
end

local function ponerFundido(destino, ms, medio)
    if not fundido then return end
    fundido.titulo:setText('Viajando a ' .. destino .. '...')
    fundido.sub:setText(MEDIO[medio] or '')
    fundido.saliendo = nil
    fundido:show()
    fundido:raise()
    fundir(fundido, 0, 1, 320)
    if seguro then removeEvent(seguro) end
    seguro = scheduleEvent(function() seguro = nil quitarFundido() end, (tonumber(ms) or 1500) + 4000)
end

local function mostrarCartel(nombre, region)
    if not cartel then return end
    cartel.nombre:setText(nombre)
    cartel.sub:setText('La Liga del Puerto ya puede traerte aquí  ·  ' .. region)
    if animCartel then removeEvent(animCartel) end
    -- después del cartel de zona (game_zonas, 3,2 s arriba): sale debajo y algo más tarde para no pisarse
    animCartel = scheduleEvent(function()
        cartel.saliendo = nil
        cartel:show()
        cartel:raise()
        fundir(cartel, 0, 1, 500, function()
            animCartel = scheduleEvent(function() animCartel = nil ocultar(cartel, 700) end, 2600)
        end)
    end, 700)
end

local function onOpcode(protocol, opcode, buffer)
    local c = buffer:sub(1, 1)
    if c == 'A' then
        datos = leer(buffer)
        mensaje = nil
        pintar()
        abrir()
    elseif c == 'M' then
        mensaje, mensajeHasta = buffer:sub(3), g_clock.seconds() + 5
        pintarPie()
    elseif c == 'X' then
        ocultar(ventana)
    elseif c == 'T' then
        local m = partir(buffer:sub(3), '^')
        ocultar(ventana, 120)
        ponerFundido(m[1] or '', m[2], m[3])
    elseif c == 'L' then
        quitarFundido(450)
    elseif c == 'C' then
        quitarFundido(200)
    elseif c == 'D' then
        local m = partir(buffer:sub(3), '^')
        mostrarCartel(m[1] or '', m[2] or '')
    end
end

-- Para probar sin servidor: modules.game_viaje.probar('A|...')
function probar(texto)
    onOpcode(nil, OPCODE, texto)
end

function elegir(i)
    elegido = i
    pintar()
end

local function tic()
    if mensaje and g_clock.seconds() >= mensajeHasta then
        mensaje = nil
        if ventana and ventana:isVisible() then pintarPie() end
    end
end
local ciclo = nil

function viajeController:onInit()
    ventana = g_ui.displayUI('viaje')
    if OtmmoVentanas then OtmmoVentanas.recordar(ventana, 'viaje') end
    ventana:hide()
    local mapa = modules.game_interface.getMapPanel()
    fundido = g_ui.createWidget('ViajeFundido', mapa)
    fundido:fill('parent')
    cartel = g_ui.createWidget('CartelDestino', mapa)
    cartel:addAnchor(AnchorTop, 'parent', AnchorTop)
    cartel:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    cartel:setMarginTop(232)
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    ciclo = cycleEvent(tic, 500)
end

function viajeController:onGameEnd()
    datos, elegido, mensaje = nil, nil, nil
    if seguro then removeEvent(seguro) seguro = nil end
    for _, w in ipairs({ ventana, fundido, cartel }) do
        if w then w:hide() w:setOpacity(1) end
    end
end

function viajeController:onTerminate()
    self:onGameEnd()
    if ciclo then removeEvent(ciclo) ciclo = nil end
    if animCartel then removeEvent(animCartel) animCartel = nil end
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    for _, w in ipairs({ ventana, fundido, cartel }) do
        if w then w:destroy() end
    end
    ventana, fundido, cartel = nil, nil, nil
end
