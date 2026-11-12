-- OT-MMO (11-nov): INVENTARIO COMBINADO (barra de 5 mochilas + una sola cuadrícula). Opción «inventarioCombinado»
-- (Opciones > Interfaz); mientras está en pruebas solo la ve el staff (PARA_TODOS = false). La vista clásica (tarjetas por
-- bolsa, game_hud.pintarBolsas) sigue igual para todos los demás.
--
-- Diseño (nada cambia en el servidor):
--   · Mochila 1 = la de la ranura de la espalda. Mochilas 2-5 = las cuatro primeras bolsas que hay DENTRO de la 1. Es la
--     misma estructura de Tibia de siempre (contenedores dentro de contenedores), así que la regla de muerte no cambia:
--     al morir se pierde la mochila de la espalda con todo lo que lleva (Blessings.DropLoot, solo CONST_SLOT_BACKPACK,
--     con su probabilidad por bendiciones / amuleto de pérdida / calavera), es decir, las cinco a la vez.
--   · La vista es solo presentación: cada casilla es la casilla REAL de su contenedor abierto (getSlotPosition), así
--     que mover, apilar, usar, soltar al suelo, depositar o comerciar van al servidor exactamente como en las ventanas
--     clásicas y el servidor decide (meter una mochila dentro de sí misma lo rechaza Canary).
--   · El cliente no sabe qué contenedor abierto es qué bolsa (containerItem llega sin posición). Por eso cada bolsa hija
--     se abre a petición con su casilla en la mochila 1 y la casilla se sigue con los avisos del contenedor (añadir en
--     la casilla k corre las de detrás, quitar las devuelve). Si una bolsa sale de la mochila 1, su contenedor se cierra.
--   · Si la mochila 1 lleva más de 4 bolsas, la quinta y siguientes son objetos normales en la cuadrícula (clic derecho
--     las abre en su ventana de siempre).
-- 12-nov:
--   · Barra del HUD (abajo a la derecha, sobre el micromenú, como las bolsas de WoW): las mismas 5 casillas, siempre a la
--     vista con el inventario combinado y oculta mientras el inventario está abierto. Por eso las bolsas se abren (ocultas)
--     al entrar aunque no se abra el inventario. Soltar en una mochila = meterlo dentro, el montón entero sin diálogo; en el
--     «+», solo mochilas (soltarEnBarra, la misma regla que la barra del inventario). Clic = abrir el inventario con esa
--     mochila resaltada.
--   · «Organizar» (botón de la barra del inventario): lo hace el servidor (server/scripts/organizar.lua, opcode 128).
--     Clic derecho en una casilla de cualquiera de las dos barras: «Organizar: ignorar / incluir esta mochila» (la marca
--     la guarda el servidor por personaje y por PUESTO canónico: 1 = espalda, 2-5 = las bolsas de la mochila 1 contadas
--     desde la más antigua, aunque el jugador haya reordenado la barra a mano). Ignorada: candado y casilla atenuada.
local PARA_TODOS = true -- 12-nov: abierto a todos (antes solo staff)
local MAX_HIJAS = 4
local BUSCAR_OP = 143 -- mismo opcode que game_hud (equipo.lua): «N|x,y,z;x,y,z...» pide nombres en español
local ORGANIZAR_OP = 128 -- server/scripts/organizar.lua: «O|k,k...» organizar, «I|k|1/0» ignorar, «E» estado

MochilasCombinadas = {}
local MC = MochilasCombinadas

local raiz = nil -- Container de la mochila 1
local hijas = {} -- [containerId] = { c = Container, slot = casilla en raiz }
local orden = {} -- containerIds de las hijas en el orden de la barra
local pedidos = {} -- { tipo = 'raiz'|'hija', id = itemId, slot = n, t = ms }
local barra = nil -- widget de la barra + buscador
local resaltada = nil -- containerId (o 'raiz') cuyas casillas se resaltan al pasar por la barra
local nombres = {} -- [x:y:z:id] = nombre en español (respuesta «N» del servidor)
local pedidosNombre = {} -- [x:y:z:id] = true: ya pedidos
local ultimoModo = nil
local barraHud = nil -- barra del HUD (abajo a la derecha)
local ignoradas = 0 -- del servidor: bit k-1 = la mochila del puesto canónico k no se toca al organizar
local estadoPedido = false
local irA = nil -- clave de la sección a la que llevar la cuadrícula al abrir desde la barra del HUD
-- Estilos de la barra, la tarjeta y las casillas, y alto de la tarjeta según sus casillas. El inventario nuevo
-- (inventario.lua) pone los suyos; lo demás es igual en las dos ventanas.
MC.estilo = { barra = 'BarraMochilas', bloque = 'BloqueBolsa', casilla = 'CasillaBolsa',
    alto = function(total) return 44 + math.ceil(total / 8) * 36 end }

local function permitido()
    return PARA_TODOS or (modules.game_staff and modules.game_staff.puede and modules.game_staff.puede()) or false
end
MC.permitido = permitido

function MC.activa()
    if not permitido() then return false end
    local o = modules.client_options and modules.client_options.getOption and modules.client_options.getOption('inventarioCombinado')
    return o ~= false
end

local function vivo(c) return c and not c:isClosed() end

local function espalda()
    local p = g_game.getLocalPlayer()
    return p and p:getInventoryItem(InventorySlotBack)
end

local function ocultarVentana(c)
    scheduleEvent(function() if c.window and c.window:isVisible() then c.window:hide() end end, 1)
end

local function limpiarPedidos()
    local ahora = g_clock.millis()
    for i = #pedidos, 1, -1 do
        if ahora - pedidos[i].t > 1500 then table.remove(pedidos, i) end
    end
end

local function hijaEnSlot(s)
    for id, h in pairs(hijas) do
        if h.slot == s then return id, h end
    end
end

local function quitarHija(id, cerrar)
    local h = hijas[id]
    hijas[id] = nil
    for i, o in ipairs(orden) do
        if o == id then table.remove(orden, i) break end
    end
    if cerrar and h and vivo(h.c) then g_game.close(h.c) end
end

-- Todo lo que abrimos, cerrado (al cambiar de vista o al perder la mochila de la espalda).
function MC.soltar(cerrarRaiz)
    for id in pairs(hijas) do quitarHija(id, true) end
    hijas, orden, pedidos = {}, {}, {}
    if cerrarRaiz and vivo(raiz) then g_game.close(raiz) end
    raiz = nil
end

-- ¿Este contenedor abierto es la mochila de la espalda? (raíz y del mismo tipo de objeto)
local function pareceRaiz(c, b)
    local it = c:getContainerItem()
    return b and it and not c:hasParent() and it:getId() == b:getId()
end

-- El servidor descarta un «usar» que llega demasiado pronto tras otro (agotamiento de acciones) y entonces no
-- contesta: si un pedido no llega en 1,5 s se olvida y se vuelve a pedir. Entre una bolsa y la siguiente, 350 ms.
local vigia, siguiente = nil, nil
local function vigilar()
    removeEvent(vigia)
    vigia = scheduleEvent(function() vigia = nil MC.asegurar() end, 1600)
end
local function luego()
    removeEvent(siguiente)
    siguiente = scheduleEvent(function() siguiente = nil MC.asegurar() HudBolsa.pintar() end, 350)
end

function MC.asegurar()
    if not MC.activa() then return end
    limpiarPedidos()
    local b = espalda()
    if vivo(raiz) and (not b or raiz:getContainerItem():getId() ~= b:getId()) then
        MC.soltar(true) -- cambió la mochila de la espalda
    end
    if not b or not b:isContainer() then return end
    if not vivo(raiz) then
        raiz = nil
        -- ¿ya abierta (por el servidor al entrar o desde la vista clásica)? Pedirla otra vez la CERRARÍA (alterna)
        for id = 0, 31 do
            local c = g_game.getContainer(id)
            if c and vivo(c) and pareceRaiz(c, b) then raiz = c ocultarVentana(c) break end
        end
        if not raiz then
            for _, p in ipairs(pedidos) do if p.tipo == 'raiz' then return end end
            pedidos[#pedidos + 1] = { tipo = 'raiz', id = b:getId(), t = g_clock.millis() }
            g_game.open(b, nil)
            vigilar()
            return
        end
    end
    -- Bolsas de la barra: las MAX_HIJAS bolsas MÁS ANTIGUAS de la mochila 1, de cualquier tipo y aunque se repitan.
    -- Canary mete lo nuevo al principio, así que las más antiguas son las de las últimas casillas: recorrerla de atrás
    -- adelante da un orden estable (el mismo dentro de la sesión y al volver a entrar). Las que sobran son objetos.
    -- (11-nov, fallo del usuario: se cogían las primeras casillas, o sea las ÚLTIMAS que entraban, y el orden cambiaba
    -- al reconectar.)
    local elegidas = {} -- [casilla] = true
    local n = 0
    for s = raiz:getItemsCount() - 1, 0, -1 do
        local it = raiz:getItem(s)
        if it and it:isContainer() and n < MAX_HIJAS then
            elegidas[s] = true
            n = n + 1
        end
    end
    for id, h in pairs(hijas) do
        if not elegidas[h.slot] then quitarHija(id, true) end -- ya no le toca (p. ej. se movió dentro de la mochila 1)
    end
    -- se abren DE UNA EN UNA: el cliente elige el id del contenedor nuevo (el primero libre) y dos peticiones seguidas
    -- saldrían con el mismo id, así que la segunda reemplazaría a la primera en el servidor.
    for _, p in ipairs(pedidos) do if p.tipo == 'hija' then return end end
    for s = raiz:getItemsCount() - 1, 0, -1 do
        local it = raiz:getItem(s)
        if elegidas[s] and not hijaEnSlot(s) then
            -- Canary vuelve a abrir al entrar las bolsas que estaban abiertas: si hay una del mismo tipo abierta y sin
            -- dueño, se cierra antes (pedir abrir una bolsa ya abierta la CERRARÍA: el servidor alterna). Cerrar y abrir
            -- van en orden por la misma conexión.
            for cid = 0, 31 do
                local o = g_game.getContainer(cid)
                if o and vivo(o) and o:hasParent() and not MC.esNuestro(o) and o:getContainerItem()
                    and o:getContainerItem():getId() == it:getId() then
                    g_game.close(o) -- todas las del mismo tipo: la reabierta puede ser una de dentro de otra
                end
            end
            pedidos[#pedidos + 1] = { tipo = 'hija', id = it:getId(), slot = s, t = g_clock.millis() }
            g_game.open(it, nil)
            vigilar()
            return
        end
    end
end

-- Eventos de contenedor (los conecta game_hud; devuelven true si el contenedor es nuestro) ------------------------------
function MC.onOpen(c, previo)
    if previo and previo == raiz then
        raiz = c
        ocultarVentana(c)
        -- el contenido vino entero: las hijas que ya no están en su casilla, fuera
        for id, h in pairs(hijas) do
            local it = c:getItem(h.slot)
            if not it or not it:isContainer() or it:getId() ~= h.c:getContainerItem():getId() then quitarHija(id, true) end
        end
        MC.asegurar()
        return true
    end
    if previo and hijas[previo:getId()] then
        hijas[previo:getId()].c = c
        ocultarVentana(c)
        return true
    end
    local id = c:getContainerItem() and c:getContainerItem():getId()
    for i, p in ipairs(pedidos) do
        if p.id == id and ((p.tipo == 'raiz') == not c:hasParent()) then
            table.remove(pedidos, i)
            if p.tipo == 'raiz' then
                raiz = c
            else
                hijas[c:getId()] = { c = c, slot = p.slot }
                table.insert(orden, c:getId())
            end
            ocultarVentana(c)
            luego()
            return true
        end
    end
    return false
end

function MC.onClose(c)
    if c == raiz then
        raiz = nil
        for id in pairs(hijas) do quitarHija(id, true) end
        return true
    end
    local h = hijas[c:getId()]
    if h and h.c == c then
        quitarHija(c:getId(), false)
        return true
    end
    return false
end

function MC.esNuestro(c)
    return c == raiz or (hijas[c:getId()] ~= nil and hijas[c:getId()].c == c)
end

function MC.onAddItem(c, slot)
    if c == raiz then
        for _, h in pairs(hijas) do if h.slot >= slot then h.slot = h.slot + 1 end end
        for _, p in ipairs(pedidos) do if p.tipo == 'hija' and p.slot >= slot then p.slot = p.slot + 1 end end
        luego()
        return true
    end
    return MC.esNuestro(c)
end

function MC.onRemoveItem(c, slot)
    if c == raiz then
        local id = hijaEnSlot(slot)
        if id then quitarHija(id, true) end -- la bolsa salió de la mochila 1
        for i = #pedidos, 1, -1 do
            local p = pedidos[i]
            if p.tipo == 'hija' and p.slot == slot then table.remove(pedidos, i) end
        end
        for _, h in pairs(hijas) do if h.slot > slot then h.slot = h.slot - 1 end end
        for _, p in ipairs(pedidos) do if p.tipo == 'hija' and p.slot > slot then p.slot = p.slot - 1 end end
        luego()
        return true
    end
    return MC.esNuestro(c)
end

-- Barra y buscador ------------------------------------------------------------------------------------------------------
local function aviso(t) modules.game_textmessage.displayStatusMessage(t) end

-- entero = el montón entero, sin el diálogo de cantidad (la barra del HUD).
local function moverA(item, pos, entero)
    if item:getCount() > 1 and not entero then
        modules.game_interface.moveStackableItem(item, pos)
    else
        g_game.move(item, pos, item:getCount())
    end
end

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if protocolo then protocolo:sendExtendedOpcode(ORGANIZAR_OP, texto) end
end

-- Soltar algo en una casilla de una barra (la del inventario o la del HUD). n = 1..5; self.position = la mochila de esa
-- casilla (nil si está vacía); entero = mover el montón entero (HUD).
local function soltarEnBarra(self, arrastrado, n, entero)
    local item = arrastrado and arrastrado.currentDragThing
    if not item or not item:isItem() then return false end
    -- de una casilla de la barra a otra: solo se reordena (no se mueve nada en el servidor)
    if arrastrado.barraN and n > 1 and arrastrado.barraN > 1 then
        local a = orden[arrastrado.barraN - 1]
        if a then
            table.remove(orden, arrastrado.barraN - 1)
            table.insert(orden, math.min(n - 1, #orden + 1), a)
        end
        HudBolsa.pintar()
        return true
    end
    if arrastrado.barraN and n == 1 then
        aviso('La mochila 1 es la de tu espalda.')
        return true
    end
    if self.position then -- casilla con mochila: dentro de ella (el servidor manda)
        moverA(item, self.position, entero)
        return true
    end
    -- casilla vacía: solo mochilas
    if not item:isContainer() then
        aviso('En la barra solo van mochilas.')
        return true
    end
    if n == 1 then
        g_game.move(item, { x = 65535, y = InventorySlotBack, z = 0 }, 1)
    elseif vivo(raiz) then
        local destino = raiz:getSlotPosition(0)
        destino.z = 255 -- «donde quepa» dentro de la mochila 1 (Container::queryDestination, índice 255)
        g_game.move(item, destino, 1)
    else
        aviso('Primero lleva una mochila en la espalda.')
    end
    return true
end

local function contenedorDe(n)
    if n == 1 then return raiz end
    local id = orden[n - 1]
    return id and hijas[id] and hijas[id].c
end

-- Puesto canónico de la casilla n de la barra (el que usa el servidor): 1 = espalda; 2-5 = la k-1.ª bolsa de la mochila 1
-- contando desde la última casilla (la más antigua), aunque el jugador haya reordenado la barra.
local function puestoCanonico(n)
    if n == 1 then return 1 end
    local id = orden[n - 1]
    if not id or not hijas[id] or not vivo(raiz) then return nil end
    local k = 1
    for s = raiz:getItemsCount() - 1, hijas[id].slot, -1 do
        local it = raiz:getItem(s)
        if it and it:isContainer() then k = k + 1 end
    end
    return k <= 1 + MAX_HIJAS and k or nil
end

local function esIgnorada(k) return k ~= nil and math.floor(ignoradas / 2 ^ (k - 1)) % 2 == 1 end

local function pedirEstado()
    if estadoPedido then return end
    estadoPedido = true
    enviar('E')
end

-- Clic derecho en una casilla de una barra: mirar y ignorar / incluir al organizar.
local function menuRanura(w, n, pos)
    local item = w:getItem()
    if not item then return false end
    local k = puestoCanonico(n)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption('Mirar', function() g_game.look(item) end)
    if k then
        local ign = esIgnorada(k)
        menu:addSeparator()
        menu:addOption(ign and 'Organizar: incluir esta mochila' or 'Organizar: ignorar esta mochila', function()
            enviar(string.format('I|%d|%d', k, ign and 0 or 1))
        end)
    end
    menu:display(pos)
    return true
end

-- Lo común a las casillas de las dos barras: soltar, clic derecho y (HUD) clic para abrir el inventario.
local function cablearRanura(w, n, hud)
    w.barraN = n
    w.onDrop = function(self, arrastrado)
        self:setBorderWidth(1)
        if not hud then resaltada = nil end
        return soltarEnBarra(self, arrastrado, n, hud)
    end
    w.onMouseRelease = function(self, pos, boton)
        if self.huboArrastre then self.huboArrastre = false return false end
        if boton == MouseRightButton and self:containsPoint(pos) then return menuRanura(self, n, pos) end
        if hud and boton == MouseLeftButton and self:containsPoint(pos) then
            MC.abrirEn(n)
            return true
        end
        return UIItem.onMouseRelease(self, pos, boton)
    end
    w.onDragEnter = function(self, pos)
        self.huboArrastre = true
        return UIItem.onDragEnter(self, pos)
    end
    w.onDragLeave = function(self, soltado, pos)
        local r = UIItem.onDragLeave(self, soltado, pos)
        self:setBorderWidth(1)
        scheduleEvent(function() if not self:isDestroyed() then self.huboArrastre = false end end, 100)
        return r
    end
end

local function crearBarra(personaje)
    barra = g_ui.createWidget(MC.estilo.barra, personaje)
    if barra.organizar then barra.organizar.onClick = function() MC.organizar() end end
    for n = 1, 5 do
        local w = barra.ranuras:getChildByIndex(n)
        cablearRanura(w, n, false)
        w.onHoverChange = function(self, hover)
            UIItem.onHoverChange(self, hover)
            self:setBorderWidth(1)
            local nuevo = hover and self.resalta or nil
            if nuevo ~= resaltada then resaltada = nuevo HudBolsa.pintar() end
        end
    end
    barra.buscar.onTextChange = function() HudBolsa.pintar() end
    -- La ventana Personaje no toma el foco (para no robar el teclado al juego). Al pulsar el buscador se deja enfocar
    -- solo mientras se escribe; las teclas de letra/número se quedan en la caja (si no, P abriría el libro, WASD
    -- caminaría...). Intro o Esc devuelven el teclado al juego.
    local function soltarFoco()
        if personaje:isFocusable() then
            barra.buscar:setFocusable(false)
            personaje:setFocusable(false)
            barra.buscar:setFocusable(true)
            modules.game_interface.getRootPanel():focus()
        end
    end
    local function imprimible(tecla, mods)
        return (mods == KeyboardNoModifier or mods == KeyboardShiftModifier) and tecla >= KeySpace and tecla <= 126
    end
    barra.buscar.onMousePress = function(self)
        personaje:setFocusable(true)
        personaje:focus()
        barra:focus()
        self:focus()
        return false
    end
    barra.buscar.onKeyDown = function(self, tecla, mods)
        if tecla == KeyEscape or tecla == KeyEnter then soltarFoco() return true end
        return imprimible(tecla, mods)
    end
    barra.buscar.onKeyPress = function(self, tecla, mods) return imprimible(tecla, mods) end
    barra.buscar.onFocusChange = function(self, enfocado) if not enfocado then soltarFoco() end end
    barra.limpiar.onClick = function() barra.buscar:setText('') end
end

-- Pinta una barra (la del inventario o la del HUD, hud = true): mochila, ocupadas/capacidad, «+», candado.
local function pintarBarra(widget, hud)
    local b = espalda()
    for n = 1, 5 do
        local w = widget.ranuras:getChildByIndex(n)
        local c = contenedorDe(n)
        local item, pos
        if n == 1 then
            item, pos = b, b and { x = 65535, y = InventorySlotBack, z = 0 } or nil
        elseif c and vivo(raiz) then
            pos = raiz:getSlotPosition(hijas[orden[n - 1]].slot)
            item = raiz:getItem(hijas[orden[n - 1]].slot)
        end
        w:setItem(item)
        w.position = pos
        w.resalta = c and (n == 1 and 'raiz' or c:getId()) or nil
        local cap = c and c:getCapacity() or 0
        local usadas = c and c:getItemsCount() or 0
        if n == 1 and c then usadas, cap = usadas - #orden, cap - #orden end
        w.cuenta:setText(c and string.format('%d/%d', usadas, cap) or '')
        local ign = item ~= nil and esIgnorada(puestoCanonico(n))
        w:setBorderColor(item and not ign and OtmmoTheme.color.borderHover or OtmmoTheme.color.border)
        w:setOpacity(item and (ign and 0.55 or 1) or 0.6)
        if w.candado then w.candado:setVisible(ign) end
        if hud and w.mas then w.mas:setVisible(item == nil) end
        if item then
            w:setTooltip(string.format('Mochila %d%s%s\nSuelta aquí un objeto para meterlo dentro.%s%s', n,
                n == 1 and ' (la de tu espalda)' or '', ign and ' · Organizar la ignora' or '',
                hud and '\nClic: abrir el inventario.' or (n > 1 and '\nArrástrala a otra casilla de la barra para ordenar.' or ''),
                ign and '\nClic derecho: incluirla al organizar.' or '\nClic derecho: ignorarla al organizar.'))
        else
            w:setTooltip(n == 1 and 'Mochila 1: equipa una mochila en la espalda.' or string.format('Mochila %d: suelta aquí una mochila.', n))
        end
    end
end

local function textoBuscar()
    local t = barra and barra.buscar:getText() or ''
    t = t:lower():gsub('^%s+', ''):gsub('%s+$', '')
    return t
end

local function clavePos(pos, it)
    return string.format('%d:%d:%d:%d', pos.x, pos.y, pos.z, it:getId())
end

local function nombreDe(pos, it)
    local es = nombres[clavePos(pos, it)]
    local tt = g_things.getThingType(it:getId(), ThingCategoryItem)
    return ((es or '') .. ' ' .. (tt and tt:getName() or '')):lower()
end

-- Nombres en español: el servidor los conoce (idioma.lua y nombres propios). Si no contesta, se busca por el nombre
-- interno del objeto (en inglés).
local function pedirNombres(lista)
    local faltan = {}
    for _, e in ipairs(lista) do
        local k = clavePos(e.pos, e.it)
        if not pedidosNombre[k] and #faltan < 120 then
            pedidosNombre[k] = true
            faltan[#faltan + 1] = string.format('%d,%d,%d', e.pos.x, e.pos.y, e.pos.z)
        end
    end
    local protocolo = g_game.getProtocolGame()
    if #faltan > 0 and protocolo then protocolo:sendExtendedOpcode(BUSCAR_OP, 'N|' .. table.concat(faltan, ';')) end
end

MC.pedirNombres = pedirNombres
--- Nombre en español de la casilla, si el servidor ya lo mandó (vista en lista del inventario nuevo).
function MC.nombre(pos, it) return nombres[clavePos(pos, it)] end

function MC.recibirNombres(d)
    for k, nombre in pairs(d or {}) do
        local x, y, z, id = tostring(k):match('^(%d+),(%d+),(%d+),(%d+)$')
        if x then nombres[string.format('%s:%s:%s:%s', x, y, z, id)] = tostring(nombre) end
    end
    HudBolsa.pintar()
end

-- Pintado ---------------------------------------------------------------------------------------------------------------
-- personaje = la ventana; devuelve usadas, total y oro de lo dibujado (nil si la mochila 1 aún no está abierta).
function MC.pintar(personaje)
    if barra and barra:isDestroyed() then barra = nil end -- la ventana se rehizo (cambio de vista)
    if not barra then crearBarra(personaje) end
    barra:show()
    MC.asegurar()
    pedirEstado()
    pintarBarra(barra, false)
    local panel = personaje.casillas
    panel:destroyChildren()
    local filtro = textoBuscar()
    barra.limpiar:setVisible(filtro ~= '')
    if not vivo(raiz) then return nil end
    local usadas, total, oro, conNombre = 0, 0, 0, {}
    local bloque = g_ui.createWidget(MC.estilo.bloque, panel)
    local cab = bloque.cabecera
    cab.icono:setItem(espalda())
    cab.titulo:setText('Inventario')
    cab.signo:setText('')
    cab:setDraggable(false)
    cab:setTooltip('Tus mochilas juntas: la 1 (espalda) y las de la barra.')
    -- secciones: mochila 1 (sin las bolsas que están en la barra) y luego cada hija en el orden de la barra
    local enBarra = {}
    for _, id in ipairs(orden) do enBarra[hijas[id].slot] = true end
    local secciones = { { c = raiz, salta = enBarra, clave = 'raiz' } }
    for _, id in ipairs(orden) do
        if vivo(hijas[id].c) then secciones[#secciones + 1] = { c = hijas[id].c, salta = {}, clave = id } end
    end
    local hayFiltro, coinciden = filtro ~= '', 0
    local primera = {} -- [clave de la sección] = su primera casilla
    for _, s in ipairs(secciones) do
        for slot = 0, s.c:getCapacity() - 1 do
            if not s.salta[slot] then
                local it = s.c:getItem(slot)
                local w = g_ui.createWidget(MC.estilo.casilla, bloque.rejilla)
                w.casillaBolsa = true
                w:setItem(it)
                w.position = s.c:getSlotPosition(slot)
                primera[s.clave] = primera[s.clave] or w
                total = total + 1
                if it then
                    usadas = usadas + 1
                    oro = oro + (HudBolsa.ORO[it:getId()] or 0) * it:getCount()
                    HudBolsa.decorar(w, it)
                    if it:isContainer() then
                        -- quinta bolsa o más (o anidada): se abre en su ventana de siempre
                        w:setTooltip('Bolsa fuera de la barra. Clic derecho: abrir en su ventana.')
                        w.onMouseRelease = function(self, pos, boton)
                            if boton == MouseRightButton then g_game.open(it, nil) return true end
                            return UIItem.onMouseRelease(self, pos, boton)
                        end
                    end
                    if hayFiltro then
                        conNombre[#conNombre + 1] = { pos = w.position, it = it }
                        if nombreDe(w.position, it):find(filtro, 1, true) then
                            coinciden = coinciden + 1
                            w:setBorderWidth(1)
                            w:setBorderColor(OtmmoTheme.color.accent)
                        else
                            w:setOpacity(0.25)
                        end
                    end
                else
                    w:setOpacity(hayFiltro and 0.2 or 0.55)
                end
                if resaltada and resaltada == s.clave then
                    w:setBorderWidth(1)
                    w:setBorderColor(OtmmoTheme.color.accent)
                end
            end
        end
    end
    bloque:setHeight(MC.estilo.alto(total))
    cab.cuenta:setText(hayFiltro and string.format('%d encontrados', coinciden) or string.format('%d/%d', usadas, total))
    if hayFiltro then pedirNombres(conNombre) end
    if irA and primera[irA] then -- abierto desde la barra del HUD: la mochila elegida a la vista
        local w = primera[irA]
        irA = nil
        scheduleEvent(function() -- su primera fila arriba del todo
            if w:isDestroyed() or panel:isDestroyed() then return end
            local sb = panel.verticalScrollBar
            if sb then sb:setValue(sb:getValue() + w:getY() - panel:getPaddingRect().y) else panel:ensureChildVisible(w) end
        end, 60)
    end
    return usadas, total, oro
end

-- Barra del HUD ---------------------------------------------------------------------------------------------------------
local function crearBarraHud(padre)
    barraHud = g_ui.createWidget('BarraMochilasHud', padre)
    barraHud:addAnchor(AnchorRight, 'parent', AnchorRight)
    barraHud:addAnchor(AnchorBottom, 'micromenu', AnchorTop)
    barraHud:setMarginRight(0)
    barraHud:setMarginBottom(6)
    for n = 1, 5 do cablearRanura(barraHud.ranuras:getChildByIndex(n), n, true) end
end

--- La pinta game_hud en cada repintado de la bolsa (también con la ventana cerrada). abierto = el inventario a la vista.
function MC.pintarHud(abierto)
    if barraHud and barraHud:isDestroyed() then barraHud = nil end
    local padre = modules.game_interface.getRootPanel()
    local mostrar = MC.activa() and g_game.isOnline() and not abierto and padre and padre:getChildById('micromenu') ~= nil
    if not mostrar then
        if barraHud then barraHud:hide() end
        return
    end
    if not abierto then resaltada = nil end
    if not barraHud then crearBarraHud(padre) end
    MC.asegurar()
    pedirEstado()
    pintarBarra(barraHud, true)
    barraHud:show()
end

--- Clic en una casilla de la barra del HUD: el inventario abierto (en su pestaña Inventario) con esa mochila resaltada.
function MC.abrirEn(n)
    local c = contenedorDe(n)
    resaltada = c and vivo(c) and (n == 1 and 'raiz' or c:getId()) or nil
    irA = resaltada
    if InventarioNuevo and InventarioNuevo.irAInventario then InventarioNuevo.irAInventario() end
    local ventana = modules.game_interface.getRootPanel():getChildById('personaje')
    if ventana and not ventana:isVisible() then togglePersonaje() else HudBolsa.pintar() end
end

-- Organizar (lo hace el servidor) -----------------------------------------------------------------------------------------
function MC.organizar()
    if not espalda() then return aviso('Primero lleva una mochila en la espalda.') end
    -- con un intercambio abierto Canary lo cancelaria al mover el objeto ofrecido (y el otro jugador lo ve): no se hace
    local pt = modules.game_playertrade
    if pt and pt.tradeWindow then return aviso('Cierra la ventana de intercambio antes de organizar.') end
    local ks = {} -- los puestos 2-5 en el orden de la barra que ve el jugador
    for n = 2, 1 + #orden do
        local k = puestoCanonico(n)
        if k then ks[#ks + 1] = k end
    end
    enviar('O|' .. table.concat(ks, ','))
end

-- La respuesta, unos segundos en el propio botón (en el inventario nuevo la ventana tapa la línea de estado).
local RESULTADO = { ['1'] = 'Organizado', combate = 'En combate', espera = 'Espera', nada = 'Vacío', ignoradas = 'Ignoradas', lleno = 'Sin sitio',
    mochila = 'Sin mochila', error = 'No se pudo' }
local avisoBoton = nil
local function avisarEnBoton(clave, bien)
    local b = barra and not barra:isDestroyed() and barra.organizar
    if not b or b:getText() == '' then return end -- el botón de solo ícono (vista combinada): basta el mensaje de estado
    b.colorBase = b.colorBase or b:getColor()
    removeEvent(avisoBoton)
    b:setText(RESULTADO[clave] or RESULTADO.error)
    b:setColor(bien and OtmmoTheme.color.accent or OtmmoTheme.color.hp)
    avisoBoton = scheduleEvent(function()
        avisoBoton = nil
        if not b:isDestroyed() then b:setText('Organizar') b:setColor(b.colorBase) end
    end, 2500)
end

--- Opcode 128 (lo registra game_hud): «E|máscara» de mochilas ignoradas; «R|1|n» organizado, «R|0|motivo» si no.
function MC.alOpcode(protocolo, opcode, buffer)
    local tipo, resto = buffer:match('^(%a)|?(.*)$')
    if tipo == 'E' then
        ignoradas = tonumber(resto) or 0
        HudBolsa.pintar()
    elseif tipo == 'R' then
        local bien, motivo = resto:match('^(%d)|(.*)$')
        avisarEnBoton(bien == '1' and '1' or motivo, bien == '1')
    end
end

-- La vista cambió (opción o permiso): lo de la otra vista se suelta. Devuelve true si cambió.
function MC.revisarModo()
    local activa = MC.activa()
    if activa == ultimoModo then return false end
    local antes = ultimoModo
    ultimoModo = activa
    if antes == nil and not activa then return false end -- al entrar en clásica no hay nada que soltar
    if not activa then
        MC.soltar(false) -- la mochila 1 la adopta la vista clásica
        if barra then barra:hide() end
        if barraHud then barraHud:hide() end
    end
    return true
end

function MC.reiniciar()
    removeEvent(vigia) removeEvent(siguiente) vigia, siguiente = nil, nil
    hijas, orden, pedidos, raiz, resaltada, ultimoModo = {}, {}, {}, nil, nil, nil
    nombres, pedidosNombre = {}, {}
    ignoradas, estadoPedido, irA = 0, false, nil
    if barra then barra:destroy() barra = nil end
    if barraHud then barraHud:destroy() barraHud = nil end
end

function MC.barraAlta() return 88 end
function MC.enBarra() return #orden end

-- Para el arnés de pruebas y la consola: qué contenedor es cada mochila.
function MC.estado()
    local t = { 'raiz=' .. (raiz and raiz:getId() or '-') }
    for i, id in ipairs(orden) do t[#t + 1] = string.format('%d:c%d@%d', i + 1, id, hijas[id].slot) end
    t[#t + 1] = 'pedidos=' .. #pedidos
    t[#t + 1] = 'ignoradas=' .. ignoradas
    t[#t + 1] = 'hud=' .. tostring(barraHud ~= nil and barraHud:isVisible())
    return table.concat(t, ' ')
end
