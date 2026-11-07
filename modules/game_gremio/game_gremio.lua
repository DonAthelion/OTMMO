-- OT-MMO: ventana de gremio (G), paso 1 «Base» de los gremios (vault OT-MMO/gremios/plan-gremios.md). Solo dibuja y
-- pide: el servidor (server/scripts/gremios/gremios.lua) decide permisos, rangos y quién entra o sale. Opcode 142:
--   servidor -> «G|gid^nombre^carta^fundado^miRango^misPermisos^lider|id^nombre^nivel^permisos~...|nombre^nivel^voc^rango^enLinea~...|invitado~...»
--              «N|gid^nombre^miembros^lider~...|coste^nivel» (sin gremio) · «M|texto» · «S» (fuera: cerrar canal) · «K» (dentro: abrir canal)
--   cliente  -> «P» · «V|nombre» · «Q|nombre» · «X|nombre» · «R|nombre^rango» · «E|rango^nombre^permisos» · «C|texto»
--              «A|gid» · «D|gid» · «L»
-- Gremios con valor (6-nov, server/scripts/gremios/valor.lua): «W» pide Renombre, encargos, estandartes y banco; el
-- servidor contesta «W|cabecera|niveles|encargos|estandartes|banco|objetos|registro|mochila». «Z|id» alza un estandarte;
-- «B|do^n» / «B|so^n» depositan o sacan oro; «B|di^id^n» guarda de la mochila; «B|si^pestana^casilla^n» saca.
-- El canal es el de gremio del motor (id 0): el servidor solo lo crea al pedir la lista de canales, así que «Canal del
-- gremio» la pide, cierra la ventana de canales que abre la consola y entra en el canal.
local OPCODE = 142 -- 30-oct: el 140 es del Admin Panel (game_admin)
local INVITAR, EXPULSAR, RANGOS, CARTA = 1, 2, 4, 8
local DEPOSITAR, SACAR_OBJ, SACAR_ORO, ESTANDARTE = 16, 32, 64, 128
local PERMISOS = { 1, 2, 4, 8, 16, 32, 64, 128, 256 }
local CLASE = { [1] = 'Hechicero', [2] = 'Druida', [3] = 'Cazador', [4] = 'Guardián', [11] = 'Brujo', [12] = 'Bardo', [13] = 'Gunslinger', [9] = 'Monje del Eco' }
local VERDE, GRIS = '#52A674', '#52606A'
local MESES = { 'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic' }

gremioController = Controller:new()

local ventana = nil
local estado = nil -- último «G» o «N»
local pestana = 'M'
local elegido = nil -- nombre del miembro elegido
local confirmar = nil -- { clave, hasta } para los botones de dos pasos
local avisoEvento = nil
local pedirCanal = false
local valor = nil -- último «W»
local pestanaBanco = 1
local bajandoEmblema = {}

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function partir(s, sep)
    local t = {}
    for x in ((s or '') .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        t[#t + 1] = x
    end
    return t
end

local function tiene(per, b)
    return math.floor((per or 0) / b) % 2 == 1
end

local function claseDe(voc)
    voc = tonumber(voc) or 0
    if CLASE[voc] then return CLASE[voc] end
    if voc >= 5 and voc <= 8 then return CLASE[voc - 4] end
    return 'Sin clase'
end

local function fecha(t)
    local d = os.date('*t', tonumber(t) or 0)
    return string.format('%d %s %d', d.day, MESES[d.month], d.year)
end

local function escribiendo()
    local w = rootWidget
    while w:getFocusedChild() do
        w = w:getFocusedChild()
    end
    return w:getClassName() == 'UITextEdit' and w:isVisible()
end

local function icono(w, nivel)
    w:setImageSource('/game_gremio/images/rango' .. math.max(0, math.min(3, tonumber(nivel) or 0)))
end

-- Fundido con salida exponencial (como game_pvp). Solo opacidad.
local function fundir(w, desde, hasta, ms, alTerminar)
    if not w then return end
    if w.fundido then removeEvent(w.fundido) end
    local t0 = g_clock.millis()
    w:setOpacity(desde)
    local function paso()
        local t = math.min(1, (g_clock.millis() - t0) / ms)
        w:setOpacity(desde + (hasta - desde) * (1 - (1 - t) ^ 4))
        if t < 1 then
            w.fundido = scheduleEvent(paso, 16)
        else
            w.fundido = nil
            if alTerminar then alTerminar() end
        end
    end
    paso()
end

local function avisar(texto)
    if not ventana then return end
    for _, w in ipairs({ ventana.conGremio.pie.aviso, ventana.sinGremio.avisoSin }) do
        w:setText(texto)
        fundir(w, 0, 1, 200)
    end
    if avisoEvento then removeEvent(avisoEvento) end
    avisoEvento = scheduleEvent(function()
        avisoEvento = nil
        if ventana then
            fundir(ventana.conGremio.pie.aviso, 1, 0, 400)
            fundir(ventana.sinGremio.avisoSin, 1, 0, 400)
        end
    end, 5000)
end

-- Botón de dos pasos: el primer clic pide confirmación durante 6 s.
local function dosPasos(clave, boton, textoConfirmar)
    if confirmar and confirmar.clave == clave and g_clock.millis() < confirmar.hasta then
        confirmar = nil
        return true
    end
    confirmar = { clave = clave, hasta = g_clock.millis() + 6000, boton = boton, texto = boton:getText() }
    boton:setText(textoConfirmar)
    boton:setColor('#DC6B6B')
    scheduleEvent(function()
        if boton and not boton:isDestroyed() and confirmar and confirmar.boton == boton and g_clock.millis() >= confirmar.hasta then
            boton:setText(confirmar.texto)
            boton:setColor('#E2E5E6')
            confirmar = nil
        end
    end, 6100)
    return false
end

-- Lectura de lo que manda el servidor ---------------------------------------------------------------------------------
local function leer(buffer)
    local p = partir(buffer, '|')
    if p[1] == 'N' then
        local e = { sin = true, invitaciones = {} }
        for _, l in ipairs(partir(p[2], '~')) do
            local c = partir(l, '^')
            if c[1] ~= '' then
                e.invitaciones[#e.invitaciones + 1] = { gid = tonumber(c[1]), nombre = c[2], miembros = tonumber(c[3]) or 0, lider = c[4] or '' }
            end
        end
        local r = partir(p[3], '^')
        e.coste, e.nivel = tonumber(r[1]) or 0, tonumber(r[2]) or 0
        return e
    end
    local c = partir(p[2], '^')
    local e = { gid = tonumber(c[1]), nombre = c[2], carta = c[3] or '', fundado = tonumber(c[4]) or 0, miRango = tonumber(c[5]) or 0,
        permisos = tonumber(c[6]) or 0, lider = c[7] or '', rangos = {}, porId = {}, miembros = {}, invitados = {} }
    for _, l in ipairs(partir(p[3], '~')) do
        local r = partir(l, '^')
        if r[1] ~= '' then
            local x = { id = tonumber(r[1]), nombre = r[2], nivel = tonumber(r[3]) or 0, permisos = tonumber(r[4]) or 0 }
            e.rangos[#e.rangos + 1] = x
            e.porId[x.id] = x
        end
    end
    for _, l in ipairs(partir(p[4], '~')) do
        local m = partir(l, '^')
        if m[1] ~= '' then
            e.miembros[#e.miembros + 1] = { nombre = m[1], nivel = tonumber(m[2]) or 0, voc = tonumber(m[3]) or 0, rango = tonumber(m[4]) or 0, enLinea = m[5] == '1' }
        end
    end
    for _, n in ipairs(partir(p[5], '~')) do
        if n ~= '' then e.invitados[#e.invitados + 1] = n end
    end
    e.yo = e.porId[e.miRango] or { nivel = 0, nombre = '' }
    local function nivelDe(m) return (e.porId[m.rango] or { nivel = -1 }).nivel end
    table.sort(e.miembros, function(a, b)
        if a.enLinea ~= b.enLinea then return a.enLinea end
        if nivelDe(a) ~= nivelDe(b) then return nivelDe(a) > nivelDe(b) end
        if a.nivel ~= b.nivel then return a.nivel > b.nivel end
        return a.nombre < b.nombre
    end)
    return e
end

-- Pintar --------------------------------------------------------------------------------------------------------------
local pintarElegido

local function pintarCabecera()
    local e = estado
    if e.sin then
        ventana.nombre:setText('Sin gremio')
        ventana.lema:setText('El registro de gremios está en la Ciudad Alta de Vigilia')
        ventana.miRango:setText('')
        ventana.miIcono:hide()
        return
    end
    local enLinea = 0
    for _, m in ipairs(e.miembros) do if m.enLinea then enLinea = enLinea + 1 end end
    ventana.nombre:setText(e.nombre)
    ventana.lema:setText(string.format('Fundado el %s  ·  %d %s, %d en línea', fecha(e.fundado), #e.miembros, #e.miembros == 1 and 'miembro' or 'miembros', enLinea))
    ventana.miRango:setText(e.yo.nombre)
    ventana.miIcono:show()
    icono(ventana.miIcono, e.yo.nivel)
end

local function pintarMiembros()
    local m = ventana.conGremio.miembros
    local e = estado
    local puedeInvitar = tiene(e.permisos, INVITAR)
    m.invitarNombre:setVisible(puedeInvitar)
    m.invitar:setVisible(puedeInvitar)
    m.lista:destroyChildren()
    local existe = false
    for _, x in ipairs(e.miembros) do
        local r = e.porId[x.rango] or { nombre = '?', nivel = 0 }
        local w = g_ui.createWidget('GrMiembro', m.lista)
        w.miembro = x
        w.punto:setBackgroundColor(x.enLinea and VERDE or GRIS)
        w.punto:setTooltip(x.enLinea and 'En línea' or 'Desconectado')
        icono(w.icono, r.nivel)
        w.nombre:setText(x.nombre)
        w.nombre:setColor(x.enLinea and '#E2E5E6' or '#9AA7AE')
        w.nivel:setText(tostring(x.nivel))
        w.clase:setText(claseDe(x.voc))
        w.rango:setText(r.nombre)
        w:setChecked(x.nombre == elegido)
        w.onClick = function()
            elegido = x.nombre
            for _, o in ipairs(m.lista:getChildren()) do
                if o.miembro then o:setChecked(o.miembro.nombre == elegido) end
            end
            pintarElegido()
        end
        if x.nombre == elegido then existe = true end
    end
    for _, n in ipairs(e.invitados) do
        local w = g_ui.createWidget('GrInvitado', m.lista)
        w.nombre:setText(n)
        w.retirar:setVisible(puedeInvitar)
        w.retirar.onClick = function() enviar('Q|' .. n) end
    end
    if not existe then elegido = nil end
    -- carta
    local lado = m.lado
    local editando = lado.cartaEdit:isVisible()
    lado.editarCarta:setVisible(tiene(e.permisos, CARTA) and not editando)
    if not editando then
        if e.carta ~= '' then
            lado.carta:setText(e.carta)
            lado.carta:setColor('#E8D3A2')
        else
            lado.carta:setText(tiene(e.permisos, CARTA) and 'Todavía no hay carta. Escribe aquí lo que todo el gremio debe leer al abrir su canal.' or 'Todavía no hay carta.')
            lado.carta:setColor('#9AA7AE')
        end
    end
    pintarElegido()
end

pintarElegido = function()
    local lado = ventana.conGremio.miembros.lado
    local e = estado
    lado.acciones:destroyChildren()
    local x
    for _, m in ipairs(e.miembros) do if m.nombre == elegido then x = m end end
    if not x then
        lado.elegidoIcono:hide()
        lado.elegido:setText('')
        lado.elegidoMeta:setText('Elige a un miembro de la lista para ver qué puedes hacer con él.')
        return
    end
    local r = e.porId[x.rango] or { nombre = '?', nivel = 0 }
    lado.elegidoIcono:show()
    icono(lado.elegidoIcono, r.nivel)
    lado.elegido:setText(x.nombre)
    local soyYo = x.nombre == g_game.getCharacterName()
    local meta = string.format('%s  ·  nivel %d  ·  %s', r.nombre, x.nivel, x.enLinea and 'en línea' or 'desconectado')
    if soyYo then
        lado.elegidoMeta:setText(meta .. '\nEres tú.')
        return
    end
    local mio = e.yo.nivel
    local botones = 0
    if tiene(e.permisos, RANGOS) and r.nivel < mio then
        for _, o in ipairs(e.rangos) do
            if o.nivel < mio and o.id ~= x.rango then
                local b = g_ui.createWidget('GrBotonRango', lado.acciones)
                b:setText('Pasar a ' .. o.nombre)
                b:setIcon('/game_gremio/images/rango' .. o.nivel)
                b.onClick = function() enviar('R|' .. x.nombre .. '^' .. o.id) end
                botones = botones + 1
            end
        end
    end
    if mio == 3 then
        local lider = e.rangos[1]
        local b = g_ui.createWidget('GrBotonRango', lado.acciones)
        b:setText('Ceder el liderazgo')
        b:setIcon('/game_gremio/images/rango3')
        b.onClick = function()
            if dosPasos('ceder' .. x.nombre, b, '¿Seguro? Otra vez') then enviar('R|' .. x.nombre .. '^' .. lider.id) end
        end
        botones = botones + 1
    end
    if tiene(e.permisos, EXPULSAR) and r.nivel < mio then
        local b = g_ui.createWidget('Button', lado.acciones)
        b:setHeight(24)
        b:setText('Expulsar del gremio')
        b:setColor('#DC6B6B')
        b.onClick = function()
            if dosPasos('expulsar' .. x.nombre, b, '¿Expulsar? Otra vez') then enviar('X|' .. x.nombre) end
        end
        botones = botones + 1
    end
    if botones == 0 then
        meta = meta .. '\nTu rango no puede cambiar nada de ' .. x.nombre .. '.'
    end
    lado.elegidoMeta:setText(meta)
end

local function pintarRangos()
    local p = ventana.conGremio.rangos
    local e = estado
    local puede = tiene(e.permisos, RANGOS)
    p.rangosNota:setText(puede and 'Cambia el nombre y los permisos de los rangos por debajo del tuyo. El Líder siempre lo puede todo; quien entra al gremio empieza en el rango más bajo.'
        or 'Los rangos de tu gremio y lo que puede hacer cada uno. Solo quien tiene el permiso de Rangos puede cambiarlos.')
    p.rangosLista:destroyChildren()
    for _, r in ipairs(e.rangos) do
        local w = g_ui.createWidget('GrRango', p.rangosLista)
        icono(w.icono, r.nivel)
        w.nombre:setText(r.nombre)
        local editable = puede and r.nivel < e.yo.nivel
        w.nombre:setEnabled(editable)
        for _, b in ipairs(PERMISOS) do
            local c = w['p' .. b]
            c:setChecked(tiene(r.permisos, b))
            -- nadie da un permiso que no tiene
            c:setEnabled(editable and tiene(e.permisos, b))
        end
        w.guardar:setVisible(editable)
        if r.nivel >= 3 then
            w:setTooltip('El Líder siempre tiene todos los permisos.')
        end
        w.guardar.onClick = function()
            local per = 0
            for _, b in ipairs(PERMISOS) do
                if w['p' .. b]:isChecked() then per = per + b end
            end
            enviar('E|' .. r.id .. '^' .. w.nombre:getText():gsub('[%^~|]', '') .. '^' .. per)
        end
    end
end

local function pintarSin()
    local s = ventana.sinGremio
    local e = estado
    s.comoFundar:setText(string.format('No perteneces a ningún gremio. Para fundar uno, habla con Maese Ivo, el Registrador de Gremios, en la plaza de la Ciudad Alta de Vigilia: '
        .. 'hace falta un líder de nivel %d, %s de oro y dos compañeros de otras cuentas que firmen el acta. También puedes unirte a un gremio que te invite.',
        e.nivel, tostring(e.coste):reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', '')))
    s.invitaciones:destroyChildren()
    if #e.invitaciones == 0 then
        local l = g_ui.createWidget('GameTextMuted', s.invitaciones)
        l:setText('Nadie te ha invitado todavía.')
        return
    end
    for _, i in ipairs(e.invitaciones) do
        local w = g_ui.createWidget('GrInvitacion', s.invitaciones)
        w.nombre:setText(i.nombre)
        w.meta:setText(string.format('%d %s  ·  líder: %s', i.miembros, i.miembros == 1 and 'miembro' or 'miembros', i.lider))
        w.aceptar.onClick = function() enviar('A|' .. i.gid) end
        w.rechazar.onClick = function() enviar('D|' .. i.gid) end
    end
end

-- Gremios con valor ---------------------------------------------------------------------------------------------------
local function miles(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''))
end

local function duracion(seg)
    seg = tonumber(seg) or 0
    local d, h, m = math.floor(seg / 86400), math.floor(seg % 86400 / 3600), math.floor(seg % 3600 / 60)
    if d > 0 then return string.format('%d d %d h', d, h) end
    if h > 0 then return string.format('%d h %d min', h, m) end
    return string.format('%d min', math.max(1, m))
end

local function raya(w, f)
    local ancho = math.max(0, w:getWidth() - 2)
    w.fill:setWidth(math.floor(ancho * math.max(0, math.min(1, f))))
end

local function leerValor(buffer)
    local p = partir(buffer, '|')
    local c = partir(p[2], '^')
    local v = { nivel = tonumber(c[1]) or 1, puntos = tonumber(c[2]) or 0, desde = tonumber(c[3]) or 0, hasta = tonumber(c[4]) or 1,
        semana = tonumber(c[5]) or 0, mia = tonumber(c[6]) or 0, tope = tonumber(c[7]) or 300, saldo = tonumber(c[8]) or 0,
        activos = tonumber(c[9]) or 0, emblema = c[10] or '', url = c[11] or '', fin = tonumber(c[12]) or 0, miNivel = tonumber(c[13]) or 0,
        permisos = tonumber(c[14]) or 0, niveles = {}, encargos = {}, estandartes = {}, objetos = {}, registro = {}, mochila = {} }
    for _, x in ipairs(partir(p[3], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then v.niveles[#v.niveles + 1] = { n = tonumber(a[1]), pts = tonumber(a[2]), texto = a[3] or '' } end
    end
    for _, x in ipairs(partir(p[4], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then v.encargos[#v.encargos + 1] = { texto = a[1], prog = tonumber(a[2]) or 0, meta = tonumber(a[3]) or 1, hecho = a[4] == '1' } end
    end
    for _, x in ipairs(partir(p[5], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then
            v.estandartes[#v.estandartes + 1] = { id = a[1], nombre = a[2], efecto = a[3], coste = tonumber(a[4]) or 0, nivel = tonumber(a[5]) or 1,
                quedan = tonumber(a[6]) or 0, espera = tonumber(a[7]) or 0 }
        end
    end
    local b = partir(p[6], '^')
    v.pestanas, v.casillas = tonumber(b[1]) or 0, tonumber(b[2]) or 40
    v.oroHoy, v.limOro, v.objHoy, v.limObj = tonumber(b[3]) or 0, tonumber(b[4]) or 0, tonumber(b[5]) or 0, tonumber(b[6]) or 0
    for _, x in ipairs(partir(p[7], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then
            v.objetos[a[1] .. ':' .. a[2]] = { pest = tonumber(a[1]), cas = tonumber(a[2]), id = tonumber(a[3]), n = tonumber(a[4]), nombre = a[5] or '' }
        end
    end
    for _, x in ipairs(partir(p[8], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then v.registro[#v.registro + 1] = { t = tonumber(a[1]) or 0, quien = a[2] or '', texto = a[3] or '' } end
    end
    for _, x in ipairs(partir(p[9], '~')) do
        local a = partir(x, '^')
        if a[1] and a[1] ~= '' then v.mochila[#v.mochila + 1] = { id = tonumber(a[1]), n = tonumber(a[2]) or 0, nombre = a[3] or '' } end
    end
    return v
end

local function pintarRenombre()
    local p, v = ventana.conGremio.renombre, valor
    p.nivel:setText('Nivel ' .. v.nivel)
    p.puntos:setText(miles(v.puntos) .. ' de Renombre')
    local max = v.nivel >= #v.niveles
    raya(p.raya, max and 1 or (v.puntos - v.desde) / math.max(1, v.hasta - v.desde))
    p.falta:setText(max and 'Nivel máximo.' or string.format('Nivel %d con %s · faltan %s', v.nivel + 1, miles(v.hasta), miles(v.hasta - v.puntos)))
    p.semana:setText(string.format('Esta semana: %s de Renombre  ·  tú %d / %d  ·  %d %s', miles(v.semana), v.mia, v.tope,
        v.activos, v.activos == 1 and 'miembro activo' or 'miembros activos'))
    p.niveles:destroyChildren()
    for _, n in ipairs(v.niveles) do
        local w = g_ui.createWidget('GrNivel', p.niveles)
        w.n:setText(tostring(n.n))
        w.pts:setText(miles(n.pts))
        w.texto:setText(n.texto)
        local ganado = n.n <= v.nivel
        w.texto:setColor(ganado and '#E2E5E6' or '#9AA7AE80')
        w.n:setColor(ganado and '#C7A86B' or '#9AA7AE80')
        w.pts:setColor(ganado and '#9AA7AE' or '#9AA7AE80')
    end
end

local function pintarEncargos()
    local p, v = ventana.conGremio.encargos, valor
    p.encNota:setText(string.format('Tres encargos por semana para todo el gremio; la meta crece con los miembros que jugaron la semana pasada. Cada uno cumplido da %d de Renombre al gremio. Se renuevan en %s.',
        150, duracion(v.fin)))
    p.encLista:destroyChildren()
    for _, e in ipairs(v.encargos) do
        local w = g_ui.createWidget('GrEncargo', p.encLista)
        w.texto:setText(e.texto)
        w.prog:setText(e.hecho and 'Cumplido' or string.format('%d / %d', math.floor(e.prog), e.meta))
        w.prog:setColor(e.hecho and '#52A674' or '#E2E5E6')
        scheduleEvent(function() if not w:isDestroyed() then raya(w.raya, e.prog / math.max(1, e.meta)) end end, 1)
    end
end

local function pintarEstandartes()
    local p, v = ventana.conGremio.estandartes, valor
    local puede = tiene(v.permisos, ESTANDARTE)
    p.estNota:setText('Bufos de 2 horas para los miembros conectados, pagados con el oro del banco del gremio. Uno a la vez (dos desde el nivel 8). '
        .. 'Ninguno da ventaja en combate.' .. (puede and '' or ' Tu rango no puede alzarlos.'))
    p.estLista:destroyChildren()
    for _, e in ipairs(v.estandartes) do
        local w = g_ui.createWidget('GrEstandarte', p.estLista)
        w.nombre:setText(e.nombre)
        w.coste:setText(miles(e.coste) .. ' de oro')
        w.efecto:setText(e.efecto)
        local bloqueado = v.nivel < e.nivel
        if e.quedan > 0 then
            w.estado:setText('Alzado · quedan ' .. duracion(e.quedan))
            w.estado:setColor('#52A674')
        elseif bloqueado then
            w.estado:setText('Gremio nivel ' .. e.nivel)
        elseif e.espera > 0 then
            w.estado:setText('De nuevo en ' .. duracion(e.espera))
        else
            w.estado:setText('')
        end
        w.alzar:setEnabled(puede and not bloqueado and e.quedan == 0 and e.espera == 0 and v.saldo >= e.coste)
        w:setOpacity(bloqueado and 0.6 or 1)
        w.alzar.onClick = function() enviar('Z|' .. e.id) end
    end
end

local function cantidadEscrita()
    local t = ventana.conGremio.banco.cantidad:getText():gsub('%D', '')
    return tonumber(t)
end

local function pintarBanco()
    local p, v = ventana.conGremio.banco, valor
    p.oro:setText('Oro del gremio: ' .. miles(v.saldo))
    if v.limOro >= 999999999 then
        p.hoy:setText('Como Líder puedes sacar oro y objetos sin límite. Todo queda en el registro.')
    elseif v.limOro <= 0 and v.limObj <= 0 then
        p.hoy:setText('Tu rango solo puede depositar. Todo queda en el registro.')
    else
        p.hoy:setText(string.format('Hoy: %s de %s de oro y %d de %d retiros de objetos. Todo queda en el registro.',
            miles(v.oroHoy), miles(v.limOro), v.objHoy, v.limObj))
    end
    p.depositarOro:setEnabled(tiene(v.permisos, DEPOSITAR))
    p.sacarOro:setEnabled(tiene(v.permisos, SACAR_ORO))
    p.pestanasBanco:destroyChildren()
    pestanaBanco = math.max(1, math.min(pestanaBanco, math.max(1, v.pestanas)))
    for i = 1, math.max(1, v.pestanas) do
        local t = g_ui.createWidget('GameTab', p.pestanasBanco)
        t:setText('Pestaña ' .. i)
        t:setChecked(i == pestanaBanco)
        t:setEnabled(v.pestanas > 0)
        t.onClick = function() pestanaBanco = i pintarBanco() end
    end
    p.rejilla:destroyChildren()
    for c = 1, v.casillas do
        local w = g_ui.createWidget('GameItemSlot', p.rejilla)
        local o = v.objetos[pestanaBanco .. ':' .. c]
        w:setVirtual(true)
        if o then
            w:setItemId(o.id)
            w:setItemCount(o.n)
            w:setTooltip(string.format('%s ×%d', o.nombre, o.n))
            w.onClick = function()
                local n = cantidadEscrita() or o.n
                enviar(string.format('B|si^%d^%d^%d', pestanaBanco, c, n))
            end
        end
        w:setEnabled(v.pestanas > 0)
    end
    p.rejillaNota:setText(v.pestanas == 0 and 'El banco de objetos se abre con el gremio a nivel 2.'
        or 'Clic en una casilla para sacar (la cantidad de arriba, o todo si está vacía). Solo se guardan objetos que se apilan.')
    p.mochila:destroyChildren()
    if #v.mochila == 0 then
        local l = g_ui.createWidget('GameTextMuted', p.mochila)
        l:setText('Nada que se pueda guardar.')
    end
    for _, m in ipairs(v.mochila) do
        local w = g_ui.createWidget('GrMochila', p.mochila)
        w.item:setItemId(m.id)
        w.item:setItemCount(m.n)
        w.nombre:setText(string.format('%s ×%d', m.nombre, m.n))
        w.guardar:setEnabled(v.pestanas > 0 and tiene(v.permisos, DEPOSITAR))
        w.guardar.onClick = function()
            enviar(string.format('B|di^%d^%d', m.id, math.min(m.n, cantidadEscrita() or m.n)))
        end
    end
    p.registro:destroyChildren()
    for _, r in ipairs(v.registro) do
        local l = g_ui.createWidget('GrRegistro', p.registro)
        local d = os.date('*t', r.t)
        l:setText(string.format('%d %s %02d:%02d   %s%s', d.day, MESES[d.month], d.hour, d.min, r.quien ~= '' and (r.quien .. ': ') or '', r.texto))
    end
end

function oro(op)
    local n = cantidadEscrita()
    if not n or n <= 0 then return avisar('Escribe una cantidad de oro.') end
    enviar(string.format('B|%s^%d', op, n))
end

-- Emblema aprobado: PNG de 64 px del servicio de fotos (POST, como game_fotos), guardado en /gremios/.
local function pintarEmblema()
    local w = ventana and ventana.emblema
    if not w then return end
    local clave = valor and not (estado and estado.sin) and valor.emblema or ''
    if clave == '' or valor.url == '' then return w:setVisible(false) end
    local ruta = '/gremios/' .. clave .. '-64.png'
    if g_resources.fileExists(ruta) then
        w:setImageSource(ruta)
        return w:setVisible(true)
    end
    if bajandoEmblema[clave] then return end
    bajandoEmblema[clave] = true
    local op = g_http.post(valor.url .. '/emblema/' .. clave .. '-64.png', 'v=64', 20, false)
    if not op or op < 0 then return end
    HTTP.operations[op] = { type = 'post', url = valor.url, callback = function(datos, err)
        bajandoEmblema[clave] = nil
        if not err and datos and datos:sub(1, 8) == '\137PNG\r\n\26\n' then
            pcall(g_resources.makeDir, '/gremios')
            if g_resources.writeFileContents(ruta, datos) then pintarEmblema() end
        end
    end }
end

local PANELES = { M = 'miembros', R = 'rangos', N = 'renombre', E = 'encargos', S = 'estandartes', B = 'banco' }

local function pintar()
    if not ventana or not estado then return end
    pintarCabecera()
    ventana:setHeight(estado.sin and math.max(440, 330 + #estado.invitaciones * 62) or 640)
    ventana.conGremio:setVisible(not estado.sin)
    ventana.sinGremio:setVisible(estado.sin == true)
    if estado.sin then
        if ventana.emblema then ventana.emblema:setVisible(false) end
        return pintarSin()
    end
    for _, t in ipairs(ventana.conGremio.pestanas:getChildren()) do
        t:setChecked(t.clave == pestana)
    end
    for clave, id in pairs(PANELES) do
        ventana.conGremio[id]:setVisible(pestana == clave)
    end
    ventana:setHeight(pestana == 'B' and 780 or (pestana == 'N' and 700 or 640))
    pintarMiembros()
    pintarRangos()
    if valor then
        pintarRenombre()
        pintarEncargos()
        pintarEstandartes()
        pintarBanco()
    end
    pintarEmblema()
    ventana.conGremio.pie.salir:setText(estado.yo.nivel == 3 and #estado.miembros == 1 and 'Disolver el gremio' or 'Salir del gremio')
end

-- Canal de gremio -----------------------------------------------------------------------------------------------------
function abrirCanal()
    local consola = modules.game_console
    local tab = consola and consola.getChannelTab and consola.getChannelTab(0)
    if tab and estado and not estado.sin and tab:getText() == estado.nombre then
        consola.consoleTabBar:selectTab(tab)
        return
    end
    pedirCanal = true
    g_game.requestChannels()
end

local function alListaDeCanales(lista)
    if not pedirCanal then return end
    pedirCanal = false
    local hay = false
    for _, c in ipairs(lista) do
        if tonumber(c[1]) == 0 and c[2] ~= 'NPCs' then hay = true end
    end
    -- la consola abre su ventana de canales con la misma lista: se cierra en cuanto aparece
    scheduleEvent(function()
        local consola = modules.game_console
        if consola and consola.channelsWindow then
            consola.channelsWindow:destroy()
            consola.channelsWindow = nil
        end
        if hay then
            g_game.joinChannel(0)
        else
            avisar('El canal del gremio estará listo al volver a entrar al juego.')
        end
    end, 1)
end

local function cerrarCanal()
    local consola = modules.game_console
    local tab = consola and consola.getChannelTab and consola.getChannelTab(0)
    if tab then
        consola.removeTab(tab)
    else
        g_game.leaveChannel(0)
    end
end

-- Acciones ------------------------------------------------------------------------------------------------------------
function invitar()
    local campo = ventana.conGremio.miembros.invitarNombre
    local n = campo:getText():gsub('^%s+', ''):gsub('%s+$', '')
    if n == '' then
        campo:focus()
        return avisar('Escribe el nombre del personaje que quieres invitar.')
    end
    enviar('V|' .. n:gsub('[%^~|]', ''))
    campo:setText('')
end

function editarCarta()
    local lado = ventana.conGremio.miembros.lado
    lado.cartaEdit:setText(estado and estado.carta or '')
    lado.carta:hide()
    lado.cartaEdit:show()
    lado.cartaEdit:focus()
    lado.guardarCarta:show()
    lado.cancelarCarta:show()
    lado.editarCarta:hide()
end

function cancelarCarta()
    local lado = ventana.conGremio.miembros.lado
    lado.cartaEdit:hide()
    lado.carta:show()
    lado.guardarCarta:hide()
    lado.cancelarCarta:hide()
    pintar()
end

function guardarCarta()
    local lado = ventana.conGremio.miembros.lado
    enviar('C|' .. lado.cartaEdit:getText():gsub('[\r\n]+', ' '))
    cancelarCarta()
end

function salir()
    local b = ventana.conGremio.pie.salir
    local disolver = estado and estado.yo.nivel == 3 and #estado.miembros == 1
    if dosPasos('salir', b, disolver and '¿Disolver? Otra vez' or '¿Salir? Pulsa otra vez') then
        enviar('L')
    end
end

function toggle()
    if not ventana or not g_game.isOnline() then return end
    if ventana:isVisible() then
        ventana:hide()
        return
    end
    enviar('P')
    enviar('W')
    pintar()
    ventana:show()
    ventana:raise()
    ventana:setOpacity(1)
    ventana:focus()
end

local function onOpcode(protocol, opcode, buffer)
    local tipo = buffer:sub(1, 1)
    if tipo == 'M' then
        return avisar(buffer:sub(3))
    elseif tipo == 'S' then
        return cerrarCanal()
    elseif tipo == 'K' then
        return scheduleEvent(abrirCanal, 400)
    end
    if tipo == 'W' then
        valor = leerValor(buffer)
        return pintar()
    end
    if tipo ~= 'G' and tipo ~= 'N' then return end
    local antes = estado
    estado = leer(buffer)
    if antes and antes.gid ~= estado.gid then
        elegido = nil
        pestana = 'M'
    end
    pintar()
end

function gremioController:onInit()
    g_ui.importStyle('/game_viaje/valdren')
    g_ui.importStyle('estilos')
    ventana = g_ui.displayUI('gremio')
    if OtmmoVentanas then OtmmoVentanas.recordar(ventana, 'gremio') end
    ventana:hide()
    for _, t in ipairs({ { 'M', 'Miembros' }, { 'R', 'Rangos' }, { 'N', 'Renombre' }, { 'E', 'Encargos' }, { 'S', 'Estandartes' }, { 'B', 'Banco' } }) do
        local tab = g_ui.createWidget('GameTab', ventana.conGremio.pestanas)
        tab.clave = t[1]
        tab:setText(t[2])
        tab.onClick = function()
            pestana = t[1]
            if t[1] ~= 'M' and t[1] ~= 'R' then enviar('W') end
            pintar()
        end
    end
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    connect(g_game, { onChannelList = alListaDeCanales })
    Keybind.new('Ventanas', 'Gremio', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'G' }, '')
    Keybind.bind('Ventanas', 'Gremio', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggle() end end } })
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function gremioController:onGameStart()
    enviar('P')
end

function gremioController:onGameEnd()
    estado, elegido, pedirCanal, valor = nil, nil, false, nil
    if ventana then ventana:hide() end
end

function gremioController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onChannelList = alListaDeCanales })
    Keybind.delete('Ventanas', 'Gremio')
    if ventana then ventana:destroy() end
    ventana = nil
end
