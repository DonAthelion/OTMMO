-- OT-MMO: misiones estilo WoW. Solo dibuja y pide: el servidor (server/scripts/misiones/misiones.lua) decide qué
-- misión ofrece cada NPC, cuenta el progreso y da las recompensas. Opcode extendido 111 (JSON):
--   «E|{activas, marcas}»  estado: misiones en curso y marcas por NPC («!» tiene misión, «?» puedes entregar)
--   «V|{…}»                abre la ventana de una misión (modo ofrecer, progreso o entregar) · «M|texto» aviso
--   El cliente envía «P» (pedir estado), «A|id» (aceptar), «C|id» (completar) y «X|id» (abandonar).
-- Las marcas las pone este cliente sobre los NPC que ve: el estado es de cada jugador, así que no sirven los íconos de
-- criatura del servidor, que ven todos.
local OPCODE = 111
local IMAGEN = { ['!'] = '/modules/game_misiones/images/marca-mision', ['?'] = '/modules/game_misiones/images/marca-entrega' }
-- Tokens (corelib/ui/theme.lua); rareza con los colores comunes de gamelib/items.lua (los mismos del tooltip).
local T = OtmmoTheme.color
local ORO, APAGADO, CENIZA = T.accent, T.text2, T.border
local CAL = (ItemsDatabase and ItemsDatabase.calidadColor) or {}
local CALIDAD = { [1] = { 'Poco común', CAL['1'] or T.ok }, [2] = { 'Rara', CAL['2'] or T.mana }, [3] = { 'Épica', CAL['3'] or T.accent } }
local MAX_SEGUIDAS = 4
-- Dificultad por nivel, como WoW (misiones.lua: colorDe). Gris = da menos experiencia.
local DIFICULTAD = { gris = T.text2, verde = T.ok, amarillo = T.xp, naranja = T.warn, rojo = T.errorText }

misionesController = Controller:new()

local ventana, diario, seguimiento = nil, nil, nil
local activas, marcas = {}, {}
local abierta, elegida = nil, nil
local premioElegido = nil -- n de la recompensa a elegir marcada en la ventana
local plegado = false
local ciclo, cicloPos = nil, nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

-- Para game_hud (contador del botón de misiones): cuántas están listas para entregar.
function getListas()
    local n = 0
    for _, m in ipairs(activas) do
        if m.completa then
            n = n + 1
        end
    end
    return n
end

-- Para game_mapa: marcas por NPC («!» / «?»)
function getMarcas()
    return marcas
end

local function porId(id)
    for _, m in ipairs(activas) do
        if m.id == id then
            return m
        end
    end
end

-- Marcas sobre los NPC ------------------------------------------------------------------------------------------------
-- Widgets de interfaz sobre el mapa (como el rótulo de crítico de game_impacto), no efectos adjuntos: un efecto
-- pegado a la criatura lo tapa el muro de la casilla de arriba (Hermana Lys, junto al muro del templo).
local capas = {} -- [idCriatura] = widget con la imagen de la marca

local function quitarCapa(id)
    if capas[id] then
        capas[id]:destroy()
        capas[id] = nil
    end
end

-- Cada segundo: qué NPC a la vista llevan marca y cuál.
local function pintarMarcas()
    local yo = g_game.getLocalPlayer()
    local mapa = modules.game_interface.getMapPanel()
    if not yo or not mapa then
        return
    end
    local vistos = {}
    for _, c in ipairs(g_map.getSpectators(yo:getPosition(), false)) do
        local quiere = c:isNpc() and marcas[c:getName()]
        if quiere and IMAGEN[quiere] then
            local id = c:getId()
            vistos[id] = true
            local w = capas[id]
            if not w then
                w = g_ui.createWidget('UIWidget', mapa)
                w:setPhantom(true)
                capas[id] = w
            end
            if w.simbolo ~= quiere then
                w:setImageSource(IMAGEN[quiere])
                w.simbolo = quiere
            end
        end
    end
    for id in pairs(capas) do
        if not vistos[id] then
            quitarCapa(id)
        end
    end
end

-- Cada 40 ms: encima del nombre del NPC, al tamaño de la casilla y con un balanceo lento (se ve de reojo).
local function colocarMarcas()
    local mapa = modules.game_interface.getMapPanel()
    if not mapa then
        return
    end
    local vaiven = math.sin(g_clock.millis() / 380) * 2
    for id, w in pairs(capas) do
        local c = g_map.getCreatureById(id)
        local r = c and mapa:getTileRect(c:getPosition())
        if r and r.width > 0 then
            local ancho = math.floor(r.width * 0.3) -- era 0.6: el usuario la vio muy grande (22-oct)
            local alto = math.floor(ancho * 1.6)
            w:resize(ancho, alto)
            w:setPosition({ x = r.x + math.floor((r.width - ancho) / 2) - math.floor(r.width / 4),
                            y = r.y - alto - math.floor(r.width * 0.5) + math.floor(vaiven) })
            w:show()
        else
            w:hide()
        end
    end
end

-- L no debe abrir el diario mientras se escribe en otra caja (ventana de NPC, terminal), como I/B en game_hud.
local function escribiendo()
    local w = rootWidget
    while w:getFocusedChild() do
        w = w:getFocusedChild()
    end
    return w:getClassName() == 'UITextEdit' and w:isVisible()
end

-- Objetivos (ventana y diario) ------------------------------------------------------------------------------------------
local function pintarObjetivos(panel, objetivos, conProgreso)
    panel:destroyChildren()
    for _, o in ipairs(objetivos) do
        local w = g_ui.createWidget('MiObjetivo', panel)
        local hecho = conProgreso and o.actual >= o.total
        w.texto:setText(o.texto)
        if o.total > 1 then
            w.cuenta:setText(conProgreso and (o.actual .. '/' .. o.total) or tostring(o.total))
        end
        w.casilla:setBackgroundColor(hecho and ORO or '#00000000')
        w.casilla:setBorderColor(hecho and ORO or CENIZA)
        w.texto:setColor(hecho and APAGADO or T.text)
        w.cuenta:setColor(hecho and ORO or APAGADO)
    end
end

local function meta(d)
    return (d.cadena ~= '' and (d.cadena .. '  \183  ') or '') .. d.zona
end

-- Ventana de misión ----------------------------------------------------------------------------------------------------
function abrirVentana(d)
    abierta = d
    ventana:setText(d.npc)
    ventana.meta:setText(meta(d) .. (d.nivel and ('  \183  nivel ' .. d.nivel) or '') .. (d.repetible == 'diaria' and '  \183  diaria' or ''))
    ventana.nombre:setText(d.nombre)
    ventana.nombre:setColor(DIFICULTAD[d.color] or T.text)
    ventana.texto:setText(d.texto)
    pintarObjetivos(ventana.objetivos, d.objetivos, d.modo ~= 'ofrecer')
    local r = d.recompensa
    local partes = {}
    if r.exp > 0 then table.insert(partes, r.exp .. ' de experiencia') end
    if r.oro > 0 then table.insert(partes, r.oro .. ' de oro') end
    ventana.exp:setText(table.concat(partes, '  \183  '))
    ventana.premios:destroyChildren()
    for _, o in ipairs(r.objetos) do
        local w = g_ui.createWidget('MiPremio', ventana.premios)
        w.marco.item:setItemId(o.id)
        if o.n > 1 then
            w.marco.item:setItemCount(o.n)
        end
        local c = CALIDAD[o.calidad or 0]
        w.nombre:setText((o.n > 1 and (o.n .. ' \215 ') or '') .. o.nombre .. (c and ('\n' .. c[1]) or ''))
        if c then
            w.marco:setBorderColor(c[2])
        end
    end
    -- a elegir (como WoW): se marca una con clic; solo al entregar hace falta haber elegido
    premioElegido = nil
    local opciones = r.elegir or {}
    if #opciones > 0 then
        local t = g_ui.createWidget('GameSection', ventana.premios)
        t:setText(d.modo == 'entregar' and 'Elige una' or 'Podr\225s elegir una')
        local marcos = {}
        for _, o in ipairs(opciones) do
            local w = g_ui.createWidget('MiPremio', ventana.premios)
            w.marco.item:setItemId(o.id)
            local c = CALIDAD[o.calidad or 0]
            w.nombre:setText(o.nombre .. (c and ('\n' .. c[1]) or ''))
            local borde = c and c[2] or CENIZA
            w.marco:setBorderColor(borde)
            table.insert(marcos, { w = w, borde = borde })
            if d.modo == 'entregar' then
                w:setPhantom(false) -- Panel y sus hijos dejan pasar el clic por defecto
                w.marco:setPhantom(true)
                w.nombre:setPhantom(true)
                w.onClick = function()
                    premioElegido = o.n
                    for _, mk in ipairs(marcos) do
                        mk.w.marco:setBorderWidth(mk.w == w and 2 or 1)
                        mk.w.marco:setBorderColor(mk.w == w and ORO or mk.borde)
                        mk.w:setBackgroundColor(mk.w == w and T.surface or '#00000000')
                    end
                end
            end
        end
    end
    local hayPremio = #partes > 0 or #r.objetos > 0 or #opciones > 0
    ventana.tRecompensa:setVisible(hayPremio)
    ventana.exp:setVisible(hayPremio)
    if d.modo == 'ofrecer' then
        ventana.principal:setText('Aceptar')
        ventana.secundario:setText('Rechazar')
        ventana.secundario:show()
    elseif d.modo == 'entregar' then
        ventana.principal:setText('Completar')
        ventana.secundario:setText('M\225s tarde')
        ventana.secundario:show()
    else
        ventana.principal:setText('Entendido')
        ventana.secundario:hide()
    end
    ventana:show()
    ventana:raise()
    ventana:focus()
    -- la altura sigue al contenido: el texto y los premios varían mucho entre misiones
    scheduleEvent(function()
        if not ventana or not ventana:isVisible() then return end
        local abajo = (hayPremio and ventana.premios or ventana.objetivos)
        local fin = abajo:getY() + abajo:getHeight() - ventana:getY()
        ventana:setHeight(math.max(300, fin + 26 + 22 + ventana:getPaddingBottom()))
    end, 50)
    scheduleEvent(function() -- el diálogo del NPC se abre justo después del saludo
        if ventana and ventana:isVisible() then ventana:raise() end
    end, 150)
end

function cerrarVentana()
    abierta = nil
    if ventana then
        ventana:hide()
    end
end

function principal()
    if abierta and abierta.modo == 'ofrecer' then
        enviar('A|' .. abierta.id)
    elseif abierta and abierta.modo == 'entregar' then
        if #(abierta.recompensa.elegir or {}) > 0 then
            if not premioElegido then
                modules.game_textmessage.displayFailureMessage('Elige una recompensa.')
                return
            end
            enviar('C|' .. abierta.id .. '|' .. premioElegido)
        else
            enviar('C|' .. abierta.id)
        end
    end
    cerrarVentana()
end

-- Diario (L) -----------------------------------------------------------------------------------------------------------
local function pintarDiario()
    diario.lista:destroyChildren()
    local hay = #activas > 0
    diario.vacio:setVisible(not hay)
    diario.detalle:setVisible(hay)
    diario.separador:setVisible(hay)
    if not hay then
        diario.vacio:setText('No llevas misiones. Busca a quien tenga un \171!\187 dorado sobre la cabeza.')
        return
    end
    if not porId(elegida) then
        elegida = activas[1].id
    end
    for _, m in ipairs(activas) do
        local f = g_ui.createWidget('MiFila', diario.lista)
        f.nombre:setText(m.nombre)
        f.nombre:setColor(DIFICULTAD[m.color] or T.text)
        f.meta:setText(m.completa and ('Lista: entrega ' .. m.recibe) or m.zona)
        f.meta:setColor(m.completa and ORO or APAGADO)
        f:setChecked(m.id == elegida)
        f.onClick = function()
            elegida = m.id
            pintarDiario()
        end
    end
    local m = porId(elegida)
    local det = diario.detalle
    det.meta:setText(meta(m))
    det.nombre:setText(m.nombre)
    det.texto:setText(m.texto)
    pintarObjetivos(det.objetivos, m.objetivos, true)
    det.entrega:setText('Se entrega ' .. m.recibe .. '.')
    det.entrega:setColor(m.completa and ORO or APAGADO)
end

function toggleDiario()
    if not diario then
        return
    end
    if diario:isVisible() then
        return diario:hide()
    end
    pintarDiario()
    diario:show()
    diario:raise()
    diario:focus()
end

function abandonar()
    if elegida then
        enviar('X|' .. elegida)
    end
end

-- Seguimiento en pantalla ----------------------------------------------------------------------------------------------
local function pintarSeguimiento()
    for _, c in ipairs(seguimiento:getChildren()) do
        if c:getId() ~= 'titulo' then
            c:destroy()
        end
    end
    seguimiento:setVisible(#activas > 0)
    seguimiento.titulo:setText(plegado and ('Misiones (' .. #activas .. ')') or 'Misiones')
    if plegado then
        return
    end
    for i, m in ipairs(activas) do
        if i > MAX_SEGUIDAS then
            break
        end
        local n = g_ui.createWidget('MiSegNombre', seguimiento)
        n:setText(m.nombre)
        n:setColor(m.completa and ORO or T.text)
        if m.completa then
            local l = g_ui.createWidget('MiSegLinea', seguimiento)
            l:setText('Entrega ' .. m.recibe)
            l:setColor(ORO)
        else
            for _, o in ipairs(m.objetivos) do
                if o.actual < o.total then
                    local l = g_ui.createWidget('MiSegLinea', seguimiento)
                    l:setText(o.total > 1 and (o.actual .. '/' .. o.total .. '  ' .. o.texto) or o.texto)
                end
            end
        end
    end
end

function plegar()
    plegado = not plegado
    g_settings.set('misionesPlegado', plegado)
    pintarSeguimiento()
end

-- Opcode -----------------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
    if tipo == 'M' then
        return modules.game_textmessage.displayStatusMessage(resto)
    end
    local ok, d = pcall(json.decode, resto)
    if not ok or type(d) ~= 'table' then
        return g_logger.error('[misiones] datos ilegibles: ' .. tostring(d))
    end
    if tipo == 'E' then
        activas, marcas = d.activas or {}, d.marcas or {}
        pintarSeguimiento()
        if diario:isVisible() then
            pintarDiario()
        end
        pintarMarcas()
        pintarZonas()
    elseif tipo == 'V' then
        abrirVentana(d)
    end
end

-- Marcas de objetivos en el minimapa de la esquina y en el mapa (M), como WoW: círculo dorado donde se caza o se
-- recoge y un ícono para hablar, llegar o entregar. El servidor manda «donde» en cada misión activa
-- (server/scripts/misiones/misiones.lua: dondeDe). Íconos: arte/iconos-objetivos/build.py.
local IMG_OBJ = '/modules/game_misiones/images/'
local zonas = {} -- { w, mm, z, r, tam }
local cicloZonas = nil
local TIPO = { caza = 'Cazar', recoger = 'Recoger', llegar = 'Ir a', hablar = 'Hablar', entregar = 'Entregar' }

local function minimapas()
    local l = {}
    local esquina = rootWidget:recursiveGetChildById('mainmappanel')
    local m1 = esquina and esquina:recursiveGetChildById('minimap')
    if m1 then
        table.insert(l, m1)
    end
    local ventanaMapa = rootWidget:recursiveGetChildById('ventanaMapa')
    local m2 = ventanaMapa and ventanaMapa:getChildById('mapa')
    if m2 then
        table.insert(l, m2)
    end
    return l
end

local function quitarZonas()
    for _, z in ipairs(zonas) do
        z.w:destroy()
    end
    zonas = {}
end

local function ajustarZonas()
    for _, z in ipairs(zonas) do
        local cam = z.mm:getCameraPosition()
        local ver = cam ~= nil and cam.z == z.z
        if ver and z.redondo then
            -- minimapa de la esquina: es redondo; lo que cae fuera del círculo no se dibuja
            local a, b = z.mm:getRect(), z.w:getRect()
            local dx = (b.x + b.width / 2) - (a.x + a.width / 2)
            local dy = (b.y + b.height / 2) - (a.y + a.height / 2)
            ver = dx * dx + dy * dy <= (a.width / 2) * (a.width / 2)
        end
        z.w:setVisible(ver)
        if ver and z.r > 0 then
            local px = math.max(16, math.floor((2 * z.r + 1) * z.mm:getScale()))
            if z.tam ~= px then
                z.tam = px
                z.w:setSize({ width = px, height = px })
            end
        end
    end
end

function pintarZonas()
    quitarZonas()
    for k, mm in ipairs(minimapas()) do
        mm:setClipping(true) -- lo que se sale del recuadro del minimapa no se dibuja
        local redondo = k == 1 and mm:getParent():getParent():getId() == 'mainmappanel'
        for _, m in ipairs(activas) do
            for _, d in ipairs(m.donde or {}) do
                local pos = { x = d.x, y = d.y, z = d.z }
                if d.r > 0 then
                    local area = g_ui.createWidget('UIWidget')
                    area:setImageSource(IMG_OBJ .. 'zona')
                    area:setPhantom(true)
                    mm:insertChild(1, area) -- debajo de cruces, banderas y lugares
                    mm:centerInPosition(area, pos)
                    table.insert(zonas, { w = area, mm = mm, z = d.z, r = d.r, redondo = redondo })
                end
                local icono = g_ui.createWidget('UIWidget', mm)
                icono:setImageSource(IMG_OBJ .. 'obj-' .. d.tipo)
                icono:setSize({ width = 13, height = 13 })
                icono:setTooltip((TIPO[d.tipo] or '') .. ': ' .. m.nombre)
                mm:centerInPosition(icono, pos)
                table.insert(zonas, { w = icono, mm = mm, z = d.z, r = 0, redondo = redondo })
            end
        end
    end
    ajustarZonas()
end

-- Para probar sin servidor: modules.game_misiones.probar('E', '<json>')
function probar(tipo, texto)
    onOpcode(nil, OPCODE, tipo .. '|' .. texto)
end

function misionesController:onInit()
    g_ui.importStyle('estilos')
    ventana = g_ui.displayUI('ventana')
    OtmmoVentanas.recordar(ventana, 'mision') -- posición entre sesiones (fase 4)
    -- a la izquierda, como el marco de misión de WoW: el diálogo del NPC (centro) sigue a la vista
    ventana:breakAnchors()
    ventana:addAnchor(AnchorTop, 'parent', AnchorTop)
    ventana:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    ventana:setMarginTop(90)
    ventana:setMarginLeft(24)
    ventana:hide()
    diario = g_ui.displayUI('diario')
    OtmmoVentanas.recordar(diario, 'diario') -- posición entre sesiones (fase 4)
    diario:hide()
    seguimiento = g_ui.loadUI('seguimiento', modules.game_interface.getRootPanel())
    -- a la izquierda de la columna derecha (minimapa, aljaba, bolsas): encima de ella tapaba esas ventanas (22-oct)
    seguimiento:addAnchor(AnchorTop, 'parent', AnchorTop)
    seguimiento:addAnchor(AnchorRight, 'gameRightExtraPanel', AnchorLeft)
    seguimiento:setMarginTop(8)
    seguimiento:setMarginRight(10)
    seguimiento:hide()
    plegado = g_settings.getBoolean('misionesPlegado', false)
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    Keybind.new('Ventanas', 'Misiones', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'L' }, '')
    Keybind.bind('Ventanas', 'Misiones', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggleDiario() end end } })
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function misionesController:onGameStart()
    if ciclo then
        removeEvent(ciclo)
        removeEvent(cicloPos)
    end
    ciclo = cycleEvent(pintarMarcas, 1000)
    cicloPos = cycleEvent(colocarMarcas, 40)
    if cicloZonas then
        removeEvent(cicloZonas)
    end
    cicloZonas = cycleEvent(ajustarZonas, 400) -- piso y zoom de cada minimapa
    enviar('P')
end

function misionesController:onGameEnd()
    if ciclo then
        removeEvent(ciclo)
        removeEvent(cicloPos)
        ciclo, cicloPos = nil, nil
    end
    for id in pairs(capas) do
        quitarCapa(id)
    end
    if cicloZonas then
        removeEvent(cicloZonas)
        cicloZonas = nil
    end
    quitarZonas()
    activas, marcas = {}, {}
    cerrarVentana()
    if diario then diario:hide() end
    if seguimiento then seguimiento:hide() end
end

function misionesController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    Keybind.delete('Ventanas', 'Misiones')
    for _, w in ipairs({ ventana, diario, seguimiento }) do
        if w then w:destroy() end
    end
    ventana, diario, seguimiento = nil, nil, nil
end
