-- OT-MMO: logros con títulos (Y), aviso al conseguir uno y perfil del jugador al mirarlo. Solo pinta: el servidor
-- (server/scripts/logros/logros.lua, opcode 118) decide qué se consigue y qué enseña cada perfil.
--   «L|{lista,puntos,titulo,titulos,equipo}» estado · «G|{nombre,puntos,titulo}» conseguido · «F|{…}» perfil
--   cliente: «P» pedir · «T|id» título · «E|0/1» mostrar equipo · «V|nombre» ver perfil de alguien
local OPCODE = 118
local CATEGORIAS = { 'Todos', 'Progreso', 'Misiones', 'Jefes', 'Grupo', 'Exploración', 'Oficios', 'Monturas' }
-- Colores de calidad: los mismos que en todo el cliente (gamelib/items.lua).
local function colorCalidad(c) return ItemsDatabase and ItemsDatabase.calidadColor and ItemsDatabase.calidadColor[tostring(c)] end

logrosController = Controller:new()

local ventana, aviso, perfil = nil, nil, nil
local estado = { lista = {}, puntos = 0, titulos = {}, titulo = '', equipo = false }
local categoria = 'Todos'
local colaAvisos, avisando = {}, false
local pintando = false -- evita reenviar al servidor lo que acaba de llegar

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function escribiendo()
    local w = rootWidget
    while w:getFocusedChild() do
        w = w:getFocusedChild()
    end
    return w:getClassName() == 'UITextEdit' and w:isVisible()
end

local function fecha(t)
    return os.date('%d/%m/%Y', t)
end

-- Ventana de logros ----------------------------------------------------------------------------------------------------
local function pintarLista()
    if not ventana then
        return
    end
    ventana.lista:destroyChildren()
    for _, l in ipairs(estado.lista) do
        if categoria == 'Todos' or l.cat == categoria then
            local f = g_ui.createWidget('LgFila', ventana.lista)
            local hecho = l.fecha > 0
            f.medalla:setText(tostring(l.puntos))
            f.nombre:setText(l.nombre .. (l.titulo ~= '' and ('   \183  título «' .. l.titulo .. '»') or ''))
            f.texto:setText(l.texto)
            if hecho then
                f.medalla:setColor(OtmmoTheme.color.accent)
                f.medalla:setBorderColor(OtmmoTheme.color.accent)
                f.nombre:setColor(OtmmoTheme.color.text)
                f.texto:setColor(OtmmoTheme.color.text2)
                f.derecha:setText(fecha(l.fecha))
            elseif l.meta then
                f.derecha:setText(l.progreso .. ' / ' .. l.meta)
                f.barra:show()
                f.barra.fill:setWidth(math.max(1, math.floor(108 * l.progreso / l.meta)))
            end
        end
    end
end

local function pintarVentana()
    if not ventana then
        return
    end
    pintando = true
    local n = 0
    for _, l in ipairs(estado.lista) do
        if l.fecha > 0 then n = n + 1 end
    end
    ventana.puntos:setText(estado.puntos .. ' puntos')
    ventana.resumen:setText(n .. ' de ' .. #estado.lista .. ' logros')
    ventana.titulo:clearOptions()
    ventana.titulo:addOption('Sin título', '')
    local elegido = 'Sin título'
    for _, t in ipairs(estado.titulos) do
        ventana.titulo:addOption(t.titulo, t.id)
        if t.id == estado.titulo then elegido = t.titulo end
    end
    ventana.titulo:setCurrentOption(elegido, true)
    ventana.mostrarEquipo:setChecked(estado.equipo)
    pintarLista()
    pintando = false
end

local function crearPestanas()
    ventana.pestanas:destroyChildren()
    for _, c in ipairs(CATEGORIAS) do
        local p = g_ui.createWidget('GameTab', ventana.pestanas)
        p:setText(c)
        p:setChecked(c == categoria)
        p.onClick = function()
            categoria = c
            for _, o in ipairs(ventana.pestanas:getChildren()) do
                o:setChecked(o:getText() == c)
            end
            pintarLista()
        end
    end
end

function toggle()
    if not ventana then
        return
    end
    if ventana:isVisible() then
        return ventana:hide()
    end
    pintarVentana()
    ventana:show()
    ventana:raise()
    ventana:focus()
    enviar('P')
end

-- Aviso: uno detrás de otro, 5 s cada uno ----------------------------------------------------------------------------
local function siguienteAviso()
    if avisando or #colaAvisos == 0 or not aviso then
        return
    end
    avisando = true
    local d = table.remove(colaAvisos, 1)
    aviso.medalla:setText(tostring(d.puntos))
    aviso.nombre:setText(d.nombre)
    aviso.titulo:setText(d.titulo ~= '' and ('Título nuevo: «' .. d.titulo .. '»') or d.texto)
    aviso:setOpacity(0)
    aviso:show()
    aviso:raise()
    local t0 = g_clock.millis()
    local ev
    ev = cycleEvent(function()
        local dt = g_clock.millis() - t0
        local a = dt < 300 and dt / 300 or dt > 4600 and math.max(0, 1 - (dt - 4600) / 400) or 1
        aviso:setOpacity(a)
        if dt >= 5000 then
            removeEvent(ev)
            aviso:hide()
            avisando = false
            siguienteAviso()
        end
    end, 30)
end

-- Perfil -------------------------------------------------------------------------------------------------------------
-- 14-nov: ventana con el marco de Talentos/Monturas (perfil.otui). Cabecera (retrato girando, nombre, título, nivel y
-- clase, gremio), franja de cifras y abajo el equipo como muñeco por ranura y los últimos logros. Todo sale del paquete
-- «F»: el equipo trae «slot» = posición en SLOTS del servidor (1 cabeza ... 10 munición).
local RANURAS = { -- slot del servidor: rótulo y silueta de game_inventory (data/images/inventory/inventory_*)
    [1] = { 'Cabeza', 'head' }, [2] = { 'Collar', 'neck' }, [3] = { 'Mochila', 'back' }, [4] = { 'Torso', 'torso' },
    [5] = { 'Mano izquierda', 'right_hand' }, [6] = { 'Arma', 'left_hand' }, [7] = { 'Piernas', 'legs' },
    [8] = { 'Pies', 'feet' }, [9] = { 'Anillo', 'finger' }, [10] = { 'Munición', 'hip' },
}
-- Muñeco de 3 x 4 como el Personaje de siempre (game_inventory); false = hueco
local MUNECO = { 2, 1, 3, 6, 4, 5, 9, 7, 10, false, 8, false }
local CALIDAD = { [1] = 'Poco común', [2] = 'Rara', [3] = 'Épica', [4] = 'Legendaria' }
local giro, giroDir = nil, 2

local function caber(w, s, ancho) -- recorta con «...» lo que no cabe en el ancho dado
    w:setText(s)
    if w:getTextSize().width <= ancho then return end
    while #s > 1 and w:getTextSize().width > ancho do
        s = s:sub(1, -2)
        w:setText(s .. '...')
    end
    w:setTooltip(nil)
end

local function pararGiro()
    if giro then removeEvent(giro) end
    giro = nil
end

local function girar()
    giro = nil
    if not perfil or not perfil:isVisible() then return end
    giroDir = (giroDir + 1) % 4 -- norte, este, sur, oeste: da la vuelta entera
    perfil.retrato.criatura:setDirection(giroDir)
    giro = scheduleEvent(girar, giroDir == 2 and 4000 or 1500) -- de frente se queda un poco más
end

local function escPerfil()
    if perfil and perfil:isVisible() then
        cerrarPerfil()
        return true
    end
end

function cerrarPerfil()
    pararGiro()
    if perfil and perfil:isVisible() then
        g_keyboard.unbindKeyDown('Escape', escPerfil, rootWidget)
        perfil:hide()
    end
end

local function cifra(w, valor, etiqueta, tip)
    w.valor:setText(valor)
    w.etiqueta:setText(etiqueta)
    w:setTooltip(tip)
end

local function pintarEquipo(d)
    perfil.equipo:destroyChildren()
    local puestos = {}
    for _, it in ipairs(d.equipo or {}) do puestos[it.slot] = it end
    for _, slot in ipairs(MUNECO) do
        if not slot then
            g_ui.createWidget('UIWidget', perfil.equipo):setPhantom(true)
        else
            local r, it = RANURAS[slot], puestos[slot]
            local c = g_ui.createWidget('LgRanura', perfil.equipo)
            if it then
                c.item:setItemId(it.id)
                local q = tonumber(it.calidad) or 0
                c:setTooltip(it.nombre .. '\n' .. r[1] .. (CALIDAD[q] and ('  \183  ' .. CALIDAD[q]) or ''))
                if colorCalidad(q) then c:setBorderColor(colorCalidad(q)) end
            else
                c.silueta:setImageSource('/images/inventory/inventory_' .. r[2])
                c:setTooltip(r[1] .. ': vacía')
            end
        end
    end
end

local function pintarLogros(d)
    perfil.logros:destroyChildren()
    local hay = #d.logros > 0
    perfil.logros:setVisible(hay)
    perfil.vacio:setVisible(not hay)
    if not hay then
        perfil.vacio.texto:setText(d.propio and 'Todavía no tienes logros.' or 'Todavía no tiene logros.')
        perfil.vacio.pista:setText(d.propio and 'Abre Logros (Y) para ver cómo conseguirlos.'
            or 'Aparecerán aquí a medida que los consiga.')
        return
    end
    for _, l in ipairs(d.logros) do
        local f = g_ui.createWidget('LgLogroPerfil', perfil.logros)
        f.medalla:setText(tostring(l.puntos))
        f.fecha:setText(fecha(l.fecha))
        caber(f.nombre, l.nombre, 176)
        caber(f.texto, l.texto, 248)
        f:setTooltip(l.nombre .. '\n' .. l.texto .. '\n' .. l.puntos .. ' puntos  \183  ' .. fecha(l.fecha))
    end
end

local function abrirPerfil(d)
    if not perfil then
        return
    end
    perfil.cartela.titulo:setText(d.propio and 'Tu perfil' or 'Perfil')
    perfil.nombre:setText(d.nombre)
    perfil.tituloLogro:setText(d.titulo ~= '' and ('\171' .. d.titulo .. '\187') or '')
    perfil.tituloLogro:setVisible(d.titulo ~= '')
    -- sin título, la línea de nivel sube a su sitio: la cabecera no deja huecos
    perfil.linea:setMarginTop(d.titulo ~= '' and 8 or -12)
    perfil.linea:setText('Nivel ' .. d.nivel .. '  \183  ' .. d.clase .. (d.rama ~= '' and ('  \183  ' .. d.rama) or ''))
    local gremio = d.gremio or ''
    perfil.gremio:setText(gremio ~= '' and ('Gremio: ' .. gremio) or 'Sin gremio')
    local a = d.atuendo or {}
    pararGiro()
    giroDir = 2
    perfil.retrato.criatura:setOutfit({ type = a[1], head = a[2], body = a[3], legs = a[4], feet = a[5], addons = a[6], mount = 0 })
    perfil.retrato.criatura:setDirection(giroDir)

    -- cifras: la puntuación de equipo solo llega si muestra su equipo (opcode 141)
    if d.puntuacion then
        cifra(perfil.cEquipo, tostring(d.puntuacion), 'Puntuación de equipo', 'Suma de lo que lleva puesto')
    else
        cifra(perfil.cEquipo, '-', 'Puntuación de equipo', 'Oculta: no muestra su equipo')
    end
    cifra(perfil.cPuntos, tostring(d.puntos), 'Puntos de logro', nil)
    cifra(perfil.cLogros, d.total .. ' / ' .. d.de, 'Logros conseguidos', nil)
    perfil.cLogros.barra:show()
    perfil.cLogros.barra.fill:setWidth(d.de > 0 and math.floor(150 * d.total / d.de) or 0)

    perfil.equipo:setVisible(d.mostrar)
    perfil.oculto:setVisible(not d.mostrar)
    if d.mostrar then pintarEquipo(d) else perfil.equipo:destroyChildren() end
    -- en el propio: si los demás lo ven o no (la casilla «Mostrar mi equipo» de la ventana de logros)
    perfil.visibilidad:setVisible(d.propio)
    perfil.visibilidad:setText(estado.equipo and 'Visible para los demás' or 'Solo lo ves tú')
    perfil.visibilidad:setTooltip('Se cambia en Logros (Y): «Mostrar mi equipo»')
    pintarLogros(d)

    if not perfil:isVisible() then
        g_keyboard.bindKeyDown('Escape', escPerfil, rootWidget)
    end
    perfil:show()
    perfil:raise()
    giro = scheduleEvent(girar, 4000)
end

function verPerfil(nombre)
    enviar('V|' .. (nombre or ''))
end

-- Titulos bajo el nombre (OT-MMO): al aparecer un jugador se pide «Q|id,id» y el servidor contesta «N|id|titulo|gremio».
-- Se pinta con Creature:setText; el motor (creature.cpp) lo dibuja ENCIMA del nombre, como el título de FFXIV: arriba el
-- gremio entre \139 \155 y, pegado al nombre, el título entre «». Un solo color por texto: oro si hay título,
-- oro atenuado si solo hay gremio.
local COLOR_TITULO, COLOR_GREMIO = '#C7A86B', '#9C8657'
local pidiendo, pendientes = false, {}

local function pedirTitulos()
    pidiendo = false
    local ids = {}
    for id in pairs(pendientes) do ids[#ids + 1] = id end
    pendientes = {}
    if #ids > 0 and g_game.isOnline() then
        enviar('Q|' .. table.concat(ids, ','))
    end
end

local function alAparecer(creature)
    if not creature:isPlayer() then return end
    pendientes[creature:getId()] = true
    if not pidiendo then
        pidiendo = true
        scheduleEvent(pedirTitulos, 250)
    end
end

local function pintarTitulo(buffer)
    local id, titulo, gremio = buffer:match('^N|(%d+)|([^|]*)|(.*)$')
    local c = id and g_map.getCreatureById(tonumber(id))
    if not c then return end
    local lineas = {}
    if gremio ~= '' then lineas[#lineas + 1] = '\139' .. gremio .. '\155' end
    if titulo ~= '' then lineas[#lineas + 1] = '\171' .. titulo .. '\187' end
    if #lineas == 0 then
        c:clearText()
    else
        c:setText(table.concat(lineas, '\n'), titulo ~= '' and COLOR_TITULO or COLOR_GREMIO)
    end
end

local function onOpcode(protocol, opcode, buffer)
    local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
    if tipo == 'N' then
        pintarTitulo(buffer)
        return
    end
    local ok, d = pcall(json.decode, resto)
    if not ok or type(d) ~= 'table' then
        return
    end
    if tipo == 'L' then
        estado = d
        if ventana and ventana:isVisible() then pintarVentana() end
    elseif tipo == 'G' then
        table.insert(colaAvisos, d)
        siguienteAviso()
    elseif tipo == 'F' then
        abrirPerfil(d)
    end
end

-- Para probar sin servidor: modules.game_logros.probar('L', '<json>')
function probar(tipo, texto)
    onOpcode(nil, OPCODE, tipo .. '|' .. texto)
end

function logrosController:onInit()
    g_ui.importStyle('estilos')
    ventana = g_ui.displayUI('logros')
    OtmmoVentanas.recordar(ventana, 'logros') -- posición entre sesiones (fase 4)
    ventana:hide()
    crearPestanas()
    ventana.titulo.onOptionChange = function(widget, texto, valor)
        if not pintando then enviar('T|' .. (valor or '')) end
    end
    ventana.mostrarEquipo.onCheckChange = function(widget, checked)
        if not pintando then enviar('E|' .. (checked and '1' or '0')) end
    end
    aviso = g_ui.loadUI('aviso', modules.game_interface.getRootPanel())
    aviso:addAnchor(AnchorTop, 'parent', AnchorTop)
    aviso:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    aviso:setMarginTop(70)
    aviso:hide()
    g_ui.importStyle('perfil')
    perfil = g_ui.createWidget('VentanaPerfil', rootWidget)
    perfil:hide()
    OtmmoVentanas.moverCon(perfil, perfil.cartela, 'perfil') -- se arrastra por la cartela; posición entre sesiones
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    connect(Creature, { onAppear = alAparecer })
    Keybind.new('Ventanas', 'Logros', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'Y' }, '')
    Keybind.bind('Ventanas', 'Logros', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggle() end end } })
    if modules.game_interface.addMenuHook then
        modules.game_interface.addMenuHook('logros', 'Ver perfil', function(menuPosition, lookThing, useThing, creatureThing)
            verPerfil(creatureThing:getName())
        end, function(menuPosition, lookThing, useThing, creatureThing)
            return creatureThing and creatureThing:isPlayer()
        end)
    end
end

function logrosController:onGameStart()
    enviar('P')
end

function logrosController:onGameEnd()
    if ventana then ventana:hide() end
    cerrarPerfil()
    colaAvisos = {}
end

function logrosController:onTerminate()
    cerrarPerfil()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(Creature, { onAppear = alAparecer })
    Keybind.delete('Ventanas', 'Logros')
    if modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('logros', 'Ver perfil')
    end
    for _, w in ipairs({ ventana, aviso, perfil }) do
        if w then w:destroy() end
    end
    ventana, aviso, perfil = nil, nil, nil
end
