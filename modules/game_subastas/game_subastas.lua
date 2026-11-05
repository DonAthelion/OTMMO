-- OT-MMO: casa de subastas de Vigilia. Solo pinta y pide: el servidor (server/scripts/subastas/subastas.lua) valida todo,
-- guarda el objeto en custodia, retiene el oro de las pujas y entrega por correo. Opcode extendido 104 (cp1252):
--   servidor -> «O» abrir · «X» cerrar · «N|texto» aviso · «Y|oro^activas^max^comision^incremento^depMil^depMin^depMax^cdMinPct^precioMax^nivel»
--              «R|total|pagina|paginas|f~f» (f = id^itemId^cant^nombre^calidad^nivel^segundos^pujaActual^nPujas^compraDirecta^
--              vendedor^mia^soyPostor^tier^sub^gemas^pujaMinima) · «K|todas^c1..c7» · «D|id|n^mediana^ultima|texto»
--              «M|clave^itemId^cant^nombre^calidad^nivel^sub^gemas^tier^resumen~...» · «H|itemId^calidad^n^mediana^ultima»
--              «S|id^itemId^cant^nombre^calidad^estado^segundos^puja^compraDirecta^nota^nPujas^rol^tier^pujaMinima~...»
--   cliente  -> «A» · «Q|nombre^cat^sub^cal^nivMin^nivMax^pMin^pMax^soloCD^orden^dir^pagina^sinPujas^mias»
--              «V|clave|itemId|cant|horas|pujaIni|compraDir» · «P|id|monto» · «C|id» · «X|id» · «T|id» · «H|clave»
local OPCODE = 104

-- Colores de calidad de la maqueta (0 común ... 4 legendaria) y de estado.
local CALIDAD_COLOR = { [0] = '#E2E5E6', '#52A674', '#4A90E2', '#A97BE0', '#E3893B' }
local CALIDAD_NOMBRE = { [0] = 'Común', 'Poco común', 'Rara', 'Épica', 'Legendaria' }
local CATEGORIAS = { 'Todas', 'Armas', 'Armaduras', 'Anillos y amuletos', 'Gemas', 'Materiales', 'Consumibles', 'Otros' }
local TEXTO, TEXTO2, ACENTO, AVISO, OK = '#E2E5E6', '#9AA7AE', '#C1A16B', '#D99A45', '#52A674'
local BORDE = '#39444C'

subastasController = Controller:new()

local ventana = nil
local estado = { oro = 0, activas = 0, max = 12, comision = 5, incremento = 5, depMil = 5, depMin = 1, depMax = 500,
                 cdMin = 120, precioMax = 10000000, nivel = 10 }
local filtro = { cat = 0, orden = 'tiempo', dir = 'asc', pagina = 1 }
local resultados, total, paginaActual, paginas = {}, 0, 1, 1
local elegida = nil         -- id de la subasta elegida en Buscar
local mochila, elegido = {}, nil
local mias, miaElegida = {}, nil
local horas = 24
local detalles = {}         -- [id] = texto del tooltip
local hoverId = nil
local historial = {}        -- [itemId:calidad] = { n, mediana, ultima }
local eventoBusqueda, eventoAviso, eventoCompra = nil, nil, nil
local confirmandoCompra = nil
local pestanaActual = 'buscar'
local contando = false      -- mientras se rellenan los filtros no se busca

-- -- Utilidades -------------------------------------------------------------------------------------------------------
local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function miles(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local function tiempoTexto(seg)
    seg = tonumber(seg) or 0
    if seg <= 0 then return '-' end
    if seg < 3600 then return math.max(1, math.floor(seg / 60)) .. ' min' end
    return math.floor(seg / 3600) .. ' h'
end

local function limpio(s)
    return (tostring(s or ''):gsub('[|^~]', ''))
end

local function numeroDe(widget)
    local t = (widget:getText() or ''):gsub('[^%d]', '')
    return tonumber(t)
end

local function campos(s)
    local t = {}
    for x in (tostring(s or '') .. '^'):gmatch('(.-)%^') do t[#t + 1] = x end
    return t
end

local function registros(s)
    local l = {}
    for r in tostring(s or ''):gmatch('[^~]+') do l[#l + 1] = campos(r) end
    return l
end

local function fuente(widget, nombre, tam)
    pcall(function() widget:setTTFFont(nombre, tam, 0, '#00000000') end)
end

-- Casilla del objeto: id, cantidad y borde del color de su calidad.
local function pintarIcono(icono, itemId, cantidad, calidad)
    icono:setItemId(itemId)
    icono:setItemCount(cantidad > 1 and cantidad or 1)
    icono:setBorderColor(calidad > 0 and (CALIDAD_COLOR[calidad] or BORDE) or BORDE)
end

local function colorCalidad(calidad)
    return CALIDAD_COLOR[calidad] or TEXTO
end

local function aviso(texto)
    if not ventana then return end
    ventana.panelBuscar.tabla.paginas.aviso:setText(texto)
    ventana.panelVender.form.problema:setText(texto)
    ventana.panelVender.form.problema:setColor(ACENTO)
    ventana.panelMis.pie.info:setText(texto)
    ventana.panelMis.pie.info:setColor(ACENTO)
    if eventoAviso then removeEvent(eventoAviso) end
    eventoAviso = scheduleEvent(function()
        eventoAviso = nil
        if not ventana then return end
        ventana.panelBuscar.tabla.paginas.aviso:setText('')
        ventana.panelMis.pie.info:setText('Lo vendido y lo devuelto llega por correo, sin esperas.')
        ventana.panelMis.pie.info:setColor(TEXTO2)
        calcular()
    end, 6000)
end

-- -- Ventana y pestañas -----------------------------------------------------------------------------------------------
local function crearCategorias()
    local lista = ventana.panelBuscar.filtros.categorias
    lista:destroyChildren()
    for i, nombre in ipairs(CATEGORIAS) do
        local b = g_ui.createWidget('SubCategoria', lista)
        b:setId('cat' .. (i - 1))
        b.nombre:setText(nombre)
        b.n:setText('0')
        b.onClick = function()
            filtro.cat = i - 1
            buscar(1)
        end
    end
end

local function pintarCategorias()
    for i = 0, #CATEGORIAS - 1 do
        local b = ventana.panelBuscar.filtros.categorias:getChildById('cat' .. i)
        if b then
            b:setOn(filtro.cat == i)
            b.nombre:setColor(filtro.cat == i and TEXTO or TEXTO2)
            b.n:setColor(filtro.cat == i and TEXTO or TEXTO2)
        end
    end
end

local function pintarCabeceras()
    local cab = ventana.panelBuscar.tabla.cabecera
    local cols = { nombre = cab.colNombre, nivel = cab.colNivel, tiempo = cab.colTiempo, puja = cab.colPuja, compra = cab.colCompra }
    for clave, w in pairs(cols) do
        local on = filtro.orden == clave
        w:setColor(on and TEXTO or TEXTO2)
        w.flecha:setVisible(on)
        pcall(function() w.flecha:setRotation(filtro.dir == 'asc' and 0 or 180) end)
        if clave == 'nombre' and on then -- la de «Objeto» va detrás del texto (alineado a la izquierda)
            w.flecha:breakAnchors()
            w.flecha:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
            w.flecha:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            w.flecha:setMarginLeft(w:getTextSize().width + 4)
        end
    end
end

local function abrir()
    if not ventana then
        ventana = g_ui.displayUI('subastas')
        OtmmoVentanas.recordar(ventana, 'subastas')
        contando = true
        local cal = ventana.panelBuscar.filtros.calidad
        for i = 0, 4 do cal:addOption(i == 0 and 'Todas' or CALIDAD_NOMBRE[i], i) end
        contando = false
        crearCategorias()
        ventana.panelBuscar.tabla.paginas.anterior:setText('<')
        ventana.panelBuscar.tabla.paginas.siguiente:setText('>')
        ventana.panelVender.form.resumen.filaDeposito.texto:setText('Depósito (no se devuelve si no se vende)')
        ventana.panelVender.form.resumen.filaTras.texto:setText('Tu oro tras publicar')
        ventana.panelVender.form.resumen.filaTras.texto:setColor(TEXTO)
        pestana(pestanaActual)
        duracion(horas)
    end
    ventana:show()
    ventana:raise()
    ventana:focus()
    pintarCategorias()
    pintarCabeceras()
end

function pestana(cual)
    pestanaActual = cual
    if not ventana then return end
    local tabs = { buscar = ventana.tabBuscar, vender = ventana.tabVender, mis = ventana.tabMis }
    local panes = { buscar = ventana.panelBuscar, vender = ventana.panelVender, mis = ventana.panelMis }
    for k, t in pairs(tabs) do
        t:setOn(k == cual)
        t.raya:setVisible(k == cual)
        panes[k]:setVisible(k == cual)
    end
end

function cerrar()
    if ventana then
        ventana:hide()
        g_tooltip.hide()
    end
end

-- -- Buscar -----------------------------------------------------------------------------------------------------------
function buscar(pagina)
    if not ventana or contando then return end
    filtro.pagina = pagina or filtro.pagina or 1
    local f = ventana.panelBuscar.filtros
    local opcion = f.calidad:getCurrentOption()
    local cal = opcion and tonumber(opcion.data) or 0
    enviar('Q|' .. table.concat({ limpio(f.nombre:getText()), filtro.cat, 0, cal, numeroDe(f.nivMin) or 0, numeroDe(f.nivMax) or 0, 0, 0,
        f.soloCD:isChecked() and 1 or 0, filtro.orden, filtro.dir, filtro.pagina, 0, 0 }, '^'))
    pintarCategorias()
    pintarCabeceras()
end

function buscarPronto()
    if not ventana or contando then return end
    if eventoBusqueda then removeEvent(eventoBusqueda) end
    eventoBusqueda = scheduleEvent(function()
        eventoBusqueda = nil
        buscar(1)
    end, 350)
end

function limpiarFiltros()
    if not ventana then return end
    local f = ventana.panelBuscar.filtros
    contando = true
    f.nombre:setText('')
    f.nivMin:setText('')
    f.nivMax:setText('')
    f.calidad:setCurrentIndex(1)
    f.soloCD:setChecked(false)
    contando = false
    filtro.cat, filtro.orden, filtro.dir = 0, 'tiempo', 'asc'
    buscar(1)
end

function ordenar(col)
    if filtro.orden == col then
        filtro.dir = filtro.dir == 'asc' and 'desc' or 'asc'
    else
        filtro.orden, filtro.dir = col, (col == 'tiempo' or col == 'nombre') and 'asc' or 'desc'
    end
    buscar(1)
end

function cambiarPagina(d)
    local p = math.max(1, math.min(paginas, paginaActual + d))
    if p ~= paginaActual then buscar(p) end
end

local function filaElegida()
    for _, r in ipairs(resultados) do
        if r.id == elegida then return r end
    end
end

local function cancelarConfirmacion()
    confirmandoCompra = nil
    if eventoCompra then removeEvent(eventoCompra); eventoCompra = nil end
end

local function pintarPie()
    local pie = ventana.panelBuscar.tabla.pie
    pie.oro:setText(miles(estado.oro))
    local r = filaElegida()
    if not r then
        pie.elegidaNombre:setText('Elige una subasta')
        pie.elegidaNombre:setColor(TEXTO2)
        pie.elegidaMinima:setText('')
        pie.botonPujar:setEnabled(false)
        pie.botonComprar:setEnabled(false)
        pie.botonComprar:setText('Comprar ya')
        pie.monto:setEnabled(false)
        return
    end
    pie.elegidaNombre:setText(r.nombre)
    pie.elegidaNombre:setColor(colorCalidad(r.calidad))
    if r.mia then
        pie.elegidaMinima:setText('Es tu subasta.')
    elseif r.soyPostor then
        pie.elegidaMinima:setText(string.format('Vas ganando. Subir a: %s', miles(r.minima)))
    else
        pie.elegidaMinima:setText(string.format('Tu puja mínima: %s%s', miles(r.minima), r.nPujas > 0 and string.format(' (+%d %%)', estado.incremento) or ''))
    end
    local puede = not r.mia
    pie.botonPujar:setEnabled(puede and r.minima <= estado.oro + (r.soyPostor and r.puja or 0))
    pie.monto:setEnabled(puede)
    local cd = r.compra > 0 and r.puja < r.compra
    pie.botonComprar:setEnabled(puede and cd)
    if confirmandoCompra == r.id then
        pie.botonComprar:setText('Confirmar ' .. miles(r.compra))
    else
        pie.botonComprar:setText(r.compra > 0 and ('Comprar ya  ' .. miles(r.compra)) or 'Comprar ya')
    end
end

local function seleccionar(id)
    if elegida ~= id then cancelarConfirmacion() end
    elegida = id
    local lista = ventana.panelBuscar.tabla.lista
    for _, w in ipairs(lista:getChildren()) do
        w:setChecked(w.subasta == id)
    end
    local r = filaElegida()
    if r then
        ventana.panelBuscar.tabla.pie.monto:setText(tostring(r.minima))
        if not detalles[id] then enviar('T|' .. id) end
    end
    pintarPie()
end

local function subtexto(r)
    local partes = {}
    if r.sub ~= '' then partes[#partes + 1] = r.sub end
    if r.gemas > 0 then partes[#partes + 1] = r.gemas == 1 and '1 gema' or (r.gemas .. ' gemas') end
    partes[#partes + 1] = r.mia and 'tuya' or r.vendedor
    return table.concat(partes, ' · ')
end

local function mostrarResultados()
    local tabla = ventana.panelBuscar.tabla
    local lista = tabla.lista
    lista:destroyChildren()
    local sigue = false
    for _, r in ipairs(resultados) do
        local w = g_ui.createWidget('SubFila', lista)
        w.subasta = r.id
        pintarIcono(w.icono, r.item, r.cantidad, r.calidad)
        w.nombre:setText(r.cantidad > 1 and string.format('%s x%d', r.nombre, r.cantidad) or r.nombre)
        w.nombre:setColor(colorCalidad(r.calidad))
        w.sub:setText(subtexto(r))
        w.nivel:setText(r.nivel > 0 and tostring(r.nivel) or '-')
        w.tiempo:setText(tiempoTexto(r.segundos))
        w.tiempo:setColor(r.segundos < 3600 and AVISO or TEXTO2)
        w.puja:setText(miles(r.nPujas > 0 and r.puja or r.minima))
        w.puja:setColor(r.nPujas > 0 and TEXTO or TEXTO2)
        if r.nPujas > 0 then
            w.puja:setMarginTop(-12)
            w.pujas:setText(r.soyPostor and 'vas ganando' or (r.nPujas == 1 and '1 puja' or (r.nPujas .. ' pujas')))
            w.pujas:setColor(r.soyPostor and OK or TEXTO2)
        end
        w.compra:setText(r.compra > 0 and miles(r.compra) or '-')
        if detalles[r.id] then w:setTooltip(detalles[r.id]) end
        w.onClick = function() seleccionar(r.id) end
        connect(w, { onHoverChange = function(self, hovered)
            if hovered then
                hoverId = r.id
                if not detalles[r.id] then enviar('T|' .. r.id) end
            elseif hoverId == r.id then
                hoverId = nil
            end
        end })
        if r.id == elegida then sigue = true end
    end
    tabla.vacio:setVisible(#resultados == 0)
    tabla.paginas.cuenta:setText(string.format('%d de %d resultados', #resultados, total))
    tabla.paginas.pagina:setText(string.format(' %d / %d ', paginaActual, paginas))
    tabla.paginas.anterior:setEnabled(paginaActual > 1)
    tabla.paginas.siguiente:setEnabled(paginaActual < paginas)
    seleccionar(sigue and elegida or nil)
end

function pujar()
    local r = filaElegida()
    local monto = numeroDe(ventana.panelBuscar.tabla.pie.monto)
    if not r or not monto then return end
    if monto < r.minima then
        return aviso(string.format('La puja mínima es %s.', miles(r.minima)))
    end
    enviar(string.format('P|%d|%d', r.id, monto))
end

-- Comprar ya pide un segundo clic (3 s) para no gastar por error.
function comprar()
    local r = filaElegida()
    if not r or r.compra <= 0 then return end
    if confirmandoCompra ~= r.id then
        confirmandoCompra = r.id
        if eventoCompra then removeEvent(eventoCompra) end
        eventoCompra = scheduleEvent(function()
            eventoCompra, confirmandoCompra = nil, nil
            if ventana then pintarPie() end
        end, 3000)
        return pintarPie()
    end
    cancelarConfirmacion()
    enviar('C|' .. r.id)
end

-- -- Vender -----------------------------------------------------------------------------------------------------------
local function elegidoActual()
    for _, m in ipairs(mochila) do
        if elegido and m.clave == elegido.clave and m.item == elegido.item then return m end
    end
end

function calcular()
    if not ventana then return end
    local f = ventana.panelVender.form
    local m = elegidoActual()
    local res = f.resumen
    local ini = numeroDe(f.ini) or 0
    local cd = numeroDe(f.cd) or 0
    local cant = numeroDe(f.cantidad) or 0
    local base = cd > 0 and cd or ini
    local deposito = math.max(estado.depMin, math.min(estado.depMax, math.floor(base * estado.depMil / 1000 * horas / 12 + 0.5)))
    if base <= 0 then deposito = 0 end
    res.filaDeposito.valor:setText(miles(deposito))
    res.filaComision.texto:setText(cd > 0 and string.format('Comisión si se compra ya (%d %%)', estado.comision)
        or string.format('Comisión a la puja inicial (%d %%)', estado.comision))
    res.filaComision.valor:setText(miles(math.floor(base * estado.comision / 100)))
    res.filaTras.valor:setText(miles(estado.oro - deposito))
    local problema = nil
    if not m then
        problema = ''
    elseif ini < 1 then
        problema = 'Pon la puja inicial.'
    elseif ini > estado.precioMax then
        problema = string.format('La puja inicial va de 1 a %s.', miles(estado.precioMax))
    elseif cd > 0 and cd < math.ceil(ini * estado.cdMin / 100) then
        problema = string.format('La compra directa, al menos %s (la puja inicial + %d %%).', miles(math.ceil(ini * estado.cdMin / 100)), estado.cdMin - 100)
    elseif cd > estado.precioMax then
        problema = string.format('La compra directa, como mucho %s.', miles(estado.precioMax))
    elseif m.cantidad > 1 and (cant < 1 or cant > m.cantidad) then
        problema = string.format('Cantidad entre 1 y %d.', m.cantidad)
    elseif deposito > estado.oro then
        problema = 'No te alcanza para el depósito.'
    elseif estado.activas >= estado.max then
        problema = string.format('Ya tienes %d subastas activas.', estado.max)
    end
    if not eventoAviso then
        f.problema:setText(problema or '')
        f.problema:setColor(AVISO)
    end
    f.publicar:setEnabled(m ~= nil and problema == nil)
    f.limite:setText(string.format('Tienes %d de %d subastas activas.', estado.activas, estado.max))
end

local function pintarHistorial()
    local f = ventana.panelVender.form
    local m = elegidoActual()
    local h = m and historial[m.item .. ':' .. m.calidad]
    if not m then
        f.historial:setText('')
    elseif not h then
        f.historial:setText('Buscando ventas recientes...')
    elseif h.n == 0 then
        f.historial:setText('Sin ventas registradas de este objeto.')
    else
        f.historial:setText(string.format('Últimas %d ventas: mediana %s c/u · última %s c/u', h.n, miles(h.mediana), miles(h.ultima)))
    end
end

local function elegirMochila(m)
    elegido = m
    local f = ventana.panelVender.form
    for _, w in ipairs(ventana.panelVender.bolsa.mochila:getChildren()) do
        w:setChecked(w.clave == m.clave)
    end
    pintarIcono(f.pickIcono, m.item, m.cantidad, m.calidad)
    f.pickNombre:setText(m.nombre)
    f.pickNombre:setColor(colorCalidad(m.calidad))
    f.pickSub:setText(m.resumen)
    f.cantidad:setText(tostring(m.cantidad))
    f.cantidad:setEnabled(m.cantidad > 1)
    f.etCantidad:setColor(m.cantidad > 1 and TEXTO2 or '#9AA7AE80')
    enviar('H|' .. m.clave)
    pintarHistorial()
    calcular()
end

function mostrarMochila()
    if not ventana then return end
    local bolsa = ventana.panelVender.bolsa
    local texto = (bolsa.filtroMochila:getText() or ''):lower()
    bolsa.mochila:destroyChildren()
    local sigue = nil
    for _, m in ipairs(mochila) do
        if texto == '' or m.nombre:lower():find(texto, 1, true) then
            local w = g_ui.createWidget('SubFilaMochila', bolsa.mochila)
            w.clave = m.clave
            pintarIcono(w.icono, m.item, m.cantidad, m.calidad)
            w.nombre:setText(m.nombre)
            w.nombre:setColor(colorCalidad(m.calidad))
            if m.resumen ~= '' then w:setTooltip(m.resumen) end
            w.onClick = function() elegirMochila(m) end
            if elegido and elegido.item == m.item and elegido.nombre == m.nombre and elegido.calidad == m.calidad then sigue = m end
        end
    end
    bolsa.mochilaVacia:setVisible(#mochila == 0)
    local f = ventana.panelVender.form
    if sigue then
        elegirMochila(sigue)
    else
        elegido = nil
        f.pickIcono:setItemId(0)
        f.pickIcono:setBorderColor(BORDE)
        f.pickNombre:setText(#mochila > 0 and 'Elige un objeto de tu mochila' or 'Nada que vender')
        f.pickNombre:setColor(TEXTO2)
        f.pickSub:setText('')
        pintarHistorial()
        calcular()
    end
end

function duracion(h)
    horas = h
    if not ventana then return end
    local f = ventana.panelVender.form
    f.h12:setOn(h == 12)
    f.h24:setOn(h == 24)
    f.h48:setOn(h == 48)
    calcular()
end

function publicar()
    local f = ventana.panelVender.form
    local m = elegidoActual()
    if not m then return end
    local cant = m.cantidad > 1 and (numeroDe(f.cantidad) or 0) or 1
    enviar(string.format('V|%d|%d|%d|%d|%d|%d', m.clave, m.item, cant, horas, numeroDe(f.ini) or 0, numeroDe(f.cd) or 0))
    f.ini:setText('')
    f.cd:setText('')
end

-- -- Mis subastas -----------------------------------------------------------------------------------------------------
local ESTADOS = {
    [0] = { 'Activa', TEXTO2 }, [1] = { 'Vendida', OK }, [2] = { 'Caducada', AVISO }, [3] = { 'Cancelada', TEXTO2 },
    [8] = { 'Cerrando', TEXTO2 }, [9] = { 'Publicando', TEXTO2 },
}

local function pintarCancelar()
    local m
    for _, x in ipairs(mias) do
        if x.id == miaElegida then m = x end
    end
    ventana.panelMis.pie.cancelar:setEnabled(m ~= nil and m.rol == 'V' and m.estado == 0 and m.nPujas == 0)
end

local function seleccionarMia(id)
    miaElegida = id
    for _, w in ipairs(ventana.panelMis.lista:getChildren()) do
        w:setChecked(w.subasta == id)
    end
    pintarCancelar()
end

local function mostrarMias()
    local lista = ventana.panelMis.lista
    lista:destroyChildren()
    local activas, sigue = 0, false
    for _, m in ipairs(mias) do
        local w = g_ui.createWidget('SubFilaMia', lista)
        w.subasta = m.id
        pintarIcono(w.icono, m.item, m.cantidad, m.calidad)
        w.nombre:setText(m.cantidad > 1 and string.format('%s x%d', m.nombre, m.cantidad) or m.nombre)
        w.nombre:setColor(colorCalidad(m.calidad))
        w.sub:setText(m.nota)
        -- la columna «nivel» hace de Estado
        w.nivel:setWidth(70)
        w.nivel:setTextAlign(AlignLeft)
        fuente(w.nivel, 'geist', 12)
        local e = ESTADOS[m.estado] or { '', TEXTO2 }
        local texto, color = e[1], e[2]
        if m.rol == 'P' then
            texto, color = 'Ganando', OK
        elseif m.estado == 0 and m.nPujas > 0 then
            texto, color = 'Pujada', OK
        end
        w.nivel:setText(texto)
        w.nivel:setColor(color)
        w.tiempo:setText(m.estado == 0 and tiempoTexto(m.segundos) or '-')
        w.tiempo:setColor(m.estado == 0 and m.segundos < 3600 and AVISO or TEXTO2)
        w.puja:setText(miles(m.puja))
        w.compra:setText(m.compra > 0 and m.estado == 0 and miles(m.compra) or '-')
        w.onClick = function() seleccionarMia(m.id) end
        if m.estado == 0 then activas = activas + 1 end
        if m.id == miaElegida then sigue = true end
    end
    ventana.panelMis.vacio:setVisible(#mias == 0)
    ventana.badge:setText(tostring(activas))
    ventana.badge:setVisible(activas > 0)
    ventana.tabMis:setPaddingRight(activas > 0 and 40 or 12)
    seleccionarMia(sigue and miaElegida or nil)
end

function cancelar()
    if miaElegida then enviar('X|' .. miaElegida) end
end

-- -- Opcode -----------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    local tipo, resto = tostring(buffer or ''):match('^(%a)|?(.*)$')
    if not tipo then return end
    if tipo == 'O' then
        abrir()
        return
    elseif tipo == 'X' then
        return cerrar()
    end
    if not ventana then return end
    if tipo == 'N' then
        aviso(resto)
    elseif tipo == 'Y' then
        local f = campos(resto)
        estado.oro, estado.activas, estado.max = tonumber(f[1]) or 0, tonumber(f[2]) or 0, tonumber(f[3]) or 12
        estado.comision, estado.incremento = tonumber(f[4]) or 5, tonumber(f[5]) or 5
        estado.depMil, estado.depMin, estado.depMax = tonumber(f[6]) or 5, tonumber(f[7]) or 1, tonumber(f[8]) or 500
        estado.cdMin, estado.precioMax, estado.nivel = tonumber(f[9]) or 120, tonumber(f[10]) or 10000000, tonumber(f[11]) or 10
        pintarPie()
        calcular()
    elseif tipo == 'R' then
        local t, p, ps, filas = resto:match('^(%d+)|(%d+)|(%d+)|?(.*)$')
        total, paginaActual, paginas = tonumber(t) or 0, tonumber(p) or 1, tonumber(ps) or 1
        resultados = {}
        for _, f in ipairs(registros(filas)) do
            if #f >= 17 then
                resultados[#resultados + 1] = { id = tonumber(f[1]), item = tonumber(f[2]), cantidad = tonumber(f[3]) or 1, nombre = f[4],
                    calidad = tonumber(f[5]) or 0, nivel = tonumber(f[6]) or 0, segundos = tonumber(f[7]) or 0, puja = tonumber(f[8]) or 0,
                    nPujas = tonumber(f[9]) or 0, compra = tonumber(f[10]) or 0, vendedor = f[11], mia = f[12] == '1',
                    soyPostor = f[13] == '1', tier = tonumber(f[14]) or 0, sub = f[15], gemas = tonumber(f[16]) or 0, minima = tonumber(f[17]) or 0 }
            end
        end
        mostrarResultados()
    elseif tipo == 'K' then
        local f = campos(resto)
        for i = 0, #CATEGORIAS - 1 do
            local b = ventana.panelBuscar.filtros.categorias:getChildById('cat' .. i)
            if b then b.n:setText(f[i + 1] or '0') end
        end
    elseif tipo == 'D' then
        local id, _, texto = resto:match('^(%d+)|([^|]*)|(.*)$')
        id = tonumber(id)
        if id then
            detalles[id] = texto
            for _, w in ipairs(ventana.panelBuscar.tabla.lista:getChildren()) do
                if w.subasta == id then w:setTooltip(texto) end
            end
            if hoverId == id then g_tooltip.display(texto) end
        end
    elseif tipo == 'M' then
        mochila = {}
        for _, f in ipairs(registros(resto)) do
            if #f >= 10 then
                mochila[#mochila + 1] = { clave = tonumber(f[1]), item = tonumber(f[2]), cantidad = tonumber(f[3]) or 1, nombre = f[4],
                    calidad = tonumber(f[5]) or 0, nivel = tonumber(f[6]) or 0, sub = f[7], gemas = tonumber(f[8]) or 0,
                    tier = tonumber(f[9]) or 0, resumen = f[10] }
            end
        end
        mostrarMochila()
    elseif tipo == 'H' then
        local f = campos(resto)
        historial[(f[1] or '') .. ':' .. (f[2] or '')] = { n = tonumber(f[3]) or 0, mediana = tonumber(f[4]) or 0, ultima = tonumber(f[5]) or 0 }
        pintarHistorial()
    elseif tipo == 'S' then
        mias = {}
        for _, f in ipairs(registros(resto)) do
            if #f >= 14 then
                mias[#mias + 1] = { id = tonumber(f[1]), item = tonumber(f[2]), cantidad = tonumber(f[3]) or 1, nombre = f[4],
                    calidad = tonumber(f[5]) or 0, estado = tonumber(f[6]) or 0, segundos = tonumber(f[7]) or 0, puja = tonumber(f[8]) or 0,
                    compra = tonumber(f[9]) or 0, nota = f[10], nPujas = tonumber(f[11]) or 0, rol = f[12], tier = tonumber(f[13]) or 0,
                    minima = tonumber(f[14]) or 0 }
            end
        end
        mostrarMias()
    end
end

function subastasController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function subastasController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    for _, e in ipairs({ eventoBusqueda, eventoAviso, eventoCompra }) do
        if e then removeEvent(e) end
    end
    eventoBusqueda, eventoAviso, eventoCompra = nil, nil, nil
    if ventana then
        ventana:destroy()
        ventana = nil
    end
end

function subastasController:onGameEnd()
    cerrar()
    detalles, historial = {}, {}
end
