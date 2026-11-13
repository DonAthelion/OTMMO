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
local ANCHO = 560 -- ancho de la ventana al lado de la conversación
local HUECO = 8 -- px entre la conversación y esta ventana
local ESPERA = 6000 -- ms sin respuesta a A / C: se avisa y se puede volver a intentar

local win = nil
local npcC = nil -- controlador de la conversación (controllerNpcTrader)
local cid = nil -- id de la criatura del NPC de la conversación
local datos = nil -- último «Q» de ese NPC
local elegida = nil -- id de la misión elegida en la lista
local pendiente = nil -- { accion, id, evento } mientras se espera el «R»
local premio = nil -- n de la recompensa a elegir marcada
local pedirEvento = nil
local superpuesta = false
local barras -- (más abajo)

local ICONO = { disponible = 'est_disponible', entregar = 'est_entregar', curso = 'est_curso', hecha = 'est_hecha',
    bloqueada = 'est_bloqueada' }
local ESTADO = { disponible = 'Disponible', entregar = 'Lista para entregar', curso = 'En progreso', hecha = 'Completada',
    bloqueada = 'Bloqueada' }
local COLOR_ESTADO = { disponible = '#e0b04a', entregar = '#ffd866', curso = '#8fbde6', hecha = '#8fcf7a',
    bloqueada = '#9a9184' }
local TIPO = { historia = 'Historia', diaria = 'Diaria', encargo = 'Encargo', secundaria = 'Secundaria' }
local OBJ = { matar = 'obj_matar', botin = 'obj_botin', recoger = 'obj_recoger', llegar = 'obj_llegar',
    hablar = 'obj_hablar', traer = 'obj_traer' }
-- dificultad por nivel (misiones.lua: colorDe), en tonos que se leen sobre el marco oscuro
local NIVEL = { gris = '#9a9184', verde = '#8fcf7a', amarillo = '#f0c96a', naranja = '#e8954a', rojo = '#e26a5a' }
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

-- Sitio: a la derecha de la conversación, alineada arriba. Si no cabe, la conversación se corre a la izquierda lo
-- justo para que quepan las dos; si ni así, esta ventana se superpone a la conversación (con «Conversación» para volver).
local function colocar()
    if not npc2Abierta() or not npcC or not vivo(npcC.ui) then return end
    local ui, raiz = npcC.ui, rootWidget
    local W = raiz:getWidth()
    local dw, mw = ui:getWidth(), ANCHO
    local bx = ui:getX() - (ui.npcDx or 0)
    local dx
    if bx + dw + HUECO + mw <= W - 8 then
        dx, superpuesta = 0, false
    elseif dw + HUECO + mw <= W - 16 then
        dx, superpuesta = (W - 8 - mw - HUECO - dw) - bx, false
    else
        dx, superpuesta = 0, true
    end
    if (ui.npcDx or 0) ~= dx then
        npcC:desplazar(dx) -- recoloca la conversación y vuelve aquí por alMoverDialogo
        return
    end
    win.volver:setVisible(superpuesta)
    win:breakAnchors()
    -- superpuesta: del tamaño exacto de la conversación, encima, para que no asomen dos marcos
    win:setWidth(superpuesta and dw or ANCHO)
    if superpuesta then
        win:setPosition({ x = ui:getX(), y = ui:getY() })
    else
        win:setPosition({ x = ui:getX() + dw + HUECO, y = ui:getY() })
    end
    win:setHeight(math.max(360, ui:getHeight()))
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
    det.meta:setColoredText(string.format('{Nivel recomendado: , #c9b48a}{%d, %s}{%s, #c9b48a}', m.nivel,
        NIVEL[m.color] or '#c9b48a', tipo ~= '' and ('   \183   ' .. tipo) or ''))
    local est = ESTADO[m.estado]
    if m.estado == 'hecha' and m.manana then est = 'Completada hoy \183 vuelve ma\241ana' end
    if m.estado == 'hecha' and m.repetible == '' then est = 'Completada' end
    if m.recibe ~= '' and (m.estado == 'curso' or m.estado == 'disponible') then
        est = est .. '   \183   se entrega a ' .. m.recibe
    end
    det.estado:setText(est)
    det.estado:setColor(COLOR_ESTADO[m.estado] or '#eadfc8')

    local cuerpo = det.cuerpo
    cuerpo:destroyChildren()
    if m.estado == 'bloqueada' or m.estado == 'disponible' then
        local partes = {}
        for _, r in ipairs(m.requisitos or {}) do
            partes[#partes + 1] = string.format('{%s, %s}', r.texto, r.ok and '#8fcf7a' or '#e26a5a')
        end
        if m.estado == 'bloqueada' and #partes > 0 then
            local w = g_ui.createWidget('MiNpcParrafo', cuerpo)
            w:setColoredText('{Requisitos:  , #c9b48a}' .. table.concat(partes, '{  \183  , #c9b48a}'))
        end
    end
    local texto = g_ui.createWidget('MiNpcParrafo', cuerpo)
    texto:setText(m.texto)
    texto:setColor(m.estado == 'bloqueada' and '#a99a80' or '#eadfc8')

    -- Objetivos (los del servidor, con su tipo y su progreso real)
    local s = g_ui.createWidget('MiNpcSeccion', cuerpo)
    s.icono:setImageSource(IMG .. 'obj_llegar')
    s.texto:setText('Objetivos')
    local conProgreso = m.estado == 'curso' or m.estado == 'entregar' or m.estado == 'hecha'
    for _, o in ipairs(m.objetivos or {}) do
        local w = g_ui.createWidget('MiNpcObjetivo', cuerpo)
        local hecho = conProgreso and o.actual >= o.total
        w.icono:setImageSource(IMG .. (hecho and 'est_hecha' or OBJ[o.tipo] or 'obj_llegar'))
        if hecho then w.icono:setSize({ width = 14, height = 14 }) end
        w.texto:setText(o.texto)
        w.texto:setColor(hecho and '#a99a80' or '#eadfc8')
        if o.total > 1 then
            w.cuenta:setText(conProgreso and (o.actual .. '/' .. o.total) or ('\215' .. o.total))
        elseif conProgreso then
            w.cuenta:setText(hecho and 'Hecho' or '')
        end
        w.cuenta:setColor(hecho and '#8fcf7a' or '#c9b48a')
        local barra = o.total > 1 and (m.estado == 'curso' or m.estado == 'entregar')
        w.barra:setVisible(barra)
        scheduleEvent(function()
            if not vivo(w) then return end
            local alto = w.texto:getHeight()
            w:setHeight(math.max(20, alto + (barra and 10 or 4)))
            if barra then
                local ancho = w.barra:getWidth() - 2
                w.barra.lleno:setWidth(math.floor(ancho * math.min(1, o.actual / o.total)))
                w.barra.lleno:setBackgroundColor(hecho and '#6fae5f' or '#c9a45c')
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
        t.icono:setImageSource(IMG .. 'obj_botin')
        t.texto:setText('Recompensas')
        local fila = nil
        local ancho, usado = premios:getWidth(), 0
        local function poner(w)
            if not fila or usado + w:getWidth() > ancho then
                fila = g_ui.createWidget('Panel', premios)
                fila:setHeight(40)
                fila:setLayout(UIHorizontalLayout.create(fila))
                fila:getLayout():setSpacing(6)
                usado = 0
            end
            fila:addChild(w)
            usado = usado + w:getWidth() + 6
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
            w:setWidth(math.max(w.texto:getTextSize().width, w.etiqueta:getTextSize().width) + 50)
            w:setTooltip(tooltip)
            poner(w)
        end
        if (r.exp or 0) > 0 then cifra('ic_exp', nil, miles(r.exp), miles(r.exp) .. ' de experiencia', 'Experiencia') end
        if (r.oro or 0) > 0 then cifra(nil, 3031, miles(r.oro), miles(r.oro) .. ' de oro', 'Oro', r.oro) end
        if r.reputacion then
            cifra('ic_reputacion', nil, '+' .. miles(r.reputacion.puntos),
                '+' .. miles(r.reputacion.puntos) .. ' de reputaci\243n con ' .. r.reputacion.faccion, 'Reputaci\243n')
        end
        local function objeto(o, elegible)
            local w = g_ui.createWidget('MiNpcObjeto')
            w.item:setItemId(o.id)
            if (o.n or 1) > 1 then w.item:setItemCount(o.n) end
            local c = CALIDAD[o.calidad or 0]
            if c then w:setBorderWidth(1) w:setBorderColor(c[2]) end
            w:setTooltip(((o.n or 1) > 1 and (o.n .. ' \215 ') or '') .. o.nombre .. (c and (' (' .. c[1] .. ')') or ''))
            poner(w)
            return w, c
        end
        for _, o in ipairs(r.objetos or {}) do objeto(o) end
        if #(r.elegir or {}) > 0 then
            local e = g_ui.createWidget('MiNpcTexto', premios)
            e:setText(m.estado == 'entregar' and 'Elige una (clic):' or 'Podr\225s elegir una al entregarla:')
            e:setColor('#c9b48a')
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
                            mk.w:setBorderColor(mk.w == w and '#f6e3a9' or (mk.c and mk.c[2] or '#00000000'))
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
        f.nombre:setColor(m.estado == 'bloqueada' and '#a99a80' or m.estado == 'hecha' and '#c9bfae' or '#f0dfb4')
        f.sub:setColoredText(string.format('{Nivel %d, %s}{  \183  %s, %s}', m.nivel, NIVEL[m.color] or '#c9b48a',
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
    win.placa.titulo:setText('Misiones de ' .. ((datos and datos.npc) or (npcC and npcC.creatureName) or ''))
    win.placa:setWidth(math.max(220, win.placa.titulo:getTextSize().width + 84))
    win.listaBarra:hide()
    if not datos then
        win.lista:destroyChildren()
        win.detalle:hide() win.sepV:hide()
        return mostrarAviso('Consultando las misiones...')
    end
    if datos.error then
        win.lista:destroyChildren()
        win.detalle:hide() win.sepV:hide()
        return mostrarAviso('La conversaci\243n termin\243. Vuelve a saludar a ' .. (npcC and npcC.creatureName or 'este NPC')
            .. ' para ver sus misiones.')
    end
    if #datos.misiones == 0 then
        win.lista:destroyChildren()
        win.detalle:hide() win.sepV:hide()
        return mostrarAviso(datos.npc .. ' no tiene misiones para ti.')
    end
    mostrarAviso(nil)
    win.sepV:show()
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
            win.detalle.resultado:setColor('#e8954a')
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
                win.detalle.resultado:setColor('#e26a5a')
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
        connect(rootWidget, { onGeometryChange = function() alMoverDialogo() end })
    end
    if cid ~= npcC.creatureId then
        cid, datos, elegida, premio = npcC.creatureId, nil, nil, nil
    end
    win.detalle.resultado:setText('') -- lo de otra vez (u otro NPC) no se arrastra
    win:show()
    win:raise()
    pintar()
    colocar()
    npc2Enviar('Q|' .. cid)
    if npcC.enfocarEntrada then npcC:enfocarEntrada() end -- el teclado sigue en la conversación (Esc cierra esto primero)
end

function cerrarNpc2()
    local abierta = npc2Abierta()
    if vivo(win) then win:hide() end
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
            win.detalle.resultado:setColor(d.ok and '#8fcf7a' or '#e26a5a')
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
