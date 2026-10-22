-- OT-MMO: HUD de la esquina derecha.
-- · Minimapa redondo (UIMinimap:setCircular, cambio en C++) con un aro dorado fino; solo eso queda fijo arriba.
-- · Ventana de Personaje (I): reutiliza el panel de equipo de game_inventory (se reubica dentro), con nivel,
--   clase, vida, maná y capacidad. La C ya es la diagonal sureste al caminar con WASD, por eso es la I.
-- · Bolsa unificada (B): una cuadrícula con todas las casillas de la mochila de la espalda y de las bolsas
--   que lleva dentro. Es solo presentación sobre los contenedores abiertos del protocolo de Tibia (cada
--   casilla tiene su posición real, así arrastrar, usar y equipar van al servidor como siempre); las
--   ventanas normales de esas mochilas se ocultan.
-- · Micromenú abajo a la derecha con una fila de botones-icono.
hudController = Controller:new()

local CLASES = { [1] = 'Guardián', [2] = 'Cazador', [3] = 'Hechicero', [4] = 'Druida', [6] = 'Brujo' } -- vocación del cliente
local ORO = { [3031] = 1, [3035] = 100, [3043] = 10000 }
local MAX_BOLSAS = 6

local personaje, bolsas, micromenu, aro = nil, nil, nil, nil
local nuestros = {} -- [containerId] = Container: contenedores que muestra la bolsa unificada
local pendientes = {} -- ids de objeto (bolsas) que pedimos abrir y aún no llegan
local abiertasPorBolsa = {} -- [x:y:z de la casilla] = true: sub-bolsas ya pedidas
local refrescoProgramado = nil
local todos = {} -- [containerId] = Container: todo lo abierto (para adoptar la mochila abierta al entrar)
local botones = {}


-- Micromenú -------------------------------------------------------------------------------------

local function aviso(texto)
    modules.game_textmessage.displayStatusMessage(texto)
end

-- Íconos = objetos reales de Tibia (pedido del usuario: «que parezcan más Tibia»), enmarcados en oro.
local BOTONES = {
    { 'personaje', 'Personaje (I)', 3357, function() togglePersonaje() end },          -- plate armor
    { 'bolsas', 'Bolsas (B)', 2854, function() toggleBolsas() end },                  -- backpack
    { 'hechizos', 'Hechizos (P)', 3059, function() modules.game_libro.toggle() end }, -- spellbook
    { 'talentos', 'Talentos (N)', 12549, function() modules.game_talentos.toggle() end }, -- rama con hojas
    { 'logros', 'Logros (Y)', 9206, function() modules.game_logros.toggle() end },     -- champion's cup
    { 'misiones', 'Misiones (L)', 2837, function() modules.game_misiones.toggleDiario() end }, -- libro pardo con marcador
    { 'enemigos', 'Enemigos (Ctrl+B)', 3114, function() modules.game_battle.toggle() end }, -- skull
    { 'grupo', 'Grupo', 3011, function() toggleGrupo() end },                         -- crown
    { 'buscador', 'Buscar grupo (O)', 3076, function() modules.game_buscador.toggle() end }, -- crystal ball
    { 'amigos', 'Amigos (Ctrl+P)', 6538, function() modules.game_viplist.toggle() end }, -- valentine's card
    { 'oficios', 'Oficios', 3460, function() g_game.talk('!oficios') end },           -- hammer
    { 'contratos', 'Contratos', 639, function() aviso('Los contratos se aceptan en el tablón del Campamento; el seguimiento sale arriba al centro.') end }, -- scroll
    { 'mapa', 'Mapa (M)', 5090, function() modules.game_mapa.toggle() end },            -- treasure map
    { 'opciones', 'Opciones', 8775, function() modules.client_options.toggle() end }, -- gear wheel
    { 'salir', 'Salir', 1949, function() modules.game_interface.tryLogout(true) end }, -- magic forcefield (portal)
}

local function ventanaEnemigos()
    return rootWidget:recursiveGetChildById('battleWindow')
end

local function marcar(id, on)
    if botones[id] then
        botones[id]:setOn(on)
    end
end

function toggleGrupo()
    local g = modules.game_grupo and modules.game_grupo.grupoController
    local ui = g and g.ui
    local player = g_game.getLocalPlayer()
    if not player or player:getShield() == ShieldNone then
        aviso('No estás en un grupo: Ctrl + clic derecho sobre un jugador, «Invitar al grupo».')
        return
    end
    if ui then
        ui:setVisible(not ui:isVisible())
        marcar('grupo', ui:isVisible())
    end
end

-- El borde oro de un botón = su ventana está abierta (estado real, mirando la ventana).
function refrescarEstados()
    local vip = modules.game_viplist and modules.game_viplist.vipWindow
    marcar('amigos', vip and vip:isVisible() or false)
    local bw = ventanaEnemigos()
    marcar('enemigos', bw and bw:isVisible() or false)
    -- se recuerda si Enemigos y Amigos quedaron abiertas
    g_settings.setNode('game_hud', { enemigos = bw and bw:isVisible() or false, amigos = vip and vip:isVisible() or false })
    local sp = modules.game_spelllist and modules.game_spelllist.spelllistWindow
    marcar('hechizos', sp and sp:isVisible() or false)
    marcar('personaje', personaje and personaje:isVisible() or false)
    marcar('bolsas', bolsas and bolsas:isVisible() or false)
end

-- Personaje -------------------------------------------------------------------------------------

local function refrescarPersonaje()
    local p = g_game.getLocalPlayer()
    if not personaje or not p or not personaje:isVisible() then
        return
    end
    personaje.nombre:setText(p:getName())
    personaje.clase:setText(string.format('Nivel %d · %s', p:getLevel(), CLASES[p:getVocation()] or 'Aventurero'))
    personaje.vida:setText(string.format('Vida  %d / %d', p:getHealth(), p:getMaxHealth()))
    personaje.mana:setText(string.format('Maná  %d / %d', p:getMana(), p:getMaxMana()))
end

local function montarEquipo()
    local ic = modules.game_inventory and modules.game_inventory.inventoryController
    local inv = ic and ic.ui
    if not inv or not personaje or inv:getParent() == personaje.equipo then
        return
    end
    inv:setParent(personaje.equipo)
    inv:breakAnchors()
    inv:addAnchor(AnchorTop, 'parent', AnchorTop)
    inv:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    inv:setWidth(176)
    inv:setDraggable(false)
    inv:setImageSource('')
    inv:setBackgroundColor('#0e0d0b80')
    inv:setBorderWidth(1)
    inv:setBorderColor('#2a2620')
    if inv.onPanel and inv.onPanel.changeSize then inv.onPanel.changeSize:hide() end
    inv:show()
end

function togglePersonaje()
    if not personaje then return end
    if personaje:isVisible() then
        personaje:hide()
    else
        montarEquipo()
        personaje:show()
        personaje:raise()
        refrescarPersonaje()
    end
    marcar('personaje', personaje:isVisible())
end

-- Bolsa unificada -------------------------------------------------------------------------------

local function contenedores()
    local lista = {}
    for _, c in pairs(nuestros) do -- guardamos los objetos: g_game.getContainers() no llega bien a Lua
        lista[#lista + 1] = c
    end
    table.sort(lista, function(a, b) return a:getId() < b:getId() end)
    return lista
end

local function claveDe(pos)
    return pos and string.format('%d:%d:%d', pos.x, pos.y, pos.z) or ''
end

-- Abre las bolsas que hay dentro de las nuestras (una vez cada una).
local function abrirSubBolsas()
    local total = #contenedores()
    for _, c in ipairs(contenedores()) do
        for _, it in ipairs(c:getItems()) do
            if total >= MAX_BOLSAS then return end
            if it:isContainer() then
                local k = claveDe(it:getPosition())
                if not abiertasPorBolsa[k] then
                    abiertasPorBolsa[k] = true
                    pendientes[#pendientes + 1] = it:getId()
                    g_game.open(it, nil)
                    total = total + 1
                end
            end
        end
    end
end

local function pintarBolsas()
    refrescoProgramado = nil
    if not bolsas or not bolsas:isVisible() then return end
    local panel = bolsas.casillas
    panel:destroyChildren()
    local usadas, total, oro = 0, 0, 0
    local lista = contenedores()
    for _, c in ipairs(lista) do
        for slot = 0, c:getCapacity() - 1 do
            local it = c:getItem(slot)
            local w = g_ui.createWidget('CasillaBolsa', panel)
            w:setItem(it)
            ItemsDatabase.setCalidad(w, it) -- marco de color de la calidad (gamelib/items.lua)
            w.position = c:getSlotPosition(slot)
            total = total + 1
            if it then
                usadas = usadas + 1
                oro = oro + (ORO[it:getId()] or 0) * it:getCount()
                if it:isContainer() then
                    -- ya se muestra su contenido aquí: el clic derecho no la abre encima de la mochila
                    w.onMouseRelease = function(self, pos, boton)
                        if boton == MouseRightButton then return true end
                        return UIItem.onMouseRelease(self, pos, boton)
                    end
                    w:setBorderWidth(1)
                    w:setBorderColor('#6b5230')
                end
            else
                w:setOpacity(0.55)
            end
        end
    end
    local filas = math.max(1, math.ceil(total / 8))
    panel:setHeight(filas * 36)
    bolsas.vacio:setVisible(#lista == 0)
    bolsas.vacio:setText('No llevas mochila: equipa una en la espalda (ventana Personaje, I).')
    bolsas.oro:setText(string.format('Oro  %d', oro))
    bolsas.cuenta:setText(string.format('%d / %d', usadas, total))
    bolsas:setHeight(32 + (#lista == 0 and 44 or filas * 36) + 30)
    if not bolsas.movida then -- pegada encima del micromenú mientras el jugador no la arrastre
        bolsas:breakAnchors()
        bolsas:addAnchor(AnchorBottom, 'micromenu', AnchorTop)
        bolsas:addAnchor(AnchorRight, 'parent', AnchorRight)
        bolsas:setMarginBottom(6)
        bolsas:setMarginRight(10)
    end
end

local function programarPintado()
    if not refrescoProgramado then
        refrescoProgramado = scheduleEvent(pintarBolsas, 30)
    end
end

function toggleBolsas()
    if not bolsas then return end
    if bolsas:isVisible() then
        bolsas:hide()
        marcar('bolsas', false)
        return
    end
    bolsas:show()
    bolsas:raise()
    marcar('bolsas', true)
    if #contenedores() == 0 then
        local p = g_game.getLocalPlayer()
        local espalda = p and p:getInventoryItem(InventorySlotBack)
        -- el servidor puede haberla abierto ya al entrar (antes de que el equipo estuviera cargado)
        for id, c in pairs(todos) do
            local it = c:getContainerItem()
            local raiz = not c:hasParent()
            if raiz and (not espalda or not it or it:getId() == espalda:getId()) then
                nuestros[id] = c
                if c.window then c.window:hide() end
            end
        end
        if #contenedores() > 0 then
            abrirSubBolsas()
        elseif espalda and espalda:isContainer() and next(todos) == nil then -- abrir una ya abierta la cerraría
            pendientes[#pendientes + 1] = espalda:getId()
            g_game.open(espalda, nil)
        end
    else
        abrirSubBolsas()
    end
    pintarBolsas()
end

local function esperado(container)
    local it = container:getContainerItem()
    local id = it and it:getId()
    for i, pid in ipairs(pendientes) do
        if pid == id then
            table.remove(pendientes, i)
            return true
        end
    end
    -- la mochila de la espalda abierta a mano (clic derecho en el equipo) también es nuestra
    local p = g_game.getLocalPlayer()
    local espalda = p and p:getInventoryItem(InventorySlotBack)
    return not container:hasParent() and espalda and id == espalda:getId() and next(nuestros) == nil
end

local function onOpen(container, previous)
    todos[container:getId()] = container
    -- el servidor reabre la misma mochila al cambiar su contenido (open con previous = la vieja): sigue siendo nuestra
    local eraNuestra = previous and nuestros[previous:getId()] ~= nil
    if eraNuestra then
        nuestros[previous:getId()] = nil
    end
    if not eraNuestra and not esperado(container) then return end
    nuestros[container:getId()] = container
    scheduleEvent(function()
        if container.window then container.window:hide() end
    end, 1)
    if bolsas and not bolsas:isVisible() then
        bolsas:show()
        marcar('bolsas', true)
    end
    abrirSubBolsas()
    programarPintado()
end

local function onClose(container)
    if todos[container:getId()] == container then
        todos[container:getId()] = nil
    end
    -- el cierre de la versión vieja llega DESPUÉS de abrir la nueva con el mismo id: no tocar la nueva
    if nuestros[container:getId()] == container then
        nuestros[container:getId()] = nil
        abiertasPorBolsa = {}
        programarPintado()
    end
end

local function onCambio(container)
    if nuestros[container:getId()] then
        if container.window and container.window:isVisible() then container.window:hide() end
        programarPintado()
    end
end

-- Minimapa redondo ------------------------------------------------------------------------------

local function montarMinimapa()
    local mc = modules.game_minimap and modules.game_minimap.mapController
    local ui = mc and mc.ui
    if not ui then return end
    ui.panelHeight = 176
    ui:setHeight(176)
    local borde = ui.minimapBorder
    borde:setImageSource('')
    borde:breakAnchors()
    borde:addAnchor(AnchorTop, 'parent', AnchorTop)
    borde:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    borde:setMarginTop(6)
    borde:setSize({ width = 164, height = 164 })
    borde.minimap:setMargin(5)
    borde.minimap:setCircular(true)
    if not aro then
        aro = g_ui.createWidget('UIWidget', borde)
        aro:fill('parent')
        aro:setImageSource('/images/game/hud/aro-minimapa')
        aro:setPhantom(true)
    end
    -- lo de Tibia alrededor (capas, rosa de los vientos) se queda oculto; zoom y pisos con la rueda/botones
    for _, id in ipairs({ 'layersPanel', 'rosePanel', 'fullMap' }) do
        if ui[id] then ui[id]:hide() end
    end
    for _, id in ipairs({ 'zoomIn', 'zoomOut' }) do
        local b = ui[id]
        if b then
            b:breakAnchors()
            b:addAnchor(AnchorBottom, 'minimapBorder', AnchorBottom)
            if id == 'zoomIn' then
                b:addAnchor(AnchorRight, 'minimapBorder', AnchorRight)
                b:setMarginRight(6)
            else
                b:addAnchor(AnchorLeft, 'minimapBorder', AnchorLeft)
                b:setMarginLeft(6)
            end
            b:setMarginBottom(2)
            b:setOpacity(0.6)
        end
    end
end

-- Arranque --------------------------------------------------------------------------------------

-- Las ventanas solo se arrastran desde el título: así arrastrar una casilla mueve el objeto, no la ventana.
local function soloTitulo(w)
    -- la ventana no es arrastrable: el arrastre de una casilla es del objeto. Se mueve solo desde el título.
    w:setDraggable(false)
    local agarre = nil
    w.onMousePress = function(self, pos, boton)
        if boton == MouseLeftButton and pos.y < self:getY() + 28 then
            local x, y = self:getX(), self:getY()
            self:breakAnchors()
            self:setPosition({ x = x, y = y })
            agarre = { x = pos.x - self:getX(), y = pos.y - self:getY() }
            return true
        end
        return false
    end
    w.onMouseMove = function(self, pos)
        if agarre then
            self:setPosition({ x = pos.x - agarre.x, y = pos.y - agarre.y })
            self:bindRectToParent()
            self.movida = true
            return true
        end
        return false
    end
    w.onMouseRelease = function()
        local habia = agarre ~= nil
        agarre = nil
        return habia
    end
end

local function montar()
    -- el panel de botones de Tibia (VIP, habilidades...) lo sustituye el micromenú
    local oc = modules.game_mainpanel and modules.game_mainpanel.optionsController
    if oc and oc.ui then
        oc.ui:hide()
    end
    montarMinimapa()
    montarEquipo()
    if modules.game_mainpanel then modules.game_mainpanel.reloadMainPanelSizes() end
    -- La barra superior de Tibia (iconos repetidos con el micromenú) se oculta: el mapa gana esa franja.
    if modules.client_topmenu then modules.client_topmenu.hide() end
    -- Barra de acciones: una sola fila de 10; las flechas para pasar de página de Tibia sobran.
    local raiz = modules.game_interface.getRootPanel()
    local function ocultarFlechas(w)
        for _, h in ipairs(w:getChildren()) do
            local id = h:getId()
            if id == 'prevPanel' or id == 'nextPanel' then
                h:setWidth(0)
                h:hide()
            else
                ocultarFlechas(h)
            end
        end
    end
    ocultarFlechas(raiz)
    -- Enemigos y Amigos ya no están fijas en el panel derecho: solo se abren desde el micromenú
    local guardado = g_settings.getNode('game_hud') or {}
    local bw = ventanaEnemigos()
    if bw and bw:isVisible() ~= (guardado.enemigos == true) then modules.game_battle.toggle() end
    local vip = modules.game_viplist and modules.game_viplist.vipWindow
    if vip and vip:isVisible() ~= (guardado.amigos == true) then modules.game_viplist.toggle() end
    refrescarEstados()
end

function hudController:onInit()
    g_ui.importStyle('hud')
    connect(Container, { onOpen = onOpen, onClose = onClose, onSizeChange = onCambio, onUpdateItem = onCambio,
                         onAddItem = onCambio, onRemoveItem = onCambio })
    Keybind.new('Ventanas', 'Personaje', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'I' }, '')
    -- I/B no deben abrir ventanas mientras se escribe en otra caja (p. ej. la ventana de NPC, que no activa el chat)
    local function escribiendo()
        local w = rootWidget
        while w:getFocusedChild() do w = w:getFocusedChild() end
        return w:getClassName() == 'UITextEdit' and w:isVisible()
    end
    Keybind.bind('Ventanas', 'Personaje', { { type = KEY_DOWN, callback = function() if not escribiendo() then togglePersonaje() end end } })
    Keybind.new('Ventanas', 'Bolsas', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'B' }, '')
    Keybind.bind('Ventanas', 'Bolsas', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggleBolsas() end end } })
end

function hudController:onTerminate()
    disconnect(Container, { onOpen = onOpen, onClose = onClose, onSizeChange = onCambio, onUpdateItem = onCambio,
                            onAddItem = onCambio, onRemoveItem = onCambio })
    Keybind.delete('Ventanas', 'Personaje')
    Keybind.delete('Ventanas', 'Bolsas')
    for _, w in ipairs({ personaje, bolsas, micromenu }) do
        if w then w:destroy() end
    end
end

function hudController:onGameStart()
    local raiz = modules.game_interface.getRootPanel()
    if not personaje then
        personaje = g_ui.createWidget('VentanaPersonaje', raiz)
        personaje.cerrar.onClick = togglePersonaje
        personaje:hide()
        bolsas = g_ui.createWidget('VentanaBolsas', raiz)
        bolsas.cerrar.onClick = toggleBolsas
        bolsas:hide()
        soloTitulo(personaje)
        soloTitulo(bolsas)
        micromenu = g_ui.createWidget('Micromenu', raiz)
        micromenu:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        micromenu:addAnchor(AnchorRight, 'parent', AnchorRight)
        micromenu:setMarginBottom(8)
        micromenu:setMarginRight(10)
        for i, b in ipairs(BOTONES) do
            local w = g_ui.createWidget('BotonMicro', micromenu)
            w:setId('micro_' .. b[1])
            w.icono:setItemId(b[3])
            w:setTooltip(b[2])
            w.onClick = function()
                b[4]()
                scheduleEvent(refrescarEstados, 100)
            end
            botones[b[1]] = w
        end
    end
    -- colocar las ventanas: personaje a la derecha bajo el minimapa, bolsas sobre el micromenú
    personaje:breakAnchors()
    personaje:addAnchor(AnchorTop, 'parent', AnchorTop)
    personaje:addAnchor(AnchorRight, 'parent', AnchorRight)
    personaje:setMarginTop(214)
    personaje:setMarginRight(184)
    -- (no se vacía «todos»: la mochila puede abrirse antes de onGameStart)
    scheduleEvent(montar, 300)
    scheduleEvent(montar, 1500) -- algunos módulos rehacen su panel al arrancar
    hudController:registerEvents(LocalPlayer, {
        onLevelChange = refrescarPersonaje, onHealthChange = refrescarPersonaje, onManaChange = refrescarPersonaje,
    })
end

function hudController:onGameEnd()
    if modules.client_topmenu then modules.client_topmenu.show() end
    nuestros, pendientes, abiertasPorBolsa, todos = {}, {}, {}, {}
    if personaje then personaje:hide() end
    if bolsas then bolsas:hide() end
    for id in pairs(botones) do marcar(id, false) end
end
