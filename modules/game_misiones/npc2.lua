-- VALDREN NPC 2.0 (13-nov-2026): ventana «Misiones de <NPC>» junto a la conversación (ventana_npc.otui). Solo dibuja y
-- pide; el servidor (server/scripts/misiones/misiones.lua) decide disponibilidad, requisitos, progreso, final,
-- recompensas y repetibilidad. Opcode 111:
--   cliente -> «Q|idCriatura» (misiones de ese NPC) · «A|id» aceptar · «C|id|elección» completar
--   servidor -> «Q|{v, cid, npc, oficio, misiones | error}» · «R|{accion, id, ok, texto}» (resultado de A / C)
-- Depende de la conversación abierta (game_npctrade/controllers/npc_dialog.lua): se cierra con ella, al cambiar de NPC y
-- al desconectarse; una respuesta de otro NPC o de una conversación vieja se descarta (cid). El servidor vuelve a mirar
-- que la conversación siga abierta antes de aceptar o entregar.
-- Mismo módulo que game_misiones.lua (sandbox compartido): usa enviar y marcas a través de npc2Enviar / getMarcas.

local NPC2_V = 1 -- versión del mensaje «Q» que entiende este cliente
local ANCHO = 640 -- el de la conversación (npc_dialogo.otui: Npc2Dialogo)
local ESPERA = 6000 -- ms sin respuesta a A / C: se avisa y se puede volver a intentar

local win = nil
local npcC = nil -- controlador de la conversación (controllerNpcTrader)
local cid = nil -- id de la criatura del NPC de la conversación
local datos = nil -- último «Q» de ese NPC
local elegida = nil -- id de la misión elegida en la lista
local pendiente = nil -- { accion, id, evento } mientras se espera el «R»
local premio = nil -- n de la recompensa a elegir marcada
local pedirEvento = nil
local barras -- (más abajo)

local ICONO = { disponible = 'est_disponible', entregar = 'est_entregar', curso = 'est_curso', hecha = 'est_hecha',
    bloqueada = 'est_bloqueada' }
local ESTADO = { disponible = 'Disponible', entregar = 'Lista para entregar', curso = 'En progreso', hecha = 'Completada',
    bloqueada = 'Bloqueada' }
local COLOR_ESTADO = { disponible = '#C1A16B', entregar = '#D99A45', curso = '#5B9BE0', hecha = '#52A674',
    bloqueada = '#9AA7AE' }
local TIPO = { historia = 'Historia', diaria = 'Diaria', encargo = 'Encargo', secundaria = 'Secundaria' }
local OBJ = { matar = 'obj_matar', botin = 'obj_botin', recoger = 'obj_recoger', llegar = 'obj_llegar',
    hablar = 'obj_hablar', traer = 'obj_traer' }
-- dificultad por nivel (misiones.lua: colorDe), en tonos que se leen sobre el marco oscuro
local NIVEL = { gris = '#9AA7AE', verde = '#52A674', amarillo = '#C8A34B', naranja = '#D99A45', rojo = '#DC6B6B' }
local CAL = (ItemsDatabase and ItemsDatabase.calidadColor) or {}
local CALIDAD = { [1] = { 'Poco com\250n', CAL['1'] or '#52A674' }, [2] = { 'Rara', CAL['2'] or '#347CCD' },
    [3] = { '\201pica', CAL['3'] or '#C1A16B' } }
local IMG = '/images/ui/npc2/'

local function vivo(w) return w and not w:isDestroyed() end

local function miles(n)
    local s = tostring(math.floor(n or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

function npc2Abierta()
    return vivo(win) and win:isVisible()
end

local function porId(id)
    for _, m in ipairs(datos and datos.misiones or {}) do
        if m.id == id then return m end
    end
end

local function pedir()
    if not cid then return end
    removeEvent(pedirEvento)
    pedirEvento = scheduleEvent(function()
        pedirEvento = nil
        if cid then npc2Enviar('Q|' .. cid) end
    end, 250)
end

-- Aviso del botón Misiones del diálogo: «?» si hay algo que entregar, «!» si hay algo que aceptar
local function avisarBoton()
    if not npcC or not npcC.avisoMisiones then return end
    if npcC.hayMisiones then npcC:hayMisiones(datos ~= nil and (datos.error ~= nil or #(datos.misiones or {}) > 0)) end
    local s = nil
    for _, m in ipairs(datos and datos.misiones or {}) do
        if m.estado == 'entregar' then s = '?' break end
        if m.estado == 'disponible' then s = '!' end
    end
    npcC:avisoMisiones(s)
end

local function colocar()
    -- 14-nov (pedido del usuario): las misiones se abren en la MISMA ventana que la conversación: encima, mismo sitio y
    -- mismo tamaño (640 x 416), con «Conversación» para volver; la charla queda debajo tal cual. Antes iban a la derecha.
    if not npc2Abierta() or not npcC or not vivo(npcC.ui) then return end
    local ui = npcC.ui
    if (ui.npcDx or 0) ~= 0 then npcC:desplazar(0) end
    win:breakAnchors()
    win:setPosition({ x = ui:getX(), y = ui:getY() })
    win:resize(ANCHO, ui:getHeight())
    win:bindRectToParent()
    win:raise()
end

-- la conversación se movió (arrastre, tienda, cambio de pantalla): la ventana la sigue
function alMoverDialogo()
    if npc2Abierta() then
        scheduleEvent(colocar, 1)
    end
end

-- Pintado -------------------------------------------------------------------------------------------------------------
local function pintarDetalle()
    local det = win.detalle
    local m = porId(elegida)
    det:setVisible(m ~= nil)
    if not m then return end
    det.icono:setImageSource(IMG .. ICONO[m.estado])
    det.nombre:setText(m.nombre)
    local meta = 'Nivel recomendado: ' .. m.nivel
    local tipo = TIPO[m.tipo] or ''
    if m.tipo == 'historia' and m.cadena ~= '' then tipo = 'Historia \183 ' .. m.cadena end
    if tipo ~= '' then meta = meta .. '   \183   ' .. tipo end
    det.meta:setText(meta)
    det.meta:setColoredText(string.format('{Nivel recomendado: , #9AA7AE}{%d, %s}{%s, #9AA7AE}', m.nivel,
        NIVEL[m.color] or '#9AA7AE', tipo ~= '' and ('   \183   ' .. tipo) or ''))
    local est = ESTADO[m.estado]
    if m.estado == 'hecha' and m.manana then est = 'Completada hoy \183 vuelve ma\241ana' end
    if m.estado == 'hecha' and m.repetible == '' then est = 'Completada' end
    if m.recibe ~= '' and (m.estado == 'curso' or m.estado == 'disponible') then
        est = est .. '   \183   se entrega a ' .. m.recibe
    end
    det.estado:setText(est)
    det.estado:setColor(COLOR_ESTADO[m.estado] or '#E2E5E6')

    local cuerpo = det.cuerpo
    for _, hijo in ipairs(cuerpo:getChildren()) do -- todo menos la cabecera de la misión, que va dentro del scroll
        if hijo ~= cuerpo.cabeza then hijo:destroy() end
    end
    scheduleEvent(function() -- su alto sigue al título y al estado (se parten en líneas)
        local cab = vivo(cuerpo) and cuerpo.cabeza
        if cab then cab:setHeight(det.estado:getY() + det.estado:getHeight() - cab:getY() + 8) end
    end, 1)
    if m.estado == 'bloqueada' or m.estado == 'disponible' then
        local partes = {}
        for _, r in ipairs(m.requisitos or {}) do
            partes[#partes + 1] = string.format('{%s, %s}', r.texto, r.ok and '#52A674' or '#DC6B6B')
        end
        if m.estado == 'bloqueada' and #partes > 0 then
            local w = g_ui.createWidget('MiNpcParrafo', cuerpo)
            w:setColoredText('{Requisitos:  , #9AA7AE}' .. table.concat(partes, '{  \183  , #9AA7AE}'))
        end
    end
    local texto = g_ui.createWidget('MiNpcParrafo', cuerpo)
    texto:setText(m.texto)
    texto:setColor(m.estado == 'bloqueada' and '#9AA7AE' or '#E2E5E6')

    -- Objetivos (los del servidor, con su tipo y su progreso real)
    local s = g_ui.createWidget('MiNpcSeccion', cuerpo)
    s.texto:setText('Objetivos')
    local conProgreso = m.estado == 'curso' or m.estado == 'entregar' or m.estado == 'hecha'
    for _, o in ipairs(m.objetivos or {}) do
        local w = g_ui.createWidget('MiNpcObjetivo', cuerpo)
        local hecho = conProgreso and o.actual >= o.total
        w.icono:setImageSource(IMG .. (hecho and 'est_hecha' or OBJ[o.tipo] or 'obj_llegar'))
        if hecho then w.icono:setSize({ width = 14, height = 14 }) end
        w.texto:setText(o.texto)
        w.texto:setColor(hecho and '#9AA7AE' or '#E2E5E6')
        if o.total > 1 then
            w.cuenta:setText(conProgreso and (o.actual .. '/' .. o.total) or ('\215' .. o.total))
        elseif conProgreso then
            w.cuenta:setText(hecho and 'Hecho' or '')
        end
        w.cuenta:setColor(hecho and '#52A674' or '#9AA7AE')
        local barra = o.total > 1 and (m.estado == 'curso' or m.estado == 'entregar')
        w.barra:setVisible(barra)
        scheduleEvent(function()
            if not vivo(w) then return end
            local alto = w.texto:getHeight()
            w:setHeight(math.max(20, alto + (barra and 10 or 4)))
            if barra then
                local ancho = w.barra:getWidth() - 2
                w.barra.lleno:setWidth(math.floor(ancho * math.min(1, o.actual / o.total)))
                w.barra.lleno:setBackgroundColor(hecho and '#52A674' or '#C1A16B')
            end
        end, 1)
    end

    -- Recompensas: solo las configuradas en la misión (servidor: recompensaDe + reputación prevista)
    local premios = det.premios
    premios:destroyChildren()
    local r = m.recompensa or {}
    local hay = (r.exp or 0) > 0 or (r.oro or 0) > 0 or #(r.objetos or {}) > 0 or #(r.elegir or {}) > 0 or r.reputacion
    if hay then
        local t = g_ui.createWidget('MiNpcSeccion', premios)
        t:setMarginTop(0)
        t.texto:setText('Recompensas')
        local fila = nil
        local ancho, usado = premios:getWidth(), 0
        local function poner(w)
            if not fila or #fila:getChildren() >= 3 then -- tres casillas iguales por fila
                fila = g_ui.createWidget('Panel', premios)
                fila:setHeight(40)
                fila:setLayout(UIHorizontalLayout.create(fila))
                fila:getLayout():setSpacing(4)
            end
            fila:addChild(w)
        end
        local function cifra(icono, item, texto, tooltip, etiqueta, cuantos)
            local w = g_ui.createWidget('MiNpcPremio')
            if item then
                -- el sprite real de la moneda: con cantidad, el montón que corresponde (sin el número encima)
                w.icono:hide() w.item:show() w.item:setItemId(item)
                w.item:setItemCount(math.max(1, math.min(cuantos or 1, 100)))
                w.item:setShowCount(false)
            else
                w.icono:setImageSource(IMG .. icono)
            end
            w.texto:setText(texto)
            w.etiqueta:setText(etiqueta)
            w:setTooltip(tooltip)
            poner(w)
        end
        if (r.exp or 0) > 0 then cifra('ic_exp', nil, miles(r.exp), miles(r.exp) .. ' de experiencia', 'Experiencia') end
        if (r.oro or 0) > 0 then cifra(nil, 3031, miles(r.oro), miles(r.oro) .. ' de oro', 'Oro', r.oro) end
        if r.reputacion then
            cifra('ic_reputacion', nil, '+' .. miles(r.reputacion.puntos),
                '+' .. miles(r.reputacion.puntos) .. ' de reputaci\243n con ' .. r.reputacion.faccion, 'Reputaci\243n')
        end
        local function objeto(o)
            local w = g_ui.createWidget('MiNpcPremio')
            w.icono:hide() w.item:show()
            w.item:setItemId(o.id)
            if (o.n or 1) > 1 then w.item:setItemCount(o.n) end
            local c = CALIDAD[o.calidad or 0]
            if c then w:setBorderWidth(1) w:setBorderColor(c[2]) end
            -- el nombre en dos líneas de 12 px; si ni así cabe, se acorta con «...» (entero en el tooltip)
            w.texto:setTextWrap(true)
            w.texto:setHeight(32)
            w.texto:setFont('verdana-11px-antialised')
            pcall(function() w.texto:setTTFFont('geist', 12, 0, '#10161C') end)
            local nombre = o.nombre
            w.texto:setText(nombre)
            while #nombre > 4 and w.texto:getTextSize().height > 32 do
                nombre = nombre:sub(1, -2)
                w.texto:setText(nombre .. '...')
            end
            w.texto:setColor(c and c[2] or '#E2E5E6')
            w.etiqueta:hide()
            w:setTooltip(((o.n or 1) > 1 and (o.n .. ' \215 ') or '') .. o.nombre .. (c and (' (' .. c[1] .. ')') or ''))
            poner(w)
            return w, c
        end
        for _, o in ipairs(r.objetos or {}) do objeto(o) end
        if #(r.elegir or {}) > 0 then
            local e = g_ui.createWidget('MiNpcTexto', premios)
            e:setText(m.estado == 'entregar' and 'Elige una (clic):' or 'Podr\225s elegir una al entregarla:')
            e:setColor('#9AA7AE')
            fila = nil
            local marcos = {}
            for _, o in ipairs(r.elegir) do
                local w, c = objeto(o)
                marcos[#marcos + 1] = { w = w, c = c }
                if m.estado == 'entregar' then
                    w.onClick = function()
                        premio = o.n
                        for _, mk in ipairs(marcos) do
                            mk.w:setBorderWidth(mk.w == w and 2 or (mk.c and 1 or 0))
                            mk.w:setBorderColor(mk.w == w and '#C1A16B' or (mk.c and mk.c[2] or '#00000000'))
                        end
                    end
                    if premio == o.n then w.onClick() end
                end
            end
        end
    end
    scheduleEvent(function() if vivo(det) then det.cuerpoBarra:setValue(0) end end, 5)

    -- Acción: solo lo que el estado permite; el resultado lo dice el servidor («R»)
    local a = det.accion
    -- Aceptar y Completar: la misma pieza verde (la acción fuerte del ciclo); lo demás, el estado desactivado
    local texto = ({ disponible = 'Aceptar misi\243n', entregar = 'Completar misi\243n', curso = 'En progreso',
        hecha = 'Completada', bloqueada = 'Bloqueada' })[m.estado]
    local activa = (m.estado == 'disponible' or m.estado == 'entregar') and not pendiente and not datos.error
    if pendiente and pendiente.id == m.id then
        texto = pendiente.accion == 'A' and 'Aceptando...' or 'Entregando...'
    end
    a:setText(texto)
    a:setEnabled(activa)
end

local function pintarLista()
    local l = win.lista
    l:destroyChildren()
    for _, m in ipairs(datos.misiones) do
        local f = g_ui.createWidget('MiNpcFila', l)
        f.icono:setImageSource(IMG .. ICONO[m.estado])
        f.nombre:setText(m.nombre)
        f.nombre:setColor(m.estado == 'bloqueada' and '#9AA7AE' or m.estado == 'hecha' and '#9AA7AE' or '#E2E5E6')
        f.sub:setColoredText(string.format('{Nivel %d, %s}{  \183  %s, %s}', m.nivel, NIVEL[m.color] or '#9AA7AE',
            ESTADO[m.estado], COLOR_ESTADO[m.estado]))
        f:setChecked(m.id == elegida)
        f.onClick = function()
            if elegida ~= m.id then premio = nil end
            elegida = m.id
            for _, x in ipairs(l:getChildren()) do x:setChecked(x == f) end
            win.detalle.resultado:setText('')
            pintarDetalle()
            barras()
        end
        scheduleEvent(function()
            if vivo(f) then f:setHeight(f.nombre:getHeight() + 30) end
        end, 1)
    end
end

-- las barras solo se ven si hay algo que desplazar
barras = function()
    scheduleEvent(function()
        if not vivo(win) then return end
        win.listaBarra:setVisible(win.lista:isVisible() and win.listaBarra:getMaximum() > 0)
        win.detalle.cuerpoBarra:setVisible(win.detalle.cuerpoBarra:getMaximum() > 0)
    end, 40)
end

local function mostrarAviso(texto)
    win.aviso:setText(texto)
    win.aviso:setVisible(texto ~= nil)
end

local function pintar()
    if not npc2Abierta() then return end
    win.titulo:setText('Misiones de ' .. ((datos and datos.npc) or (npcC and npcC.creatureName) or ''))
    win.subtitulo:setText(datos and datos.oficio or '')
    win.listaBarra:hide()
    if not datos then
        win.lista:destroyChildren()
        win.detalle:hide() win.listaMarco:hide()
        return mostrarAviso('Consultando las misiones...')
    end
    if datos.error then
        win.lista:destroyChildren()
        win.detalle:hide() win.listaMarco:hide()
        return mostrarAviso('La conversaci\243n termin\243. Vuelve a saludar a ' .. (npcC and npcC.creatureName or 'este NPC')
            .. ' para ver sus misiones.')
    end
    if #datos.misiones == 0 then
        win.lista:destroyChildren()
        win.detalle:hide() win.listaMarco:hide()
        return mostrarAviso(datos.npc .. ' no tiene misiones para ti.')
    end
    mostrarAviso(nil)
    win.listaMarco:show()
    barras()
    if not porId(elegida) then elegida = datos.misiones[1].id premio = nil end
    pintarLista()
    pintarDetalle()
end

-- Acciones ------------------------------------------------------------------------------------------------------------
local function accion()
    local m = porId(elegida)
    if not m or pendiente or not datos or datos.error then return end
    local tipo
    if m.estado == 'disponible' then
        tipo = 'A'
        npc2Enviar('A|' .. m.id)
    elseif m.estado == 'entregar' then
        if #(m.recompensa.elegir or {}) > 0 and not premio then
            win.detalle.resultado:setText('Elige primero una de las recompensas.')
            win.detalle.resultado:setColor('#D99A45')
            return
        end
        tipo = 'C'
        npc2Enviar('C|' .. m.id .. (premio and ('|' .. premio) or ''))
    else
        return
    end
    -- un solo envío por clic: el botón queda desactivado hasta que el servidor conteste (o pase ESPERA)
    pendiente = { accion = tipo, id = m.id }
    pendiente.evento = scheduleEvent(function()
        if pendiente and pendiente.id == m.id then
            pendiente = nil
            if npc2Abierta() then
                win.detalle.resultado:setText('El servidor no contest\243. Int\233ntalo de nuevo.')
                win.detalle.resultado:setColor('#DC6B6B')
                pintarDetalle()
            end
        end
    end, ESPERA)
    win.detalle.resultado:setText('')
    pintarDetalle()
end

function abrirNpc2(c)
    npcC = c or npcC
    if not npcC or not npcC.creatureId then return end
    if not vivo(win) then
        win = g_ui.displayUI('ventana_npc')
        win.detalle.accion.onClick = accion
        -- 14-nov: la cabecera de la misión va dentro del scroll del detalle; se sigue usando como det.nombre, etc.
        local cab = win.detalle.cuerpo.cabeza
        win.detalle.icono, win.detalle.nombre, win.detalle.meta, win.detalle.estado = cab.icono, cab.nombre, cab.meta, cab.estado
        connect(rootWidget, { onGeometryChange = function() alMoverDialogo() end })
    end
    if cid ~= npcC.creatureId then
        cid, datos, elegida, premio = npcC.creatureId, nil, nil, nil
    end
    win.detalle.resultado:setText('') -- lo de otra vez (u otro NPC) no se arrastra
    win:show()
    win:raise()
    -- la conversación queda debajo tal cual, pero oculta: el marco del cliente es algo translúcido y se transparentaba
    if npcC.dialogo and not npcC.dialogo:isDestroyed() then npcC.dialogo:hide() end
    pintar()
    colocar()
    npc2Enviar('Q|' .. cid)
    if npcC.enfocarEntrada then npcC:enfocarEntrada() end -- el teclado sigue en la conversación (Esc cierra esto primero)
end

function cerrarNpc2()
    local abierta = npc2Abierta()
    if vivo(win) then win:hide() end
    if npcC and npcC.dialogo and not npcC.dialogo:isDestroyed() then npcC.dialogo:show() end
    if npcC and npcC.desplazar then npcC:desplazar(0) end
    if abierta and npcC then
        if npcC.marcarVista then npcC:marcarVista() end
        if npcC.enfocarEntrada then npcC:enfocarEntrada() end
    end
end

-- La conversación cambió (game_npctrade la llama en cada aviso del servidor): otro NPC = todo de cero
function onNpcDialog(c)
    if npcC and npcC ~= c then cerrarNpc2() end
    npcC = c
    if cid ~= c.creatureId then
        if npc2Abierta() then cerrarNpc2() end
        if pendiente then removeEvent(pendiente.evento) pendiente = nil end
        cid, datos, elegida, premio = c.creatureId, nil, nil, nil
        if c.avisoMisiones then c:avisoMisiones(nil) end
    end
    if c.ponerOficio and datos and datos.oficio then c:ponerOficio(datos.oficio) end
    pedir() -- oficio del NPC y aviso del botón Misiones, aunque no se abra la ventana
end

-- La conversación terminó (despedida, alejarse, desconectar): nada de esta ventana sigue valiendo
function cerrarNpcMisiones()
    cerrarNpc2()
    if pendiente then removeEvent(pendiente.evento) end
    removeEvent(pedirEvento)
    pedirEvento, pendiente, npcC, cid, datos, elegida, premio = nil, nil, nil, nil, nil, nil, nil
end

-- ¿Es de la conversación de ahora? (para no abrir la ventana vieja de los tablones sobre el diálogo)
function npc2EsDeLaConversacion(nombre)
    return npcC ~= nil and vivo(npcC.ui) and npcC.ui:isVisible() and (nombre == nil or npcC.creatureName == nombre)
end

function npc2Refrescar()
    if npcC and cid then pedir() end
end

-- Mensajes del servidor -----------------------------------------------------------------------------------------------
function npc2Recibir(tipo, d)
    if tipo == 'Q' then
        if not cid or d.cid ~= cid then return end -- otra conversación (o una que ya terminó)
        if (d.v or 0) > NPC2_V then g_logger.warning('[misiones] Q v' .. tostring(d.v) .. ': cliente desactualizado') end
        datos = d
        datos.misiones = d.misiones or {}
        if npcC and npcC.ponerOficio and not d.error then npcC:ponerOficio(d.oficio) end
        avisarBoton()
        pintar()
    elseif tipo == 'R' then
        if not pendiente or pendiente.id ~= d.id then return end
        removeEvent(pendiente.evento)
        pendiente = nil
        if npc2Abierta() then
            win.detalle.resultado:setText(d.texto)
            win.detalle.resultado:setColor(d.ok and '#52A674' or '#DC6B6B')
            if d.ok then premio = nil end
            pintarDetalle()
        end
        pedir()
    end
end

function npc2Terminar()
    cerrarNpcMisiones()
    if vivo(win) then win:destroy() end
    win = nil
end
