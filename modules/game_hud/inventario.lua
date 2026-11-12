-- OT-MMO (11-nov): INVENTARIO NUEVO, según la maqueta del usuario (vault OT-MMO/cliente/inventario-rediseno-2026-11-11).
-- Una ventana con pestañas (estilos en inventario.otui) que sustituye a Personaje cuando la opción «inventarioNuevo»
-- está marcada (Opciones > Interfaz). En pruebas: solo el staff (PARA_TODOS = false) y solo con el inventario combinado.
--
-- No hay lógica de objetos nueva: es otra piel sobre lo que ya existe.
--   · La ventana tiene los mismos ids que VentanaPersonaje: game_hud la pinta igual (nombre, clase, oro, stats, equipo).
--   · La barra de mochilas y la cuadrícula son las de mochilas.lua (MochilasCombinadas.estilo cambia solo los estilos);
--     aquí se añade encima, tras cada pintado: la casilla elegida, la categoría, «solo lo que coincide» y la vista en lista.
--   · Usar, Equipar, Mover, Dividir y Soltar mandan las órdenes normales del cliente sobre la casilla REAL del objeto
--     (g_game.use / equipItem / move): el servidor valida todo, igual que al arrastrar o al hacer clic derecho.
--   · Incrustaciones: la ventana de game_incrustaciones, abierta al lado (botón, o la pestaña Equipo: una fila por pieza).
--   · Pestañas: Inventario, Equipo y Atributos cambian la columna izquierda. Talentos y Reputación ocupan todo el ancho
--     con el CONTENIDO de sus módulos (game_talentos y game_reputacion lo mudan aquí con incrustar(panel) y lo devuelven
--     a su ventana de siempre al salir): la lógica y los opcodes son los suyos, aquí solo se les da sitio.
InventarioNuevo = {}
local N = InventarioNuevo

local PARA_TODOS = true -- 12-nov: abierto a todos (antes solo staff)
local MARGEN_CASILLAS = 100 -- bajo las pestañas: 10 + barra (82) + 8
local PESTANAS = {
    { 'inventario', 'Inventario', '/images/game/hud/iconos/bolsas' },
    { 'equipo', 'Equipo', '/images/game/hud/iconos/personaje' },
    { 'atributos', 'Atributos', '/modules/game_hud/images/inv/atributos' },
    { 'talentos', 'Talentos', '/images/game/hud/iconos/talentos', function() return modules.game_talentos end },
    { 'reputacion', 'Reputación', '/modules/game_hud/images/inv/reputacion', function() return modules.game_reputacion end },
}
-- Categorías del desplegable: por la categoría de mercado del objeto (la trae el cliente), más las piezas del catálogo
-- de equipo y las gemas, que son de Valdren.
local CATEGORIAS = {
    { 'todo', 'Todo' }, { 'equipo', 'Equipo' }, { 'consumibles', 'Consumibles' }, { 'herramientas', 'Herramientas' },
    { 'gemas', 'Gemas' }, { 'otros', 'Otros' },
}
local MERCADO = { [1] = 'equipo', [2] = 'equipo', [3] = 'equipo', [7] = 'equipo', [8] = 'equipo', [11] = 'equipo',
    [13] = 'equipo', [16] = 'equipo', [17] = 'equipo', [18] = 'equipo', [19] = 'equipo', [20] = 'equipo', [21] = 'equipo',
    [6] = 'consumibles', [10] = 'consumibles', [12] = 'consumibles', [14] = 'herramientas' }
local RANURAS = { -- pestaña Equipo: ranura, rótulo, id de la casilla en game_inventory
    { InventorySlotHead, 'Cabeza', 'helmet' }, { InventorySlotNeck, 'Collar', 'amulet' }, { InventorySlotBody, 'Torso', 'armor' },
    { InventorySlotLeft, 'Arma', 'sword' }, { InventorySlotRight, 'Mano izquierda', 'shield' }, { InventorySlotLeg, 'Piernas', 'legs' },
    { InventorySlotFeet, 'Pies', 'boots' }, { InventorySlotFinger, 'Anillo', 'ring' },
}

local ventana = nil
local pestana = 'inventario'
local categoria = 'todo'
local soloCoinciden = false
local elegido = nil -- { pos = {x,y,z}, id = id del objeto }
local marca = nil -- widget MarcaElegida (o fila marcada) de la casilla elegida
local ultimoTotal = 0
local desplazado, pintando = 0, false -- la cuadrícula se rehace en cada pintado: se conserva por dónde iba

local function permitido()
    return PARA_TODOS or (modules.game_staff and modules.game_staff.puede and modules.game_staff.puede()) or false
end
N.permitido = permitido

function N.activo()
    if not permitido() or not MochilasCombinadas.activa() then return false end
    local o = modules.client_options and modules.client_options.getOption and modules.client_options.getOption('inventarioNuevo')
    return o ~= false
end

function N.es(w) return w ~= nil and w.inventarioNuevo == true end

local function vista() return g_settings.getString('otmmoInventarioVista', 'rejilla') == 'lista' and 'lista' or 'rejilla' end
local function inc() return modules.game_incrustaciones and modules.game_incrustaciones.Incrustaciones end
local function aviso(t) modules.game_textmessage.displayStatusMessage(t) end
local function barra() return ventana and ventana:getChildById('barraMochilas') end

-- El objeto que hay AHORA en una posición del cliente (x 65535: y < 64 = ranura del equipo; y >= 64 = contenedor y - 64).
local function objetoEn(pos)
    local p = g_game.getLocalPlayer()
    if not p or not pos then return nil end
    if pos.y < 64 then return p:getInventoryItem(pos.y) end
    local c = g_game.getContainer(pos.y - 64)
    return c and not c:isClosed() and c:getItem(pos.z) or nil
end

--- El objeto elegido, si sigue en su casilla (si se movió o se gastó, ya no hay nada elegido).
function N.objeto()
    if not elegido then return nil end
    local it = objetoEn(elegido.pos)
    if not it or it:getId() ~= elegido.id then
        elegido = nil
        return nil
    end
    return it, elegido.pos
end

local function mismaPos(a, b) return a and b and a.x == b.x and a.y == b.y and a.z == b.z end

local function categoriaDe(it)
    if inc() and inc().esGema(it) then return 'gemas' end
    if HudBolsa.esPieza(it) then return 'equipo' end
    local md = it:getMarketData()
    return MERCADO[md and md.category or 0] or 'otros'
end

-- Botones -------------------------------------------------------------------------------------------------------------
local function pintarBotones()
    if not ventana then return end
    local it, pos = N.objeto()
    local puesto = it and pos.y < 64
    local a = ventana.acciones
    a.usar:setEnabled(it ~= nil)
    a.equipar:setEnabled(it ~= nil and (puesto or HudBolsa.esPieza(it)))
    a.equipar:setText(puesto and 'Quitar' or 'Equipar')
    a.mover:setEnabled(it ~= nil)
    a.dividir:setEnabled(it ~= nil and it:getCount() > 1)
    a.soltar:setEnabled(it ~= nil)
    ventana.gemasBoton:setEnabled(it ~= nil and HudBolsa.esPieza(it))
end

local function quitarMarca()
    if marca and not marca:isDestroyed() then
        if marca.esFila then marca:setChecked(false) else marca:destroy() end
    end
    marca = nil
end

local function marcar(w)
    quitarMarca()
    if not w or w:isDestroyed() then return end
    if w.esFila then
        w:setChecked(true)
        marca = w
    else
        marca = g_ui.createWidget('MarcaElegida', w)
        marca:setMargin(-w:getPaddingLeft())
    end
end

--- Elegir el objeto de una casilla (clic). No repinta: la casilla puede estar empezando un arrastre.
function N.elegir(pos, w)
    local it = objetoEn(pos)
    if not it then return end
    elegido = { pos = { x = pos.x, y = pos.y, z = pos.z }, id = it:getId() }
    marcar(w)
    pintarBotones()
end

-- Acciones (las órdenes de siempre; el servidor decide) ----------------------------------------------------------------
local function usar()
    local it = N.objeto()
    if not it then return end
    if it:isContainer() then
        g_game.open(it, nil)
    elseif it:isMultiUse() then
        modules.game_interface.startUseWith(it) -- «usar con»: apuntar con la cruz
    else
        g_game.use(it)
    end
end

local function equipar()
    local it = N.objeto()
    if it then g_game.equipItem(it) end -- puesto: lo quita; en la bolsa: lo pone (clase y nivel los mira el servidor)
end

-- Destino «donde quepa» dentro del contenedor de una casilla (índice 255, Container::queryDestination).
local function dondeQuepa(pos) return { x = 65535, y = pos.y, z = 255 } end

local function mover(boton)
    local it = N.objeto()
    local b = barra()
    if not it or not b then return end
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    local hay = false
    for n = 1, 5 do
        local r = b.ranuras:getChildByIndex(n)
        local destino = r.position
        if r:getItem() and destino then
            hay = true
            menu:addOption(string.format('A la mochila %d  (%s)', n, r.cuenta:getText()), function()
                local o = N.objeto()
                if o then g_game.move(o, destino, o:getCount()) end
            end)
        end
    end
    if not hay then
        menu:destroy()
        return aviso('No llevas ninguna mochila en la barra.')
    end
    local r = boton:getRect()
    menu:display({ x = r.x, y = r.y - 4 })
end

local function dividir()
    local it, pos = N.objeto()
    if not it or it:getCount() < 2 then return end
    if pos.y < 64 then return aviso('Primero pasa el montón a una mochila.') end
    -- en su misma mochila; si está llena, en la primera de la barra con sitio (soltar sobre la mochila = dentro)
    local destino = dondeQuepa(pos)
    local c = g_game.getContainer(pos.y - 64)
    if c and c:getItemsCount() >= c:getCapacity() then
        destino = nil
        local b = barra()
        for n = 1, 5 do
            local r = b and b.ranuras:getChildByIndex(n)
            local u, t = (r and r.cuenta:getText() or ''):match('^(%d+)/(%d+)$')
            if r and r.position and r:getItem() and u and tonumber(u) < tonumber(t) then destino = r.position break end
        end
        if not destino then return aviso('No tienes una casilla libre para separar el montón.') end
    end
    if modules.client_options.getOption('moveStack') then
        g_game.move(it, destino, math.floor(it:getCount() / 2)) -- con «mover el montón entero» no hay diálogo: la mitad
    else
        modules.game_interface.moveStackableItem(it, destino) -- diálogo de cantidad de siempre
    end
end

local cajaSoltar = nil
local function soltar()
    local it = N.objeto()
    local p = g_game.getLocalPlayer()
    if not it or not p then return end
    local suelo = p:getPosition()
    if it:getCount() > 1 then
        return modules.game_interface.moveStackableItem(it, suelo)
    end
    if cajaSoltar then cajaSoltar:destroy() cajaSoltar = nil end
    local function cerrar() if cajaSoltar then cajaSoltar:destroy() cajaSoltar = nil end end
    cajaSoltar = displayGeneralBox('Soltar', '¿Dejar este objeto en el suelo, a tus pies?\nCualquiera podrá recogerlo.',
        { { text = 'Soltar', callback = function()
            cerrar()
            local o = N.objeto()
            if o then g_game.move(o, suelo, 1) end
        end }, { text = 'Cancelar', callback = cerrar } }, nil, cerrar)
end

local function verIncrustaciones()
    local it, pos = N.objeto()
    if it and inc() then inc().abrir(it, pos, ventana) end
end

-- Pestañas --------------------------------------------------------------------------------------------------------------
local TITULOS = { inventario = 'Inventario', equipo = 'Equipo', atributos = 'Atributos', talentos = 'Talentos', reputacion = 'Reputación' }
-- Lo de la columna derecha (el personaje): se oculta en las pestañas que ocupan todo el ancho.
local DERECHA = { 'centro', 'fondo', 'equipo', 'nombre', 'clase', 'pozoResumen', 'cartera', 'divisorCartera', 'resumen',
    'gemasBoton', 'detalleBoton' }
local hospedado = nil -- módulo cuyo contenido está ahora dentro de la ventana

-- El módulo de una pestaña incrustada (nil en las demás).
local function moduloDe(id)
    for _, t in ipairs(PESTANAS) do
        if t[1] == id and t[4] then return t[4]() end
    end
end

--- Devuelve a su ventana de siempre el contenido que esté incrustado (al cambiar de pestaña, cerrar o rehacer la ventana).
function N.soltar()
    if hospedado and hospedado.incrustar then hospedado.incrustar(nil) end
    hospedado = nil
end

local function pintarEquipo()
    if not ventana or pestana ~= 'equipo' then return end
    local lista = ventana.listaEquipo
    lista:destroyChildren()
    local p = g_game.getLocalPlayer()
    local sinNombre = {}
    for _, r in ipairs(RANURAS) do
        local pos = { x = 65535, y = r[1], z = 0 }
        local it = p and p:getInventoryItem(r[1])
        local f = g_ui.createWidget('FilaEquipo', lista)
        f.esFila = true
        f.ranura:setText(r[2])
        f.casilla:setItem(it)
        if it then
            ItemsDatabase.setCalidad(f.casilla, it)
            local d = inc() and inc().de(pos)
            -- el nombre en español (el mismo pedido que el buscador); mientras llega, el que viene con las gemas
            local nombre = MochilasCombinadas.nombre(pos, it)
            if not nombre then
                sinNombre[#sinNombre + 1] = { pos = pos, it = it }
                nombre = d and d.nm or ''
            end
            f.nombre:setText(nombre ~= '' and nombre:gsub('^%l', string.upper) or '...')
            local n, puestas = d and d.n or 0, 0
            for i = 1, n do if d.g and d.g[i] and (d.g[i].i or 0) > 0 then puestas = puestas + 1 end end
            f.gemas:setText(not d and '' or (n == 0 and 'Sin engarces' or string.format('%d de %d %s', puestas, n, n == 1 and 'engarce' or 'engarces')))
            if n > 0 then f.gemas:setColor(OtmmoTheme.color.text) end
            if inc() then inc().marcar(f.casilla, pos) end
            f:setTooltip((inc() and inc().texto(pos)) or 'Clic: ver sus incrustaciones.')
            f.onClick = function(self)
                N.elegir(pos, self)
                verIncrustaciones()
            end
            if elegido and mismaPos(elegido.pos, pos) then marcar(f) end
        else
            f.nombre:setText('Vacío')
            f.nombre:setColor(OtmmoTheme.color.text2 or '#9AA7AE')
            f.casilla:setOpacity(0.55)
            f:setEnabled(false)
        end
    end
    if #sinNombre > 0 then MochilasCombinadas.pedirNombres(sinNombre) end
end

function N.pestana(id)
    if not ventana then return end
    local m = moduloDe(id)
    if m and not m.incrustar then return end -- módulo sin cargar o viejo: la pestaña no hace nada
    N.soltar()
    pestana = id
    for _, t in ipairs(PESTANAS) do
        local b = ventana.pestanas:getChildById('pest_' .. t[1])
        if b then b:setOn(t[1] == id) end
    end
    local inv = id == 'inventario'
    ventana.cartela.titulo:setText(TITULOS[id] or 'Inventario')
    for _, w in ipairs({ ventana.casillas, ventana.scrollBolsas, ventana.capacidad, ventana.acciones }) do w:setVisible(inv) end
    if barra() then barra():setVisible(inv) end
    if not inv then ventana.vacio:hide() end
    ventana.listaEquipo:setVisible(id == 'equipo')
    ventana.stats:setVisible(id == 'atributos')
    for _, d in ipairs(DERECHA) do ventana[d]:setVisible(m == nil) end
    ventana.anfitrion:setVisible(m ~= nil)
    if m and ventana:isVisible() then
        hospedado = m
        m.incrustar(ventana.anfitrion)
    end
    if id == 'equipo' then pintarEquipo() end
    HudBolsa.pintar()
end

--- Para game_talentos y game_reputacion (su tecla, su botón o el servidor piden abrirlos): con el inventario nuevo en
--- uso, abre la ventana en esa pestaña; si ya estaba abierta en ella, la cierra. false = no se usa el inventario nuevo.
function N.alternarPestana(id, soloAbrir)
    if not ventana or ventana:isDestroyed() or not N.es(ventana) or not N.activo() then return false end
    if ventana:isVisible() and pestana == id then
        if not soloAbrir then togglePersonaje() end
        return true
    end
    pestana = id
    if ventana:isVisible() then N.pestana(id) else togglePersonaje() end -- al abrirse se coloca en su pestaña
    return true
end

--- La barra de mochilas del HUD (mochilas.lua) abre el inventario en la pestaña Inventario.
function N.irAInventario()
    if ventana and not ventana:isDestroyed() and N.es(ventana) and ventana:isVisible() then
        if pestana ~= 'inventario' then N.pestana('inventario') end
    else
        pestana = 'inventario'
    end
end

--- game_hud acaba de ocultar la ventana.
function N.alCerrar(w)
    if N.es(w) then N.soltar() end
end

-- Tras cada pintado de la cuadrícula (game_hud.pintarBolsas) -----------------------------------------------------------
local function cablearBarra(b)
    if b.cableada then return end
    b.cableada = true
    b.embudo.onClick = function(self)
        soloCoinciden = not soloCoinciden
        self:setOn(soloCoinciden)
        HudBolsa.pintar()
    end
    b.categoria.onClick = function(self)
        local menu = g_ui.createWidget('PopupMenu')
        menu:setGameMenu(true)
        for _, c in ipairs(CATEGORIAS) do
            menu:addOption(c[2], function()
                categoria = c[1]
                self:setText(c[2])
                self:setOn(categoria ~= 'todo')
                HudBolsa.pintar()
            end)
        end
        local r = self:getRect()
        menu:display({ x = r.x, y = r.y + r.height })
    end
    local function poner(v)
        g_settings.set('otmmoInventarioVista', v)
        HudBolsa.pintar()
    end
    b.vistaRejilla.onClick = function() poner('rejilla') end
    b.vistaLista.onClick = function() poner('lista') end
end

local function alPulsar(w, pos)
    if w.invElegir then return end
    w.invElegir = true
    local antes = w.onMousePress
    w.onMousePress = function(self, mpos, boton)
        if boton == MouseLeftButton and self:getItem() and N.es(ventana) then N.elegir(self.position or pos, self) end
        if antes then return antes(self, mpos, boton) end
        return false
    end
    -- doble clic: usar (lo detecta UIWidget::onMousePress, 200 ms)
    w.onDoubleClick = function(self)
        if not (self:getItem() and N.es(ventana)) then return false end
        N.elegir(self.position or pos, self)
        usar()
        return true
    end
end

-- Las casillas del muñeco también se eligen con un clic.
local function cablearEquipo()
    local ic = modules.game_inventory and modules.game_inventory.inventoryController
    local panel = ic and ic.ui and ic.ui.onPanel
    if not panel then return end
    for _, r in ipairs(RANURAS) do
        local caja = panel[r[3]]
        local w = caja and caja.item
        if w then
            local pos = { x = 65535, y = r[1], z = 0 }
            alPulsar(w, pos)
            if elegido and mismaPos(elegido.pos, pos) and w:getItem() then marcar(w) end
        end
    end
end

--- Antes de que mochilas.lua rehaga la cuadrícula: desde aquí los cambios de la barra de desplazamiento no cuentan.
function N.antesDePintar(w)
    if N.es(w) then pintando = true end
end

function N.despuesDePintar(w)
    if not N.es(w) then return end
    ventana = w
    scheduleEvent(function()
        if not w:isDestroyed() then w.scrollBolsas:setValue(desplazado) end
        pintando = false
    end, 20)
    local b = barra()
    if b then
        cablearBarra(b)
        b:setVisible(pestana == 'inventario')
        b.embudo:setOn(soloCoinciden)
        b.vistaRejilla:setOn(vista() == 'rejilla')
        b.vistaLista:setOn(vista() == 'lista')
        for n = 1, 5 do
            local r = b.ranuras:getChildByIndex(n)
            r.mas:setVisible(r:getItem() == nil)
        end
    end
    if pestana ~= 'inventario' then w.vacio:hide() end
    N.objeto() -- si el elegido ya no está, se suelta
    quitarMarca() -- las casillas se rehicieron; la del muñeco no, y hay que quitársela
    local bloque = w.casillas:getChildByIndex(1)
    if bloque and bloque.rejilla then
        local hayFiltro = categoria ~= 'todo' or (b and b.buscar:getText():gsub('%s', '') ~= '')
        local enLista = vista() == 'lista'
        local visibles, filas, sinNombre = 0, {}, {}
        for _, c in ipairs(bloque.rejilla:getChildren()) do
            local it = c:getItem()
            if categoria ~= 'todo' and (not it or categoriaDe(it) ~= categoria) then c:setOpacity(0.2) end
            local coincide = c:getOpacity() > 0.5
            if soloCoinciden and hayFiltro and not coincide then
                c:hide()
            else
                visibles = visibles + 1
            end
            if it then
                alPulsar(c)
                if elegido and mismaPos(elegido.pos, c.position) and not enLista then marcar(c) end
                if enLista and (coincide or not hayFiltro) then filas[#filas + 1] = c end
            end
        end
        bloque.rejilla:setVisible(not enLista)
        bloque.lista:setVisible(enLista)
        if enLista then
            for _, c in ipairs(filas) do
                local it = c:getItem()
                local f = g_ui.createWidget('FilaInventario', bloque.lista)
                f.esFila = true
                f.casilla:setItem(it)
                f.casilla.position = c.position
                f.casilla.casillaBolsa = true
                HudBolsa.decorar(f.casilla, it)
                alPulsar(f.casilla)
                local nombre = MochilasCombinadas.nombre(c.position, it)
                if not nombre then
                    sinNombre[#sinNombre + 1] = { pos = c.position, it = it }
                    local md = it:getMarketData()
                    nombre = md and md.name or ''
                end
                f.nombre:setText((nombre:gsub('^%l', string.upper)))
                f.cantidad:setText(it:getCount() > 1 and ('x' .. it:getCount()) or '')
                f.onClick = function(self) N.elegir(c.position, self) end
                f.onDoubleClick = function(self) N.elegir(c.position, self) usar() return true end
                f.casilla.onMousePress = function(self, mpos, boton)
                    if boton == MouseLeftButton then N.elegir(c.position, f) end
                    return false
                end
                f.casilla.onDoubleClick = function() return f:onDoubleClick() end
                if elegido and mismaPos(elegido.pos, c.position) then marcar(f) end
            end
            if #sinNombre > 0 then MochilasCombinadas.pedirNombres(sinNombre) end
            bloque:setHeight(30 + 8 + math.max(1, #filas) * 40)
        else
            bloque:setHeight(MochilasCombinadas.estilo.alto(visibles))
        end
    end
    cablearEquipo()
    pintarEquipo()
    pintarBotones()
end

-- Capacidad y vitales ---------------------------------------------------------------------------------------------------
--- Peso que llevas / peso máximo. Devuelve true si la ventana es la nueva (game_hud no pinta la suya).
function N.pintarCarga(w)
    local p = g_game.getLocalPlayer()
    if p and p:getTotalCapacity() > 0 then ultimoTotal = p:getTotalCapacity() end -- a veces llega 0: el último bueno
    if not N.es(w) or not p then return N.es(w) end
    local c = w.capacidad
    local libre, total = p:getFreeCapacity(), ultimoTotal
    if total <= 0 then
        c.valor:setText(HudBolsa.miles(libre) .. ' libre')
        c.barra:hide()
        return true
    end
    local llevas = math.max(0, total - libre)
    local justa = libre / total <= 0.2
    c.valor:setText(HudBolsa.miles(llevas) .. ' / ' .. HudBolsa.miles(total))
    c.valor:setColor(justa and OtmmoTheme.color.hp or OtmmoTheme.color.text)
    c.barra:show()
    c.barra.lleno:setWidth(math.floor((c.barra:getWidth() - 2) * math.min(1, llevas / total)))
    c.barra.lleno:setBackgroundColor(justa and OtmmoTheme.color.hp or OtmmoTheme.color.accent)
    return true
end

function N.vitales(w)
    local p = g_game.getLocalPlayer()
    if not N.es(w) or not p then return end
    local function poner(fila, actual, maximo)
        local ancho = fila.barra:getWidth() - 2
        fila.barra.fill:setWidth(maximo > 0 and math.floor(ancho * math.min(1, actual / maximo)) or 0)
        fila.barra.text:setText(HudBolsa.miles(actual) .. ' / ' .. HudBolsa.miles(maximo))
    end
    poner(w.resumen.vida, p:getHealth(), p:getMaxHealth())
    poner(w.resumen.mana, p:getMana(), p:getMaxMana())
end

-- Montaje ---------------------------------------------------------------------------------------------------------------
--- game_hud acaba de crear la ventana con el estilo VentanaInventario.
function N.montar(w)
    ventana = w
    w.inventarioNuevo = true
    elegido, marca, pestana = nil, nil, 'inventario'
    N.soltar()
    for _, t in ipairs(PESTANAS) do
        local b = g_ui.createWidget('PestanaInventario', w.pestanas)
        b:setId('pest_' .. t[1]) -- con prefijo: otros módulos buscan «talentos», «equipo»... desde la raíz
        b:setText(t[2])
        b:setIcon(t[3])
        b.onClick = function() N.pestana(t[1]) end
    end
    w.pestanas:getChildById('pest_inventario'):setOn(true)
    local a = w.acciones
    a.usar.onClick = usar
    a.equipar.onClick = equipar
    a.mover.onClick = function(self) mover(self) end
    a.dividir.onClick = dividir
    a.soltar.onClick = soltar
    a.usar:setTooltip('Usa el objeto elegido (los que se usan sobre algo: apunta con la cruz)')
    a.equipar:setTooltip('Pone la pieza elegida; si ya la llevas puesta, la quita')
    a.mover:setTooltip('Pasa el objeto elegido a otra mochila de la barra')
    a.dividir:setTooltip('Separa parte del montón elegido')
    a.soltar:setTooltip('Deja el objeto elegido en el suelo, a tus pies')
    w.gemasBoton.onClick = verIncrustaciones
    local r = w.resumen
    r.vida.icono:setImageSource('/images/game/hud/iconos/corazon')
    r.vida.etiqueta:setText('Vida')
    r.vida.barra.fill:setBackgroundColor(OtmmoTheme.color.hp)
    r.mana.icono:setImageSource('/images/game/hud/iconos/gota')
    r.mana.etiqueta:setText('Maná')
    r.mana.barra.fill:setBackgroundColor(OtmmoTheme.color.mana)
    r.velocidad.etiqueta:setText('Velocidad')
    local ala = g_ui.createWidget('UIWidget', r.velocidad) -- su ícono, alineado con el corazón y la gota
    ala:setPhantom(true)
    ala:setImageSource('/modules/game_hud/images/inv/velocidad')
    ala:setImageColor(OtmmoTheme.color.text2)
    ala:setSize({ width = 14, height = 14 })
    ala:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    ala:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    ala:setMarginLeft(-1)
    r.velocidad.etiqueta:setMarginLeft(20)
    for _, f in ipairs({ r.vida, r.mana, r.velocidad }) do f.valor:setText('-') end
    w.scrollBolsas.onValueChange = function(_, v) if not pintando then desplazado = v end end
    OtmmoVentanas.moverCon(w, w.cartela, 'inventarioNuevo')
    pintarBotones()
end

--- Al abrirla: centrada (un poco arriba, para no tapar la barra de acción) si el jugador no la movió.
function N.alAbrir(w)
    if not N.es(w) then return end
    ventana = w
    if not w.movida then
        w:breakAnchors()
        w:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        w:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        w:setMarginTop(-math.min(40, math.max(0, math.floor((w:getParent():getHeight() - w:getHeight()) / 2))))
    end
    w.casillas:setMarginTop(MARGEN_CASILLAS)
    N.pestana(pestana) -- lo que toca ver; si es Talentos o Reputación, su contenido se muda aquí
    N.pintarCarga(w)
    N.vitales(w)
    pintarBotones()
end

--- Estilos de la barra y de la cuadrícula de mochilas.lua para la ventana que está en uso.
function N.estilos(nuevo)
    local e = MochilasCombinadas.estilo
    e.barra = nuevo and 'BarraMochilasNueva' or 'BarraMochilas'
    e.bloque = nuevo and 'BloqueInventario' or 'BloqueBolsa'
    e.casilla = nuevo and 'CasillaInventario' or 'CasillaBolsa'
    e.alto = nuevo and function(total) return 34 + math.max(1, math.ceil(total / 8)) * 56 end
        or function(total) return 44 + math.ceil(total / 8) * 36 end
end

-- El peso máximo llega en un paquete (habilidades) y otro (estado) lo deja en 0 a cada golpe: se guarda el último
-- bueno desde que carga el módulo, también el que llega al entrar, antes de que exista la ventana.
local function alCambiarTotal(_, total)
    if total and total > 0 then ultimoTotal = total end
end
function N.iniciar() connect(LocalPlayer, { onTotalCapacityChange = alCambiarTotal }) end
function N.terminar() disconnect(LocalPlayer, { onTotalCapacityChange = alCambiarTotal }) end

function N.reiniciar()
    N.soltar()
    elegido, marca, categoria, soloCoinciden, pestana = nil, nil, 'todo', false, 'inventario'
    desplazado, pintando, ultimoTotal = 0, false, 0
    if cajaSoltar then cajaSoltar:destroy() cajaSoltar = nil end
end

--- Para el arnés de pruebas y la consola.
function N.estado()
    local it, pos = N.objeto()
    return string.format('pestana=%s categoria=%s solo=%s vista=%s elegido=%s', pestana, categoria, tostring(soloCoinciden), vista(),
        it and string.format('%dx%d@%d/%d', it:getId(), it:getCount(), pos.y, pos.z) or '-')
end
