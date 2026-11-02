-- OT-MMO: ventana «Mi casa». Lo decide todo el servidor (server/scripts/casas/ventana.lua, opcode 176: ver su cabecera,
-- también para cómo tratan las puertas el motor): este módulo solo pinta lo que llega y pide cambios.
--   · Botón con una casa en el micromenú del HUD (se añade desde aquí, junto a «Más») y «Gestionar casa» en el clic
--     derecho sobre una puerta de tu casa (addMenuHook de game_interface).
--   · Pestañas: Resumen (alquiler, pagado hasta, avisos, Dejar la casa con confirmación), Invitados, Subinquilinos,
--     Puertas (abierta / cerrada / lista propia) y Dentro (quién está ahora; Echar).
-- Solo Lua: igual en web y Windows.
local OPCODE = 176

casaController = Controller:new()

local ventana, boton = nil, nil
local casa = nil          -- { id, nombre, ciudad, barrio, alquiler, pagado, impago, portador, rol, gremio, max }
local sinCasa = nil       -- texto del servidor cuando no hay casa que gestionar
local listas = { i = { editable = false, e = {} }, s = { editable = false, e = {} } }
local puertas, puertaSel = {}, nil   -- puertas[i] = { id, etiqueta, x, y, z, modo, editable, e }
local nuevasPuertas = nil
local dentro = {}
local actual = 'resumen'
local refrescoEv, borrarEv, botonEv = nil, nil, nil

local PESTANAS = { 'resumen', 'invitados', 'subinquilinos', 'puertas', 'dentro' }
local MODOS = {
    abierta = { 'Abierta', 'Cualquiera puede abrirla, pero solo entran los invitados, los subinquilinos y tú.' },
    cerrada = { 'Cerrada', 'Solo la abren el dueño y los subinquilinos. Los invitados no pueden abrirla, ni para salir.' },
    propia = { 'Lista propia', 'La abren los de esta lista (además del dueño y los subinquilinos). Para entrar siguen haciendo falta en Invitados.' },
}

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol and g_game.isOnline() then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function partir(s, sep)
    local t = {}
    if s == nil or s == '' then return t end
    for x in (s .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        t[#t + 1] = x
    end
    return t
end

local function estadoTexto(texto, color)
    if not ventana then return end
    ventana.estado:setText(texto or '')
    ventana.estado:setColor(color or '#9AA7AE')
    if borrarEv then removeEvent(borrarEv) borrarEv = nil end
    if texto and texto ~= '' then
        borrarEv = scheduleEvent(function()
            borrarEv = nil
            if ventana then ventana.estado:setText('') end
        end, 6000)
    end
end

-- Entrada de una lista que manda el servidor: j1Nombre j0Nombre g@Gremio t* rRango@Gremio
local function entrada(s)
    local tipo = s:sub(1, 1)
    if tipo == 'j' then
        return { linea = s:sub(3), texto = s:sub(3), conectado = s:sub(2, 2) == '1', tipo = 'j' }
    elseif tipo == 'g' then
        return { linea = s:sub(2), texto = 'Todo el gremio «' .. s:sub(3) .. '»', tipo = 'g' }
    elseif tipo == 't' then
        return { linea = '*', texto = 'Cualquiera', tipo = 't' }
    end
    local rango, gremio = s:sub(2):match('^(.-)@(.*)$')
    return { linea = s:sub(2), texto = ('Rango «%s» de «%s»'):format(rango or '?', gremio or '?'), tipo = 'r' }
end

local function entradas(s)
    local l = {}
    for _, x in ipairs(partir(s, '~')) do
        if x ~= '' then l[#l + 1] = entrada(x) end
    end
    return l
end

-- -- Pintar ---------------------------------------------------------------------------------------------------------
-- Rellena un CasaPanelLista. clave = lo que va antes de «^» en las órdenes (i, s o el número de la puerta).
local function pintarLista(panel, clave, datos, titulo, nota, vacia)
    local max = casa and casa.max or 30
    panel.etiqueta:setText(('%s · %d de %d'):format(titulo, #datos.e, max))
    panel.nota:setText(nota)
    panel.lista:destroyChildren()
    for _, e in ipairs(datos.e) do
        local f = g_ui.createWidget('CasaFila', panel.lista)
        f.nombre:setText(e.texto)
        if e.tipo == 'j' then
            f.punto:setBackgroundColor(e.conectado and '#7BC47F' or '#5A666E')
            f:setTooltip(e.conectado and 'Conectado ahora' or 'Desconectado')
        else
            f.punto:setBackgroundColor('#C7A86B')
        end
        f.quitar:setVisible(datos.editable)
        f.quitar.onClick = function() enviar('Q|' .. clave .. '^' .. e.linea) end
    end
    panel.vacia:setText(vacia)
    panel.vacia:setVisible(#datos.e == 0)
    panel.barra:setVisible(#datos.e > 6)
    local hayGremio = casa and casa.gremio ~= ''
    panel.nombre:setEnabled(datos.editable)
    panel.anadir:setEnabled(datos.editable and #datos.e < max)
    panel.gremio:setEnabled(datos.editable and hayGremio and #datos.e < max)
    panel.gremio:setTooltip(hayGremio and ('Añade «@%s»: entra todo tu gremio'):format(casa.gremio) or 'No perteneces a ningún gremio')
    panel.anadir.onClick = function()
        local nombre = panel.nombre:getText():gsub('^%s+', ''):gsub('%s+$', '')
        if nombre == '' then return end
        enviar('A|' .. clave .. '^' .. nombre)
        panel.nombre:setText('')
    end
    panel.nombre.onEnter = panel.anadir.onClick
    panel.gremio.onClick = function() enviar('G|' .. clave) end
end

local function pintarResumen()
    local r = ventana.contenido.resumen
    r.alquiler:setText(casa.alquiler .. ' de oro')
    r.pagado:setText(casa.pagado ~= '' and casa.pagado or '-')
    local avisos = {}
    if casa.impago ~= '' then avisos[#avisos + 1] = casa.impago end
    if casa.portador ~= '' then avisos[#avisos + 1] = casa.portador end
    r.aviso:setText(table.concat(avisos, '\n'))
    r.aviso:setVisible(#avisos > 0)
    r.explica:setMarginTop(#avisos > 0 and 12 or -48)
    local dueno = casa.rol == 'dueno'
    r.explica:setText(dueno
        and 'El alquiler se cobra cada semana de tu banco. Si no hay oro, te avisamos por carta y tienes 3 días antes de perder la casa.\n\nInvitados: pueden entrar. Subinquilinos: pueden entrar, abrir todas las puertas, cambiar los invitados y echar a gente. En Puertas eliges quién puede abrir cada una.'
        or 'Eres subinquilino: puedes entrar, abrir todas las puertas, cambiar los invitados y echar a los invitados. Los subinquilinos, las puertas y el alquiler son cosa del dueño.')
    r.dejar:setVisible(dueno and not r.confirmar:isVisible())
    r.nota:setVisible(dueno and not r.confirmar:isVisible())
    r.sep:setVisible(dueno)
end

local function nombreModo(m)
    return MODOS[m] and MODOS[m][1] or m
end

local function pintarPuertas()
    local p = ventana.contenido.puertas
    p.filas:destroyChildren()
    local sel = nil
    for _, d in ipairs(puertas) do
        if puertaSel == d.id then sel = d end
    end
    if not sel then sel = puertas[1] puertaSel = sel and sel.id end
    for _, d in ipairs(puertas) do
        local f = g_ui.createWidget('CasaFilaPuerta', p.filas)
        f.nombre:setText(d.etiqueta)
        f.modo:setText(nombreModo(d.modo) .. (d.modo == 'propia' and (' · ' .. #d.e) or ''))
        f:setChecked(sel == d)
        f:setTooltip(('Posición %d, %d, %d'):format(d.x, d.y, d.z))
        f.onClick = function() puertaSel = d.id pintarPuertas() end
    end
    local hay = sel ~= nil
    for _, m in ipairs({ 'abierta', 'cerrada', 'propia' }) do
        p[m]:setVisible(hay)
        p[m]:setChecked(hay and sel.modo == m)
        p[m]:setEnabled(hay and sel.editable)
    end
    p.explica:setText(hay and (MODOS[sel.modo] and MODOS[sel.modo][2] or '') or 'Esta casa no tiene puertas propias.')
    p.editor:setVisible(hay and sel.modo == 'propia')
    if hay and sel.modo == 'propia' then
        pintarLista(p.editor, tostring(sel.id), { editable = sel.editable, e = sel.e }, 'Quién abre «' .. sel.etiqueta .. '»',
            sel.editable and 'Solo abren esta puerta los de la lista, además del dueño y los subinquilinos.' or 'Solo el dueño cambia las puertas.',
            'Nadie en la lista: solo la abren el dueño y los subinquilinos.')
    end
    if hay and not sel.editable then
        p.explica:setText(p.explica:getText() .. ' Solo el dueño cambia las puertas.')
    end
end

local ROL = { dueno = 'Dueño', subinquilino = 'Subinquilino', invitado = 'Invitado' }

local function pintarDentro()
    local d = ventana.contenido.dentro
    d.lista:destroyChildren()
    local yo = g_game.getLocalPlayer() and g_game.getLocalPlayer():getName() or ''
    for _, x in ipairs(dentro) do
        local f = g_ui.createWidget('CasaFilaDentro', d.lista)
        f.nombre:setText(x.nombre)
        f.ficha:setText(('Nivel %d · %s'):format(x.nivel, ROL[x.rol] or x.rol))
        -- el servidor decide; aquí solo se oculta lo que seguro no se puede (a ti mismo, al dueño)
        f.echar:setVisible(listas.i.editable and x.nombre ~= yo and x.rol ~= 'dueno')
        f.echar.onClick = function() enviar('E|' .. x.nombre) end
    end
    d.vacia:setVisible(#dentro == 0)
    d.barra:setVisible(#dentro > 8)
end

local function pintar()
    if not ventana then return end
    local c = ventana.contenido
    if not casa then
        ventana.nombre:setText('Mi casa')
        ventana.lugar:setText('')
        ventana.rol:setText('')
        ventana.pestanas:hide()
        for _, id in ipairs(PESTANAS) do c[id]:hide() end
        c.sinCasa:setText(sinCasa or 'Consultando...')
        c.sinCasa:show()
        return
    end
    c.sinCasa:hide()
    ventana.pestanas:show()
    ventana.nombre:setText(casa.nombre)
    ventana.lugar:setText(casa.ciudad .. (casa.barrio ~= '' and (' · ' .. casa.barrio) or ''))
    ventana.rol:setText(casa.rol == 'dueno' and 'ERES EL DUEÑO' or 'ERES SUBINQUILINO')
    for _, id in ipairs(PESTANAS) do
        ventana.pestanas[id]:setChecked(id == actual)
        c[id]:setVisible(id == actual)
    end
    ventana.pestanas.invitados:setText('Invitados (' .. #listas.i.e .. ')')
    ventana.pestanas.dentro:setText('Dentro (' .. #dentro .. ')')
    pintarResumen()
    pintarLista(c.invitados, 'i', listas.i, 'Invitados',
        'Pueden entrar en la casa. El dueño y los subinquilinos los cambian. Para pasar, la puerta tiene que estar abierta para ellos (pestaña Puertas).',
        'Nadie todavía. Añade a alguien por su nombre o a todo tu gremio.')
    pintarLista(c.subinquilinos, 's', listas.s, 'Subinquilinos',
        listas.s.editable and 'Pueden entrar, abrir todas las puertas, cambiar los invitados y echar a los invitados.'
            or 'Solo el dueño cambia los subinquilinos.',
        'Nadie todavía.')
    pintarPuertas()
    pintarDentro()
end

-- -- Opcodes --------------------------------------------------------------------------------------------------------
local function onOpcode(buffer)
    local c, resto = buffer:match('^(%a)|?(.*)$')
    if c == 'N' then
        casa, sinCasa, puertas, dentro = nil, resto, {}, {}
        listas.i.e, listas.s.e = {}, {}
        pintar()
    elseif c == 'C' then
        local a = partir(resto, '^')
        local nueva = tonumber(a[1])
        casa = { id = nueva, nombre = a[2] or '', ciudad = a[3] or '', barrio = a[4] or '', alquiler = a[5] or '0',
            pagado = a[6] or '', impago = a[7] or '', portador = a[8] or '', rol = a[9] or 'dueno', gremio = a[10] or '',
            max = tonumber(a[11]) or 30 }
        sinCasa = nil
        nuevasPuertas = {}
    elseif c == 'L' then
        local cual, editable, resto2 = resto:match('^(%a)%^(%d)%^?(.*)$')
        if cual and listas[cual] then
            listas[cual] = { editable = editable == '1', e = entradas(resto2) }
        end
    elseif c == 'P' then
        local a = partir(resto, '^')
        local x, y, z = (a[3] or ''):match('^(%d+),(%d+),(%d+)$')
        local d = { id = tonumber(a[1]), etiqueta = a[2] or '?', x = tonumber(x) or 0, y = tonumber(y) or 0, z = tonumber(z) or 0,
            modo = a[4] or 'cerrada', editable = a[5] == '1', e = entradas(a[6]) }
        if nuevasPuertas then nuevasPuertas[#nuevasPuertas + 1] = d end
    elseif c == 'Y' then
        dentro = {}
        for _, x in ipairs(partir(resto, '~')) do
            local nombre, nivel, rol = x:match('^(.-)%*(%d+)%*(%a+)$')
            if nombre then dentro[#dentro + 1] = { nombre = nombre, nivel = tonumber(nivel), rol = rol } end
        end
        if not nuevasPuertas then pintar() end -- «W» suelto
    elseif c == 'F' then
        puertas = nuevasPuertas or puertas
        nuevasPuertas = nil
        pintar()
    elseif c == 'A' then
        estadoTexto(resto, '#DC6B6B')
    elseif c == 'O' then
        estadoTexto(resto, '#7BC47F')
        if ventana then ventana.contenido.resumen.confirmar:hide() end
    end
end

-- -- Acciones de la ventana -----------------------------------------------------------------------------------------
local function programarRefresco()
    if refrescoEv then removeEvent(refrescoEv) refrescoEv = nil end
    if ventana and ventana:isVisible() and actual == 'dentro' then
        refrescoEv = scheduleEvent(function()
            refrescoEv = nil
            enviar('W|')
            programarRefresco()
        end, 3000)
    end
end

function pestana(id)
    actual = id
    if ventana then ventana.contenido.resumen.confirmar:hide() end
    pintar()
    if id == 'dentro' then enviar('W|') end
    programarRefresco()
end

function modoPuerta(modo)
    if puertaSel then enviar('M|' .. puertaSel .. '^' .. modo) end
end

function pedirDejar(si)
    if not ventana then return end
    local r = ventana.contenido.resumen
    r.confirmar:setVisible(si)
    pintarResumen()
end

function dejar()
    if casa then enviar('X|' .. casa.id) end
    if ventana then ventana.contenido.resumen.confirmar:hide() end
end

function abrir(pestanaInicial)
    if not ventana or not g_game.isOnline() then return end
    if pestanaInicial then actual = pestanaInicial end
    ventana.contenido.resumen.confirmar:hide()
    ventana:show()
    ventana:raise()
    ventana:focus()
    pintar()
    enviar('H|')
    programarRefresco()
end

function cerrar()
    if ventana then ventana:hide() end
    if refrescoEv then removeEvent(refrescoEv) refrescoEv = nil end
end

function toggle()
    if ventana and ventana:isVisible() then cerrar() else abrir() end
end

-- -- Botón del micromenú y clic derecho en la puerta ---------------------------------------------------------------
local function ponerBoton(intentos)
    botonEv = nil
    if boton and not boton:isDestroyed() then return end
    local micro = rootWidget:recursiveGetChildById('micromenu')
    local mas = micro and micro:getChildById('hud_mas')
    if not micro or not mas then
        if (intentos or 0) < 20 then botonEv = scheduleEvent(function() ponerBoton((intentos or 0) + 1) end, 500) end
        return
    end
    boton = g_ui.createWidget('BotonMicro')
    boton:setId('hud_casa')
    boton:setIcon('/game_casa/icono')
    boton:setTooltip('Mi casa')
    boton:setSize(mas:getSize())
    boton.onClick = function() toggle() end
    micro:insertChild(micro:getChildIndex(mas), boton)
end

local function esPuertaMia(thing)
    if not thing or not thing.isItem or not thing:isItem() then return false end
    local pos = thing:getPosition()
    if not pos then return false end
    for _, d in ipairs(puertas) do
        if d.x == pos.x and d.y == pos.y and d.z == pos.z then return true end
    end
    return false
end

local function condicionMenu(menuPosition, lookThing, useThing, creatureThing)
    return casa ~= nil and (esPuertaMia(useThing) or esPuertaMia(lookThing))
end

function casaController:onInit()
    g_ui.importStyle('/game_viaje/valdren')
    g_ui.importStyle('casa')
    ventana = g_ui.createWidget('CasaVentana', rootWidget)
    ventana:hide()
    ProtocolGame.registerExtendedOpcode(OPCODE, function(protocol, opcode, buffer) onOpcode(buffer) end)
    if modules.game_interface and modules.game_interface.addMenuHook then
        modules.game_interface.addMenuHook('casa', 'Gestionar casa', function(menuPosition, lookThing, useThing)
            for _, t in ipairs({ useThing, lookThing }) do
                if esPuertaMia(t) then
                    local pos = t:getPosition()
                    for _, d in ipairs(puertas) do
                        if d.x == pos.x and d.y == pos.y and d.z == pos.z then puertaSel = d.id end
                    end
                    break
                end
            end
            abrir('puertas')
        end, condicionMenu)
    end
    if g_game.isOnline() then casaController:onGameStart() end
end

function casaController:onGameStart()
    ponerBoton(0)
    -- las puertas de tu casa, para el clic derecho
    scheduleEvent(function() if g_game.isOnline() then enviar('H|') end end, 2500)
end

function casaController:onGameEnd()
    cerrar()
    casa, sinCasa, puertas, dentro = nil, nil, {}, {}
    listas = { i = { editable = false, e = {} }, s = { editable = false, e = {} } }
end

function casaController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if modules.game_interface and modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('casa')
    end
    for _, ev in ipairs({ refrescoEv, borrarEv, botonEv }) do removeEvent(ev) end
    refrescoEv, borrarEv, botonEv = nil, nil, nil
    if boton and not boton:isDestroyed() then boton:destroy() end
    if ventana then ventana:destroy() end
    boton, ventana = nil, nil
end

--- Para el arnés de pruebas
function depurar()
    return ('casa=%s rol=%s inv=%d sub=%d puertas=%d dentro=%d pestana=%s'):format(casa and casa.id or '-', casa and casa.rol or '-',
        #listas.i.e, #listas.s.e, #puertas, #dentro, actual)
end
