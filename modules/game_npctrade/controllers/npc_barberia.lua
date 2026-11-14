-- VALDREN (14-nov): pestaña Barbería de la conversación con el barbero (templates/npc_barberia.otui). El atuendo ya no se
-- cambia desde el cliente (sin «Cambiar atuendo» en el clic derecho; el servidor ignora la ventana de atuendo): solo
-- aquí, hablando con el barbero. Reutiliza el paso Apariencia de la creación de personaje (client_entergame:
-- apariencia.otui y CrearPersonaje.APARIENCIA). Solo dibuja y pide; el servidor (server/scripts/barberia/barberia.lua)
-- dice qué atuendos y accesorios puedes llevar, comprueba todo, cobra y guarda. Opcode 207:
--   servidor -> «N|{cid, precio, gratis}» (este NPC es barbero) · «D|{cid, sexo, actual, atuendos, precio, gratis, oro}»
--               o «D|{cid, error}» · «R|{ok, texto, gratis, precio, oro}»
--   cliente  -> «P|cid» datos · «C|cid|lt|head|body|legs|feet|addons» cambiar

local OPCODE = 207
local GIRO_MS = 2000
local ESPERA = 6000 -- ms sin respuesta a «C»: se avisa y se puede volver a intentar

local oferta = nil -- { cid, precio, gratis }: el último barbero que saludó
local datos = nil -- último «D» del barbero de la conversación
local look = nil -- lo elegido: { lt, head, body, legs, feet, addons }
local deshacer = {}
local zona = 'body'
local p = nil -- el panel (Npc2Barberia) dentro de la zona de contenido de la conversación
local dir, autoGiro, giro = 2, true, nil
local pendiente = nil -- evento de espera mientras se manda «C»
local aviso = nil -- { texto, color }: resultado del último «C» (hasta que se cambie algo)

local function vivo(w) return w and not w:isDestroyed() end
local function A() return CrearPersonaje and CrearPersonaje.APARIENCIA end
local function color(clave)
    local t = A() and A().T or {}
    return t[clave] or '#E2E5E6'
end

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then protocol:sendExtendedOpcode(OPCODE, texto) end
end

function barberiaAbierta()
    return vivo(p) and p:isVisible()
end

local function miles(n)
    local s = tostring(math.floor(n or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function igual(a, b)
    return a and b and a.lt == b.lt and a.head == b.head and a.body == b.body and a.legs == b.legs and a.feet == b.feet
        and a.addons == b.addons
end

local function copia(o)
    return { lt = o.lt, head = o.head, body = o.body, legs = o.legs, feet = o.feet, addons = o.addons or 0 }
end

-- máscara de accesorios que tiene (1, 2 o 3) -> ¿puede llevar v (0-3)?
local function tieneAddons(mascara, v)
    if v == 0 then return true end
    local uno, dos = mascara % 2 == 1, math.floor(mascara / 2) % 2 == 1
    if v == 1 then return uno end
    if v == 2 then return dos end
    return uno and dos
end

local function atuendo(lt)
    for _, a in ipairs(datos and datos.atuendos or {}) do
        if a.lt == lt then return a end
    end
end

local function nombreAtuendo(lt)
    return (CrearPersonaje and CrearPersonaje.nombreAtuendo and datos and CrearPersonaje.nombreAtuendo(lt, datos.sexo))
        or 'Atuendo propio'
end

-- Pintado --------------------------------------------------------------------------------------------------------------
local pintar

local function pintarFigura()
    if not vivo(p) or not look then return end
    p.escena.figura:setOutfit({ type = look.lt, head = look.head, body = look.body, legs = look.legs, feet = look.feet,
        addons = look.addons })
    p.escena.figura:setDirection(dir)
end

local function textoAccesorios(v)
    for _, a in ipairs(A().ACCESORIOS) do
        if a[1] == v then return a[2] end
    end
    return ''
end

local function pintarPie()
    local cambio = not igual(look, datos.actual)
    local gratis = datos.gratis
    local alcanza = gratis or (datos.oro or 0) >= (datos.precio or 0)
    p.aceptar:setText(gratis and 'Aceptar \183 gratis' or ('Aceptar \183 ' .. miles(datos.precio) .. ' de oro'))
    p.aceptar:setEnabled(cambio and alcanza and not pendiente)
    p.aceptar:setTooltip(not cambio and 'Cambia algo para poder aceptar' or (not alcanza and 'No te alcanza el oro') or nil)
    if pendiente then
        p.pie:setText('Un momento...')
        p.pie:setColor(color('texto2'))
    elseif aviso then
        p.pie:setText(aviso.texto)
        p.pie:setColor(aviso.color)
    elseif not alcanza and cambio then
        p.pie:setText(string.format('Te faltan %s de oro (encima o en el banco).', miles(datos.precio - (datos.oro or 0))))
        p.pie:setColor(color('error'))
    elseif gratis then
        p.pie:setText('El primer cambio es gratis. Despu\233s, ' .. miles(datos.precio) .. ' de oro.')
        p.pie:setColor(color('texto2'))
    else
        p.pie:setText('Cada cambio cuesta ' .. miles(datos.precio) .. ' de oro.')
        p.pie:setColor(color('texto2'))
    end
end

pintar = function()
    if not vivo(p) then return end
    local AP = A()
    if not datos or datos.error or not look or not AP then
        for _, k in ipairs({ 'escena', 'girar', 'nota', 'zonas', 'selector', 'cancelar', 'aceptar' }) do p[k]:setVisible(false) end
        p.pie:setText(datos and datos.error or 'Un momento...')
        p.pie:setColor(datos and datos.error and color('error') or color('texto2'))
        return
    end
    for _, k in ipairs({ 'escena', 'girar', 'nota', 'zonas', 'selector', 'cancelar', 'aceptar' }) do p[k]:setVisible(true) end
    pintarFigura()
    p.nota:setText((datos.sexo == 'mujer' and 'Mujer' or 'Hombre') .. '  \183  atuendos de tu clase')
    -- zonas
    for _, w in ipairs(p.zonas:getChildren()) do
        local z = w.zona
        w:setChecked(z == zona)
        if AP.ES_PARTE[z] then
            w.muestra:setBackgroundColor(getOutfitColor(look[z]))
            w.muestra:setBorderColor(color('borde'))
            w.valor:setText('')
        else
            w.muestra:setBackgroundColor('alpha')
            w.muestra:setBorderColor('alpha')
            local v = z == 'atuendo' and nombreAtuendo(look.lt) or textoAccesorios(look.addons)
            w.valor:setText(v)
            -- la columna es más estrecha que en la creación: si no cabe junto al nombre, se acorta con «...»
            local libre = w:getWidth() - (w.nombre:getX() - w:getX()) - w.nombre:getTextSize().width - 24
            while #v > 3 and w.valor:getTextSize().width > libre do
                v = v:sub(1, -2)
                w.valor:setText(v .. '...')
            end
        end
    end
    -- selector
    local s = p.selector
    s.titulo:setText(AP.TITULO_ZONA[zona] or '')
    s.colores:setVisible(AP.ES_PARTE[zona] == true)
    s.atuendos:setVisible(zona == 'atuendo')
    s.accesorios:setVisible(zona == 'accesorios')
    if AP.ES_PARTE[zona] then
        for _, w in ipairs(s.colores.paleta:getChildren()) do w:setChecked(w.color == look[zona]) end
        s.colores.deshacer:setEnabled(#deshacer > 0)
        for _, w in ipairs(s.colores.combos:getChildren()) do
            local cc = w.colores
            w:setChecked(look.head == cc[1] and look.body == cc[2] and look.legs == cc[3] and look.feet == cc[4])
        end
    elseif zona == 'atuendo' then
        local lista = s.atuendos.lista
        lista:destroyChildren()
        for _, a in ipairs(datos.atuendos) do
            local w = g_ui.createWidget('CPAtuendo', lista)
            w:setChecked(a.lt == look.lt)
            w.figura:setOutfit({ type = a.lt, head = look.head, body = look.body, legs = look.legs, feet = look.feet })
            w.figura:setDirection(2)
            w.nombre:setText(nombreAtuendo(a.lt))
            w.onClick = function() barberiaAtuendo(a.lt) end
        end
        s.atuendos.texto:setText(#datos.atuendos > 1 and 'Los de tu clase y el que llevas.' or 'Solo tienes este atuendo.')
    else
        local a = atuendo(look.lt)
        local mascara = a and a.addons or 0
        for _, w in ipairs(s.accesorios.botones:getChildren()) do
            local puede = tieneAddons(mascara, w.valor)
            w:setChecked(w.valor == look.addons)
            w:setEnabled(puede)
            w:setTooltip(not puede and 'A\250n no lo tienes: se gana jugando' or nil)
        end
        s.accesorios.texto:setText(mascara == 0 and 'Este atuendo a\250n no tiene accesorios. Se ganan jugando.'
            or 'Solo los accesorios que ya ganaste.')
    end
    pintarPie()
end

local function guardar()
    table.insert(deshacer, copia(look))
    if #deshacer > 20 then table.remove(deshacer, 1) end
    aviso = nil
end

function barberiaColor(c)
    if not look or not A().ES_PARTE[zona] or look[zona] == c then return end
    guardar()
    look[zona] = c
    pintar()
end

function barberiaAtuendo(lt)
    if not look or look.lt == lt then return end
    guardar()
    look.lt = lt
    local a = atuendo(lt)
    if not tieneAddons(a and a.addons or 0, look.addons) then look.addons = 0 end
    pintar()
end

function barberiaAccesorios(v)
    if not look or look.addons == v then return end
    guardar()
    look.addons = v
    pintar()
end

local function girar()
    autoGiro = false
    dir = (dir + 1) % 4
    pintarFigura()
end

local function tick()
    if not barberiaAbierta() then return end
    if autoGiro then
        dir = (dir + 1) % 4
        pintarFigura()
    end
end

-- Construcción (una vez por panel) ------------------------------------------------------------------------------------
local estilos = false
local function construir(zonaContenido)
    if not estilos then
        g_ui.importStyle('/modules/client_entergame/apariencia')
        g_ui.importStyle('/modules/game_npctrade/templates/npc_barberia')
        estilos = true
    end
    p = g_ui.createWidget('Npc2Barberia', zonaContenido)
    local AP = A()
    for _ = 1, 9 do
        local b = g_ui.createWidget('CPBaldosa', p.escena.suelo)
        b:setSize({ width = 64, height = 64 })
        b:setItemId(AP.SUELO)
    end
    for _, z in ipairs(AP.ZONAS) do
        local w = g_ui.createWidget('CPZona', p.zonas)
        w.zona = z[1]
        w.nombre:setText(z[2])
        w.onClick = function() zona = z[1] pintar() end
    end
    for c = 0, AP.NUM_COLORES - 1 do
        local w = g_ui.createWidget('CPColor', p.selector.colores.paleta)
        w.color = c
        w:setBackgroundColor(getOutfitColor(c))
        w.onClick = function() barberiaColor(c) end
    end
    for _, a in ipairs(AP.ACCESORIOS) do
        local b = g_ui.createWidget('CPSeg', p.selector.accesorios.botones)
        b.valor = a[1]
        b:setText(a[2])
        b:setTextHorizontalAutoResize(false)
        b:setWidth(228)
        b.onClick = function() barberiaAccesorios(a[1]) end
    end
    for _, cb in ipairs(AP.COMBOS or {}) do
        local w = g_ui.createWidget('CPCombo', p.selector.colores.combos)
        w.colores = cb[2]
        w.nombre:setText(cb[1])
        for _, c in ipairs(cb[2]) do
            local m = g_ui.createWidget('UIWidget', w.muestras)
            m:setPhantom(true)
            m:setSize({ width = 14, height = 9 })
            m:setBackgroundColor(getOutfitColor(c))
        end
        w.onClick = function()
            if not look then return end
            guardar()
            for i, k in ipairs(A().PARTES) do look[k] = cb[2][i] end
            pintar()
        end
    end
    p.selector.colores.deshacer.onClick = function()
        local u = table.remove(deshacer)
        if u then look = u aviso = nil pintar() end
    end
    p.selector.colores.copiar.onClick = function()
        if not A().ES_PARTE[zona] then return end
        local c = look[zona]
        guardar()
        for _, k in ipairs(A().PARTES) do look[k] = c end
        pintar()
    end
    p.girar.onClick = girar
    p.cancelar.onClick = function() controllerNpcTrader:verConversacion() end
    p.aceptar.onClick = function() barberiaAceptar() end
end

-- Abrir / cerrar --------------------------------------------------------------------------------------------------------
function barberiaOfrecida(cid)
    return oferta ~= nil and oferta.cid == cid
end

function abrirBarberia(c)
    local d = c and c.dialogo
    if not vivo(d) or not barberiaOfrecida(c.creatureId) then return end
    if vivo(p) and p:getParent() ~= d.contenido then p:destroy() p = nil end
    if not vivo(p) then construir(d.contenido) end
    datos, look, deshacer, zona, aviso = nil, nil, {}, 'body', nil
    dir, autoGiro = 2, not (CrearPersonaje.sinMovimiento and CrearPersonaje.sinMovimiento())
    p:show()
    p:raise()
    pintar()
    enviar('P|' .. c.creatureId)
    removeEvent(giro)
    giro = cycleEvent(tick, GIRO_MS)
end

function cerrarBarberia()
    if vivo(p) then p:hide() end
    removeEvent(giro)
    giro = nil
    if pendiente then removeEvent(pendiente) pendiente = nil end
end

-- La conversación terminó (despedida, alejarse, desconectar)
function barberiaTerminarConversacion()
    cerrarBarberia()
    datos, look, deshacer, aviso = nil, nil, {}, nil
end

function barberiaAceptar()
    if not barberiaAbierta() or not datos or datos.error or not look or pendiente then return end
    if igual(look, datos.actual) then return end
    enviar(string.format('C|%d|%d|%d|%d|%d|%d|%d', datos.cid, look.lt, look.head, look.body, look.legs, look.feet,
        look.addons or 0))
    pendiente = scheduleEvent(function()
        pendiente = nil
        aviso = { texto = 'El servidor no contest\243. Int\233ntalo de nuevo.', color = color('error') }
        pintar()
    end, ESPERA)
    pintar()
end

-- Mensajes del servidor -----------------------------------------------------------------------------------------------
local function alOpcode(protocol, opcode, buffer)
    local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
    local ok, d = pcall(json.decode, resto)
    if not ok or type(d) ~= 'table' then return end
    local c = controllerNpcTrader
    if tipo == 'N' then
        oferta = d
        if c.dialogo and vivo(c.dialogo) and c.creatureId == d.cid then c:ponerBarberia(true) end
    elseif tipo == 'D' then
        if not barberiaAbierta() or c.creatureId ~= d.cid then return end
        datos = d
        if not d.error then
            datos.atuendos = d.atuendos or {}
            look = copia(d.actual)
        end
        pintar()
    elseif tipo == 'R' then
        if pendiente then removeEvent(pendiente) pendiente = nil end
        if not datos then return end
        datos.gratis, datos.precio, datos.oro = d.gratis, d.precio or datos.precio, d.oro or datos.oro
        if oferta then oferta.gratis = d.gratis end
        aviso = { texto = d.texto or '', color = d.ok and color('ok') or color('error') }
        if d.ok then
            datos.actual = copia(look)
            deshacer = {}
        end
        pintar()
    end
end

function barberiaIniciar()
    ProtocolGame.registerExtendedOpcode(OPCODE, alOpcode)
end

function barberiaTerminar()
    barberiaTerminarConversacion()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if vivo(p) then p:destroy() end
    p, oferta = nil, nil
end

-- La pestaña: visible solo con un barbero; con ella, las cuatro pestañas en su versión estrecha (npc_dialogo.otui)
function controllerNpcTrader:ponerBarberia(si)
    local d = self.dialogo
    if not vivo(d) then return end
    if d.barberia:isVisible() == si then return end
    for _, k in ipairs({ 'conversar', 'tienda', 'misiones' }) do
        d[k]:setStyle(si and 'Npc2PestanaEstrecha' or 'Npc2Pestana')
    end
    d.barberia:setVisible(si)
end

function controllerNpcTrader:verBarberia()
    if not barberiaOfrecida(self.creatureId) then return end
    if not barberiaAbierta() then
        modules.game_misiones.cerrarNpc2()
        if self.isTradeOpen then
            g_game.closeNpcTrade()
            self:cerrarSoloTienda()
        end
        local ok, err = pcall(abrirBarberia, self) -- 14-nov: un fallo al pintar no deja la charla encima de la pestaña
        if not ok then g_logger.error('[npc] abrir barberia: ' .. tostring(err)) end
    end
    self:marcarVista()
    self:enfocarEntrada()
end
