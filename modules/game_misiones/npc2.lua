-- VALDREN NPC 2.0 (13-nov-2026): pestaña «Misiones» de la ventana de conversación con NPC (ventana_npc.otui). Solo dibuja y
-- pide; el servidor (server/scripts/misiones/misiones.lua) decide disponibilidad, requisitos, progreso, final,
-- recompensas y repetibilidad. Opcode 111:
--   cliente -> «Q|idCriatura» (misiones de ese NPC) · «A|id» aceptar · «C|id|elección» completar
--   servidor -> «Q|{v, cid, npc, oficio, misiones | error}» · «R|{accion, id, ok, texto}» (resultado de A / C)
-- Depende de la conversación abierta (game_npctrade/controllers/npc_dialog.lua): se cierra con ella, al cambiar de NPC y
-- al desconectarse; una respuesta de otro NPC o de una conversación vieja se descarta (cid). El servidor vuelve a mirar
-- que la conversación siga abierta antes de aceptar o entregar.
-- Mismo módulo que game_misiones.lua (sandbox compartido): usa enviar y marcas a través de npc2Enviar / getMarcas.

local NPC2_V = 1 -- versión del mensaje «Q» que entiende este cliente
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
    [3] = { '\201pica', CAL['3'] or '#C1A16B' }, [4] = { 'Legendaria', CAL['4'] or '#e6b23a' } }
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

local function colocar() end -- 14-nov (2): la pestaña va dentro de la ventana de la conversación; no hay que colocarla

-- la conversación se movió (arrastre, tienda, cambio de pantalla): la ventana la sigue
function alMoverDialogo() end

-- Pintado -------------------------------------------------------------------------------------------------------------
-- Ficha de recompensa (14-nov, pedido del usuario: «que muestren los stats y que te deje comparar los equipos»).
-- Al pasar el ratón por un objeto de recompensa: su ficha (stats reales con la calidad, del catálogo de equipo que ya usa
-- la bolsa: game_hud, HudBolsa.pieza) y, al lado, «Equipado» (lo que llevas en esa ranura: HudBolsa.puesto), con la
-- diferencia en verde (mejor) o rojo (peor). Sin nada en la ranura, todo cuenta como mejora. Tipo, huecos y peso llegan
-- del servidor en «info» (misiones.lua: infoDe).
local fichaW = nil
local RANURA_NOMBRE = { cabeza = 'Cabeza', collar = 'Collar', cuerpo = 'Cuerpo', piernas = 'Piernas', pies = 'Pies',
    anillo = 'Anillo', mano = 'Mano', municion = 'Munici\243n' }
local CLASE_NOMBRE = { ['1'] = 'Hechicero', ['2'] = 'Druida', ['3'] = 'Cazador', ['4'] = 'Guardi\225n', ['9'] = 'Monje del Eco',
    ['11'] = 'Brujo', ['12'] = 'Bardo', ['13'] = 'Pistolero', ['14'] = 'Velador', ['15'] = 'Ladr\243n' }

local function hud()
    return modules.game_hud and modules.game_hud.HudBolsa
end

-- Stats de la recompensa y de lo que llevas puesto en esa ranura (o nil si no es una pieza del catálogo)
local function compararPieza(id, calidad)
    local H = hud()
    if not H or not H.pieza then return nil end
    local t, f = H.pieza(id, calidad or 0)
    if not t then return nil end
    local puesto = H.puesto(f)
    local otro = puesto and H.valores(puesto) or {}
    return t, f, puesto, otro
end

-- ¿Mejora lo que llevas puesto? (la suma de las diferencias; sin nada puesto, cualquier stat es mejora)
local function esMejora(id, calidad)
    local t, f, puesto, otro = compararPieza(id, calidad)
    if not t then return false end
    local suma, hay = 0, false
    for col, v in pairs(t) do suma = suma + v - (otro[col] or 0) hay = true end
    for col, v in pairs(otro) do if t[col] == nil then suma = suma - v end end
    return hay and suma > 0
end

local function nombreDe(item)
    local MC = modules.game_hud and modules.game_hud.MochilasCombinadas
    local pos = item.getPosition and item:getPosition()
    local n = MC and MC.nombre and pos and MC.nombre(pos, item)
    if n and n ~= '' then return n end
    local md = item.getMarketData and item:getMarketData()
    return md and md.name ~= '' and md.name or 'Pieza equipada'
end

local function linea(panel, texto, estilo, color)
    local l = g_ui.createWidget(estilo or 'GameText', panel)
    l:setText(texto)
    if color then l:setColor(color) end
    l:setTextWrap(true)
    l:setTextAutoResize(true)
    return l
end

local function filaStat(panel, nombre, valor, dif)
    local w = g_ui.createWidget('MiNpcFichaFila', panel)
    w.etiqueta:setText(nombre)
    w.valor:setText(tostring(valor))
    if dif and dif ~= 0 then
        w.dif:setText(string.format('%+d', dif))
        w.dif:setColor(dif > 0 and '#52A674' or '#DC6B6B')
    else
        w.dif:setText('')
        w.valor:setMarginRight(0)
    end
end

local function ocultarFicha()
    if fichaW and not fichaW:isDestroyed() then fichaW:destroy() end
    fichaW = nil
end

-- o = { id, n, nombre, calidad, info = { tipo, huecos, prisma, peso } } (recompensaDe del servidor)
local function mostrarFicha(o, ancla)
    ocultarFicha()
    local H = hud()
    if H and H.pedirCatalogo then H.pedirCatalogo() end
    fichaW = g_ui.createWidget('MiNpcFichaPar', rootWidget)
    local yo = g_game.getLocalPlayer()
    local info = o.info or {}
    local c = CALIDAD[o.calidad or 0]
    local t, f, puesto, otro = compararPieza(o.id, o.calidad)

    -- la recompensa
    local a = g_ui.createWidget('MiNpcFicha', fichaW)
    a:addAnchor(AnchorTop, 'parent', AnchorTop)
    a:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    linea(a, o.nombre, 'GameLabelStrong', c and c[2] or '#E2E5E6')
    local sub = {}
    if c then sub[#sub + 1] = c[1] end
    if f and RANURA_NOMBRE[f.r] then sub[#sub + 1] = RANURA_NOMBRE[f.r] end
    if (info.tipo or '') ~= '' then sub[#sub + 1] = info.tipo end
    if #sub > 0 then linea(a, table.concat(sub, ' \183 '), 'GameTextSmall', '#C1A16B') end
    if t then
        local H2 = hud()
        for _, s in ipairs(H2.STATS) do
            local col = s and s[1]
            if col and ((t[col] or 0) ~= 0 or (otro[col] or 0) ~= 0) then
                -- sin nada puesto, la diferencia es el valor entero (todo es mejora)
                filaStat(a, s[2], t[col] or 0, (t[col] or 0) - (otro[col] or 0))
            end
        end
        if (f.n or 0) > 0 then
            linea(a, 'Nivel ' .. f.n, 'GameTextSmall', (yo and yo:getLevel() < f.n) and '#DC6B6B' or '#9AA7AE')
        end
        if (f.k or '') ~= '' then
            local cl = {}
            for k in tostring(f.k):gmatch('[^,]+') do if CLASE_NOMBRE[k] then cl[#cl + 1] = CLASE_NOMBRE[k] end end
            table.sort(cl)
            if #cl > 0 then linea(a, table.concat(cl, ', '), 'GameTextSmall') end
        end
    end
    if (info.huecos or 0) > 0 then
        linea(a, string.format('Huecos de gema: %d%s', info.huecos, info.prisma and ' (el \250ltimo, prism\225tico)' or ''),
            'GameTextSmall')
    end
    if (info.peso or 0) > 0 then
        linea(a, string.format('Peso: %s oz', string.format('%.2f', info.peso / 100):gsub('%.', ',')), 'GameTextSmall')
    end
    if t and not puesto then
        linea(a, 'No llevas nada en esa ranura: todo es mejora.', 'GameTextSmall', '#52A674')
    end

    -- lo que llevas puesto en esa ranura
    if t and puesto then
        local b = g_ui.createWidget('MiNpcFicha', fichaW)
        b:addAnchor(AnchorTop, 'parent', AnchorTop)
        b:addAnchor(AnchorLeft, 'prev', AnchorRight)
        b:setMarginLeft(8)
        linea(b, 'Equipado', 'GameTextSmall', '#9AA7AE')
        local cp = CALIDAD[puesto:getTier() or 0]
        -- el nombre en español si es la misma pieza que la recompensa (el cliente solo trae el de Tibia, en inglés)
        linea(b, puesto:getId() == o.id and o.nombre or nombreDe(puesto), 'GameLabelStrong', cp and cp[2] or '#E2E5E6')
        if cp then linea(b, cp[1], 'GameTextSmall', '#C1A16B') end
        for _, s in ipairs(hud().STATS) do
            local col = s and s[1]
            if col and ((t[col] or 0) ~= 0 or (otro[col] or 0) ~= 0) then
                filaStat(b, s[2], otro[col] or 0, nil)
            end
        end
    end

    -- junto a la casilla (a la derecha; si no cabe, a la izquierda), dentro de la pantalla
    scheduleEvent(function()
        if not fichaW or fichaW:isDestroyed() or not ancla or ancla:isDestroyed() then return end
        local ancho, alto = 0, 0
        for _, h in ipairs(fichaW:getChildren()) do
            ancho = ancho + h:getWidth() + (ancho > 0 and 8 or 0)
            alto = math.max(alto, h:getHeight())
        end
        fichaW:resize(ancho, alto)
        local W, Hh = rootWidget:getWidth(), rootWidget:getHeight()
        local x = ancla:getX() + ancla:getWidth() + 8
        if x + fichaW:getWidth() > W - 8 then x = ancla:getX() - fichaW:getWidth() - 8 end
        local y = math.min(ancla:getY(), Hh - fichaW:getHeight() - 8)
        fichaW:setPosition({ x = math.max(8, x), y = math.max(8, y) })
        fichaW:raise()
    end, 40) -- tras la maqueta de las fichas (su alto sale del contenido)
end

-- Botón del pie del detalle: solo lo que el estado permite; el resultado lo dice el servidor («R»). Siempre con texto.
local function ponerAccion(det, m)
    local a = det.accion
    -- Aceptar y Completar: la misma pieza verde (la acción fuerte del ciclo); lo demás, el estado desactivado
    local texto = ({ disponible = 'Aceptar misi\243n', entregar = 'Completar misi\243n', curso = 'En progreso',
        hecha = 'Completada', bloqueada = 'Bloqueada' })[m.estado]
    local activa = (m.estado == 'disponible' or m.estado == 'entregar') and not pendiente and not datos.error
    if pendiente and pendiente.id == m.id then
        texto = pendiente.accion == 'A' and 'Aceptando...' or 'Entregando...'
    end
    a:setText(texto or 'Misi\243n')
    a:setEnabled(activa)
end

local function pintarDetalle()
    local det = win.detalle
    local m = porId(elegida)
    det:setVisible(m ~= nil)
    if not m then return end
    ponerAccion(det, m)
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
        local function objeto(o, aElegir)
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
            -- ficha con stats y comparación con lo equipado (en lugar del tooltip con solo el nombre)
            w.onHoverChange = function(self, dentro)
                if dentro then mostrarFicha(o, self) else ocultarFicha() end
            end
            w.onDestroy = function() ocultarFicha() end
            if aElegir and esMejora(o.id, o.calidad) then -- mejora lo que llevas puesto: flecha verde en la esquina
                local fl = g_ui.createWidget('MiNpcMejora', w)
                fl:addAnchor(AnchorTop, 'parent', AnchorTop)
                fl:addAnchor(AnchorRight, 'parent', AnchorRight)
                fl:setMarginTop(2)
                fl:setMarginRight(2)
                fl:setTooltip('Mejora lo que llevas puesto')
            end
            poner(w)
            return w, c
        end
        for _, o in ipairs(r.objetos or {}) do objeto(o) end
        if #(r.elegir or {}) > 0 and m.estado ~= 'hecha' then -- ya entregada: no se ofrece elegir
            local e = g_ui.createWidget('GameTextMuted', premios) -- 14-nov: era MiNpcTexto, borrado al pasar al Design System
            e:setText(m.estado == 'entregar' and 'Elige una (clic):' or 'Podr\225s elegir una al entregarla:')
            e:setColor('#9AA7AE')
            fila = nil
            local marcos = {}
            for _, o in ipairs(r.elegir) do
                local w, c = objeto(o, true)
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

    ponerAccion(det, m)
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
    if not npcC or not npcC.creatureId or not vivo(npcC.dialogo) then return end
    -- 14-nov (2): la pestaña Misiones de la ventana de la conversación (npc_dialogo.otui, zona «contenido»)
    local zona = npcC.dialogo.contenido
    if vivo(win) and win:getParent() ~= zona then win:destroy() win = nil end -- la ventana se rehízo (otra charla)
    if not vivo(win) then
        win = g_ui.loadUI('ventana_npc', zona)
        win.detalle.accion.onClick = accion
        -- la cabecera de la misión va dentro del scroll del detalle; se sigue usando como det.nombre, etc.
        local cab = win.detalle.cuerpo.cabeza
        win.detalle.icono, win.detalle.nombre, win.detalle.meta, win.detalle.estado = cab.icono, cab.nombre, cab.meta, cab.estado
    end
    if cid ~= npcC.creatureId then
        cid, datos, elegida, premio = npcC.creatureId, nil, nil, nil
    end
    win.detalle.resultado:setText('') -- lo de otra vez (u otro NPC) no se arrastra
    local H = hud()
    if H and H.pedirCatalogo then H.pedirCatalogo() end -- para las fichas y flechas de las recompensas
    win:show()
    -- primero la pestaña (oculta la charla); luego se pinta. Si pintar fallara, la charla no queda encima (bug del
    -- 14-nov: «El carro hundido» cortaba pintarDetalle y la charla se quedaba visible sobre la lista)
    if npcC.marcarVista then npcC:marcarVista() end
    local ok, err = pcall(pintar)
    if not ok then g_logger.error('[misiones] pintar: ' .. tostring(err)) end
    npc2Enviar('Q|' .. cid)
    if npcC.enfocarEntrada then npcC:enfocarEntrada() end -- el teclado sigue en la conversación (Esc vuelve a Conversar)
end

function cerrarNpc2()
    local abierta = npc2Abierta()
    ocultarFicha()
    if vivo(win) then win:hide() end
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
        local ok, err = pcall(pintar)
        if not ok then g_logger.error('[misiones] pintar: ' .. tostring(err)) end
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
