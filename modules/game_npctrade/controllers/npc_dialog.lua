-- VALDREN NPC 2.0 (13-nov-2026): conversación con NPC rehecha según la maqueta del usuario (bóveda,
-- OT-MMO/cliente/npc-dialogo-misiones-2026-11-13). La ventana sigue siendo la HTML de siempre (game_npctrader.html: el
-- comercio vive en ella), pero su lado izquierdo es un panel OTUI (templates/npc_dialogo.otui: Npc2Dialogo) que se crea
-- aquí: nombre y oficio del NPC, retrato con su atuendo, burbuja con la conversación, respuestas clicables (las palabras
-- clave {...} que dice el NPC), botones Conversar / Tienda / Misiones / Salir y la entrada de texto.
-- Misiones abre la ventana secundaria «Misiones de <NPC>» de game_misiones (ventana_npc.otui), que depende de esta
-- conversación: se cierra con ella, al cambiar de NPC y al desconectarse.

-- 14-nov: Design System, como el resto de ventanas (corelib/ui/theme.lua): lo del NPC en text, lo del jugador en
-- text-2 y las palabras clave en acento.
local COLOR_NPC = OtmmoTheme.color.text
local COLOR_YO = OtmmoTheme.color.text2
local COLOR_CLAVE = OtmmoTheme.color.accent
local MAX_OPCIONES = 8

local function vivo(w)
    return w and not w:isDestroyed()
end

-- «Saludos, ¿quieres medir tu daño contra el {Centinela}?» -> texto con la palabra clave en oro (sin llaves)
local function colorear(texto, base)
    local partes, ultimo = {}, 1
    for ini, clave, fin in texto:gmatch("()%{([^}]*)%}()") do
        if ini > ultimo then
            partes[#partes + 1] = string.format("{%s, %s}", texto:sub(ultimo, ini - 1), base)
        end
        partes[#partes + 1] = string.format("{%s, %s}", clave:match("([^,]+)") or clave, COLOR_CLAVE)
        ultimo = fin
    end
    if ultimo <= #texto then
        partes[#partes + 1] = string.format("{%s, %s}", texto:sub(ultimo), base)
    end
    return table.concat(partes)
end

-- Lo dicho en la conversación se guarda además de pintarse: la ventana se rehace (el servidor repite el aviso con
-- botones nuevos) y el saludo puede llegar ANTES de que la ventana exista (en el navegador casi siempre). Al montarla se
-- vuelve a pintar lo guardado desde que empezó esta conversación (con un margen para el saludo que se adelantó).
local MARGEN_SALUDO = 800 -- ms antes de abrirse la ventana que aún cuentan como esta conversación
local historial = {} -- { t = ms, npc = nombre del NPC o nil si lo dijo el jugador, texto = ... }
local desde = 0 -- ms: principio de la conversación en curso

local function recordarLinea(npc, texto)
    historial[#historial + 1] = { t = g_clock.millis(), npc = npc, texto = texto }
    if #historial > 80 then table.remove(historial, 1) end
end

function controllerNpcTrader:olvidarConversacion()
    historial = {}
end

local function deEstaConversacion(c, h)
    return h.t >= desde and (h.npc == nil or h.npc == c.creatureName or c.creatureName == 'Unknown')
end

function controllerNpcTrader:pintarLinea(h)
    local d = self.dialogo
    if not vivo(d) then return end
    local w = g_ui.createWidget('Npc2Linea', d.historial)
    if h.npc then
        w:setColoredText(colorear(h.texto, COLOR_NPC))
    else
        w:setText('T\250: ' .. h.texto)
        w:setColor(COLOR_YO)
    end
    -- lo anterior se apaga un poco: lo último que dijo el NPC es lo que se lee primero
    for _, hijo in ipairs(d.historial:getChildren()) do
        hijo:setOpacity(hijo == w and 1 or 0.72)
    end
    scheduleEvent(function()
        if vivo(d) and d.historialBarra then
            d.historialBarra:setValue(d.historialBarra:getMaximum())
            d.historialBarra:setVisible(d.historialBarra:getMaximum() > 0)
        end
    end, 30)
end

-- Respuestas: las palabras clave de lo último que dijo el NPC primero, luego las de antes (sin repetir), y Sí / No si lo
-- último fue una pregunta. Los botones del servidor que no son Sí/No/Adiós/Comerciar (banco, viajar) van también aquí.
local RESPUESTA_SERVIDOR = {
    [KeywordButtonIcon.KEYWORDBUTTONICON_SAIL] = 'Viajar',
    [KeywordButtonIcon.KEYWORDBUTTONICON_DEPOSITALL] = 'Depositar todo',
    [KeywordButtonIcon.KEYWORDBUTTONICON_WITHDRAW] = 'Retirar',
    [KeywordButtonIcon.KEYWORDBUTTONICON_BALANCE] = 'Saldo',
    [KeywordButtonIcon.KEYWORDBUTTONICON_POTIONTRADE] = 'Pociones',
    [KeywordButtonIcon.KEYWORDBUTTONICON_EQUIPMENTTRADE] = 'Equipo',
}
local COMERCIO = {
    [KeywordButtonIcon.KEYWORDBUTTONICON_GENERALTRADE] = true,
}

local function mayuscula(s)
    return s:sub(1, 1):upper() .. s:sub(2)
end

function controllerNpcTrader:opcionesDeLaConversacion()
    local lineas = {}
    for _, h in ipairs(historial) do
        if h.npc and deEstaConversacion(self, h) then lineas[#lineas + 1] = h.texto end
    end
    local lista, vistas = {}, {}
    local function poner(texto, palabra)
        local k = palabra:lower()
        if vistas[k] or #lista >= MAX_OPCIONES then return end
        vistas[k] = true
        lista[#lista + 1] = { texto = texto, palabra = palabra }
    end
    local ultima = lineas[#lineas]
    if ultima and ultima:find('?', 1, true) then
        poner('S\237', 'si')
        poner('No', 'no')
    end
    for i = #lineas, 1, -1 do
        for clave in lineas[i]:gmatch("%{([^}]*)%}") do
            clave = clave:match("([^,]+)") or clave
            poner(mayuscula(clave), clave:lower())
        end
    end
    for _, b in ipairs(self.buttons or {}) do
        if RESPUESTA_SERVIDOR[b.id] then poner(RESPUESTA_SERVIDOR[b.id], b.text) end
    end
    return lista
end

function controllerNpcTrader:montarOpciones()
    local d = self.dialogo
    if not vivo(d) then return end
    d.opciones:destroyChildren()
    scheduleEvent(function()
        if vivo(d) then d.opcionesBarra:setVisible(d.opcionesBarra:getMaximum() > 0) end
    end, 30)
    for _, o in ipairs(self:opcionesDeLaConversacion()) do
        local w = g_ui.createWidget('Npc2Opcion', d.opciones)
        w.texto:setText(o.texto)
        local palabra = o.palabra
        w.palabra = palabra
        w.onClick = function()
            w:setChecked(true) -- se ve elegida hasta que el NPC conteste (y se rehacen las opciones)
            self:onConsoleTextClicked(nil, palabra)
        end
    end
end

-- ¿El NPC comercia? (el servidor manda «trade» en los botones si npc:isMerchant(): canary npc_dialog.lua)
function controllerNpcTrader:tieneTienda()
    for _, b in ipairs(self.buttons or {}) do
        if COMERCIO[b.id] then return b.text end
    end
    return nil
end

function controllerNpcTrader:cloneConsoleMessages()
    local d = self.dialogo
    if not vivo(d) then return end
    d.historial:destroyChildren()
    for _, h in ipairs(historial) do
        if deEstaConversacion(self, h) then self:pintarLinea(h) end
    end
    self:montarOpciones()
end

-- Clic en una respuesta o Enter en la entrada: se dice en el canal de NPC (como escribirlo en el chat).
function controllerNpcTrader:onConsoleTextClicked(widget, text)
    if type(widget) == "string" and not text then
        text = widget
        widget = nil
    end
    if not text or text == "" then
        return
    end
    local npcTab = modules.game_console.consoleTabBar:getTab("NPCs")
    if npcTab then
        modules.game_console.sendMessage(text, npcTab)
        onNpcTalk(g_game.getCharacterName(), 0, MessageModes.NpcTo, text)
    end
    if text == "bye" then
        controllerNpcTrader:onCloseNpcTrade()
    end
end

-- Mover la ventana desde la cabecera del panel (la ventana HTML no se arrastra sola desde un hijo OTUI).
function controllerNpcTrader:arrastrarCon(asa)
    if not vivo(asa) or not self.ui then return end
    local ui = self.ui
    asa:setDraggable(true)
    asa.onDragEnter = function(widget, mousePos)
        ui.npcArrastrando = true
        return ui:onDragEnter(mousePos)
    end
    asa.onDragMove = function(widget, mousePos, mouseMoved)
        ui:onDragMove(mousePos, mouseMoved)
        return true
    end
    asa.onDragLeave = function(widget, droppedWidget, mousePos)
        -- signalcall y no ui:onDragLeave(): OtmmoVentanas.recordar (connect) lo convierte en una lista de manejadores,
        -- y así también corre el que guarda la posición.
        signalcall(ui.onDragLeave, ui, droppedWidget, mousePos)
        ui.npcArrastrando = nil
        ui.npcDx = 0 -- el jugador la puso donde quiere: deja de correrse para hacer sitio a Misiones
        ui.npcSitio = { x = ui:getX(), y = ui:getY(), w = ui:getWidth(), h = ui:getHeight() }
        if modules.game_misiones.alMoverDialogo then modules.game_misiones.alMoverDialogo() end
        return true
    end
end
function controllerNpcTrader:setupWindowDragBehavior() end -- compatibilidad: la cabecera la monta montarDialogo

-- El cursor va a la entrada al abrir la ventana y tras cada respuesta. Si no, lo que se escribía sin hacer clic iba al
-- juego y las letras abrían ventanas por sus atajos (B bolsas, M mapa; 22-oct). focus() solo no basta: hay que enfocar
-- toda la cadena de padres hasta la raíz. Con el chat apagado (movimiento con WASD) no se le quita el teclado al juego.
function controllerNpcTrader:enfocarEntrada()
    scheduleEvent(function()
        local d = self.dialogo
        local input = vivo(d) and self.ui and self.ui:isVisible() and d.entrada
        if not input or not input:isVisible() or not input:isEnabled() then
            return
        end
        if modules.game_console.isChatEnabled and not modules.game_console.isChatEnabled() then
            return
        end
        -- 14-nov: si el jugador escribe en otra caja (la del chat), no se le quita el teclado: lo que seguía tecleando
        -- caía en la entrada del NPC («se pierde el foco», «el cursor vuelve al principio»)
        local caja = g_keyboard.cajaConFoco and g_keyboard.cajaConFoco()
        if caja and caja ~= input then
            return
        end
        local hijo, padre = input, input:getParent()
        while padre do
            padre:focusChild(hijo, ActiveFocusReason)
            hijo, padre = padre, padre:getParent()
        end
    end, 50)
end

-- Vista en uso: Conversar (solo la charla), Tienda (el comercio a la derecha) o Misiones (la ventana secundaria).
function controllerNpcTrader:marcarVista()
    local d = self.dialogo
    if not vivo(d) then return end
    local misiones = modules.game_misiones.npc2Abierta and modules.game_misiones.npc2Abierta()
    local tienda = self.isTradeOpen == true
    local barberia = barberiaAbierta() and not tienda and not misiones -- 14-nov: npc_barberia.lua
    d.tienda:setOn(tienda)
    d.misiones:setOn(misiones == true and not tienda)
    d.barberia:setOn(barberia)
    d.conversar:setOn(not tienda and not misiones and not barberia)
    -- una sola vista en la zona de contenido; el comercio es HTML y se pinta encima (este panel va debajo)
    local charla = not tienda and not misiones and not barberia
    d.charla:setVisible(charla)
    if charla and self.charlaPendiente then -- lo que dijo el NPC mientras se miraba otra pestaña
        self.charlaPendiente = false
        self:cloneConsoleMessages()
    end
    local nombre = self.creatureName or ''
    self:ponerTitulo(misiones and ('Misiones de ' .. nombre) or tienda and ('Tienda de ' .. nombre)
        or barberia and ('Barber\237a de ' .. nombre) or nombre)
end

-- Título de la cartela (como Inventario / Talentos): el nombre del NPC o «Misiones de X» / «Tienda de X»
function controllerNpcTrader:ponerTitulo(texto)
    local d = self.dialogo
    if not vivo(d) then return end
    d.nombre:setText(texto)
    d.cartela:setWidth(math.max(220, d.nombre:getTextSize().width + 48))
end

-- Esc: primero cierra la ventana de Misiones; si no está abierta, se despide (como la X)
local ultimoEsc = 0
function controllerNpcTrader:escapar()
    -- una pulsación puede llegar dos veces (onescape de la ventana y el atajo global): solo cuenta la primera
    if g_clock.millis() - ultimoEsc < 150 then return end
    ultimoEsc = g_clock.millis()
    if modules.game_misiones.npc2Abierta and modules.game_misiones.npc2Abierta() then
        modules.game_misiones.cerrarNpc2()
        return
    end
    if barberiaAbierta() then -- Esc en la Barbería = Cancelar: vuelve a Conversar sin cambiar nada
        self:verConversacion()
        return
    end
    self:cerrarDespidiendo()
end

function controllerNpcTrader:verConversacion()
    modules.game_misiones.cerrarNpc2()
    cerrarBarberia()
    if self.isTradeOpen then g_game.closeNpcTrade() end
    self:cerrarSoloTienda()
    self:marcarVista()
    self:enfocarEntrada()
end

function controllerNpcTrader:verTienda()
    local palabra = self:tieneTienda()
    if not palabra or self.isTradeOpen then return end
    modules.game_misiones.cerrarNpc2()
    cerrarBarberia()
    self:onConsoleTextClicked(nil, palabra)
end

function controllerNpcTrader:verMisiones()
    if not modules.game_misiones.npc2Abierta() then
        cerrarBarberia()
        if self.isTradeOpen then
            g_game.closeNpcTrade()
            self:cerrarSoloTienda()
        end
        local ok, err = pcall(modules.game_misiones.abrirNpc2, self)
        if not ok then g_logger.error('[npc] abrir misiones: ' .. tostring(err)) end
    end
    self:marcarVista()
    self:enfocarEntrada()
end

-- Aviso del botón Misiones (lo pone game_misiones con lo que dice el servidor): «?» hay algo para entregar, «!» hay
-- algo que aceptar, nada si no.
function controllerNpcTrader:avisoMisiones(simbolo)
    local d = self.dialogo
    if not vivo(d) then return end
    d.misiones.aviso:setVisible(simbolo ~= nil)
    d.misiones.aviso:setText(simbolo or '')
end

-- Sin misiones con este NPC (lo dice el servidor): el botón se apaga, como Tienda cuando no comercia
function controllerNpcTrader:hayMisiones(si)
    local d = self.dialogo
    if not vivo(d) then return end
    if not si and modules.game_misiones.npc2Abierta() then return end -- abierta: que se lea el «no tiene misiones»
    d.misiones:setEnabled(si)
    d.misiones.tooltip = not si and ((self.creatureName or '') .. ' no tiene misiones para ti') or nil
end

function controllerNpcTrader:ponerOficio(oficio)
    local d = self.dialogo
    if not vivo(d) then return end
    local hay = oficio and oficio ~= ''
    d.oficio:setText(hay and oficio or '')
end

-- Esc con la conversación abierta aunque el foco no esté en ella (chat apagado: el teclado sigue en el juego para
-- andar con WASD). Si la entrada tiene el foco, el onescape de la ventana HTML llega antes y hace lo mismo.
local function escGlobal()
    local c = controllerNpcTrader
    if c.ui and not c.ui:isDestroyed() and c.ui:isVisible() then
        c:escapar()
        return true
    end
    return false
end
local escAtado = false
function controllerNpcTrader:atarEsc(si)
    if si and not escAtado then
        g_keyboard.bindKeyDown('Escape', escGlobal, rootWidget)
    elseif not si and escAtado then
        g_keyboard.unbindKeyDown('Escape', escGlobal, rootWidget)
    end
    escAtado = si
end

local estilosCargados = false
function controllerNpcTrader:montarDialogo()
    if not self.ui then
        return
    end
    if not estilosCargados then
        g_ui.importStyle('/modules/game_npctrade/templates/npc_dialogo')
        estilosCargados = true
    end
    local d = self.dialogo
    local mismoNpc = vivo(d) and d.npcId == self.creatureId
    if not vivo(d) or d:getParent() ~= self.ui then
        d = g_ui.createWidget('Npc2Dialogo', self.ui)
        d:addAnchor(AnchorTop, 'parent', AnchorTop)
        d:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        self.ui:lowerChild(d) -- debajo de lo HTML: el comercio se pinta encima, en la zona de contenido
        self.dialogo = d
        -- lo de la pestaña Conversar vive en «charla»; el título, en la cartela
        for _, k in ipairs({ 'oficio', 'retrato', 'burbuja', 'historial', 'historialBarra', 'opciones', 'opcionesBarra',
            'entrada', 'enviar' }) do
            d[k] = d.charla[k]
        end
        d.nombre = d.cartela.nombre
        d.conversar.onClick = function() self:verConversacion() end
        d.tienda.onClick = function() self:verTienda() end
        d.misiones.onClick = function() self:verMisiones() end
        d.barberia.onClick = function() self:verBarberia() end
        d.salir.onClick = function() self:cerrarDespidiendo() end
        d.enviar.onClick = function() self:decirEntrada() end
        d.cerrar.onClick = function() self:cerrarDespidiendo() end
        d.entrada.onKeyPress = function(w, code)
            if code == KeyEnter then
                self:decirEntrada()
                return true
            end
            return false
        end
        self:arrastrarCon(d.cartela)
    end
    self:atarEsc(true)
    d.npcId = self.creatureId
    d.tienda:setEnabled(self:tieneTienda() ~= nil)
    if not mismoNpc then d.misiones:setEnabled(true) end
    self:ponerBarberia(barberiaOfrecida(self.creatureId)) -- solo con el barbero (npc_barberia.lua)
    d.tienda.tooltip = self:tieneTienda() and nil or 'Este NPC no comercia'
    self:marcarVista()
end

function controllerNpcTrader:decirEntrada()
    local d = self.dialogo
    if not vivo(d) then return end
    local texto = d.entrada:getText()
    if texto and #texto > 0 then
        self:onConsoleTextClicked(nil, texto)
        d.entrada:clearText()
    end
    self:enfocarEntrada()
end

function controllerNpcTrader:initNpcWindow(creature, buttons)
    if self:isLegacyMode() then
        return
    end
    self:connectNpcTalkEvent()
    -- ¿sigue la misma conversación? (el servidor repite este aviso con la ventana abierta: botones nuevos)
    local abierta = self.ui and not self.ui:isDestroyed() and self.ui:isVisible()
    local mismo = abierta and creature and self.creatureId == creature:getId()
    if not mismo then
        desde = g_clock.millis() - MARGEN_SALUDO
        cerrarBarberia() -- otro NPC: la Barbería del anterior no sigue abierta
    end
    if not abierta then
        self.widthConsole = self.DEFAULT_CONSOLE_WIDTH
        self.isTradeOpen = false
    end
    if creature then
        self.creatureId = creature:getId()
        self.creatureName = creature:getName() or "Unknown"
        self.outfit = creature:getOutfit()
    elseif not abierta then
        self.creatureName = "Unknown"
        self.outfit = "/game_npctrade/assets/images/icon-npcdialog-multiplenpcs"
    end
    self.buttons = buttons or self.buttons or self.buttonsDefault
    if not abierta then
        self:loadHtml('templates/game_npctrader.html')
    end
    self:montarDialogo()
    if not mismo then self:ponerOficio('') end
    -- recuerda dónde la dejó el jugador (corelib/ui/ventanas.lua; se guarda al soltar la cabecera)
    if OtmmoVentanas and self.ui and not self.ui.npcVigilada then
        OtmmoVentanas.recordar(self.ui, 'npc', { controles = false })
        -- 12-nov: el motor HTML vuelve a CENTRAR la ventana (placement="center") cada vez que recalcula su maqueta: al
        -- crearla (uno o varios cuadros después) y cuando cambia el ancho enlazado (abrir el comercio). En vez de
        -- adivinar cuándo, se vigila: si la ventana se mueve sin que el jugador la arrastre, vuelve a su sitio (el
        -- guardado o, si no hay, el centro), corrida npcDx píxeles si la ventana de Misiones le pidió sitio.
        local ui = self.ui
        ui.npcVigilada = true
        ui.npcDx = 0
        connect(ui, { onGeometryChange = function(w)
            if w.npcArrastrando or w.npcPendiente then return end
            local s = w.npcSitio
            if s and s.x == w:getX() and s.y == w:getY() and s.w == w:getWidth() and s.h == w:getHeight() then return end
            w.npcPendiente = true -- una vez por cuadro, fuera de la maqueta en curso
            addEvent(function()
                w.npcPendiente = nil
                self:recolocar()
            end)
        end })
        self:recolocar()
        scheduleEvent(function() self:recolocar() end, 50)
    end
    local criatura = vivo(self.dialogo) and self.dialogo.retrato.criatura
    if criatura then
        criatura:setCreatureSize(192)
        criatura:setCenter(true)
        if type(self.outfit) == "string" then
            criatura:setImageSource(self.outfit)
        else
            criatura:setOutfit(self.outfit)
        end
    end
    modules.game_misiones.onNpcDialog(self)
    self:cloneConsoleMessages()
    self:enfocarEntrada()
end

-- Sitio de la ventana: el guardado (o el centro), más el corrimiento que pide la ventana de Misiones, dentro de pantalla.
function controllerNpcTrader:recolocar()
    local ui = self.ui
    if not ui or ui:isDestroyed() or not ui:isVisible() or ui.npcArrastrando then return end
    if not OtmmoVentanas.aplicar(ui) then
        local p = ui:getParent()
        if not p then return end
        ui:breakAnchors()
        ui:setPosition({ x = p:getX() + math.floor((p:getWidth() - ui:getWidth()) / 2),
            y = p:getY() + math.floor((p:getHeight() - ui:getHeight()) / 2) })
    end
    if (ui.npcDx or 0) ~= 0 then
        ui:setPosition({ x = ui:getX() + ui.npcDx, y = ui:getY() })
    end
    ui:bindRectToParent()
    ui.npcSitio = { x = ui:getX(), y = ui:getY(), w = ui:getWidth(), h = ui:getHeight() }
    if modules.game_misiones.alMoverDialogo then modules.game_misiones.alMoverDialogo() end
end

-- La ventana de Misiones pide sitio: dx píxeles a la izquierda (negativo) respecto del sitio de siempre; 0 lo devuelve.
function controllerNpcTrader:desplazar(dx)
    local ui = self.ui
    if not ui or ui:isDestroyed() then return end
    if (ui.npcDx or 0) == dx then return end
    ui.npcDx = dx
    self:recolocar()
end

-- La tienda se cierra (servidor o botón) y la conversación sigue: solo se encoge la ventana.
function controllerNpcTrader:cerrarSoloTienda()
    if not self.isTradeOpen then return end
    self.isTradeOpen = false
    self.widthConsole = self.DEFAULT_CONSOLE_WIDTH
    if self.sellAllWithDelayEvent then
        removeEvent(self.sellAllWithDelayEvent)
        self.sellAllWithDelayEvent = nil
    end
    self.selectedItem = nil
    self:marcarVista()
end

function onNpcChatWindow(data)
    if controllerNpcTrader:isLegacyMode() then
        controllerNpcTrader:legacy_show()
        return
    end
    if type(data) ~= "table" or type(data.npcIds) ~= "table" or #data.npcIds == 0 then
        return
    end
    -- The server appends every greeting NPC to the list and builds the buttons from the
    -- LAST id (the active conversation); npcIds[1] is the oldest, e.g. a bystander that
    -- happened to be in talk range. Showing npcIds[1] paints the wrong name and outfit.
    local creature = g_map.getCreatureById(data.npcIds[#data.npcIds])
    if creature then
        controllerNpcTrader:initNpcWindow(creature, data.buttons)
    end
end

function controllerNpcTrader:onConsoleKeyPress(event)
    -- la entrada del panel OTUI se ocupa de Enter (montarDialogo); la ventana HTML ya no tiene entrada propia
end

function onNpcTalk(name, level, mode, text, channelId, creaturePos)
    if mode ~= MessageModes.NpcTo and mode ~= MessageModes.NpcFrom and mode ~= MessageModes.NpcFromStartBlock then
        return
    end
    local h = { t = g_clock.millis(), npc = mode ~= MessageModes.NpcTo and name or nil, texto = text }
    -- se guarda siempre (la ventana puede no existir todavía: cloneConsoleMessages lo pinta al montarla)
    recordarLinea(h.npc, text)
    local c = controllerNpcTrader
    if not c.ui or c.ui:isDestroyed() or not c.ui:isVisible() then
        return
    end
    if h.npc and name ~= c.creatureName and c.creatureName ~= 'Unknown' then
        return -- otro NPC hablando cerca: no es esta conversación
    end
    -- 14-nov: con otra pestaña activa (Misiones, Tienda, Barbería) lo dicho se guarda (historial) y se pinta al volver
    -- a Conversar (marcarVista -> cloneConsoleMessages); antes se pintaba en la charla oculta
    local d = c.dialogo
    if vivo(d) and d.charla and not d.charla:isVisible() then
        c.charlaPendiente = true
        return
    end
    c:pintarLinea(h)
    if h.npc then c:montarOpciones() end
    c:enfocarEntrada()
end

function controllerNpcTrader:updateChatButton() end -- compatibilidad (ya no hay botón Chat en la ventana)

function controllerNpcTrader:toggleChatMode()
    modules.game_console.toggleChat()
end
