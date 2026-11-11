-- OT-MMO: Almacén de la Liga (11-nov). Solo pinta y pide: el servidor (server/scripts/almacen/almacen.lua, opcode 153)
-- decide quién lo ve (staff mientras está en pruebas), valida cada movimiento y mueve los objetos con Canary.
--   servidor -> «O|json» abrir · «E|json» estado · «N|texto» aviso · «K|texto» hecho (con Deshacer) · «Q|texto» hecho · «X» cerrar
--               «P|tipo|i|n|trozo» un mensaje largo en trozos
--   cliente  -> «H|1» (al entrar: este cliente tiene la ventana) · «A» · «Z» · «G|ref|n|destino» · «S|grupo|clave|n|mochila»
--               «M|grupo|clave|n|destino» · «B|estante|candados» · «X|grupo» · «Y» · «O» · «C» · «U»
-- Izquierda: tu inventario con las 5 mochilas del inventario combinado (la 1 = la de la espalda; 2-5 = las cuatro
-- bolsas más antiguas que lleva dentro, la misma regla que game_hud/mochilas.lua). Lo manda el servidor, así que se ve igual
-- con la vista combinada o con la clásica, y las referencias que se devuelven («k:casilla:id») las comprueba él.
-- Derecha: estantes (pestañas), Recibido (el inbox) y el buscador. Ficha abajo para elegir cuántos.
local OPCODE = 153
local ESTANTES = { 'Equipo', 'Materiales', 'Consumibles', 'Pesca', 'Granja', 'Misiones', 'Valiosos', 'Mío', 'Sin estante' }
local MIO, SIN, RECIBIDO = 8, 9, 10
local BLOQUE = { { 2, 'Materiales' }, { 3, 'Consumibles' }, { 4, 'Pesca' }, { 5, 'Granja' }, { 1, 'Equipo' }, { 7, 'Valiosos' } }
local CALIDAD_COLOR = { [1] = '#52A674', [2] = '#4A90E2', [3] = '#A97BE0', [4] = '#E3893B' }
local TEXTO, TEXTO2, ACENTO, OK, ERROR, VERDE = '#E2E5E6', '#9AA7AE', '#C1A16B', '#52A674', '#DC6B6B', '#52A674'
local F_CANDADO, F_BOLSA, F_ORO, F_APILA = 1, 2, 4, 8

almacenController = Controller:new()

local ventana = nil
local estado = nil          -- último estado del servidor
local trozos = {}           -- [tipo] = { n, partes }
local actual = 0            -- pestaña: 0 Todo, 1-9 estantes, 10 Recibido
local elegido = nil         -- { lado = 'm'|'a'|'r', e = entrada }
local destinoMochila = 0    -- 0 = la que mejor encaje
local resaltar = nil        -- estante cuyos montones se marcan en la mochila (al pasar por un botón de bloque)
local resaltarMochila = nil -- mochila (1-5) cuyas casillas se marcan al pasar por la barra
local confirmarCompra = nil -- ms hasta los que vale el segundo clic
local abiertoEn = nil
local hasta = 0             -- ms en los que caduca el Deshacer
local avisoHasta = 0        -- ms hasta los que se ve el último aviso en la barra de estado
local reloj, vigia, refresco = nil, nil, nil

local aviso, pintarEstado -- más abajo (barra de estado)

local function enviar(t)
    local p = g_game.getProtocolGame()
    if p then p:sendExtendedOpcode(OPCODE, t) end
end

local function miles(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local function abierta() return ventana and ventana:isVisible() end

local function minus(s)
    s = tostring(s or ''):lower()
    return (s:gsub('[\193\225]', 'a'):gsub('[\201\233]', 'e'):gsub('[\205\237]', 'i'):gsub('[\211\243]', 'o'):gsub('[\218\250\220\252]', 'u'))
end

local function texto(campo)
    return minus(campo:getText()):gsub('^%s+', ''):gsub('%s+$', '')
end

-- Lo de la barra de atajos lleva candado: no se guarda en bloque.
local function candados()
    local t = {}
    local ab = modules.game_actionbar
    local cache = ab and ab.cachedItemWidget
    if type(cache) == 'table' then
        for id in pairs(cache) do if tonumber(id) and tonumber(id) > 100 then t[#t + 1] = tostring(id) end end
    end
    return table.concat(t, ',')
end
local function conCandado(id)
    local cache = modules.game_actionbar and modules.game_actionbar.cachedItemWidget
    return type(cache) == 'table' and cache[id] ~= nil
end

-- Entradas (listas del servidor) con nombres -----------------------------------------------------------------------
-- mochila: { k, casilla, id, n, tier, estante, balda, nombre, flags }
-- almacén: { estante visto, id, n, huecos, tier, balda, nombre, ref («» = apilable: la clave es el id), flags (1 sin ordenar) }
local function claveDe(a) return (a[8] and a[8] ~= '') and a[8] or tostring(a[2]) end
local function refMochila(m) return string.format('%d:%d:%d', m[1], m[2], m[3]) end

local function enMochila(id)
    local n = 0
    for _, m in ipairs(estado and estado.m or {}) do if m[3] == id then n = n + m[4] end end
    return n
end
local function guardados(id)
    local n = 0
    for _, a in ipairs(estado and estado.a or {}) do if a[2] == id then n = n + a[3] end end
    return n
end

-- Acciones ---------------------------------------------------------------------------------------------------------
local function guardar(m, n, mio)
    enviar(string.format('G|%s|%d|%s', refMochila(m), n or m[4], mio and 'mio' or ''))
end
local function sacar(a, n, lado, mochila)
    enviar(string.format('S|%s|%s|%d|%d', lado == 'r' and 'R' or tostring(a[1]), claveDe(a), n or a[3], mochila or destinoMochila))
end
local function moverDentro(a, n, lado, destino)
    enviar(string.format('M|%s|%s|%d|%s', lado == 'r' and 'R' or tostring(a[1]), claveDe(a), n or a[3], destino or ''))
end

-- Pinta una casilla con su objeto: id, cuenta (hasta 3,200 juntos), calidad y la marca de «sin ordenar».
local function pintarCasilla(w, id, n, tier, flags)
    local it = Item.create(id, math.max(1, math.min(n, 100)))
    if tier and tier > 0 and it.setTier then it:setTier(tier) end
    w:setItem(it)
    if n > 1 then w:setDisplayCount(n) end
    local c = CALIDAD_COLOR[tier or 0]
    w.calidad:setVisible(c ~= nil)
    if c then w.calidad:setBackgroundColor(c) end
    w.marca:setVisible(flags ~= nil and flags % 2 == 1)
end

local function crearCasilla(padre)
    local w = g_ui.createWidget('AlmCasilla', padre)
    w.onDrop = function() return false end -- las casillas no reciben (lo hace el panel)
    return w
end

-- Arrastrar de una casilla propia: sin currentDragThing (el HUD y el mapa no la aceptan), con el objeto bajo el ratón y
-- el lado de destino encendido en verde: de la mochila, el almacén y la pestaña del estante al que irá; del almacén,
-- tu inventario («Suelta para sacarlo», o sobre una mochila de la barra para esa mochila).
local function senalarDestino(d)
    if not ventana then return end
    local der, izq = ventana.der, ventana.izq
    local tabs = der.pestanas:getChildren()
    for _, w in ipairs(tabs) do w.raya:setBackgroundColor(ACENTO) w.raya:setVisible(w.i == actual) end
    der.contenido:setBorderWidth(0)
    izq.rejilla:setBorderColor(OtmmoTheme.color.border)
    if not d then return end
    if d.lado == 'm' then
        der.contenido:setBorderWidth(1)
        der.contenido:setBorderColor(VERDE)
        local e = actual == MIO and MIO or d.e[6]
        for _, w in ipairs(tabs) do if w.i == e then w.raya:setVisible(true) w.raya:setBackgroundColor(VERDE) end end
        aviso('Suelta en el almacén para guardar en ' .. (ESTANTES[e] or '') .. '.', VERDE)
    else
        izq.rejilla:setBorderColor(VERDE)
        aviso('Suelta en tu inventario para sacarlo (o sobre una mochila de la barra).', VERDE)
    end
end
-- al soltar, el aviso de arrastre se va (el del servidor lo sustituye)

local function hacerArrastrable(w, datos)
    w:setDraggable(true)
    w.almArrastre = datos
    w.onDragEnter = function(self, pos)
        local it = self:getItem()
        if it then UIDragIcon:display(it) end -- el ícono de arrastre de siempre (Opciones: «mostrar ícono al arrastrar»)
        g_mouse.pushCursor('target')
        senalarDestino(datos)
        return true
    end
    w.onDragLeave = function(self, droppedWidget, pos)
        g_mouse.popCursor('target')
        UIDragIcon:hide()
        senalarDestino(nil)
        avisoHasta = 0
        if estado then pintarEstado() end
        return true
    end
end

-- El foco de un campo solo cuenta si la ventana es la enfocada de la raíz (widget:focus() solo sube un nivel).
function enfocar(w)
    if not ventana then return end
    ventana:raise()
    ventana:focus()
    if w then
        local p = w:getParent()
        while p and p ~= ventana do p:focus() p = p:getParent() end
        w:focus()
    end
end

local function seleccionar(lado, e, conCantidad)
    elegido = { lado = lado, e = e }
    pintarFicha(conCantidad)
end

-- Gestos de una casilla: doble clic o clic derecho pasan al otro lado; Mayús+clic elige cuántos; clic elige.
local ultimoDoble = 0 -- tras un doble clic, el soltar del segundo clic no elige (la casilla ya puede ser otra)
local function gestos(w, lado, e)
    w.onDoubleClick = function()
        ultimoDoble = g_clock.millis()
        if lado == 'm' then guardar(e, nil, actual == MIO) else sacar(e, nil, lado) end
        return true
    end
    w.onMouseRelease = function(self, pos, boton)
        if not self:containsPoint(pos) then return false end
        if g_clock.millis() - ultimoDoble < 500 then return true end
        if boton == MouseRightButton then
            if lado == 'm' then guardar(e, nil, actual == MIO) else sacar(e, nil, lado) end
            return true
        end
        if boton == MouseLeftButton then
            seleccionar(lado, e, g_keyboard.isShiftPressed())
            return true
        end
        return false
    end
end

-- Izquierda ---------------------------------------------------------------------------------------------------------
local function filtroIzq()
    local t = texto(ventana.izq.buscar)
    if t == '' then t = texto(ventana.der.buscar) end
    return t
end

local pintarIzq

local function pintarMochilas()
    local izq = ventana.izq
    local panel = izq.ranuras
    if panel:getChildCount() == 0 then
        for k = 1, 5 do
            local w = g_ui.createWidget('RanuraMochila', panel)
            w:setVirtual(true)
            w.k = k
            w.onClick = function(self)
                destinoMochila = (destinoMochila == self.k) and 0 or self.k
                pintarMochilas()
            end
            w.onHoverChange = function(self, hover)
                local nuevo = hover and self.k or nil
                if nuevo ~= resaltarMochila then resaltarMochila = nuevo pintarIzq() end
            end
            -- soltar algo del almacén aquí: a ESTA mochila
            w.onDrop = function(self, arrastrado)
                local d = arrastrado and arrastrado.almArrastre
                if d and d.lado ~= 'm' then sacar(d.e, nil, d.lado, self.k) return true end
                return false
            end
        end
    end
    local mb = {}
    for _, b in ipairs(estado.mb or {}) do mb[b[1]] = b end
    for k = 1, 5 do
        local w = panel:getChildByIndex(k)
        local b = mb[k]
        if b then
            w:setItem(Item.create(b[2], 1))
            w.cuenta:setText(string.format('%d/%d', b[3], b[4]))
            w:setOpacity(1)
        else
            w:setItem(nil)
            w.cuenta:setText('')
            w:setOpacity(0.5)
        end
        local elegida = destinoMochila == k
        w:setBorderColor(elegida and VERDE or (b and OtmmoTheme.color.borderHover or OtmmoTheme.color.border))
        w:setBorderWidth(elegida and 2 or 1)
        w:setTooltip(b and string.format('Mochila %d%s\nClic: lo que saques va aquí%s.\nSuelta aquí algo del almacén para sacarlo a esta mochila.',
            k, k == 1 and ' (la de tu espalda)' or '', elegida and ' (elegida; otro clic: la que mejor encaje)' or '')
            or string.format('Mochila %d: no llevas.', k))
    end
end

function pintarIzq()
    local izq = ventana.izq
    pintarMochilas()
    izq.carga:setText(string.format('Carga %s / %s', miles(((estado.capmax or 0) - (estado.cap or 0)) / 100), miles((estado.capmax or 0) / 100)))
    local rejilla = izq.rejilla
    rejilla:destroyChildren()
    local filtro = filtroIzq()
    izq.limpiar:setVisible(texto(izq.buscar) ~= '')
    local porMochila = {}
    for _, m in ipairs(estado.m or {}) do
        porMochila[m[1]] = porMochila[m[1]] or {}
        table.insert(porMochila[m[1]], m)
    end
    for _, b in ipairs(estado.mb or {}) do
        local lista = porMochila[b[1]] or {}
        table.sort(lista, function(x, y) return x[2] < y[2] end)
        for _, m in ipairs(lista) do
            local w = crearCasilla(rejilla)
            pintarCasilla(w, m[3], m[4], m[5], 0)
            local candado = (m[9] % 2 == 1) or conCandado(m[3])
            w:setTooltip(string.format('%s%s\n%s · %s%s\nDoble clic o clic derecho: guardar%s. Mayús+clic: cuántos.', m[8], m[4] > 1 and (' x' .. m[4]) or '',
                ESTANTES[m[6]] or '', m[7], candado and '\nCon candado: no se guarda en bloque.' or '', actual == MIO and ' en Mío' or ''))
            gestos(w, 'm', m)
            hacerArrastrable(w, { lado = 'm', e = m })
            if filtro ~= '' then
                if minus(m[8]):find(filtro, 1, true) or minus(ESTANTES[m[6]] or ''):find(filtro, 1, true) then
                    w:setBorderColor(ACENTO)
                else
                    w:setOpacity(0.25)
                end
            elseif resaltar and m[6] == resaltar and math.floor(m[9] / F_BOLSA) % 2 == 0 and not candado then
                w:setBorderColor(ACENTO)
            elseif resaltar == 'apilable' and math.floor(m[9] / F_APILA) % 2 == 1 and not candado and math.floor(m[9] / F_ORO) % 2 == 0 then
                w:setBorderColor(ACENTO)
            end
            if resaltarMochila == b[1] then w:setBorderColor(VERDE) end
            if elegido and elegido.lado == 'm' and refMochila(elegido.e) == refMochila(m) then w:setBorderColor(TEXTO) end
        end
        for _ = 1, math.max(0, b[4] - b[3]) do
            local w = crearCasilla(rejilla)
            w:setOpacity(filtro ~= '' and 0.2 or 0.55)
            w:setDraggable(false)
            w:setTooltip(string.format('Hueco libre de la mochila %d', b[1]))
            if resaltarMochila == b[1] then w:setBorderColor(VERDE) w:setOpacity(1) end
        end
    end
    if #(estado.mb or {}) == 0 then
        local l = g_ui.createWidget('GameParagraph', rejilla)
        l:setText('No llevas mochila.')
    end
    -- botones de bloque con cuántos montones irían
    local cuenta, apilables = {}, 0
    for _, m in ipairs(estado.m or {}) do
        local f = m[9]
        local fuera = f % 2 == 1 or math.floor(f / F_BOLSA) % 2 == 1 or math.floor(f / F_ORO) % 2 == 1 or conCandado(m[3])
        if not fuera then
            cuenta[m[6]] = (cuenta[m[6]] or 0) + 1
            if math.floor(f / F_APILA) % 2 == 1 then apilables = apilables + 1 end
        end
    end
    local bloque = izq.bloque
    if bloque:getChildCount() == 0 then
        for _, b in ipairs(BLOQUE) do
            local w = g_ui.createWidget('AlmBloqueBoton', bloque)
            w:setText(b[2])
            w.estante = b[1]
            w.onClick = function() enviar('B|' .. b[1] .. '|' .. candados()) end
            w.onHoverChange = function(self, hover)
                resaltar = hover and b[1] or nil
                pintarIzq()
            end
        end
        local w = g_ui.createWidget('AlmBloqueBoton', bloque)
        w:setText('Todo lo apilable')
        w.estante = 'apilable'
        w.onClick = function() enviar('B|apilable|' .. candados()) end
        w.onHoverChange = function(self, hover)
            resaltar = hover and 'apilable' or nil
            pintarIzq()
        end
        w:setTooltip('Guarda cada montón en su estante. No toca lo que tiene candado ni el oro.')
    end
    for _, w in ipairs(bloque:getChildren()) do
        local n = w.estante == 'apilable' and apilables or (cuenta[w.estante] or 0)
        w.n:setText(tostring(n))
        w:setEnabled(n > 0)
        if w.estante ~= 'apilable' then
            w:setTooltip(n > 0 and string.format('Guardar en %s los %d %s de la mochila (un clic; se puede deshacer 10 s).', ESTANTES[w.estante], n, n == 1 and 'montón' or 'montones')
                or ('No llevas nada para ' .. ESTANTES[w.estante] .. '.'))
        end
    end
end

-- Derecha -----------------------------------------------------------------------------------------------------------
local function porEstante(e)
    for _, p in ipairs(estado.pe or {}) do if p[1] == e then return p end end
    return { e, 0, 0 }
end

local function ordenar(lista)
    table.sort(lista, function(x, y)
        if x[6] ~= y[6] then return tostring(x[6]) < tostring(y[6]) end
        if x[7] ~= y[7] then return tostring(x[7]) < tostring(y[7]) end
        return (x[3] or 0) > (y[3] or 0)
    end)
    return lista
end

local function casillaAlmacen(rejilla, a, lado)
    local w = crearCasilla(rejilla)
    pintarCasilla(w, a[2], a[3], a[5], lado == 'a' and a[9] or 0)
    local donde = lado == 'r' and 'Recibido' or (ESTANTES[a[1]] .. ' · ' .. tostring(a[6]))
    local n = enMochila(a[2])
    w:setTooltip(string.format('%s%s\n%s%s%s\nDoble clic o clic derecho: sacar. Mayús+clic: cuántos.%s', a[7], a[3] > 1 and (' x' .. miles(a[3])) or '', donde,
        (a[4] or 1) > 1 and string.format(' · %d huecos', a[4]) or '', n > 0 and string.format(' · en la mochila %d', n) or '',
        (lado == 'a' and a[9] % 2 == 1) and '\nSin ordenar: «Ordenar» lo lleva a su estante.' or ''))
    gestos(w, lado, a)
    hacerArrastrable(w, { lado = lado, e = a })
    if elegido and elegido.lado == lado and claveDe(elegido.e) == claveDe(a) and elegido.e[1] == a[1] then w:setBorderColor(TEXTO) end
    return w
end

local function bloqueCon(contenido, titulo, detalle, entradas, lado, e)
    local b = g_ui.createWidget('AlmBloque', contenido)
    b.cabecera.titulo:setText(titulo)
    b.cabecera.detalle:setText(detalle or '')
    if e == 'R' then
        b.cabecera.abrir:hide()
        b.cabecera.sacarTodo.onClick = function() enviar('X|R') end
        b.cabecera.sacarTodo:setEnabled(#entradas > 0)
        b.cabecera.sacarTodo:setTooltip('Todo lo de Recibido a tu mochila (lo que quepa).')
    elseif e then
        b.cabecera.abrir.onClick = function() modules.game_almacen.pestana(e) end
        b.cabecera.sacarTodo.onClick = function() enviar('X|' .. e) end
        b.cabecera.sacarTodo:setEnabled(#entradas > 0)
    else
        b.cabecera.abrir:hide()
        b.cabecera.sacarTodo:hide()
    end
    for _, a in ipairs(entradas) do casillaAlmacen(b.rejilla, a, lado) end
    -- alto: 26 de cabecera + filas de 36 (cuántas caben a lo ancho)
    local ancho = math.max(36, contenido:getWidth() - 16)
    local porFila = math.max(1, math.floor((ancho + 2) / 36))
    local filas = math.max(1, math.ceil(#entradas / porFila))
    b:setHeight(26 + 2 + 8 + 6 + filas * 36)
    if #entradas == 0 then
        local l = g_ui.createWidget('GameTextSmall', b.rejilla)
        l:setText('Vacío')
    end
    return b
end

local function pintarBuscador(filtro)
    local contenido = ventana.der.contenido
    local filas = {}
    local function mira(nombre, extra) return minus(nombre):find(filtro, 1, true) or minus(extra or ''):find(filtro, 1, true) end
    for _, a in ipairs(estado.a or {}) do
        if mira(a[7], ESTANTES[a[1]] .. ' ' .. tostring(a[6])) then
            filas[#filas + 1] = { lado = 'a', e = a, nombre = a[7], donde = ESTANTES[a[1]] .. ' · ' .. tostring(a[6]), n = a[3], id = a[2], tier = a[5] }
        end
    end
    for _, a in ipairs(estado.r or {}) do
        if mira(a[7], 'recibido') then
            filas[#filas + 1] = { lado = 'r', e = a, nombre = a[7], donde = 'Recibido', n = a[3], id = a[2], tier = a[5] }
        end
    end
    for _, m in ipairs(estado.m or {}) do
        if mira(m[8], ESTANTES[m[6]]) then
            filas[#filas + 1] = { lado = 'm', e = m, nombre = m[8], donde = 'Mochila ' .. m[1], n = m[4], id = m[3], tier = m[5] }
        end
    end
    for _, f in ipairs(filas) do
        local w = g_ui.createWidget('AlmFila', contenido)
        pintarCasilla(w.icono, f.id, f.n, f.tier, 0)
        w.icono.onDrop = function() return false end
        w.nombre:setText(f.nombre)
        w.nombre:setColor(ACENTO)
        w.donde:setText(f.donde)
        w.cuantos:setText(miles(f.n))
        w.accion:setText(f.lado == 'm' and 'Guardar' or 'Sacar')
        w.accion.onClick = function()
            if f.lado == 'm' then guardar(f.e) else sacar(f.e, nil, f.lado) end
        end
        gestos(w, f.lado, f.e)
        w.onDoubleClick = function()
            if f.lado == 'm' then guardar(f.e) else sacar(f.e, nil, f.lado) end
            return true
        end
    end
    ventana.der.vacio:setVisible(#filas == 0)
    ventana.der.vacio:setText('Nada coincide con «' .. ventana.der.buscar:getText() .. '».')
end

local function pintarPestanas()
    local panel = ventana.der.pestanas
    if panel:getChildCount() == 0 then
        local nombres = { [0] = 'Todo' }
        for i, n in ipairs(ESTANTES) do nombres[i] = n end
        nombres[RECIBIDO] = 'Recibido'
        for i = 0, RECIBIDO do
            local w = g_ui.createWidget('AlmPestana', panel)
            w:setText(nombres[i])
            w.i = i
            w.onClick = function() modules.game_almacen.pestana(i) end
            -- soltar en una pestaña: de la mochila se guarda (en Mío si es Mío); del almacén a Mío o a su estante
            w.onDrop = function(self, arrastrado)
                local d = arrastrado and arrastrado.almArrastre
                if not d then
                    local it = arrastrado and arrastrado.currentDragThing
                    if it and it:isItem() and it:getPosition() and it:getPosition().x == 65535 and it:getPosition().y >= 64 then
                        local p = it:getPosition()
                        enviar(string.format('G|p:%d:%d:%d|%d|%s', p.y, p.z, it:getId(), it:getCount(), i == MIO and 'mio' or ''))
                        return true
                    end
                    return false
                end
                if d.lado == 'm' then guardar(d.e, nil, i == MIO) return true end
                if i == MIO then moverDentro(d.e, nil, d.lado, 'mio') return true end
                if d.lado == 'a' and d.e[1] == MIO and i ~= RECIBIDO then moverDentro(d.e, nil, d.lado, '') return true end
                return false
            end
        end
    end
    local cuenta = {}
    for _, a in ipairs(estado.a or {}) do cuenta[a[1]] = (cuenta[a[1]] or 0) + 1 end
    for _, w in ipairs(panel:getChildren()) do
        local i = w.i
        w:setOn(i == actual)
        w.raya:setVisible(i == actual)
        if i == RECIBIDO then
            local n = #(estado.r or {})
            w.contador:setVisible(n > 0)
            w.contador:setText(n > 99 and '99' or tostring(n))
            w:setTooltip(n > 0 and string.format('Recibido: %d %s (lo que te mandan la Liga, los oficios y las recompensas)', n, n == 1 and 'cosa' or 'cosas')
                or 'Recibido: lo que te mandan la Liga, los oficios y las recompensas')
        elseif i == 0 then
            w:setTooltip(string.format('Todo: %d objetos en %d huecos', #(estado.a or {}), estado.h or 0))
        else
            local p = porEstante(i)
            w:setTooltip(string.format('%s: %d %s · %d / %d huecos', ESTANTES[i], cuenta[i] or 0, (cuenta[i] or 0) == 1 and 'objeto' or 'objetos', p[3], p[2] * 32))
        end
    end
end

local function pintarDer()
    local der = ventana.der
    pintarPestanas()
    local contenido = der.contenido
    contenido:destroyChildren()
    der.vacio:hide()
    local filtro = texto(der.buscar)
    der.limpiar:setVisible(filtro ~= '')
    -- barra: ordenar, sacar todo, comprar
    der.ordenar:setText((estado.so or 0) > 0 and string.format('Ordenar (%d)', estado.so) or 'Ordenar')
    der.sacarEstante:setVisible(actual > 0)
    if actual == RECIBIDO then
        der.sacarEstante:setText('Todo a su estante')
        der.sacarEstante.onClick = function() enviar('Y') end
        der.sacarEstante:setEnabled(#(estado.r or {}) > 0)
    else
        der.sacarEstante:setText('Sacar todo de ' .. (ESTANTES[actual] or ''))
        der.sacarEstante.onClick = function() enviar('X|' .. actual) end
        local hay = false
        for _, a in ipairs(estado.a or {}) do if a[1] == actual then hay = true break end end
        der.sacarEstante:setEnabled(hay)
    end
    if (estado.p or 0) > 0 then
        der.comprar:show()
        local confirmando = confirmarCompra and g_clock.millis() < confirmarCompra
        der.comprar:setText(confirmando and string.format('¿Pagar %s de oro?', miles(estado.p))
            or string.format('Estante %d · %s de oro', (estado.u or 10) + 1, miles(estado.p)))
        der.comprar:setTooltip(string.format('Amplía el almacén con un estante más (32 huecos). Tienes %d de 20.\nSe paga del banco y, si falta, de la mochila. Banco: %s.',
            estado.u or 10, miles(estado.o)))
    else
        der.comprar:hide()
    end
    if filtro ~= '' then
        pintarBuscador(filtro)
        return
    end
    if actual == 0 then
        local hay = false
        for e = 1, #ESTANTES do
            local l = {}
            for _, a in ipairs(estado.a or {}) do if a[1] == e then l[#l + 1] = a end end
            local p = porEstante(e)
            if #l > 0 or p[2] > 0 then
                hay = true
                bloqueCon(contenido, ESTANTES[e], string.format('%d %s · %d / %d huecos', #l, #l == 1 and 'objeto' or 'objetos', p[3], math.max(p[2], 1) * 32), ordenar(l), 'a', e)
            end
        end
        if not hay then
            der.vacio:show()
            der.vacio:setText('El almacén está vacío. Arrastra algo de tu inventario, haz doble clic o usa los botones de «Guardar en el almacén».')
        end
    elseif actual == RECIBIDO then
        if (estado.cartas or '') ~= '' then
            local l = g_ui.createWidget('GameParagraph', contenido)
            l:setText(estado.cartas)
            l:setColor(ACENTO)
        end
        local r = estado.r or {}
        bloqueCon(contenido, 'Recibido', string.format('%d %s · lo que te mandan la Liga, los oficios y las recompensas', #r, #r == 1 and 'cosa' or 'cosas'), ordenar(r), 'r', 'R')
    else
        -- un estante, por baldas
        local baldas, orden = {}, {}
        for _, a in ipairs(estado.a or {}) do
            if a[1] == actual then
                local k = tostring(a[6])
                if not baldas[k] then baldas[k] = {} orden[#orden + 1] = k end
                table.insert(baldas[k], a)
            end
        end
        table.sort(orden)
        local p = porEstante(actual)
        if #orden == 0 then
            der.vacio:show()
            der.vacio:setText(actual == MIO and 'Mío es tu estante: lo que pongas aquí no lo mueve «Ordenar». Arrastra algo a la pestaña Mío, o guarda con esta pestaña abierta.'
                or ('Nada en ' .. ESTANTES[actual] .. '.'))
        end
        for _, k in ipairs(orden) do
            local l = ordenar(baldas[k])
            bloqueCon(contenido, k, string.format('%d %s', #l, #l == 1 and 'objeto' or 'objetos'), l, 'a', nil)
        end
        if #orden > 0 then
            local pie = g_ui.createWidget('GameTextSmall', contenido)
            pie:setText(string.format('%s: %d / %d huecos en %d %s.', ESTANTES[actual], p[3], p[2] * 32, p[2], p[2] == 1 and 'estante' or 'estantes'))
        end
    end
end

-- Ficha -------------------------------------------------------------------------------------------------------------
local function cantidad()
    local n = tonumber((ventana.der.ficha.cantidad:getText() or ''):gsub('%D', ''), 10)
    return n
end

function pintarFicha(conCantidad)
    local f = ventana.der.ficha
    local e = elegido and elegido.e
    local visible = e ~= nil
    for _, id in ipairs({ 'icono', 'nombre', 'detalle', 'hacer', 'todo', 'diez', 'mas', 'cantidad', 'menos', 'mio' }) do f[id]:setVisible(visible) end
    f.pista:setVisible(not visible)
    if not visible then return end
    local lado = elegido.lado
    local id, n, tier, nombre
    if lado == 'm' then
        id, n, tier, nombre = e[3], e[4], e[5], e[8]
        f.detalle:setText(string.format('En la mochila %d · guardados %s · va a %s · %s', e[1], miles(guardados(id)), ESTANTES[e[6]] or '', e[7]))
    else
        id, n, tier, nombre = e[2], e[3], e[5], e[7]
        f.detalle:setText(string.format('%s %s · en la mochila %s%s', lado == 'r' and 'En Recibido' or 'Guardados', miles(n), miles(enMochila(id)),
            lado == 'r' and '' or (' · ' .. ESTANTES[e[1]] .. ' · ' .. tostring(e[6]))))
    end
    pintarCasilla(f.icono, id, n, tier, 0)
    f.icono.onDrop = function() return false end
    f.nombre:setText(nombre)
    if conCantidad or not cantidad() or cantidad() > n then f.cantidad:setText(tostring(n)) end
    local function actualizar()
        local q = math.max(1, math.min(n, cantidad() or n))
        f.hacer:setText(string.format('%s %s', lado == 'm' and 'Guardar' or 'Sacar', miles(q)))
    end
    f.cantidad.onTextChange = function() actualizar() end
    f.menos.onClick = function() f.cantidad:setText(tostring(math.max(1, (cantidad() or n) - 1))) end
    f.mas.onClick = function() f.cantidad:setText(tostring(math.min(n, (cantidad() or 0) + 1))) end
    f.diez.onClick = function() f.cantidad:setText(tostring(math.min(n, 10))) end
    f.todo.onClick = function() f.cantidad:setText(tostring(n)) end
    f.cantidad.onMouseWheel = function(self, pos, dir)
        local q = cantidad() or n
        self:setText(tostring(math.max(1, math.min(n, q + (dir == MouseWheelUp and 1 or -1)))))
        return true
    end
    f.hacer.onClick = function()
        local q = math.max(1, math.min(n, cantidad() or n))
        if lado == 'm' then guardar(e, q, actual == MIO) else sacar(e, q, lado) end
    end
    -- «A Mío» / «A su estante»
    if lado == 'm' then
        f.mio:setText('Guardar en Mío')
        f.mio.onClick = function() guardar(e, math.max(1, math.min(n, cantidad() or n)), true) end
    elseif lado == 'r' or e[1] == MIO then
        f.mio:setText('A su estante')
        f.mio.onClick = function() moverDentro(e, math.max(1, math.min(n, cantidad() or n)), lado, '') end
    else
        f.mio:setText('A Mío')
        f.mio.onClick = function() moverDentro(e, math.max(1, math.min(n, cantidad() or n)), lado, 'mio') end
    end
    local unico = n <= 1
    for _, id2 in ipairs({ 'todo', 'diez', 'mas', 'cantidad', 'menos' }) do f[id2]:setVisible(not unico) end
    actualizar()
    if conCantidad and not unico then
        -- después del clic (el clic deja el foco en la lista)
        scheduleEvent(function()
            if ventana and ventana:isVisible() and f.cantidad:isVisible() then enfocar(f.cantidad) f.cantidad:selectAll() end
        end, 1)
    end
end

-- Barra de estado y Deshacer ------------------------------------------------------------------------------------------
function pintarEstado()
    local s = ventana.estado
    s.huecos:setText(string.format('Huecos %s / %s', miles(estado.h), miles(estado.t)))
    s.banco:setText(string.format('Banco %s de oro', miles(estado.o)))
    local quedan = math.ceil((hasta - g_clock.millis()) / 1000)
    local conTexto = quedan > 0 or g_clock.millis() < avisoHasta
    s.deshacer:setVisible(quedan > 0)
    s.hecho:setVisible(conTexto)
    s.gestos:setVisible(not conTexto)
    if quedan > 0 then s.deshacer:setText(string.format('Deshacer (%d s)', quedan)) end
end

local function pintar()
    if not ventana or not estado then return end
    -- un objeto elegido que ya no existe deja la ficha vacía
    if elegido then
        local sigue = false
        local lista = elegido.lado == 'm' and estado.m or (elegido.lado == 'r' and estado.r or estado.a)
        for _, x in ipairs(lista or {}) do
            if elegido.lado == 'm' and refMochila(x) == refMochila(elegido.e) and x[3] == elegido.e[3] then elegido.e = x sigue = true break end
            if elegido.lado ~= 'm' and x[2] == elegido.e[2] and claveDe(x) == claveDe(elegido.e) and (elegido.lado == 'r' or x[1] == elegido.e[1]) then elegido.e = x sigue = true break end
        end
        if not sigue then elegido = nil end
    end
    pintarIzq()
    pintarDer()
    pintarFicha(false)
    pintarEstado()
end

-- Avisos -------------------------------------------------------------------------------------------------------------
local avisoEv = nil
function aviso(t, color)
    if not ventana then return end
    local s = ventana.estado
    s.hecho:setText(t)
    s.hecho:setColor(color or TEXTO)
    s.hecho:show()
    s.gestos:hide()
    avisoHasta = g_clock.millis() + 5000
    removeEvent(avisoEv)
    avisoEv = scheduleEvent(function()
        avisoEv = nil
        if ventana and estado then pintarEstado() end
    end, 5100)
end

-- Abrir y cerrar -----------------------------------------------------------------------------------------------------
local function ajustarTamano()
    local r = rootWidget:getSize()
    ventana:setSize({ width = math.min(1168, r.width - 8), height = math.min(628, r.height - 8) })
end

local function abrir()
    if not ventana then return end
    local yo = g_game.getLocalPlayer()
    abiertoEn = yo and yo:getPosition()
    ajustarTamano()
    ventana:show()
    ventana:raise()
    ventana:focus()
end

function cerrar(sinAvisar)
    if not ventana then return end
    if ventana:isVisible() and not sinAvisar then enviar('Z') end
    ventana:hide()
    elegido, confirmarCompra, abiertoEn = nil, nil, nil
    UIDragIcon:hide()
end

function pestana(i)
    actual = i
    elegido = (elegido and elegido.lado == 'm') and elegido or nil
    if estado then pintar() end
end

local function onOpcode(protocol, opcode, buffer)
    local c = buffer:sub(1, 1)
    local resto = buffer:sub(3)
    if c == 'P' then
        local tipo, i, n, trozo = resto:match('^(%a)|(%d+)|(%d+)|(.*)$')
        if not tipo then return end
        i, n = tonumber(i), tonumber(n)
        if i == 1 then trozos[tipo] = {} end
        local t = trozos[tipo]
        if not t then return end
        t[i] = trozo
        if i == n then
            trozos[tipo] = nil
            onOpcode(protocol, opcode, tipo .. '|' .. table.concat(t))
        end
        return
    end
    if c == 'O' or c == 'E' then
        local ok, d = pcall(json.decode, resto)
        if not ok or type(d) ~= 'table' then
            g_logger.warning('[almacen] estado ilegible: ' .. tostring(d))
            return
        end
        estado = d
        if (d.d or 0) > 0 then hasta = math.max(hasta, g_clock.millis() + d.d * 1000) else hasta = 0 end
        if c == 'O' then
            if not abierta() then actual = 0 end
            abrir()
        end
        if abierta() then pintar() end
    elseif c == 'K' then
        hasta = g_clock.millis() + 10000
        if abierta() then aviso(resto, OK) pintarEstado() end
    elseif c == 'Q' then
        if abierta() then aviso(resto, OK) end
    elseif c == 'N' then
        if abierta() then aviso(resto, ERROR) else modules.game_textmessage.displayFailureMessage(resto) end
    elseif c == 'X' then
        cerrar(true)
    end
end

-- Para el arnés y la consola: modules.game_almacen.probar('E|{...}')
function probar(t) onOpcode(nil, OPCODE, t) end
function estadoActual() return estado end

-- Si el jugador mueve cosas por su cuenta (HUD, suelo) con la ventana abierta, se pide el estado otra vez.
local function pedirEstado()
    if not abierta() then return end
    removeEvent(refresco)
    refresco = scheduleEvent(function() refresco = nil if abierta() then enviar('A') end end, 300)
end

local function vigilar()
    if not abierta() then return end
    local yo = g_game.getLocalPlayer()
    local p = yo and yo:getPosition()
    if p and abiertoEn and (p.z ~= abiertoEn.z or math.max(math.abs(p.x - abiertoEn.x), math.abs(p.y - abiertoEn.y)) > 1) then
        cerrar()
        return
    end
    if estado then pintarEstado() end
    if confirmarCompra and g_clock.millis() > confirmarCompra then confirmarCompra = nil pintarDer() end
end

-- Soltar en un panel: de la mochila al almacén (guardar) o del almacén a la mochila (sacar); también desde el HUD.
local function soltarEnDer(self, arrastrado)
    local d = arrastrado and arrastrado.almArrastre
    if d then
        if d.lado == 'm' then guardar(d.e, nil, actual == MIO) return true end
        return false
    end
    local it = arrastrado and arrastrado.currentDragThing
    if it and it:isItem() then
        local p = it:getPosition()
        if p and p.x == 65535 and p.y >= 64 then
            enviar(string.format('G|p:%d:%d:%d|%d|%s', p.y, p.z, it:getId(), it:getCount(), actual == MIO and 'mio' or ''))
            return true
        end
    end
    return false
end
local function soltarEnIzq(self, arrastrado)
    local d = arrastrado and arrastrado.almArrastre
    if d and d.lado ~= 'm' then sacar(d.e, nil, d.lado) return true end
    return false
end

function almacenController:onInit()
    g_ui.importStyle('/game_viaje/valdren')
    g_ui.importStyle('/game_hud/hud')
    g_ui.importStyle('almacen')
    ventana = g_ui.displayUI('almacen')
    ventana:hide()
    local izq, der = ventana.izq, ventana.der
    izq.onDrop = soltarEnIzq
    izq.rejilla.onDrop = soltarEnIzq
    der.onDrop = soltarEnDer
    der.contenido.onDrop = soltarEnDer
    -- Mientras se escribe, las letras se quedan en el campo (si no, P abriría el libro, WASD caminaría...), como el
    -- buscador del inventario combinado. Intro en la cantidad = sacar / guardar.
    local function imprimible(tecla, mods)
        return (mods == KeyboardNoModifier or mods == KeyboardShiftModifier) and tecla >= KeySpace and tecla <= 126
    end
    for _, campo in ipairs({ izq.buscar, der.buscar, der.ficha.cantidad }) do
        campo.onMousePress = function(self) enfocar(self) return false end
        campo.onKeyDown = function(self, tecla, mods) return imprimible(tecla, mods) end
        campo.onKeyPress = function(self, tecla, mods)
            if tecla == KeyEnter and self == der.ficha.cantidad then der.ficha.hacer.onClick() return true end
            return imprimible(tecla, mods)
        end
    end
    -- buscar: se repinta 150 ms después de la última tecla (rehacer las dos rejillas en cada letra se nota)
    local buscarEv = nil
    local function buscarPronto(ambos)
        removeEvent(buscarEv)
        buscarEv = scheduleEvent(function()
            buscarEv = nil
            if estado and abierta() then pintarIzq() if ambos then pintarDer() end end
        end, 150)
    end
    izq.buscar.onTextChange = function() buscarPronto(false) end
    der.buscar.onTextChange = function() buscarPronto(true) end
    izq.limpiar.onClick = function() izq.buscar:setText('') end
    der.limpiar.onClick = function() der.buscar:setText('') end
    der.ordenar.onClick = function() enviar('O') end
    der.comprar.onClick = function()
        if confirmarCompra and g_clock.millis() < confirmarCompra then
            confirmarCompra = nil
            enviar('C')
        else
            confirmarCompra = g_clock.millis() + 4000
        end
        pintarDer()
    end
    ventana.estado.deshacer.onClick = function() enviar('U') hasta = 0 pintarEstado() end
    -- Esc: primero borra la búsqueda; Ctrl+F: al buscador
    ventana.onKeyDown = function(self, tecla, mods)
        if tecla == KeyF and mods == KeyboardCtrlModifier then enfocar(der.buscar) return true end
        return false
    end
    ventana.onEscape = function()
        if der.buscar:getText() ~= '' then der.buscar:setText('') return end
        if izq.buscar:getText() ~= '' then izq.buscar:setText('') return end
        cerrar()
    end
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    connect(Container, { onAddItem = pedirEstado, onRemoveItem = pedirEstado, onUpdateItem = pedirEstado, onSizeChange = pedirEstado })
    connect(LocalPlayer, { onInventoryChange = pedirEstado, onFreeCapacityChange = pedirEstado })
    vigia = cycleEvent(vigilar, 500)
    if g_game.isOnline() then enviar('H|1') end
end

function almacenController:onGameStart()
    enviar('H|1')
end

function almacenController:onGameEnd()
    cerrar(true)
    estado, trozos, hasta = nil, {}, 0
end

function almacenController:onTerminate()
    cerrar(true)
    removeEvent(vigia) removeEvent(refresco) removeEvent(avisoEv)
    disconnect(Container, { onAddItem = pedirEstado, onRemoveItem = pedirEstado, onUpdateItem = pedirEstado, onSizeChange = pedirEstado })
    disconnect(LocalPlayer, { onInventoryChange = pedirEstado, onFreeCapacityChange = pedirEstado })
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if ventana then ventana:destroy() ventana = nil end
end
