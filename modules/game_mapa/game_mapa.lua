-- OT-MMO: mapa del juego (M), estilo WoW con toque propio. El terreno es el minimapa del cliente, ya con el mundo entero
-- (data/mapa-mundo.otmm, tools/map-editor/scripts/generar_minimapa.mts); encima van los lugares que manda el servidor
-- (server/scripts/mapa.lua, opcode 113 «L|[…]»), los rótulos de cada zona, las marcas de misión de game_misiones
-- («!» / «?» sobre el lugar del NPC) y tu posición.
-- 23-oct: objetivos de misión encima de los lugares (antes quedaban debajo del ícono del NPC), grupo «Misiones» en la
-- lista (clic = marcar la ruta y centrar), zoom de -2 a 3 con botones + y - que se apagan en el límite, rueda a un paso
-- por gesto (game_minimap.ruedaConPausa) y el zoom se recuerda entre sesiones.
-- 27-oct (atlas): las 10 regiones (REGIONES: rótulo en el mapa y la lista sigue a la región que mira la cámara) y las
-- paradas de la Liga del Puerto (server/scripts/mapa.lua las manda por jugador con «icono":"viaje"» y «viaje»: 1/0): el
-- faro de la carta de viaje (game_viaje/images/marca) encendido si la descubriste, en sombra (marca-sombra) si no. Marco
-- VALDREN (game_viaje/valdren.otui). Vault OT-MMO/mundo/viaje-rapido.md §Atlas.
local OPCODE = 113
local IMG = '/modules/game_mapa/images/'
local MARCA = { ['!'] = '/modules/game_misiones/images/marca-mision', ['?'] = '/modules/game_misiones/images/marca-entrega' }

-- Zonas: nombre por caja (x0, y0, x1, y1, z o nil = cualquiera). La primera que contiene la posición gana.
local ZONAS = {
    { 'Cloaca de Vigilia', 1460, 1360, 1530, 1455, 8 },
    { 'Cueva de los Contrabandistas', 1130, 1300, 1330, 1480, 8 },
    { 'Fortaleza del Tuerto', 1780, 1150, 1900, 1500 },
    { 'Vigilia', 1450, 1280, 1640, 1520 },
    { 'Aldea del Molino', 1330, 1280, 1450, 1520 },
    { 'Bosque del Tuerto', 1100, 1280, 1330, 1520 },
    { 'Tierras Grises', 1040, 950, 1135, 1045 }, -- el islote del portal (antes 0-1100 × 0-1150: tapaba Ardamar)
    { 'Mina de Hondahierro', 1580, 1100, 1700, 1240, 8 }, { 'Mina de Hondahierro', 1580, 1100, 1700, 1240, 9 },
    { 'Mina de Hondahierro', 1580, 1100, 1700, 1240, 10 },
    { 'Tierras Altas', 1330, 1040, 1700, 1262 },
}
-- El rótulo de una zona solo se pinta si el servidor mandó algún lugar de ella (áreas sin publicar: sin rótulo).
local ROTULOS = { { 'VIGILIA', 1548, 1372, 'Vigilia' }, { 'ALDEA DEL MOLINO', 1395, 1366, 'Aldea del Molino' }, { 'BOSQUE DEL TUERTO', 1232, 1386, 'Bosque del Tuerto' },
    { 'TIERRAS ALTAS', 1500, 1150, 'Tierras Altas' } }
-- Las 10 regiones (cajas de maps/atlas/isla.json) y el islote de las Tierras Grises. La lista de la derecha enseña los
-- lugares de la región que mira la cámara; un lugar fuera de todas las cajas va a la de centro más cercano.
local REGIONES = {
    { 'Bosque del Tuerto y Vigilia', 1136, 1300, 1640, 1520, '1-10' },
    { 'Tierras Altas', 1345, 1050, 1700, 1299, '10-20' },
    { 'Marismas de Cenagal', 1235, 1960, 1566, 2220, '20-30' },
    { 'Costa de las Campanas', 800, 1660, 1234, 2240, '30-40' },
    { 'Cicatriz de Vidrio', 1000, 2650, 1400, 3020, '40-50' },
    { 'Isla de la Raíz Antigua', 100, 2580, 560, 3030, '50-60' },
    { 'Bóvedas de Micelio', 2030, 1250, 2560, 1740, '60-70' },
    { 'Mesetas del Viento Roto', 1180, 260, 1780, 880, '70-80' },
    { 'Ruinas de Ardamar', 560, 260, 1179, 880, '80-90' },
    { 'Umbral de Brasa', 1781, 300, 2390, 880, '90-100' },
    { 'Tierras Grises', 1040, 950, 1135, 1045, '' },
}
for i = 3, 10 do -- rótulo arriba y al centro de las regiones nuevas (1 y 2 los llevan por zona): en el centro tapaba el pueblo
    local r = REGIONES[i]
    table.insert(ROTULOS, { r[1], math.floor((r[2] + r[4]) / 2), r[3] + 40, r[1], true })
end
local FARO = { [1] = '/game_viaje/images/marca', [0] = '/game_viaje/images/marca-sombra' }

mapaController = Controller:new()

local ventana, mapa = nil, nil
local lugares = {}      -- lo que mandó el servidor
local encima = {}       -- widgets sobre el mapa (lugares, rótulos, marcas)
local marcasW = {}
local ZOOM_MIN, ZOOM_MAX, ZOOM_INICIAL = -2, 3, 1
local filasMision = {}  -- filas del grupo «Misiones» de la lista
local regionLista = nil -- región cuyos lugares enseña la lista

function getMapa()
    return mapa
end

-- Región de una posición (índice en REGIONES): la caja que la contiene o la de centro más cercano.
local function regionDe(pos)
    local mejor, dist = 1, math.huge
    for i, r in ipairs(REGIONES) do
        if pos.x >= r[2] and pos.x <= r[4] and pos.y >= r[3] and pos.y <= r[5] then
            return i
        end
        local d = math.abs(pos.x - (r[2] + r[4]) / 2) + math.abs(pos.y - (r[3] + r[5]) / 2)
        if d < dist then
            mejor, dist = i, d
        end
    end
    return mejor
end

local function zonaDe(pos)
    -- dentro de una dungeon, el nombre de la copia (game_plano: plano sin niebla)
    local plano = modules.game_plano and modules.game_plano.zonaDe and modules.game_plano.zonaDe(pos)
    if plano then
        return plano
    end
    for _, z in ipairs(ZONAS) do
        if pos.x >= z[2] and pos.x <= z[4] and pos.y >= z[3] and pos.y <= z[5] and (not z[6] or z[6] == pos.z) then
            return z[1]
        end
    end
    return REGIONES[regionDe(pos)][1] -- regiones 3-10: el nombre de la región
end

local function escribiendo()
    local w = rootWidget
    while w:getFocusedChild() do
        w = w:getFocusedChild()
    end
    return w:getClassName() == 'UITextEdit' and w:isVisible()
end

-- Lo que va encima del terreno solo vale para su piso: en otro piso el ancla de posición no existe y el widget
-- caería en la esquina del mapa.
local function verPiso()
    local c = mapa:getCameraPosition() -- nil hasta la primera vez que se centra
    if not c then
        return
    end
    local z = c.z
    for _, w in ipairs(encima) do
        w:setVisible(w.pos.z == z)
    end
    ventana.piso:setText(z == 7 and 'Superficie' or z < 7 and ('Piso ' .. (7 - z) .. ' hacia arriba') or ('Bajo tierra, piso ' .. (z - 7)))
end

local function poner(w, pos)
    w.pos = pos
    mapa:centerInPosition(w, pos)
    table.insert(encima, w)
    return w
end

local function limpiar()
    for _, w in ipairs(encima) do
        w:destroy()
    end
    encima, marcasW = {}, {}
end

local function pintarMarcas()
    for _, w in ipairs(marcasW) do
        table.removevalue(encima, w)
        w:destroy()
    end
    marcasW = {}
    local marcas = modules.game_misiones and modules.game_misiones.getMarcas and modules.game_misiones.getMarcas() or {}
    for _, l in ipairs(lugares) do
        local m = l.npc ~= '' and marcas[l.npc]
        if m and MARCA[m] then
            local w = g_ui.createWidget('MapaMarca', mapa)
            w:setImageSource(MARCA[m])
            w:setMarginBottom(14) -- encima del ícono del lugar
            w:setTooltip(m == '?' and 'Puedes entregar una misión' or 'Hay una misión para ti')
            table.insert(marcasW, poner(w, { x = l.x, y = l.y, z = l.z }))
        end
    end
end

local function pintar()
    limpiar()
    local conLugar = {}
    for _, l in ipairs(lugares) do
        conLugar[zonaDe(l)] = true
        conLugar[REGIONES[regionDe(l)][1]] = true
    end
    for _, r in ipairs(ROTULOS) do
        if conLugar[r[4]] then
            local w = g_ui.createWidget('MapaRotulo', mapa)
            w:setText(r[4]) -- nombre en sentence case (guía B.3: nada de versalitas)
            poner(w, { x = r[2], y = r[3], z = 7 })
        end
    end
    for _, l in ipairs(lugares) do
        if l.icono ~= 'viaje' then
            local w = g_ui.createWidget('MapaMarca', mapa)
            w:setImageSource(IMG .. l.icono)
            w:setTooltip(l.nombre .. '\n' .. l.detalle)
            poner(w, { x = l.x, y = l.y, z = l.z })
        end
    end
    for _, l in ipairs(lugares) do -- paradas de la Liga: encima de los demás lugares
        if l.icono == 'viaje' then
            local w = g_ui.createWidget('MapaFaro', mapa)
            w:setImageSource(FARO[l.viaje == 1 and 1 or 0])
            if l.viaje ~= 1 then
                w:setOpacity(0.8) -- en sombra: se ve que está, pero no compite con las encendidas
            end
            w:setTooltip(l.nombre .. (l.viaje == 1 and '  ·  Liga del Puerto' or '  ·  sin descubrir') .. '\n' .. l.detalle)
            poner(w, { x = l.x, y = l.y, z = l.z })
        end
    end
    pintarMarcas()
    -- objetivos de misión: encima de los lugares
    if modules.game_misiones and modules.game_misiones.pintarZonas then
        modules.game_misiones.pintarZonas()
    end
    pintarLista(true)
    verPiso()
end

-- Lista de la derecha: las paradas de la Liga del Puerto (encendidas o en sombra, con cuántas llevas) y los lugares de
-- la región que mira la cámara. Se rehace al cambiar de región (forzar: al llegar la lista del servidor).
function pintarLista(forzar)
    if not ventana then
        return
    end
    local c = mapa and mapa:getCameraPosition()
    local g = c and regionDe(c) or regionDe(lugares[1] or { x = 1512, y = 1397 })
    if g == regionLista and not forzar then
        return
    end
    regionLista = g
    if c then
        ventana.zona:setText(zonaDe(c)) -- lo que mira la cámara (centrar() vuelve a poner dónde estás tú)
    end
    ventana.lista:destroyChildren()
    filasMision = {}
    local liga, vistas = {}, 0
    for _, l in ipairs(lugares) do
        if l.icono == 'viaje' then
            liga[#liga + 1] = l
            if l.viaje == 1 then vistas = vistas + 1 end
        end
    end
    local function fila(l, icono, apagada)
        local f = g_ui.createWidget(icono and 'MapaFila' or 'MapaFilaLiga', ventana.lista)
        f.icono:setImageSource(icono or FARO[apagada and 0 or 1])
        f.nombre:setText(l.nombre)
        if apagada then
            f.nombre:setColor('#9AA7AE80')
        end
        if f.dato then
            f.dato:setText(apagada and 'sin descubrir' or l.niveles or '')
        end
        f:setTooltip(l.detalle)
        f.onClick = function()
            mapa:setCameraPosition({ x = l.x, y = l.y, z = l.z })
        end
        return f
    end
    if #liga > 0 then
        local t = g_ui.createWidget('MapaZona', ventana.lista)
        t:setText(('Liga del Puerto  %d/%d'):format(vistas, #liga))
        t:setTooltip('Paradas del viaje rápido. Las que están en sombra se descubren llegando a ellas.')
        for _, l in ipairs(liga) do
            fila(l, nil, l.viaje ~= 1)
        end
    end
    local r = REGIONES[g]
    local t = g_ui.createWidget('MapaZona', ventana.lista)
    t:setText(r[6] ~= '' and (r[1] .. '  ·  ' .. r[6]) or r[1])
    local n = 0
    for _, l in ipairs(lugares) do
        if l.icono ~= 'viaje' and regionDe(l) == g then
            fila(l, IMG .. l.icono)
            n = n + 1
        end
    end
    if n == 0 then
        local v = g_ui.createWidget('MapaVacio', ventana.lista)
        v:setText('Aún no hay lugares conocidos en esta región.')
    end
    pintarMisiones()
end

-- Grupo «Misiones» al principio de la lista: una fila por misión activa con el ícono de su objetivo más cercano.
-- Clic: marca (o quita) la ruta y centra el mapa en el objetivo.
function pintarMisiones()
    if not ventana then
        return
    end
    for _, w in ipairs(filasMision) do
        if not w:isDestroyed() then
            w:destroy()
        end
    end
    filasMision = {}
    local gm = modules.game_misiones
    local activas = gm and gm.getActivas and gm.getActivas() or {}
    if #activas == 0 then
        return
    end
    local ruta = gm.getRuta()
    local titulo = g_ui.createWidget('MapaZona')
    titulo:setText('Misiones')
    titulo:setMarginTop(0)
    ventana.lista:insertChild(1, titulo)
    table.insert(filasMision, titulo)
    for i, m in ipairs(activas) do
        local d = gm.destinoDe(m)
        local fila = g_ui.createWidget('MapaFila')
        ventana.lista:insertChild(i + 1, fila)
        fila.icono:setImageSource('/modules/game_misiones/images/obj-' .. (d and d.tipo or 'llegar'))
        fila.nombre:setText(m.nombre)
        fila:setOn(m.id == ruta)
        fila.nombre:setColor(m.id == ruta and OtmmoTheme.color.accent or OtmmoTheme.color.text)
        fila:setTooltip(m.id == ruta and 'Clic: quitar la ruta' or 'Clic: marcar la ruta y centrar el mapa')
        fila.onClick = function()
            gm.setRuta(m.id)
            local destino = gm.destinoDe(m)
            if destino then
                mapa:setCameraPosition({ x = destino.x, y = destino.y, z = destino.z })
            end
        end
        table.insert(filasMision, fila)
    end
    local primeraZona = ventana.lista:getChildByIndex(#activas + 2)
    if primeraZona then
        primeraZona:setMarginTop(12)
    end
end

-- Zoom: botones + y - sobre el mapa, apagados en el límite; se guarda entre sesiones.
local function refrescarZoom()
    if not mapa then
        return
    end
    local z = mapa:getZoom()
    ventana.zoomMas:setEnabled(z < mapa:getMaxZoom())
    ventana.zoomMenos:setEnabled(z > mapa:getMinZoom())
    g_settings.set('mapaZoom', z)
end

function zoomMas()
    mapa:zoomIn()
    refrescarZoom()
end

function zoomMenos()
    mapa:zoomOut()
    refrescarZoom()
end

-- Solo con la ventana abierta: cerrada, la cámara no está puesta y setCrossPosition fallaría. Un error aquí corta la
-- cadena de onPositionChange y el minimapa de la esquina deja de seguir al jugador (pasó el 22-oct).
local function alMoverse(_, pos)
    if mapa and pos and ventana:isVisible() and mapa:getCameraPosition() then
        mapa:setCrossPosition({ x = pos.x, y = pos.y, z = pos.z })
    end
end

function centrar()
    local yo = g_game.getLocalPlayer()
    if not yo or not mapa then
        return
    end
    local pos = yo:getPosition()
    -- dentro de una dungeon, la copia entera encuadrada (game_plano); fuera, centrado en ti
    if not (modules.game_plano and modules.game_plano.encuadrar and modules.game_plano.encuadrar(mapa)) then
        mapa:setCameraPosition(pos)
    end
    mapa:setCrossPosition({ x = pos.x, y = pos.y, z = pos.z })
    ventana.zona:setText(zonaDe(pos))
end

function toggle()
    if not ventana then
        return
    end
    if ventana:isVisible() then
        ventana:hide()
        return
    end
    ventana:show()
    ventana:raise()
    ventana:focus()
    pintarMarcas()
    pintarMisiones()
    refrescarZoom()
    verPiso()
    centrar()
end

-- Solo pruebas del cliente sin servidor (fixture del cliente web): pinta una lista «L|[…]» como si llegara.
function probar(buffer)
    onOpcode(nil, OPCODE, buffer)
end

function onOpcode(protocol, opcode, buffer)
    if buffer:sub(1, 2) ~= 'L|' then
        return
    end
    local ok, datos = pcall(json.decode, buffer:sub(3))
    if ok and type(datos) == 'table' then
        lugares = datos
        pintar()
    end
end

function mapaController:onInit()
    g_ui.importStyle('/game_viaje/valdren') -- marco VALDREN (modules/game_viaje/valdren.otui)
    ventana = g_ui.displayUI('mapa')
    OtmmoVentanas.recordar(ventana, 'mapa') -- posición entre sesiones (fase 4)
    ventana:hide()
    -- en pantallas de menos de ~610 px de alto toma el alto que hay: el mapa y la lista (con scroll) se encogen
    if OtmmoVentanas.ajustarAlto then OtmmoVentanas.ajustarAlto(ventana, 'mapa', 604, 360) end
    mapa = ventana.mapa
    for _, id in ipairs({ 'floorUpButton', 'floorDownButton', 'zoomInButton', 'zoomOutButton', 'resetButton' }) do
        local b = mapa:getChildById(id)
        if b then b:hide() end
    end
    local fijarMin = mapa.setMinZoom or mapa.setMixZoom -- en C++ se enlazó con errata («setMixZoom»)
    fijarMin(mapa, ZOOM_MIN)
    mapa:setMaxZoom(ZOOM_MAX)
    local guardado = g_settings.getNumber('mapaZoom', ZOOM_INICIAL)
    if modules.game_minimap and modules.game_minimap.encajarZoom then
        modules.game_minimap.encajarZoom(mapa, guardado)
        modules.game_minimap.ruedaConPausa(mapa, refrescarZoom)
    else
        mapa:setZoom(ZOOM_INICIAL)
    end
    refrescarZoom()
    -- el ancla de los widgets no sigue al piso: al cambiar de piso (Ctrl + rueda) se esconden los de otro piso
    mapa.onCameraPositionChange = function(self, pos)
        UIMinimap.onCameraPositionChange(self, pos)
        verPiso()
        pintarLista() -- solo si la cámara pasó a otra región
    end
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    Keybind.new('Ventanas', 'Mapa', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'M' }, '')
    Keybind.bind('Ventanas', 'Mapa', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggle() end end } })
    connect(LocalPlayer, { onPositionChange = alMoverse })
end

function mapaController:onGameStart()
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, 'P')
    end
end

function mapaController:onGameEnd()
    if ventana then
        ventana:hide()
    end
end

function mapaController:onTerminate()
    disconnect(LocalPlayer, { onPositionChange = alMoverse })
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    Keybind.delete('Ventanas', 'Mapa')
    limpiar()
    if ventana then
        ventana:destroy()
    end
    ventana, mapa = nil, nil
end
