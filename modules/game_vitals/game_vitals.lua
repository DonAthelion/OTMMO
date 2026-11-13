-- OT-MMO: bloque central de vitales (etapa 3 del rediseño): vida, clase, nivel y maná encima de la
-- barra de habilidades. Se actualiza por eventos del jugador, no por ciclo (en WebAssembly no hay LuaJIT).
-- El servidor envía el «clientid» de server/xml/vocations.xml, no el id interno:
-- Guardian (id 4) -> 1, Cazador (id 3) -> 2, Hechicero (id 1) -> 3, Druida (id 2) -> 4.
local CLASES = { [0] = 'Sin clase', [1] = 'Guardián', [2] = 'Cazador', [3] = 'Hechicero', [4] = 'Druida', [6] = 'Brujo', [7] = 'Bardo', [8] = 'Gunslinger', [5] = 'Monje del Eco', [9] = 'Velador', [10] = 'Ladrón' }

vitalsController = Controller:new()
vitalsController:setUI('vitals', modules.game_interface.getRootPanel())

local function setBar(bar, value, max)
    local frac = (max and max > 0) and math.max(0, math.min(1, value / max)) or 0
    bar.fill:setWidth(math.max(0, math.floor((bar:getWidth() - 2) * frac)))
    bar.text:setText(string.format('%d / %d', value, max or 0))
end

local function refresh()
    local player = g_game.getLocalPlayer()
    local ui = vitalsController.ui
    if not player or not ui then
        return
    end
    setBar(ui.health, player:getHealth(), player:getMaxHealth())
    setBar(ui.mana, player:getMana(), player:getMaxMana())
    ui.nivel:setText('Nv ' .. player:getLevel())
    ui.nivel:setTooltip(CLASES[player:getVocation()] or 'Aventurero')
end

-- Experiencia (curva de Tibia; tope de nivel 100: server/canary/data/events/scripts/player.lua).
local NIVEL_MAX = 100
local function expNivel(n)
    return math.floor((50 * (n - 1) ^ 3 - 150 * (n - 1) ^ 2 + 400 * (n - 1)) / 3)
end

local function miles(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub('^(-?%d+)(%d%d%d)', '%1.%2')
        s = r
        if k == 0 then break end
    end
    return s
end

local function refreshExp()
    local player = g_game.getLocalPlayer()
    local bar = vitalsController.ui and vitalsController.ui.exp
    if not player or not bar then
        return
    end
    local nivel, exp = player:getLevel(), player:getExperience()
    if nivel >= NIVEL_MAX then
        bar.fill:setWidth(bar:getWidth() - 2)
        bar.text:setText('Nivel máximo')
        bar:setTooltip(string.format('Experiencia total: %s', miles(exp)))
        return
    end
    local desde, hasta = expNivel(nivel), expNivel(nivel + 1)
    local frac = math.max(0, math.min(1, (exp - desde) / math.max(1, hasta - desde)))
    bar.fill:setWidth(math.max(0, math.floor((bar:getWidth() - 2) * frac)))
    bar.text:setText(string.format('%s / %s (%d %%)', miles(exp - desde), miles(hasta - desde), math.floor(frac * 100)))
    bar:setTooltip(string.format('Faltan %s para el nivel %d\nExperiencia total: %s', miles(hasta - exp), nivel + 1, miles(exp)))
end

-- Colores y cifra de las tres barras (GameProgressBar, data/styles/50-otmmo.otui): tokens de OtmmoTheme.
local function pintarBarras(ui)
    ui.health.fill:setBackgroundColor(OtmmoTheme.color.hp)
    ui.mana.fill:setBackgroundColor(OtmmoTheme.color.mana)
    ui.exp.fill:setBackgroundColor(OtmmoTheme.color.xp)
    -- la de experiencia es fina: cifra de 11 (el mínimo de la guía) con el mismo contorno bg
    pcall(function() ui.exp.text:setTTFFont(OtmmoTheme.font.num, OtmmoTheme.size.xs, 1, OtmmoTheme.color.bg) end)
end

-- Barra de lanzamiento: el servidor (server/scripts/lanzamiento.lua) avisa por el opcode 101 a todos los que ven al
-- lanzador: «C|idCriatura|nombre|ms[|circulo]» al empezar y «X|idCriatura|ok» o «|x» al terminar. Desde el 13-nov solo
-- quien lanza ve la barra (HUD); los demás ven el círculo de lanzamiento si el hechizo lo tiene.
-- La barra va en el panel del mapa y se recoloca en cada paso sobre la casilla del lanzador (moverse interrumpe
-- la carga, así que no hace falta seguir el paso). attachWidget daba coordenadas inválidas en la versión web.
local OPCODE_LANZAMIENTO = 101
local NOMBRES = { Regeneracion = 'Regeneración' } -- el servidor envía los nombres sin acentos
-- Estilo WoW con la paleta del juego: nombre a la izquierda y tiempo a la derecha DENTRO de la barra, que crece con
-- el nombre (con 100 px fijos «Piedra de Hogar» salía cortado). Dorado al cargar, destello al terminar, rojo si se corta.
local ANCHO_MIN, ALTO = 112, 16
local ORO, ORO_CLARO, ROJO = OtmmoTheme.color.accent, OtmmoTheme.color.text, OtmmoTheme.color.hp -- tokens
local cargas = {} -- [idCriatura] = { barra, inicio, ms, ancho, evento }

local function texto(padre, id, alinear)
    local l = g_ui.createWidget('Label', padre)
    l:setId(id)
    l:addAnchor(AnchorTop, 'parent', AnchorTop)
    l:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    l:setTextAlign(alinear)
    l:setFont('verdana-11px-rounded')
    l:setColor(OtmmoTheme.color.text)
    l:setPhantom(true)
    return l
end

local function crearBarra(nombreTexto)
    local barra = g_ui.createWidget('UIWidget', modules.game_interface.getMapPanel())
    barra:setPhantom(true)
    barra:setBackgroundColor(OtmmoTheme.color.bg .. 'D9')
    barra:setBorderWidth(1)
    barra:setBorderColor(OtmmoTheme.color.border)
    local fill = g_ui.createWidget('UIWidget', barra)
    fill:addAnchor(AnchorTop, 'parent', AnchorTop)
    fill:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    fill:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    fill:setMargin(1)
    fill:setWidth(1)
    fill:setBackgroundColor(ORO)
    fill:setPhantom(true)
    -- punta clara del relleno: se ve avanzar aunque la barra sea corta
    local punta = g_ui.createWidget('UIWidget', barra)
    punta:addAnchor(AnchorTop, 'parent', AnchorTop)
    punta:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    punta:setMarginTop(1)
    punta:setMarginBottom(1)
    punta:setWidth(2)
    punta:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    punta:setBackgroundColor(ORO_CLARO)
    punta:setPhantom(true)
    local nombre = texto(barra, 'nombre', AlignLeft)
    nombre:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    nombre:setMarginLeft(5)
    nombre:setText(nombreTexto)
    local anchoNombre = nombre:getTextSize().width
    nombre:setWidth(anchoNombre + 2)
    local tiempo = texto(barra, 'tiempo', AlignRight)
    tiempo:addAnchor(AnchorRight, 'parent', AnchorRight)
    tiempo:setMarginRight(5)
    tiempo:setWidth(34)
    barra.fill, barra.punta, barra.nombre, barra.tiempo = fill, punta, nombre, tiempo
    local ancho = math.max(ANCHO_MIN, anchoNombre + 34 + 18)
    barra:setSize({ width = ancho, height = ALTO })
    return barra, ancho
end

-- 13-nov: tu propio lanzamiento va en el HUD, encima del bloque de vitales (opción B de la maqueta
-- cliente/barra-lanzamiento-2026-11-13 del vault): icono del hechizo, pozo oscuro, marcas cada 25 %, nombre y
-- «1,2 / 2,0 s». Los demás no ven barra: ven el círculo de lanzamiento (13-nov).
local HUD_ANCHO, HUD_ALTO = 290, 22

local function iconoHechizo(nombre)
    local ok, sp = pcall(Spells.getSpellByName, nombre)
    if not ok or not sp or not sp.clientId then
        return nil
    end
    return SpelllistSettings.Default.iconsForGameCooldown, Spells.getImageClipCooldown(sp.clientId)
end

local function fuente(l, cual, tam)
    pcall(function() l:setTTFFont(cual, tam, 1, OtmmoTheme.color.bg) end)
end

local function crearBarraHud(nombreTexto)
    local vit = vitalsController.ui
    local barra = g_ui.createWidget('UIWidget', modules.game_interface.getRootPanel())
    barra:setPhantom(true)
    barra:setSize({ width = HUD_ANCHO, height = HUD_ALTO })
    barra:addAnchor(AnchorBottom, vit:getId(), AnchorTop)
    barra:addAnchor(AnchorHorizontalCenter, vit:getId(), AnchorHorizontalCenter)
    barra:setMarginBottom(8)
    local archivo, clip = iconoHechizo(nombreTexto)
    local izq = 0
    if archivo then
        local ic = g_ui.createWidget('UIWidget', barra)
        ic:setPhantom(true)
        ic:setSize({ width = HUD_ALTO, height = HUD_ALTO })
        ic:addAnchor(AnchorTop, 'parent', AnchorTop)
        ic:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        ic:setBackgroundColor(OtmmoTheme.color.bg)
        ic:setBorderWidth(1)
        ic:setBorderColor(OtmmoTheme.color.borderHover)
        ic:setImageSource(archivo)
        ic:setImageClip(clip)
        ic:setImageRect({ x = 1, y = 1, width = HUD_ALTO - 2, height = HUD_ALTO - 2 })
        izq = HUD_ALTO
    end
    local pozo = g_ui.createWidget('UIWidget', barra)
    pozo:setPhantom(true)
    pozo:addAnchor(AnchorTop, 'parent', AnchorTop)
    pozo:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    pozo:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    pozo:addAnchor(AnchorRight, 'parent', AnchorRight)
    pozo:setMarginLeft(izq)
    pozo:setBackgroundColor(OtmmoTheme.color.bg)
    pozo:setBorderWidth(1)
    pozo:setBorderColor(OtmmoTheme.color.border)
    local anchoPozo = HUD_ANCHO - izq
    local fill = g_ui.createWidget('UIWidget', pozo)
    fill:setPhantom(true)
    fill:addAnchor(AnchorTop, 'parent', AnchorTop)
    fill:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    fill:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    fill:setMargin(1)
    fill:setWidth(1)
    fill:setBackgroundColor(ORO)
    -- hilo claro de 1 px arriba del relleno (no es brillo: marca el borde, como en las barras de vida)
    local hilo = g_ui.createWidget('UIWidget', fill)
    hilo:setPhantom(true)
    hilo:addAnchor(AnchorTop, 'parent', AnchorTop)
    hilo:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    hilo:addAnchor(AnchorRight, 'parent', AnchorRight)
    hilo:setHeight(1)
    hilo:setBackgroundColor(OtmmoTheme.color.text .. '55')
    for i = 1, 3 do
        local m = g_ui.createWidget('UIWidget', pozo)
        m:setPhantom(true)
        m:addAnchor(AnchorTop, 'parent', AnchorTop)
        m:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        m:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        m:setMarginTop(1)
        m:setMarginBottom(1)
        m:setMarginLeft(math.floor(anchoPozo * i / 4))
        m:setWidth(1)
        m:setBackgroundColor(OtmmoTheme.color.bg .. '66')
    end
    local punta = g_ui.createWidget('UIWidget', pozo) -- sin uso visible; cerrarCarga la oculta igual que en la placa
    punta:setPhantom(true)
    punta:setVisible(false)
    local nombre = texto(pozo, 'nombre', AlignLeft)
    nombre:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    nombre:addAnchor(AnchorRight, 'parent', AnchorRight)
    nombre:setMarginLeft(8)
    nombre:setMarginRight(108)
    fuente(nombre, OtmmoTheme.font.strong, OtmmoTheme.size.md)
    nombre:setText(nombreTexto)
    local tiempo = texto(pozo, 'tiempo', AlignRight)
    tiempo:addAnchor(AnchorRight, 'parent', AnchorRight)
    tiempo:setMarginRight(8)
    tiempo:setWidth(104)
    fuente(tiempo, OtmmoTheme.font.num, OtmmoTheme.size.xs)
    barra.fill, barra.punta, barra.nombre, barra.tiempo = fill, punta, nombre, tiempo
    barra:raise()
    return barra, anchoPozo
end

local function pintar(c, frac)
    local w = math.max(1, math.floor((c.ancho - 2) * frac))
    c.barra.fill:setWidth(w)
    if not c.hud then
        c.barra.punta:setMarginLeft(math.max(1, w - 1))
    end
end

local function cerrarCarga(id, ok)
    local c = cargas[id]
    if not c then
        return
    end
    cargas[id] = nil
    removeEvent(c.evento)
    c.barra.tiempo:setText('')
    if ok then
        -- destello: llena y aclara un instante antes de irse
        pintar(c, 1)
        c.barra.fill:setBackgroundColor(ORO_CLARO)
        c.barra.punta:hide()
        scheduleEvent(function() c.barra:destroy() end, 140)
        return
    end
    c.barra.nombre:setText('Interrumpido')
    if c.hud then
        pintar(c, 1)
        c.barra.fill:setBackgroundColor(ROJO)
        scheduleEvent(function() c.barra:destroy() end, 650)
        return
    end
    -- la barra se calculó para el nombre de la habilidad («Montar» es más corto): que quepa el aviso
    local necesita = c.barra.nombre:getTextSize().width + 34 + 18
    if necesita > c.ancho then
        c.barra:setX(c.barra:getX() - math.floor((necesita - c.ancho) / 2))
        c.ancho = necesita
        c.barra:setWidth(necesita)
    end
    c.barra.nombre:setWidth(c.barra.nombre:getTextSize().width + 2)
    pintar(c, 1)
    c.barra.punta:hide()
    c.barra.fill:setBackgroundColor(ROJO)
    scheduleEvent(function() c.barra:destroy() end, 650)
end

local function onLanzamiento(protocol, opcode, buffer)
    local partes = buffer:split('|')
    local id = tonumber(partes[2])
    if not id then
        return
    end
    local ae = modules.game_attachedeffects
    if partes[1] == 'C' then
        cerrarCarga(id, true)
        local criatura = g_map.getCreatureById(id)
        if not criatura then
            return
        end
        -- 13-nov: círculo de lanzamiento bajo quien carga (quinto campo; game_attachedeffects/wst_magia.lua). Lo ven todos.
        if partes[5] and ae and ae.wstMagiaCirculo then
            ae.wstMagiaCirculo(id, partes[5], tonumber(partes[4]) or 1000)
        end
        local nombre = NOMBRES[partes[3]] or partes[3]
        local yo = g_game.getLocalPlayer()
        local mio = yo and yo:getId() == id
        -- 13-nov (decisión del usuario): sobre la cabeza de los demás ya no hay barra (la placa se veía fea): con
        -- círculo se ve el círculo y sin él (campana, recolectar...) nada; el marco del objetivo (game_objetivo) tiene la
        -- suya. Tu barra va en el HUD (o sobre tu cabeza si el HUD está oculto).
        if not mio then
            return
        end
        local hud = vitalsController.ui and vitalsController.ui:isVisible()
        local barra, ancho
        if hud then
            barra, ancho = crearBarraHud(nombre)
        else
            barra, ancho = crearBarra(nombre)
        end
        local c = { barra = barra, ancho = ancho, hud = hud, inicio = g_clock.millis(), ms = tonumber(partes[4]) or 1000 }
        local mapa = modules.game_interface.getMapPanel()
        local function paso()
            if c.hud then
                local pasado = g_clock.millis() - c.inicio
                pintar(c, math.min(1, pasado / c.ms))
                c.barra.tiempo:setText((string.format('%.1f / %.1f s', math.max(0, (c.ms - pasado) / 1000), c.ms / 1000):gsub('%.', ',')))
                return
            end
            local p = criatura:getPosition() -- nil si la criatura ya no está a la vista
            local r = p and mapa:getTileRect(p)
            if r then
                -- el personaje se dibuja desplazado 1/4 de casilla arriba a la izquierda; el nombre va encima
                local d = r.width / 4
                c.barra:setPosition({ x = r.x + r.width / 2 - d - c.ancho / 2, y = r.y - d - ALTO - 16 })
            end
            local pasado = g_clock.millis() - c.inicio
            pintar(c, math.min(1, pasado / c.ms))
            c.barra.tiempo:setText((string.format('%.1f s', math.max(0, (c.ms - pasado) / 1000)):gsub('%.', ',')))
        end
        paso()
        c.evento = cycleEvent(paso, 30)
        cargas[id] = c
    elseif partes[1] == 'X' then
        if ae and ae.wstMagiaCirculoFin then
            ae.wstMagiaCirculoFin(id, partes[3] == 'ok')
        end
        cerrarCarga(id, partes[3] == 'ok')
    end
end

-- Para probar sin servidor: modules.game_vitals.probarCarga('Piedra de Hogar', 4000[, true = interrumpir a la mitad])
function probarCarga(nombre, ms, cortar)
    local yo = g_game.getLocalPlayer()
    if not yo then
        return
    end
    local id = yo:getId()
    onLanzamiento(nil, OPCODE_LANZAMIENTO, ('C|%d|%s|%d'):format(id, nombre, ms))
    scheduleEvent(function() onLanzamiento(nil, OPCODE_LANZAMIENTO, ('X|%d|%s'):format(id, cortar and 'x' or 'ok')) end, cortar and ms / 2 or ms)
end

-- Reserva de Ceniza del Brujo: «R|actual|máximo» (opcode 120). Solo la recibe el Brujo; el resto no ve el hilo.
local function onCeniza(protocol, opcode, buffer)
    local cur, max = buffer:match('^R|(%d+)|(%d+)$')
    local ui = vitalsController.ui
    if not cur or not ui or not ui.ceniza then
        return
    end
    cur, max = tonumber(cur), math.max(1, tonumber(max))
    ui.ceniza:show()
    ui.ceniza.fill:setWidth(math.floor((ui.ceniza:getWidth() - 2) * math.min(1, cur / max)))
    ui.ceniza:setTooltip(('Reserva de Ceniza: %d / %d'):format(cur, max))
end

function vitalsController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE_LANZAMIENTO, onLanzamiento)
    ProtocolGame.registerExtendedOpcode(120, onCeniza)
end

function vitalsController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE_LANZAMIENTO)
    ProtocolGame.unregisterExtendedOpcode(120)
    for id in pairs(cargas) do
        cerrarCarga(id, true)
    end
end

-- 31-oct: el bloque va encima de la pila de barras (la barra 2 si está desplegada encima de la 1; la 1 si van lado a
-- lado o la 2 está plegada), con anclas: sigue a las barras cuando cambia el tamaño de la ventana o el modo del HUD
-- (OtmmoHud). Mismo ancho que una barra. Si el jugador lo arrastró, manda su posición guardada; si arrastró las barras,
-- vuelve a su sitio de siempre sobre el borde de abajo.
local ANCHO = { normal = 468, compacto = 408 }
local function hostLibre(id)
    local w = modules.game_interface.getRootPanel():getChildById(id)
    if w and w:isVisible() and not w.movida then return w end
end

function acomodar()
    local ui = vitalsController.ui
    if not ui or ui:isDestroyed() then return end
    local compacto = OtmmoHud and OtmmoHud.modo == 'compacto'
    ui:setWidth(compacto and ANCHO.compacto or ANCHO.normal)
    if ui.movida then
        ui:bindRectToParent()
        return
    end
    ui:breakAnchors()
    ui:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    local b1, b2 = hostLibre('barraFlotante1'), hostLibre('barraFlotante2')
    local ancha = OtmmoHud and OtmmoHud.ancha
    local base = (not ancha and b2) or b1 or (ancha and b2)
    if base then
        ui:addAnchor(AnchorBottom, base:getId(), AnchorTop)
        ui:setMarginBottom(6)
    else
        ui:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        ui:setMarginBottom(compacto and 74 or 90)
    end
    if refresh then scheduleEvent(function() refresh() refreshExp() end, 50) end
end

function vitalsController:onGameStart()
    local ui = self.ui
    ui.nivel:setPhantom(false)
    ui.nivel:setTooltip('Arrastra el bloque para moverlo')
    -- Todo el bloque (insignia, experiencia, vida y maná) agarra y arrastra, no solo la insignia «Nv»: antes nadie
    -- encontraba el agarre. La posición se recuerda entre sesiones (OtmmoVentanas, clave "vitales").
    for _, id in ipairs({ 'nivel', 'exp', 'health', 'mana' }) do
        OtmmoVentanas.moverCon(ui, ui[id], 'vitales')
    end
    ui:show()
    ui:raise()
    OtmmoVentanas.aplicar(ui) -- posición guardada (si la movió); al reconectar el anclaje por defecto la pisaba
    OtmmoHud.alCambiar('vitales', acomodar)
    pintarBarras(ui)

    self:registerEvents(LocalPlayer, {
        onHealthChange = refresh,
        onManaChange = refresh,
        onLevelChange = function() refresh() refreshExp() end,
        onVocationChange = refresh,
        onExperienceChange = refreshExp
    }):execute()
    -- El ancho de las barras se conoce tras el primer acomodo de la interfaz.
    ui.onGeometryChange = function() refresh() refreshExp() end
    scheduleEvent(function() refresh() refreshExp() end, 100)

    -- La vida y el maná ya están aquí: se oculta la copia del panel derecho.
    scheduleEvent(function()
        local hp = modules.game_healthinfo and modules.game_healthinfo.healthManaController
        if hp and hp.ui then
            hp.ui:hide()
        end
    end, 200)
end
