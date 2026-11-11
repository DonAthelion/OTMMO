-- OT-MMO: incrustaciones de gemas (3-nov, pedido del usuario; maqueta aprobada).
-- · Rombos bajo cada pieza (muñeco y bolsa de la ventana Personaje): de color = gema, gris = hueco libre, borde dorado =
--   prismático. · Tooltip de la bolsa con sus gemas. · Ventana «Incrustaciones» (Ctrl + clic derecho en una pieza, o el
--   menú del clic derecho): cada hueco con su gema; se incrusta ARRASTRANDO una gema de la bolsa a un hueco libre.
-- Las gemas viven en el servidor (atributo de la pieza): opcode 143 de equipo.lua (lo recibe game_hud y lo pasa aquí):
--   cliente «G|x,y,z;…» pide, servidor «G|{"x,y,z":{n,p,g:[{i,t,e,r}]}}»; cliente «E|gema;pieza;hueco» incrusta.
Incrustaciones = {}
local I = Incrustaciones

local OPCODE = 143
local PRIMERA, ULTIMA = 60200, 60251
local RAREZA = { 'poco común', 'rara', 'épica', 'legendaria' }
local COLOR_RAREZA = { '#6FCF5A', '#5D97F0', '#B277E6', '#E08A2A' }
-- color del rombo por tipo de gema (orden de G.TIPOS en gemas.lua)
local COLOR_TIPO = { '#9B59D0', '#3FAE5A', '#E0902A', '#9A9A9A', '#D0313B', '#3A6FE0', '#E0C03A', '#E8F2F8',
    '#E0609A', '#5FD0D0', '#B8F0E0', '#C0C8D8', '#A02020' }
local SLOTS = { InventorySlotHead, InventorySlotNeck, InventorySlotBody, InventorySlotRight, InventorySlotLeft,
    InventorySlotLeg, InventorySlotFeet, InventorySlotFinger }

local datos = {} -- [clave x,y,z] = { n, p, g }
local firma = {} -- [clave] = texto para saber si cambió
local pedidas = {} -- claves a pedir en el próximo envío
local ventana, abierta = nil, nil -- abierta = { clave, item }

local DEPURAR = false -- true: traza «[inc]» en la consola (depurar)
local function dep(...)
    if DEPURAR then g_logger.info('[inc] ' .. string.format(...)) end
end

-- Nombre de la pieza: el que manda el servidor (nm); si no, el de su ThingType (market) o «Pieza».
local function nombreDe(item, d)
    if d and d.nm and d.nm ~= '' then return (d.nm:gsub('^%l', string.upper)) end
    local tt = item and item.getThingType and item:getThingType()
    local md = tt and tt.getMarketData and tt:getMarketData()
    local n = md and md.name or ''
    return n ~= '' and n:gsub('^%l', string.upper) or 'Pieza'
end

local function clave(pos)
    return pos and string.format('%d,%d,%d', pos.x, pos.y, pos.z) or nil
end

function I.esGema(item)
    local id = item and item:getId() or 0
    return id >= PRIMERA and id <= ULTIMA
end

local function tipoDe(id)
    return math.floor((id - PRIMERA) / 4) + 1
end

-- Rombos sobre la casilla `w` para la pieza en `pos` (se rehacen en cada pintado).
local function pintarRombos(w, k)
    local viejo = w:getChildById('rombos')
    if viejo then viejo:destroy() end
    local d = k and datos[k]
    dep('rombos %s n=%s w=%s', tostring(k), tostring(d and d.n), w:getId())
    if not d or (d.n or 0) == 0 then return end
    local fila = g_ui.createWidget('UIWidget', w)
    fila:setId('rombos')
    fila:setPhantom(true)
    fila:setSize({ width = d.n * 11, height = 11 })
    fila:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    fila:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    fila:setMarginBottom(-4)
    scheduleEvent(function()
        if fila:isDestroyed() then return dep('fila destruida') end
        local r, pr = fila:getRect(), w:getRect()
        dep('rect fila %d,%d %dx%d casilla %d,%d %dx%d hijos %d', r.x, r.y, r.width, r.height, pr.x, pr.y, pr.width, pr.height, fila:getChildCount())
    end, 300)
    for i = 1, d.n do
        local g = d.g and d.g[i]
        local r = g_ui.createWidget('RomboGema', fila)
        r:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        r:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        r:setMarginLeft((i - 1) * 11 + 1)
        if g and (g.i or 0) > 0 then
            r:setImageSource('/modules/game_incrustaciones/images/rombo')
            r:setImageColor(COLOR_TIPO[tipoDe(g.i)] or '#FFFFFF')
        end
        if d.p == 1 and i == d.n then
            local m = g_ui.createWidget('RomboGema', r)
            m:setSize({ width = 11, height = 11 })
            m:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
            m:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
            m:setImageSource('/modules/game_incrustaciones/images/rombo-prisma')
        end
    end
end

--- Líneas para el tooltip de la pieza en `pos` (nil si no tiene huecos o aún no llegó).
function I.texto(pos)
    local d = datos[clave(pos)]
    if not d or (d.n or 0) == 0 then return nil end
    local l = { 'Incrustaciones:' }
    for i = 1, d.n do
        local g = d.g and d.g[i]
        local prisma = d.p == 1 and i == d.n
        if g and (g.i or 0) > 0 then
            l[#l + 1] = string.format('  %s%s (%s): %s', prisma and 'prismático, ' or '', g.t, RAREZA[g.r] or '', g.e)
        else
            l[#l + 1] = prisma and '  hueco prismático libre' or '  hueco libre'
        end
    end
    l[#l + 1] = 'Ctrl + clic derecho: ver incrustaciones.'
    return table.concat(l, '\n')
end

--- Lo que se sabe de la pieza en `pos` ({ n, p, g, nm }) o nil si aún no llegó (pestaña Equipo del inventario nuevo).
function I.de(pos)
    return datos[clave(pos)]
end

--- La llama game_hud por cada pieza que pinta (bolsa). Pide sus gemas y dibuja lo que ya sabemos.
function I.marcar(w, pos)
    local k = clave(pos)
    if not k then return end
    pedidas[k] = true
    pintarRombos(w, k)
end

local function casillaEquipo(slot)
    local ic = modules.game_inventory and modules.game_inventory.inventoryController
    local panel = ic and ic.ui and ic.ui.onPanel
    local nombres = { [InventorySlotHead] = 'helmet', [InventorySlotNeck] = 'amulet', [InventorySlotBody] = 'armor',
        [InventorySlotRight] = 'shield', [InventorySlotLeft] = 'sword', [InventorySlotLeg] = 'legs',
        [InventorySlotFeet] = 'boots', [InventorySlotFinger] = 'ring' }
    local caja = panel and panel[nombres[slot]]
    return caja and caja.item
end

-- Lo equipado: rombos y Ctrl + clic derecho en las casillas del muñeco.
local function marcarEquipo()
    local p = g_game.getLocalPlayer()
    if not p then return end
    for _, slot in ipairs(SLOTS) do
        local w = casillaEquipo(slot)
        if w then
            local it = p:getInventoryItem(slot)
            local k = clave({ x = 65535, y = slot, z = 0 })
            if it then pedidas[k] = true else datos[k], firma[k] = nil, nil end
            pintarRombos(w, it and k or nil)
            if not w.incrustaciones then
                w.incrustaciones = true
                local antes = w.onMouseRelease
                w.onMouseRelease = function(self, mpos, boton)
                    local item = self:getItem()
                    if boton == MouseRightButton and g_keyboard.isCtrlPressed() and item then
                        I.abrir(item, { x = 65535, y = slot, z = 0 })
                        return true
                    end
                    if antes then return antes(self, mpos, boton) end
                    return UIItem.onMouseRelease(self, mpos, boton)
                end
            end
        end
    end
end

--- Al final de cada pintado de game_hud: manda una sola petición con todo lo visible.
function I.enviar()
    marcarEquipo()
    local protocolo = g_game.getProtocolGame()
    local l = {}
    for k in pairs(pedidas) do l[#l + 1] = k end
    pedidas = {}
    dep('pido %d: %s', #l, table.concat(l, ';'))
    if protocolo and #l > 0 then protocolo:sendExtendedOpcode(OPCODE, 'G|' .. table.concat(l, ';')) end
end

-- Ventana -----------------------------------------------------------------------------------------

local function pintarVentana()
    if not ventana or not abierta then return end
    local d = datos[abierta.clave]
    ventana.pieza:setItem(abierta.item)
    ventana.nombre:setText(nombreDe(abierta.item, d))
    ventana.lista:destroyChildren()
    local n = d and d.n or 0
    if not d then
        ventana.sub:setText('Consultando...')
    elseif n == 0 then
        ventana.sub:setText('Esta pieza no tiene huecos para gemas.')
    else
        ventana.sub:setText(string.format('%d %s%s', n, n == 1 and 'hueco' or 'huecos',
            d.p == 1 and (n == 1 and ', prismático' or ', el último prismático') or ''))
    end
    for i = 1, n do
        local g = d.g and d.g[i]
        local prisma = d.p == 1 and i == n
        local f = g_ui.createWidget('FilaHueco', ventana.lista)
        local base = prisma and '/modules/game_incrustaciones/images/engaste-prisma' or '/modules/game_incrustaciones/images/engaste'
        f.engaste:setImageSource(base)
        if g and (g.i or 0) > 0 then
            f.engaste.gema:setItemId(g.i)
            f.nombre:setText(string.format('%s · %s', g.t:gsub('^%l', string.upper), RAREZA[g.r] or ''))
            f.nombre:setColor(COLOR_RAREZA[g.r] or '#E2E5E6')
            f.efecto:setText(g.e .. (prisma and ' · hueco prismático' or ''))
        else
            f.engaste.gema:hide()
            f.nombre:setText(prisma and 'Hueco prismático libre' or 'Hueco libre')
            f.nombre:setColor('#9AA7AE')
            f.efecto:setText(prisma and 'Velocidad, temple y saña solo van aquí.' or 'Arrastra aquí una gema de tu bolsa.')
            -- soltar una gema en el hueco: el servidor la incrusta en ESTE hueco (y valida todo)
            f.engaste.onDragEnter = nil
            f.engaste.onHoverChange = function(self, hover)
                local arrastrada = g_ui.getDraggingWidget()
                local ok = hover and arrastrada and arrastrada.getItem and I.esGema(arrastrada:getItem())
                self:setImageSource(ok and '/modules/game_incrustaciones/images/engaste-destino' or base)
            end
            f.engaste.onDrop = function(self, widget)
                local gema = widget and widget.getItem and widget:getItem()
                self:setImageSource(base)
                if not I.esGema(gema) then
                    if modules.game_textmessage then modules.game_textmessage.displayFailureMessage('Solo puedes soltar aquí una gema.') end
                    return true
                end
                local gp = widget.position or gema:getPosition()
                local protocolo = g_game.getProtocolGame()
                if protocolo and gp and gp.x == 65535 then
                    protocolo:sendExtendedOpcode(OPCODE, string.format('E|%s;%s;%d', clave(gp), abierta.clave, i))
                end
                return true
            end
        end
    end
    ventana.lista:setVisible(n > 0)
    ventana.pie:setText(n > 0 and ('Incrustar: arrastra una gema de tu bolsa a un hueco libre (o úsala sobre la pieza).\n'
        .. 'Quitar: Ilda, la joyera de Vigilia. Cuesta oro y la gema puede romperse (20 %).')
        or 'Los engarces aparecen en piezas de calidad poco común o mejor, según la ranura.')
    -- alto según lo que ocupa: se mide tras el layout (el pie ajusta su alto al texto)
    ventana:setHeight(400)
    scheduleEvent(function()
        if ventana and ventana.pie then
            local r, p = ventana:getRect(), ventana.pie:getRect()
            ventana:setHeight(p.y + p.height - r.y + 26)
        end
    end, 50)
end

--- `junto` (opcional): ventana a cuyo lado se abre (el inventario nuevo); sin ella, centrada.
function I.abrir(item, pos, junto)
    if not item then return end
    if not ventana then
        ventana = g_ui.createWidget('VentanaIncrustaciones', modules.game_interface.getRootPanel())
        ventana:centerIn('parent')
    end
    abierta = { clave = clave(pos or item:getPosition()), item = item }
    pintarVentana()
    ventana:show()
    ventana:raise()
    ventana:focus()
    if junto and not junto:isDestroyed() then
        -- a la izquierda de la ventana; si no cabe, a la derecha; si tampoco, encima, pegada al borde
        local raiz = ventana:getParent()
        local x = junto:getX() - ventana:getWidth() - 8
        if x < 0 then x = junto:getX() + junto:getWidth() + 8 end
        if x + ventana:getWidth() > raiz:getWidth() then x = math.max(0, raiz:getWidth() - ventana:getWidth()) end
        ventana:breakAnchors()
        ventana:setPosition({ x = x, y = junto:getY() + 48 })
    end
    local protocolo = g_game.getProtocolGame()
    if protocolo then protocolo:sendExtendedOpcode(OPCODE, 'G|' .. abierta.clave) end
end

--- Respuesta «G» del servidor (game_hud se la pasa).
function I.recibir(d)
    local cambio = false
    for k, v in pairs(d) do
        local s = json.encode(v)
        dep('recibo %s %s', k, s)
        if firma[k] ~= s then cambio = true end
        datos[k], firma[k] = v, s
        if abierta and abierta.clave == k and ventana and ventana:isVisible() then
            -- tras incrustar, la pieza es la misma pero hay que releerla de su sitio
            local p = g_game.getLocalPlayer()
            local x, y, z = k:match('^(%d+),(%d+),(%d+)$')
            y, z = tonumber(y), tonumber(z)
            if p and y and y < 64 then
                abierta.item = p:getInventoryItem(y) or abierta.item
            elseif y then
                local c = g_game.getContainer(y - 64)
                abierta.item = (c and c:getItem(z)) or abierta.item
            end
            pintarVentana()
        end
    end
    return cambio -- game_hud repinta la bolsa y el muñeco (su programarPintado es local)
end

function I.init()
    g_ui.importStyle('incrustaciones')
    connect(g_game, { onGameEnd = I.fin })
    if modules.game_interface and modules.game_interface.addMenuHook then
        modules.game_interface.addMenuHook('otmmo-incrustaciones', 'Ver incrustaciones', function(_, look, use)
            local it = use or look
            I.abrir(it, it:getPosition())
        end, function(_, look, use)
            local it = use or look
            local d = it and it.isItem and it:isItem() and datos[clave(it:getPosition())]
            return d and (d.n or 0) > 0
        end)
    end
end

function I.fin()
    datos, firma, pedidas, abierta = {}, {}, {}, nil
    if ventana then ventana:hide() end
end

function I.terminate()
    disconnect(g_game, { onGameEnd = I.fin })
    if modules.game_interface and modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('otmmo-incrustaciones')
    end
    if ventana then ventana:destroy() ventana = nil end
end
