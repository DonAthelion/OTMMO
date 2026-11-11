-- OT-MMO: MODO CONSTRUCCIÓN de los lotes (servidor server/scripts/obra/obra.lua y ventana.lua, opcode 198: ver su
-- cabecera para el protocolo). El servidor decide y valida todo; aquí se pinta la rejilla del lote, la vista previa de la
-- pieza (fantasma verde si se puede, rojo con el motivo si no) con su pieza de autotile, el catálogo con su coste y lo
-- que llevas, y se mandan las órdenes. Solo Lua: igual en web y Windows.
--   · Se abre con «/obra» dentro de tu lote (el servidor manda «A»). Se cierra con «Salir» o Esc.
--   · Herramientas: Colocar y Derribar (los números quedan para la barra de acciones); trazo: una casilla, Línea (L) o Rectángulo (R) con dos clics;
--     Girar (G) la puerta o la ventana que va en casilla vacía; Deshacer (Ctrl+Z); Terminar / Reabrir.
--   · Las piezas de 64 px se dibujan como en el mapa: el UIItem mide lo que mide el sprite y se apoya en la esquina SE
--     de la casilla (el cliente pinta así los objetos grandes).
local OPCODE = 198

obraController = Controller:new()

local abierto = false
local raiz, mapa = nil, nil
local ui = {}            -- cabecera, catalogo, materiales, barra, aviso, ficha
local lote = nil         -- { id, nombre, x0, y0, x1, y1, z, estado, piezas, tope, techadas, topeTechadas, embargo, tejado }
local cat, porClave = {}, {}
local fams = {}          -- [fam] = { H, V, C, P, puerta = {H, V}, ventana = {H, V}, fija = {H, V} }
local tejados = {}
local mats = {}          -- [id] = n
local piezas = {}        -- ["x,y,z"] = { est = { tipo, fam, ori }, suelo = { fam } }
local deshacibles = 0
local sel = { grupo = 'muros', fam = 'entramado', clave = 'muro:entramado', tejado = 'paja', herramienta = 'colocar', trazo = 'uno', ori = 'H', planta = 0 }
-- planta: 0 = la de la calle, -1 = planta alta (piso de arriba), 1 = sótano (piso de abajo)
local PLANTAS = { [0] = 'planta de la calle', [-1] = 'planta alta', [1] = 'sótano' }
local ancla, hover = nil, nil
local culpa = {}         -- casillas marcadas en rojo tras un «no se pudo»
local plan = {}          -- lo que se va a hacer: { { x, y, z, item, ok, motivo } }
local overlay = { borde = nil, lineas = {}, cajas = {}, fantasmas = {}, culpas = {} }
local cicloEv, avisoEv = nil, nil
local original = nil
local tamano = {}        -- [id] = tamaño exacto del sprite

local NOMBRE_MAT = { [5901] = 'Madera', [953] = 'Clavos', [1781] = 'Piedra', [10305] = 'Arcilla', [3605] = 'Haces de trigo',
    [3737] = 'Juncos', [16138] = 'Vidrio', [3110] = 'Lingotes', [0] = 'Oro' }
local ORDEN_MAT = { 5901, 953, 1781, 10305, 3605, 16138, 3110, 0 }
local ICONO_ORO = 3031
local GRUPOS = { { 'muros', 'Muros y huecos' }, { 'suelos', 'Suelos' }, { 'vallas', 'Vallas' }, { 'tejado', 'Tejado' } }
local FAMS = { { 'madera', 'Madera' }, { 'entramado', 'Entramado' }, { 'piedra', 'Piedra' }, { 'ladrillo', 'Ladrillo' } }
local NOTA = {
    muro = 'Se une solo con sus vecinos.',
    calle = 'Con lista de invitados. Sobre un muro recto o en casilla vacía (G gira).',
    puerta = 'Entre salas. Sobre un muro recto o en casilla vacía (G gira).',
    ventana = 'Se abre desde dentro. En un tramo recto.',
    fija = 'De cristal. En un tramo recto.',
}

local VERDE, ROJO, ORO = '#52A674', '#C94242', '#C1A16B'

local function k3(x, y, z) return x .. ',' .. y .. ',' .. z end
local function partir(s, sep)
    local t = {}
    if not s or s == '' then return t end
    for x in (s .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do t[#t + 1] = x end
    return t
end

local function enviar(texto)
    local p = g_game.getProtocolGame()
    if p and g_game.isOnline() then p:sendExtendedOpcode(OPCODE, texto) end
end

local function costeDe(s)
    local l = {}
    for _, c in ipairs(partir(s, ',')) do
        local id, n, nombre = c:match('^(%d+):(%d+):(.*)$')
        if id then l[#l + 1] = { tonumber(id), tonumber(n), nombre } end
    end
    return l
end

local CORTO = { [5901] = 'madera', [953] = 'clavos', [1781] = 'piedra', [10305] = 'arcilla', [3605] = 'haces', [3737] = 'juncos',
    [16138] = 'vidrio', [3110] = 'lingote', [0] = 'oro' }
local function costeTexto(c, veces)
    local t = {}
    for _, x in ipairs(c) do t[#t + 1] = (x[2] * (veces or 1)) .. ' ' .. (CORTO[x[1]] or x[3]) end
    return table.concat(t, ' · ')
end

local function llega(c, veces)
    for _, x in ipairs(c) do
        if (mats[x[1]] or 0) < x[2] * (veces or 1) then return false, x end
    end
    return true
end

-- Aviso de una línea encima de la barra --------------------------------------------------------------------------------
local function avisar(texto, color)
    if not ui.aviso then return end
    if avisoEv then removeEvent(avisoEv) avisoEv = nil end
    if not texto or texto == '' then ui.aviso:hide() return end
    ui.aviso.texto:setColor(color or '#E2E5E6')
    -- una línea si cabe; si no, dos o tres a 720 px
    local ancho = g_ui.createWidget('ObraTexto')
    ancho:setText(texto)
    local w = ancho:getTextSize().width
    ancho:destroy()
    ui.aviso.texto:setTextWrap(w > 720)
    ui.aviso.texto:setTextAutoResize(true)
    ui.aviso.texto:setWidth(math.min(720, w))
    ui.aviso.texto:setText(texto)
    ui.aviso:setWidth(math.min(720, w) + 26)
    ui.aviso:setHeight(ui.aviso.texto:getHeight() + 14)
    ui.aviso:show()
    avisoEv = scheduleEvent(function() avisoEv = nil if ui.aviso then ui.aviso:hide() end end, 6000)
end

-- Piezas y autotile en el cliente (solo para la vista previa) --------------------------------------------------------------
local function estEn(x, y, z, extra)
    local k = k3(x, y, z)
    if extra and extra[k] ~= nil then return extra[k] or nil end
    local p = piezas[k]
    return p and p.est or nil
end

local function oriMuro(fam, x, y, z, extra)
    local function une(a, b) local e = estEn(a, b, z, extra) return e and e.fam == fam and e.tipo ~= 'escalera' end
    local n, w = une(x, y - 1), une(x - 1, y)
    if n and w then return 'C' elseif w then return 'H' elseif n then return 'V' end
    return 'P'
end

local function enSolar(x, y, z)
    return lote and z >= lote.z - 1 and z <= lote.z + 1 and x >= lote.x0 and x <= lote.x1 and y >= lote.y0 and y <= lote.y1
end
local function enFranja(x, y)
    return x == lote.x0 or x == lote.x1 or y == lote.y0 or y == lote.y1
end

-- Casillas del trazo (de la ancla a la casilla del ratón)
local function trazo()
    if not hover then return {} end
    local a = ancla or hover
    local l = {}
    if sel.trazo == 'uno' or not ancla then
        l[1] = { hover.x, hover.y, hover.z }
    elseif sel.trazo == 'linea' then
        local dx, dy = hover.x - a.x, hover.y - a.y
        if math.abs(dx) >= math.abs(dy) then
            for x = math.min(a.x, hover.x), math.max(a.x, hover.x) do l[#l + 1] = { x, a.y, a.z } end
        else
            for y = math.min(a.y, hover.y), math.max(a.y, hover.y) do l[#l + 1] = { a.x, y, a.z } end
        end
    else
        local x0, x1, y0, y1 = math.min(a.x, hover.x), math.max(a.x, hover.x), math.min(a.y, hover.y), math.max(a.y, hover.y)
        local lleno = sel.herramienta == 'derribar' or sel.grupo == 'suelos'
        for y = y0, y1 do
            for x = x0, x1 do
                if lleno or x == x0 or x == x1 or y == y0 or y == y1 then l[#l + 1] = { x, y, a.z } end
            end
        end
    end
    return l
end

local function tipoFam(clave) return clave:match('^(%a+):(%a+)$') end

-- Calcula el plan (qué pieza y si se puede) de cada casilla del trazo
local function calcularPlan()
    plan = {}
    if not abierto or not lote or not hover then return end
    local casillas = trazo()
    if #casillas > 40 then
        for i = #casillas, 41, -1 do casillas[i] = nil end
    end
    if sel.herramienta == 'derribar' then
        for _, c in ipairs(casillas) do
            local p = piezas[k3(c[1], c[2], c[3])]
            plan[#plan + 1] = { x = c[1], y = c[2], z = c[3], ok = p ~= nil, motivo = p and nil or 'Aquí no hay nada tuyo.' }
        end
        return
    end
    if sel.grupo == 'tejado' then return end
    local e = porClave[sel.clave]
    if not e then return end
    local tipo, fam = tipoFam(sel.clave)
    local extra = {}
    local subida = tipo == 'escalera' or tipo == 'trampilla'
    local yoZ = g_game.getLocalPlayer() and g_game.getLocalPlayer():getPosition().z
    if tipo ~= 'suelo' and not subida then
        for _, c in ipairs(casillas) do
            local k = k3(c[1], c[2], c[3])
            local ya = piezas[k] and piezas[k].est
            extra[k] = ya and ya or { tipo = tipo, fam = fam }
        end
    end
    for _, c in ipairs(casillas) do
        local x, y, z = c[1], c[2], c[3]
        local k = k3(x, y, z)
        local p = { x = x, y = y, z = z, ok = true }
        local ya = piezas[k] or {}
        if lote.estado == 'embargado' then
            p.ok, p.motivo = false, 'Lote embargado: no se construye.'
        elseif not enSolar(x, y, z) then
            p.ok, p.motivo = false, 'Fuera del lote: solo dentro del borde dorado.'
        elseif sel.planta == 1 and yoZ ~= z then
            p.ok, p.motivo = false, 'Baja al sótano por la trampilla para construirlo.'
        elseif sel.planta == 1 and tipo ~= 'suelo' then
            p.ok, p.motivo = false, 'En el sótano solo se ponen suelos.'
        elseif subida then
            p.item = e.h
            if sel.planta ~= 0 then p.ok, p.motivo = false, 'La escalera y la trampilla van en la planta de la calle.'
            elseif lote.estado == 'terminada' then p.ok, p.motivo = false, 'Obra terminada: «Reabrir» para cambiarla.'
            elseif ya.est then p.ok, p.motivo = false, 'Ya hay una pieza aquí.'
            elseif tipo == 'trampilla' and ya.suelo then p.ok, p.motivo = false, 'Derriba antes el suelo de esa casilla.' end
        elseif sel.planta == -1 and lote.estado == 'terminada' then
            p.ok, p.motivo = false, 'Obra terminada: «Reabrir» para construir arriba.'
        elseif tipo == 'suelo' then
            p.item = e.h
            if ya.suelo then p.ok, p.motivo = false, 'Ya hay suelo aquí.' end
        else
            if lote.estado == 'terminada' then p.ok, p.motivo = false, 'Obra terminada: «Reabrir» para cambiar muros.'
            elseif enFranja(x, y) then p.ok, p.motivo = false, 'Deja libre la franja junto a la valla.' end
            if tipo == 'muro' then
                p.item = fams[fam] and fams[fam][oriMuro(fam, x, y, z, extra)] or e.h
                if p.ok and ya.est then p.ok, p.motivo = false, 'Ya hay una pieza aquí.' end
            else
                local ori = sel.ori
                if ya.est then
                    if ya.est.tipo ~= 'muro' then p.ok, p.motivo = false, 'Ya hay un hueco aquí.'
                    elseif ya.est.fam ~= fam then p.ok, p.motivo = false, 'El hueco tiene que ser del mismo material que el muro.'
                    else
                        ori = oriMuro(fam, x, y, z)
                        if ori ~= 'H' and ori ~= 'V' then p.ok, p.motivo = false, 'Solo en un tramo recto de muro.' ori = 'H' end
                    end
                end
                p.item = ori == 'V' and e.v or e.h
                p.ori = ori
            end
            if p.ok then
                local t = g_map.getTile({ x = x, y = y, z = z })
                if t and t:getTopCreature() and not ya.est then p.ok, p.motivo = false, 'Hay alguien en esa casilla.' end
            end
        end
        plan[#plan + 1] = p
    end
end

-- Overlay sobre el mapa -----------------------------------------------------------------------------------------------------
local function caja()
    local w = g_ui.createWidget('UIWidget', raiz)
    w:setPhantom(true)
    w:setFocusable(false)
    raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1)
    return w
end

local function fantasma()
    local w = g_ui.createWidget('UIItem', raiz)
    w:setPhantom(true)
    w:setVirtual(true)
    w:setFocusable(false)
    w:setDraggable(false) -- un UIItem arrastrable recibe el ratón aunque sea «phantom» (UIWidget::propagateOnMouseEvent)
    raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1)
    return w
end

local function exacto(id)
    if not tamano[id] then
        local it = Item.create(id, 1)
        tamano[id] = it and math.max(32, it:getExactSize()) or 32
    end
    return tamano[id]
end

-- El rectángulo de una casilla en pantalla, aunque esté fuera de la vista (getTileRect solo da las visibles): se cuenta
-- desde la casilla del jugador, que siempre se ve.
local function rectDe(x, y, z)
    local yo = g_game.getLocalPlayer()
    local p = yo and yo:getPosition()
    if not p then return nil end
    local r = mapa:getTileRect(p)
    if not r or not r.width or r.width <= 1 then return nil end
    -- un piso más arriba se pinta una casilla arriba y a la izquierda (como el cliente)
    local dz = z - p.z
    return { x = r.x + (x - p.x + dz) * r.width, y = r.y + (y - p.y + dz) * r.height, width = r.width, height = r.height }
end

-- La casilla del piso de la planta elegida que se ve bajo el ratón (pos = casilla del piso del jugador)
local function objetivo(pos)
    if not lote then return pos end
    local tz = lote.z + sel.planta
    local dz = tz - pos.z
    return { x = pos.x - dz, y = pos.y - dz, z = tz }
end

local function recortar(r, m)
    local x1, y1 = math.max(r.x, m.x), math.max(r.y, m.y)
    local x2, y2 = math.min(r.x + r.width, m.x + m.width), math.min(r.y + r.height, m.y + m.height)
    if x2 <= x1 or y2 <= y1 then return nil end
    return { x = x1, y = y1, width = x2 - x1, height = y2 - y1 }
end

local function ocultarDesde(lista, i)
    for j = i, #lista do lista[j]:hide() end
end

local function pintarOverlay()
    if not abierto or not lote or not mapa then return end
    local yo = g_game.getLocalPlayer()
    local tz = lote.z + sel.planta
    local pzy = yo and yo:getPosition().z
    -- el sótano solo se ve desde el sótano; la planta alta, desde la calle o desde arriba
    if not yo or not ((sel.planta ~= 1 and (pzy == lote.z or pzy == tz)) or (sel.planta == 1 and pzy == tz)) then
        if overlay.borde then overlay.borde:hide() end
        ocultarDesde(overlay.lineas, 1) ocultarDesde(overlay.cajas, 1) ocultarDesde(overlay.fantasmas, 1) ocultarDesde(overlay.culpas, 1)
        return
    end
    local a, b = rectDe(lote.x0, lote.y0, tz), rectDe(lote.x1, lote.y1, tz)
    local m = mapa:getRect()
    if a and b then
        local r = { x = a.x, y = a.y, width = b.x + b.width - a.x, height = b.y + b.height - a.y }
        -- el borde son cuatro líneas (cada una recortada al mapa: si un lado no se ve, no se pinta)
        local n = 0
        local function linea(x, y, w, h, color)
            n = n + 1
            local l = overlay.lineas[n]
            if not l then l = caja() overlay.lineas[n] = l end
            local rv = recortar({ x = x, y = y, width = w, height = h }, m)
            if not rv then l:hide() return end
            l:setRect(rv)
            l:setBackgroundColor(color or '#C1A16B2E')
            l:show()
        end
        local oro = lote.estado == 'embargado' and '#D99A45' or ORO
        linea(r.x, r.y, r.width, 1, oro)
        linea(r.x, r.y + r.height - 1, r.width, 1, oro)
        linea(r.x, r.y, 1, r.height, oro)
        linea(r.x + r.width - 1, r.y, 1, r.height, oro)
        local s = a.width
        for i = 1, lote.x1 - lote.x0 do linea(r.x + i * s, r.y, 1, r.height) end
        for i = 1, lote.y1 - lote.y0 do linea(r.x, r.y + i * s, r.width, 1) end
        ocultarDesde(overlay.lineas, n + 1)
    else
        ocultarDesde(overlay.lineas, 1)
    end
    -- plan: caja de la casilla y fantasma de la pieza
    local nc, nf = 0, 0
    for _, p in ipairs(plan) do
        local r = rectDe(p.x, p.y, p.z)
        if r and recortar(r, m) then
            nc = nc + 1
            local c = overlay.cajas[nc]
            if not c then c = caja() overlay.cajas[nc] = c end
            c:setRect(r)
            c:setBorderWidth(1)
            local col = (sel.herramienta == 'derribar') and (p.ok and ROJO or '#9AA7AE') or (p.ok and VERDE or ROJO)
            c:setBorderColor(col)
            c:setBackgroundColor(col .. (sel.herramienta == 'derribar' and '38' or '24'))
            c:show()
            if p.item then
                nf = nf + 1
                local f = overlay.fantasmas[nf]
                if not f then f = fantasma() overlay.fantasmas[nf] = f end
                if f:getItemId() ~= p.item then f:setItemId(p.item) end
                local e = exacto(p.item) * r.width / 32
                f:setRect({ x = r.x + r.width - e, y = r.y + r.height - e, width = e, height = e })
                f:setOpacity(p.ok and 0.72 or 0.5)
                f:setColor(p.ok and '#FFFFFFFF' or '#FF9A9AFF')
                f:show()
            end
        end
    end
    ocultarDesde(overlay.cajas, nc + 1)
    ocultarDesde(overlay.fantasmas, nf + 1)
    local nu = 0
    for _, q in ipairs(culpa) do
        local r = rectDe(q[1], q[2], q[3])
        if r and recortar(r, m) then
            nu = nu + 1
            local c = overlay.culpas[nu]
            if not c then c = caja() overlay.culpas[nu] = c end
            c:setRect(r)
            c:setBorderWidth(2)
            c:setBorderColor(ROJO)
            c:setBackgroundColor(ROJO .. '30')
            c:show()
        end
    end
    ocultarDesde(overlay.culpas, nu + 1)
    -- ficha junto al ratón
    local f = ui.ficha
    if f and #plan > 0 and sel.grupo ~= 'tejado' then
        local r = rectDe(plan[#plan].x, plan[#plan].y, plan[#plan].z)
        if r then
            local malo
            for _, p in ipairs(plan) do if not p.ok then malo = p break end end
            if sel.herramienta == 'derribar' then
                local n = 0
                for _, p in ipairs(plan) do if p.ok then n = n + 1 end end
                f.titulo:setText(('Derribar × %d'):format(n))
                f.estado:setText(n > 0 and 'vuelve la mitad' or '')
                f.estado:setColor('#9AA7AE')
                f.texto:setText(n > 0 and 'Vuelve la mitad de la madera y la piedra; clavos, arcilla y vidrio no.' or 'Aquí no hay nada tuyo que derribar.')
            else
                local e = porClave[sel.clave]
                local n = #plan
                f.titulo:setText(('%s × %d'):format(e.nombre, n))
                local ok, falta = llega(e.coste, n)
                if malo then
                    f.estado:setText('no se puede') f.estado:setColor('#DC6B6B')
                    f.texto:setText(malo.motivo or '')
                elseif not ok then
                    f.estado:setText('falta material') f.estado:setColor('#D99A45')
                    f.texto:setText(('%s. Te falta %s.'):format(costeTexto(e.coste, n), falta[3]))
                else
                    f.estado:setText('se puede') f.estado:setColor(VERDE)
                    f.texto:setText(costeTexto(e.coste, n) .. (ancla and '' or (sel.trazo ~= 'uno' and '. Clic para empezar el trazo.' or '')))
                end
            end
            f:setHeight(f.texto:getHeight() + 38)
            -- a la derecha de todo el trazo; si no cabe (catálogo), a su izquierda
            local x0, x1 = r.x, r.x + r.width
            for _, p in ipairs(plan) do
                local q = rectDe(p.x, p.y, p.z)
                if q then x0, x1 = math.min(x0, q.x), math.max(x1, q.x + q.width) end
            end
            local x = x1 + 12
            local limite = ui.catalogo and ui.catalogo:getX() - 8 or (m.x + m.width)
            if x + f:getWidth() > limite then x = x0 - f:getWidth() - 12 - math.floor(r.width / 2) end
            f:setPosition({ x = x, y = math.max(m.y, r.y - 6) })
            f:show()
        else
            f:hide()
        end
    elseif f then
        f:hide()
    end
end

-- Catálogo ---------------------------------------------------------------------------------------------------------------
local function rowsDe()
    local l = {}
    if sel.grupo == 'muros' and sel.planta ~= 1 then
        for _, t in ipairs({ 'muro', 'calle', 'puerta', 'ventana', 'fija' }) do
            local e = porClave[t .. ':' .. sel.fam]
            if e and not (t == 'calle' and sel.planta == -1) then l[#l + 1] = e end
        end
    elseif sel.grupo == 'suelos' then
        for _, e in ipairs(cat) do if e.grupo == 'Suelos' or (e.grupo == 'Subidas' and sel.planta == 0) then l[#l + 1] = e end end
    elseif sel.grupo == 'vallas' and sel.planta == 0 then
        for _, k in ipairs({ 'muro:valla', 'puerta:valla' }) do if porClave[k] then l[#l + 1] = porClave[k] end end
    end
    return l
end

local pintarCatalogo
local function elegir(clave)
    culpa = {}
    sel.clave = clave
    ancla = nil
    sel.herramienta = 'colocar'
    pintarCatalogo()
    calcularPlan()
end

local function pintarBarra()
    if not ui.barra then return end
    for _, b in ipairs(ui.barra:getChildren()) do
        if b.herramienta then b:setChecked(sel.herramienta == b.herramienta) end
        if b.trazo then b:setChecked(sel.trazo == b.trazo) end
    end
    local emb = lote and lote.estado == 'embargado'
    ui.barra.deshacer:setEnabled(deshacibles > 0 and not emb)
    ui.barra.deshacer:setText(deshacibles > 0 and ('Deshacer (' .. deshacibles .. ')') or 'Deshacer')
    ui.barra.terminar:setText(lote and lote.estado == 'terminada' and 'Reabrir' or 'Terminar')
    ui.barra.terminar:setEnabled(not emb)
    ui.barra.girar:setText(sel.ori == 'H' and 'Girar  G (horizontal)' or 'Girar  G (vertical)')
    ui.barra.planta:setText(({ [0] = 'Planta: calle', [-1] = 'Planta: alta', [1] = 'Planta: sótano' })[sel.planta] .. '  Re/Av Pág')
    ui.barra.planta:setChecked(sel.planta ~= 0)
end

function pintarCatalogo()
    local c = ui.catalogo
    if not c then return end
    for _, b in ipairs(c.grupos:getChildren()) do b:setChecked(b.grupo == sel.grupo) b.raya:setBackgroundColor(b.grupo == sel.grupo and ORO or '#00000000') end
    c.familias:setVisible(sel.grupo == 'muros')
    c.familias:setHeight(sel.grupo == 'muros' and 24 or 0)
    for _, b in ipairs(c.familias:getChildren()) do b:setChecked(b.fam == sel.fam) b.raya:setBackgroundColor(b.fam == sel.fam and ORO or '#00000000') end
    c.subtitulo:setText(sel.grupo == 'muros' and (FAMS[({ madera = 1, entramado = 2, piedra = 3, ladrillo = 4 })[sel.fam] or 2][2]) or '')
    c.filas:destroyChildren()
    local nota = ''
    if sel.grupo == 'tejado' then
        for _, t in ipairs(tejados) do
            local f = g_ui.createWidget('ObraFila', c.filas)
            f.icono:setItemId(t.item)
            f.nombre:setText(t.nombre)
            local ok = llega(t.coste)
            f.coste:setText(costeTexto(t.coste) .. ' por casilla techada')
            f.coste:setColor(ok and '#9AA7AE' or '#D99A45')
            f:setChecked(sel.tejado == t.clave)
            f.onClick = function() sel.tejado = t.clave pintarCatalogo() end
        end
        nota = 'El tejado lo pone el juego al pulsar «Terminar»: cubre la casa entera y se oculta al entrar. Madera y teja a dos aguas piden una planta rectangular.'
    else
        local filas = rowsDe()
        if not porClave[sel.clave] or (function() for _, e in ipairs(filas) do if e.clave == sel.clave then return false end end return true end)() then
            sel.clave = filas[1] and filas[1].clave or sel.clave
        end
        for _, e in ipairs(filas) do
            local f = g_ui.createWidget('ObraFila', c.filas)
            f.icono:setItemId(e.h)
            f.nombre:setText(e.nombre)
            local ok = llega(e.coste)
            f.coste:setText(costeTexto(e.coste))
            f.coste:setColor(ok and '#9AA7AE' or '#D99A45')
            f:setChecked(sel.clave == e.clave and sel.herramienta == 'colocar')
            f.onClick = function() elegir(e.clave) end
            f:setTooltip(#e.vuelve > 0 and ('Al derribar vuelve: ' .. costeTexto(e.vuelve)) or 'Al derribar no vuelve nada.')
        end
        local tipo = tipoFam(sel.clave)
        nota = NOTA[tipo] or (sel.grupo == 'suelos' and 'Sobre la hierba del solar. Al derribarlo vuelve la hierba.') or ''
    end
    c.nota:setText(nota)
    c.filas:getLayout():update()
    local alto = 0
    for _, ch in ipairs(c.filas:getChildren()) do alto = alto + ch:getHeight() + 2 end
    c:setHeight(10 + 16 + 8 + 24 + (sel.grupo == 'muros' and 28 or 4) + 1 + 6 + alto + 6 + c.nota:getHeight() + 12)
    pintarBarra()
end

local function pintarMateriales()
    local m = ui.materiales
    if not m then return end
    m.lista:destroyChildren()
    local n = 0
    for _, id in ipairs(ORDEN_MAT) do
        if mats[id] ~= nil then
            local w = g_ui.createWidget('ObraMaterial', m.lista)
            w.icono:setItemId(id == 0 and ICONO_ORO or id)
            w.nombre:setText(NOMBRE_MAT[id])
            w.cuenta:setText(tostring(mats[id]))
            w.cuenta:setColor((mats[id] or 0) > 0 and '#E2E5E6' or '#9AA7AE')
            n = n + 1
        end
    end
    m:setHeight(10 + 16 + 6 + math.ceil(n / 2) * 26 + 8)
end

local function pintarCabecera()
    local h = ui.cabecera
    if not h or not lote then return end
    local est = ({ obras = 'en obras', terminada = 'casa terminada', embargado = 'EMBARGADO' })[lote.estado] or lote.estado
    h.lote:setText(('Lote %d · %s · %s'):format(lote.id, PLANTAS[sel.planta], est))
    h.lote:setColor(lote.estado == 'embargado' and '#D99A45' or '#9AA7AE')
    h.valPiezas:setText(('%d / %d'):format(lote.piezas, lote.tope))
    h.valTechadas:setText(('%d / %d'):format(lote.techadas, lote.topeTechadas))
end

-- Mensajes del servidor ------------------------------------------------------------------------------------------------
local construir, cerrar

local function onOpcode(buffer)
    local c, resto = buffer:match('^(%a)|?(.*)$')
    if not c then return end
    if c == 'V' then
        -- tejado nuevo o quitado en un lote: la vista de los pisos de arriba solo se recalcula al mover la cámara
        local m = modules.game_interface.getMapPanel()
        if m then m:setFloorViewMode(m:getFloorViewMode()) end
    elseif c == 'A' then
        construir()
    elseif c == 'X' then
        cerrar(true)
    elseif c == 'F' then
        fams = {}
        for _, s in ipairs(partir(resto, '~')) do
            local p = partir(s, '^')
            local n = function(i) return tonumber(p[i]) or 0 end
            fams[p[1]] = { H = n(2), V = n(3), C = n(4), P = n(5) }
        end
    elseif c == 'K' then
        cat, porClave = {}, {}
        for _, s in ipairs(partir(resto, '~')) do
            local p = partir(s, '^')
            local e = { clave = p[1], nombre = p[2], grupo = p[3], h = tonumber(p[4]), v = tonumber(p[5]), coste = costeDe(p[6]), vuelve = costeDe(p[7]) }
            cat[#cat + 1] = e
            porClave[e.clave] = e
        end
        pintarCatalogo()
    elseif c == 'T' then
        tejados = {}
        for _, s in ipairs(partir(resto, '~')) do
            local p = partir(s, '^')
            tejados[#tejados + 1] = { clave = p[1], nombre = p[2], coste = costeDe(p[3]), item = tonumber(p[4]) }
        end
        pintarCatalogo()
    elseif c == 'L' then
        local p = partir(resto, '^')
        local n = function(i) return tonumber(p[i]) or 0 end
        lote = { id = n(1), nombre = p[2], x0 = n(3), y0 = n(4), x1 = n(5), y1 = n(6), z = n(7), estado = p[8], piezas = n(9), tope = n(10),
            techadas = n(11), topeTechadas = n(12), embargo = p[13] or '', tejado = p[14] or '' }
        if lote.embargo ~= '' then lote.estado = 'embargado' avisar(lote.embargo, '#D99A45') end
        pintarCabecera()
        pintarBarra()
    elseif c == 'P' then
        piezas = {}
        for _, s in ipairs(partir(resto, ';')) do
            local x, y, z, tipo, fam, ori = s:match('^(%d+),(%d+),(%d+),(%a+),(%a+),(%a*)$')
            if x then
                local k = k3(x, y, z)
                piezas[k] = piezas[k] or {}
                if tipo == 'suelo' or tipo == 'trampilla' then piezas[k].suelo = { tipo = tipo, fam = fam } else piezas[k].est = { tipo = tipo, fam = fam, ori = ori } end
            end
        end
        calcularPlan()
    elseif c == 'M' then
        mats = {}
        for id, n in resto:gmatch('(%d+):(%d+)') do mats[tonumber(id)] = tonumber(n) end
        pintarMateriales()
        pintarCatalogo()
    elseif c == 'U' then
        deshacibles = tonumber(resto) or 0
        pintarBarra()
    elseif c == 'E' then
        local texto, cas = resto:match('^(.-)|(.*)$')
        culpa = {}
        for x, y, z in (cas or ''):gmatch('(%d+),(%d+),(%d+)') do culpa[#culpa + 1] = { tonumber(x), tonumber(y), tonumber(z) } end
        avisar(texto or resto, '#DC6B6B')
    elseif c == 'O' then
        culpa = {}
        avisar(resto, '#9FD3B1')
    end
end

-- Ratón y teclas -----------------------------------------------------------------------------------------------------------
local function lista(pl, soloOk)
    local t = {}
    for _, p in ipairs(pl) do if not soloOk or p.ok then t[#t + 1] = k3(p.x, p.y, p.z) end end
    return table.concat(t, ';')
end

local function ejecutar()
    calcularPlan()
    if #plan == 0 then return end
    if sel.herramienta == 'derribar' then
        local l = lista(plan, true)
        if l == '' then avisar('Aquí no hay nada tuyo que derribar.', '#DC6B6B') return end
        enviar('D|' .. l)
    else
        -- se manda todo: el servidor dice el motivo exacto si algo no vale
        enviar(('C|%s|%s|%s'):format(sel.clave, sel.ori, lista(plan)))
    end
    ancla = nil
    calcularPlan()
end

local function clic(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature, ...)
    if abierto and autoWalkPos and g_keyboard.getModifiers() == KeyboardNoModifier then
        if mouseButton == MouseLeftButton then
            if sel.grupo == 'tejado' and sel.herramienta ~= 'derribar' then
                avisar('Elige una pieza (el tejado se pone con «Terminar»).', '#9AA7AE')
                return true
            end
            hover = objetivo({ x = autoWalkPos.x, y = autoWalkPos.y, z = autoWalkPos.z })
            culpa = {}
            if sel.trazo ~= 'uno' and not ancla then
                ancla = hover
                calcularPlan()
                return true
            end
            ejecutar()
            return true
        elseif mouseButton == MouseRightButton and ancla then
            ancla = nil
            calcularPlan()
            return true
        end
    end
    return original(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature, ...)
end

local function alMoverRaton(widget, pos)
    if not abierto then return end
    local p = mapa and mapa:getPosition(pos)
    p = p and objetivo(p)
    if p and (not hover or p.x ~= hover.x or p.y ~= hover.y or p.z ~= hover.z) then
        hover = { x = p.x, y = p.y, z = p.z }
        calcularPlan()
    end
end

local function herramienta(h)
    sel.herramienta = h
    ancla = nil
    pintarCatalogo()
    calcularPlan()
end
local function cambiarTrazo(t)
    sel.trazo = sel.trazo == t and 'uno' or t
    ancla = nil
    pintarBarra()
    calcularPlan()
end
local function girar()
    sel.ori = sel.ori == 'H' and 'V' or 'H'
    pintarBarra()
    calcularPlan()
end
local function terminar()
    if not lote then return end
    if lote.estado == 'terminada' then enviar('R') else enviar('T|' .. sel.tejado) end
end

-- d = -1 sube un piso, 1 baja, 0 da la vuelta (calle -> alta -> sótano -> calle)
function cambiarPlanta(d)
    local orden = { [0] = -1, [-1] = 1, [1] = 0 }
    if d == 0 then sel.planta = orden[sel.planta]
    else sel.planta = math.max(-1, math.min(1, sel.planta + d)) end
    ancla = nil
    culpa = {}
    pintarCatalogo()
    pintarCabecera()
    calcularPlan()
end

local TECLAS = {
    { 'L', function() cambiarTrazo('linea') end }, { 'R', function() cambiarTrazo('rect') end },
    { 'G', girar }, { 'PageUp', function() cambiarPlanta(-1) end }, { 'PageDown', function() cambiarPlanta(1) end }, { 'Ctrl+Z', function() enviar('U') end }, { 'Escape', function() if ancla then ancla = nil calcularPlan() else cerrar() end end },
}

local function barra()
    local b = g_ui.createWidget('ObraBarra', raiz)
    local function boton(id, texto, fn, estilo)
        local w = g_ui.createWidget(estilo or 'ObraBoton', b)
        w:setId(id)
        w:setText(texto)
        w.onClick = fn
        return w
    end
    boton('colocar', 'Colocar', function() herramienta('colocar') end).herramienta = 'colocar'
    boton('derribar', 'Derribar', function() herramienta('derribar') end).herramienta = 'derribar'
    boton('linea', 'Línea  L', function() cambiarTrazo('linea') end).trazo = 'linea'
    boton('rect', 'Rectángulo  R', function() cambiarTrazo('rect') end).trazo = 'rect'
    boton('girar', 'Girar', girar)
    boton('planta', 'Planta: calle', function() cambiarPlanta(0) end)
    boton('deshacer', 'Deshacer', function() enviar('U') end)
    boton('terminar', 'Terminar', terminar, 'ObraBotonOro')
    boton('salir', 'Salir', function() cerrar() end)
    b:addAnchor(AnchorBottom, 'gameMapPanel', AnchorBottom)
    b:addAnchor(AnchorHorizontalCenter, 'gameMapPanel', AnchorHorizontalCenter)
    b:setMarginBottom(56)
    return b
end

function construir()
    if abierto then return end
    raiz = modules.game_interface.getRootPanel()
    mapa = modules.game_interface.getMapPanel()
    if not raiz or not mapa then return end
    abierto = true
    ui.cabecera = g_ui.createWidget('ObraCabecera', raiz)
    ui.cabecera:addAnchor(AnchorTop, 'gameMapPanel', AnchorTop)
    ui.cabecera:addAnchor(AnchorLeft, 'gameMapPanel', AnchorLeft)
    ui.cabecera:setMarginTop(64)
    ui.cabecera:setMarginLeft(16)
    ui.catalogo = g_ui.createWidget('ObraCatalogo', raiz)
    ui.catalogo:addAnchor(AnchorTop, 'gameMapPanel', AnchorTop)
    ui.catalogo:addAnchor(AnchorRight, 'gameMapPanel', AnchorRight)
    ui.catalogo:setMarginTop(230)
    ui.catalogo:setMarginRight(16)
    for _, g in ipairs(GRUPOS) do
        local b = g_ui.createWidget('ObraPestana', ui.catalogo.grupos)
        b:setText(g[2])
        b.grupo = g[1]
        b.onClick = function() sel.grupo = g[1] if sel.herramienta == 'derribar' then sel.herramienta = 'colocar' end ancla = nil pintarCatalogo() calcularPlan() end
    end
    for _, f in ipairs(FAMS) do
        local b = g_ui.createWidget('ObraPestana', ui.catalogo.familias)
        b:setText(f[2])
        b.fam = f[1]
        b.onClick = function() sel.fam = f[1] local t = tipoFam(sel.clave) sel.clave = (t or 'muro') .. ':' .. f[1] pintarCatalogo() calcularPlan() end
    end
    ui.catalogo:setId('obraCatalogo')
    ui.materiales = g_ui.createWidget('ObraMateriales', raiz)
    ui.materiales:addAnchor(AnchorTop, 'obraCatalogo', AnchorBottom)
    ui.materiales:addAnchor(AnchorRight, 'gameMapPanel', AnchorRight)
    ui.materiales:setMarginTop(8)
    ui.materiales:setMarginRight(16)
    ui.barra = barra()
    ui.barra:setId('obraBarra')
    ui.aviso = g_ui.createWidget('ObraAviso', raiz)
    ui.aviso:addAnchor(AnchorBottom, 'obraBarra', AnchorTop)
    ui.aviso:addAnchor(AnchorHorizontalCenter, 'gameMapPanel', AnchorHorizontalCenter)
    ui.aviso:setMarginBottom(8)
    ui.aviso:hide()
    ui.ficha = g_ui.createWidget('ObraFicha', raiz)
    ui.ficha:hide()
    original = modules.game_interface.processMouseAction
    modules.game_interface.processMouseAction = clic
    connect(mapa, { onMouseMove = alMoverRaton })
    for _, t in ipairs(TECLAS) do g_keyboard.bindKeyDown(t[1], t[2], raiz) end
    cicloEv = cycleEvent(pintarOverlay, 30)
    pintarCatalogo()
    pintarBarra()
end

function cerrar(desdeServidor)
    if not abierto then return end
    abierto = false
    if not desdeServidor then enviar('S') end
    if cicloEv then removeEvent(cicloEv) cicloEv = nil end
    if avisoEv then removeEvent(avisoEv) avisoEv = nil end
    if modules.game_interface.processMouseAction == clic then modules.game_interface.processMouseAction = original end
    original = nil
    if mapa then disconnect(mapa, { onMouseMove = alMoverRaton }) end
    for _, t in ipairs(TECLAS) do g_keyboard.unbindKeyDown(t[1], t[2], raiz) end
    for _, w in pairs(ui) do if w and not w:isDestroyed() then w:destroy() end end
    ui = {}
    for _, l in ipairs({ overlay.lineas, overlay.cajas, overlay.fantasmas, overlay.culpas }) do for _, w in ipairs(l) do w:destroy() end end
    if overlay.borde then overlay.borde:destroy() end
    overlay = { borde = nil, lineas = {}, cajas = {}, fantasmas = {}, culpas = {} }
    plan, culpa, ancla, hover, lote = {}, {}, nil, nil, nil
end

function obraController:onInit()
    g_ui.importStyle('obra')
    ProtocolGame.registerExtendedOpcode(OPCODE, function(protocol, opcode, buffer) onOpcode(buffer) end)
end

function obraController:onGameEnd()
    cerrar(true)
end

function obraController:onTerminate()
    cerrar(true)
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
end

--- Para el arnés de pruebas
function abrir() enviar('A') end
function depurar()
    return ('abierto=%s lote=%s estado=%s piezas=%d plan=%d sel=%s/%s/%s/%s ancla=%s'):format(tostring(abierto), lote and lote.id or '-',
        lote and lote.estado or '-', (function() local n = 0 for _ in pairs(piezas) do n = n + 1 end return n end)(), #plan, sel.grupo, sel.clave,
        sel.herramienta, sel.trazo, ancla and k3(ancla.x, ancla.y, ancla.z) or '-')
end
function elegirPieza(clave, grupo, fam) sel.grupo = grupo or sel.grupo sel.fam = fam or sel.fam elegir(clave) end
function elegirTejado(t) sel.tejado = t pintarCatalogo() end
function apuntar(x, y, z) hover = { x = x, y = y, z = z } calcularPlan() end
function fijarAncla(x, y, z) culpa = {} ancla = { x = x, y = y, z = z } calcularPlan() end
function usarHerramienta(h, t) sel.herramienta = h or sel.herramienta sel.trazo = t or sel.trazo ancla = nil pintarCatalogo() calcularPlan() end
function hacer() ejecutar() end
function pedirTerminar() terminar() end
function pedirDeshacer() enviar('U') end
