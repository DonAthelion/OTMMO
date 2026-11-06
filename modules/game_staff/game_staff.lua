-- OT-MMO: menú rápido del staff. El servidor (server/scripts/staff/staff.lua, opcode 146) dice el rango con «R|…»:
-- 2 admin (todo), 1 moderador (jugadores: ir, silenciar, expulsar, banear), 0 nada (ni botón ni tecla). El cliente solo
-- pinta: cada acción la vuelve a validar el servidor y queda en el registro del panel y en #registro-moderación.
-- Abrir: F10, el botón «Staff» del micromenú de game_hud (solo staff) o clic derecho sobre un jugador.
local OPCODE = 146
local ADMIN, MODERADOR = 2, 1

staffController = Controller:new()

local ventana = nil
local rango, invisible, dios, enIsla = 0, false, false, false
local pestana = 'jugadores'
local datos = { online = {}, recientes = {}, ahora = 0 }
local lugares = {}
local sancion = { nombre = nil, tipo = 'silenciar' }

local DURACIONES = {
    silenciar = { { '5 minutos', 5 }, { '15 minutos', 15 }, { '1 hora', 60 }, { '6 horas', 360 }, { '24 horas', 1440 }, { '7 días', 10080 } },
    banear = { { '1 hora', 1 }, { '24 horas', 24 }, { '3 días', 72 }, { '7 días', 168 }, { '30 días', 720 }, { 'Para siempre', 0 } },
}

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function limpio(s)
    return (tostring(s or ''):gsub('|', '/'))
end

local function estado(texto, bien)
    if not ventana then return end
    ventana.estado:setText(texto or '')
    ventana.estado:setColor(bien == false and '#D46A6A' or '#9AA7AE')
end

function puede()
    return rango >= MODERADOR
end

function esAdmin()
    return rango >= ADMIN
end

function abierta()
    return ventana ~= nil and ventana:isVisible()
end

local function avisarHud()
    local hud = modules.game_hud
    if hud and hud.mostrarStaff then
        hud.mostrarStaff(rango >= MODERADOR)
    end
end

-- -- Pestañas ---------------------------------------------------------------------------------------------------------
local function pintarPestanas()
    for _, id in ipairs({ 'jugadores', 'lugares', 'yo' }) do
        local b = ventana.pestanas:getChildById(id)
        if b then
            b:setVisible(id == 'jugadores' or rango >= ADMIN)
            b:setOn(id == pestana)
        end
    end
    if pestana ~= 'jugadores' and rango < ADMIN then pestana = 'jugadores' end
    ventana.pJugadores:setVisible(pestana == 'jugadores')
    ventana.pLugares:setVisible(pestana == 'lugares')
    ventana.pYo:setVisible(pestana == 'yo')
    ventana.rango:setText(rango >= ADMIN and 'Admin' or 'Moderador')
end

local function irA(id)
    pestana = id
    pintarPestanas()
    if id == 'jugadores' then enviar('J') elseif id == 'lugares' then enviar('Z') end
end

-- -- Jugadores --------------------------------------------------------------------------------------------------------
local function cerrarSancion()
    sancion.nombre = nil
    local p = ventana.pJugadores.sancion
    p:setVisible(false)
    p:setHeight(0)
end

local function pintarDuraciones()
    local p = ventana.pJugadores.sancion
    p.duracion:clearOptions()
    local lista = DURACIONES[sancion.tipo]
    p.duracion:setVisible(lista ~= nil)
    for _, d in ipairs(lista or {}) do p.duracion:addOption(d[1], d[2]) end
    for _, b in ipairs(p.tipos:getChildren()) do b:setOn(b:getId() == sancion.tipo) end
    p.aplicar:setText(({ silenciar = 'Silenciar', expulsar = 'Expulsar', banear = 'Banear' })[sancion.tipo])
end

local function abrirSancion(nombre, tipo, enLinea)
    sancion.nombre, sancion.tipo = nombre, tipo or 'silenciar'
    local p = ventana.pJugadores.sancion
    p.quien:setText('Sancionar a ' .. nombre .. (enLinea and '' or '  (desconectado: solo baneo)'))
    p.tipos.silenciar:setEnabled(enLinea)
    p.tipos.expulsar:setEnabled(enLinea)
    if not enLinea then sancion.tipo = 'banear' end
    p.motivo:setText('')
    pintarDuraciones()
    p:setHeight(104)
    p:setVisible(true)
    p.motivo:focus()
end

local function aplicarSancion()
    local p = ventana.pJugadores.sancion
    local motivo = p.motivo:getText():gsub('^%s+', ''):gsub('%s+$', '')
    if motivo == '' then
        return estado('Escribe el motivo: el jugador lo verá.', false)
    end
    local n = 0
    if DURACIONES[sancion.tipo] then n = tonumber(p.duracion:getCurrentOption().data) or 0 end
    enviar(('A|%s|%s|%d|%s'):format(sancion.tipo, limpio(sancion.nombre), n, limpio(motivo)))
    cerrarSancion()
    scheduleEvent(function() enviar('J') end, 600)
end

local function tiempoAtras(seg)
    if seg < 3600 then return ('hace %d min'):format(math.max(1, math.floor(seg / 60))) end
    return ('hace %d h'):format(math.floor(seg / 3600))
end

local function boton(fila, texto, accion, ancho)
    local b = g_ui.createWidget('StaffBoton', fila.botones)
    b:setText(texto)
    if ancho then b:setWidth(ancho) end
    b.onClick = accion
    return b
end

local function pintarJugadores()
    if not ventana then return end
    local lista = ventana.pJugadores.lista
    lista:destroyChildren()
    local filtro = ventana.pJugadores.buscar:getText():lower()
    local function pasa(n) return filtro == '' or n:lower():find(filtro, 1, true) end
    local g = g_ui.createWidget('StaffGrupo', lista)
    g:setText(('EN LÍNEA (%d)'):format(#datos.online))
    for _, j in ipairs(datos.online) do
        if pasa(j.n) then
            local f = g_ui.createWidget('StaffFila', lista)
            f.nombre:setText(j.n .. (j.r == ADMIN and '  · admin' or j.r == MODERADOR and '  · moderador' or ''))
            if j.r > 0 then f.nombre:setColor('#C7A86B') end
            local info = ('Nivel %d · %s · %s'):format(j.l, j.c ~= '' and j.c or 'sin clase', j.z ~= '' and j.z or 'sin zona')
            if j.s > 0 then info = info .. (' · silenciado %d min'):format(math.ceil(j.s / 60)) end
            f.info:setText(info)
            local yo = g_game.getLocalPlayer()
            if yo and yo:getName() ~= j.n then
                if j.r < rango then
                    if j.s > 0 then
                        boton(f, 'Hablar', function() enviar(('A|desilenciar|%s|0|'):format(limpio(j.n))) scheduleEvent(function() enviar('J') end, 600) end)
                    end
                    boton(f, 'Sancionar', function() abrirSancion(j.n, 'silenciar', true) end, 80)
                end
                if rango >= ADMIN then boton(f, 'Traer', function() enviar(('A|traer|%s|0|'):format(limpio(j.n))) end, 56) end
                boton(f, 'Ir', function() enviar(('A|ir|%s|0|'):format(limpio(j.n))) end, 44)
            end
        end
    end
    local r = g_ui.createWidget('StaffGrupo', lista)
    r:setText(('DESCONECTADOS EN LAS ÚLTIMAS 24 H (%d)'):format(#datos.recientes))
    for _, j in ipairs(datos.recientes) do
        if pasa(j.n) then
            local f = g_ui.createWidget('StaffFila', lista)
            f.nombre:setText(j.n)
            f.nombre:setColor('#9AA7AE')
            f.info:setText(('Nivel %d · %s'):format(j.l, tiempoAtras(math.max(0, datos.ahora - j.t))))
            boton(f, 'Banear', function() abrirSancion(j.n, 'banear', false) end, 70)
        end
    end
end

-- -- Lugares ----------------------------------------------------------------------------------------------------------
local function pintarLugares()
    if not ventana then return end
    local lista = ventana.pLugares.lista
    lista:destroyChildren()
    local filtro = ventana.pLugares.buscar:getText():lower()
    local grupo = nil
    for _, l in ipairs(lugares) do
        if filtro == '' or l.n:lower():find(filtro, 1, true) then
            if l.g ~= grupo then
                grupo = l.g
                g_ui.createWidget('StaffGrupo', lista):setText(grupo:upper())
            end
            local b = g_ui.createWidget('StaffLugar', lista)
            b:setText(l.n .. (l.s ~= '' and ('   ·   ' .. l.s) or ''))
            b.onClick = function() enviar('T|' .. l.i) end
        end
    end
end

-- -- Yo ---------------------------------------------------------------------------------------------------------------
local function pintarYo()
    if not ventana then return end
    local m = ventana.pYo.modos
    m.invisible:setOn(invisible)
    m.dios:setOn(dios)
    ventana.pYo.isla:setText(enIsla and 'Volver de la isla' or 'Ir a la isla')
end

-- -- Servidor ---------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    local tipo = buffer:sub(1, 1)
    if tipo == 'R' then
        local r, i, d, e = buffer:match('^R|(%d+)|(%d+)|(%d+)|(%d+)')
        rango, invisible, dios, enIsla = tonumber(r) or 0, i == '1', d == '1', e == '1'
        avisarHud()
        if rango < MODERADOR then
            if ventana then ventana:hide() end
            return
        end
        pintarPestanas()
        pintarYo()
    elseif tipo == 'J' then
        local ok, d = pcall(json.decode, buffer:sub(3))
        if ok and d then datos = d pintarJugadores() end
    elseif tipo == 'Z' then
        local ok, d = pcall(json.decode, buffer:sub(3))
        if ok and d then lugares = d pintarLugares() end
    elseif tipo == 'M' then
        estado(buffer:sub(5), buffer:sub(3, 3) == '1')
    elseif tipo == 'V' then
        local admin = modules.game_admin
        local abrir = { articulos = 'toggleArticulos', personaje = 'togglePersonaje', talentos = 'toggleTalentos', hechizos = 'toggleHechizos' }
        local f = admin and admin[abrir[buffer:sub(3)] or '']
        if f then f() end
    end
end

function toggle()
    if not ventana or rango < MODERADOR then
        return
    end
    if ventana:isVisible() then
        return ventana:hide()
    end
    ventana:show()
    ventana:raise()
    ventana:focus()
    irA(pestana)
end

-- -- Clic derecho sobre un jugador ------------------------------------------------------------------------------------
local function sobreJugador(_, _, _, creature)
    local yo = g_game.getLocalPlayer()
    return rango >= MODERADOR and creature ~= nil and creature:isPlayer() and yo ~= nil and creature:getId() ~= yo:getId()
end

local function abrirCon(nombre, tipo)
    if not ventana:isVisible() then toggle() end
    irA('jugadores')
    abrirSancion(nombre, tipo, true)
end

local function engancharMenu()
    local gi = modules.game_interface
    if not gi or not gi.addMenuHook then return end
    gi.addMenuHook('otmmo-staff', 'Staff: silenciar', function(_, _, _, c) abrirCon(c:getName(), 'silenciar') end, sobreJugador)
    gi.addMenuHook('otmmo-staff', 'Staff: expulsar', function(_, _, _, c) abrirCon(c:getName(), 'expulsar') end, sobreJugador)
    gi.addMenuHook('otmmo-staff', 'Staff: banear', function(_, _, _, c) abrirCon(c:getName(), 'banear') end, sobreJugador)
    gi.addMenuHook('otmmo-staff', 'Staff: traer aquí', function(_, _, _, c) enviar(('A|traer|%s|0|'):format(limpio(c:getName()))) end,
        function(...) return rango >= ADMIN and sobreJugador(...) end)
end

-- -- Ciclo de vida ----------------------------------------------------------------------------------------------------
function staffController:onInit()
    g_ui.importStyle('/game_viaje/valdren')
    ventana = g_ui.displayUI('staff')
    OtmmoVentanas.recordar(ventana, 'staff')
    ventana:hide()
    for _, t in ipairs({ { 'jugadores', 'Jugadores' }, { 'lugares', 'Lugares' }, { 'yo', 'Yo' } }) do
        local b = g_ui.createWidget('StaffTab', ventana.pestanas)
        b:setId(t[1])
        b:setText(t[2])
        b.onClick = function() irA(t[1]) end
    end
    local pj = ventana.pJugadores
    pj.buscar.onTextChange = pintarJugadores
    pj.actualizar.onClick = function() enviar('J') end
    for _, t in ipairs({ { 'silenciar', 'Silenciar' }, { 'expulsar', 'Expulsar' }, { 'banear', 'Banear' } }) do
        local b = g_ui.createWidget('StaffOpcion', pj.sancion.tipos)
        b:setId(t[1])
        b:setText(t[2])
        b.onClick = function() sancion.tipo = t[1] pintarDuraciones() end
    end
    pj.sancion.aplicar.onClick = aplicarSancion
    pj.sancion.cancelar.onClick = cerrarSancion
    pj.sancion.motivo.onEnter = aplicarSancion
    ventana.pLugares.buscar.onTextChange = pintarLugares
    local yo = ventana.pYo
    for _, t in ipairs({ { 'invisible', 'Invisible' }, { 'dios', 'Dios' } }) do
        local b = g_ui.createWidget('StaffOpcion', yo.modos)
        b:setId(t[1])
        b:setText(t[2])
        b.onClick = function() enviar('Y|' .. t[1]) end
    end
    yo.isla.onClick = function() enviar('Y|isla') end
    for _, t in ipairs({ { 'articulos', 'Artículos', 'toggleArticulos' }, { 'personaje', 'Nivel y skills', 'togglePersonaje' },
        { 'talentos', 'Talentos', 'toggleTalentos' }, { 'hechizos', 'Hechizos', 'toggleHechizos' } }) do
        local b = g_ui.createWidget('StaffOpcion', yo.accesos)
        b:setWidth(112)
        b:setText(t[2])
        b.onClick = function()
            local f = modules.game_admin and modules.game_admin[t[3]]
            if f then f() end
        end
    end
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    Keybind.new('Staff', 'Menú rápido del staff', 'F10', '')
    Keybind.bind('Staff', 'Menú rápido del staff', { { type = KEY_DOWN, callback = toggle } })
    engancharMenu()
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function staffController:onGameStart()
    rango, invisible, dios, enIsla = 0, false, false, false
    avisarHud()
    scheduleEvent(function() enviar('P') end, 1200)
end

function staffController:onGameEnd()
    rango = 0
    if ventana then ventana:hide() end
    avisarHud()
end

function staffController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    Keybind.delete('Staff', 'Menú rápido del staff')
    local gi = modules.game_interface
    if gi and gi.removeMenuHook then gi.removeMenuHook('otmmo-staff') end
    if ventana then ventana:destroy() end
    ventana = nil
end
