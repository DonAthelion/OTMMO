-- OT-MMO: seguimiento en pantalla de las Invasiones de Vigilia (vault OT-MMO/diseno/invasiones-vigilia.md). Solo
-- muestra; el servidor (server/scripts/invasion/invasion.lua) lo manda a quien está en Vigilia cada 6 s y al cambiar
-- de fase, y lo cierra al salir de Vigilia o al acabar. Entre envíos, el reloj se descuenta aquí. Opcode 190:
--   «S|fase|oleada|oleadas|segundos|vivos/total^…(E1-E4)|jefe|tu escalón|puntos oleada|puntos total|presente^plata^oro»
--   fase: A aviso · O oleada · R respiro    jefe: «» · «~» en camino · «sitio^vida^máxima»    «C» cierra
local OPCODE = 190
local T = OtmmoTheme.color
local FRENTES = {
    { 'Calles bajas', 'E1 (niveles 1-10): La Ribera y el Mercado' },
    { 'Puerta Oeste', 'E2 (niveles 11-30): la Puerta Oeste y el Arrabal del Molino' },
    { 'Puerto', 'E3 (niveles 31-60): el Puerto de la Liga' },
    { 'Ciudad Alta', 'E4 (niveles 61-100): la Ciudad Alta y el Muelle del Faro' },
}
local ESCALON = { 'Presente', 'Plata', 'Oro' }

invasionController = Controller:new()

local panel = nil
local plegado = false
local d = nil          -- último estado recibido
local fin = 0          -- g_clock.seconds() en que el reloj llega a 0
local reloj = nil      -- evento de cada segundo

-- string:split (corelib) tira los campos vacíos y aquí hay campos vacíos con sentido («sin jefe»)
local function partir(s, sep)
    local t, i = {}, 1
    while true do
        local j = s:find(sep, i, true)
        if not j then t[#t + 1] = s:sub(i) return t end
        t[#t + 1] = s:sub(i, j - 1)
        i = j + #sep
    end
end

local function mmss(s)
    s = math.max(0, math.floor(s))
    if s >= 3600 then return string.format('%d:%02d:%02d', math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60) end
    return string.format('%d:%02d', math.floor(s / 60), s % 60)
end

local function barra(w, frac)
    frac = math.max(0, math.min(1, frac))
    w.fill:setWidth(math.floor((w:getWidth() - 2) * frac + 0.5))
end

-- Bajo el seguimiento de misiones si está a la vista; si no, a la izquierda del minimapa (como él; game_hud lo coloca).
local bajoMisiones = nil
local function colocar()
    if not panel then return end
    local raiz = modules.game_interface.getRootPanel()
    local seg = raiz:getChildById('seguimientoMisiones')
    local marco = raiz:getChildById('marcoMinimapa')
    bajoMisiones = seg and seg:isVisible() or false
    panel:breakAnchors()
    if seg and seg:isVisible() then
        panel:addAnchor(AnchorTop, 'seguimientoMisiones', AnchorBottom)
        panel:addAnchor(AnchorRight, 'seguimientoMisiones', AnchorRight)
        panel:setMarginTop(8)
        panel:setMarginRight(0)
    elseif marco then
        panel:addAnchor(AnchorTop, 'marcoMinimapa', AnchorTop)
        panel:addAnchor(AnchorRight, 'marcoMinimapa', AnchorLeft)
        panel:setMarginTop(0)
        panel:setMarginRight(8)
    else
        panel:addAnchor(AnchorTop, 'parent', AnchorTop)
        panel:addAnchor(AnchorRight, 'parent', AnchorRight)
        panel:setMarginTop(8)
        panel:setMarginRight(220)
    end
end

local function textoFase(resta)
    local t = mmss(resta)
    if d.fase == 'A' then -- la cuenta va en la cabecera
        return 'La niebla entra en la bahía. Tu frente: ' .. FRENTES[d.e][1] .. '.'
    elseif d.fase == 'R' then
        return string.format('Respiro: la oleada %d llega en %s', d.oleada + 1, t)
    end
    if d.jefe and d.jefe.vida then return 'El Pregonero se retira en ' .. t end
    if d.jefe then return 'El Pregonero llega en ' .. t end
    return 'La oleada se retira en ' .. t
end

local function tic()
    if not panel or not d then return end
    local seg = modules.game_interface.getRootPanel():getChildById('seguimientoMisiones')
    if (seg and seg:isVisible() or false) ~= bajoMisiones then colocar() end -- aparecieron o se acabaron las misiones
    panel.fase:setText(textoFase(fin - g_clock.seconds()))
    if d.fase == 'A' then panel.cabecera.reloj:setText(mmss(fin - g_clock.seconds())) end
end

local function pintar()
    if not panel or not d then return end
    local c = panel.cabecera
    c:setTooltip(plegado and 'Clic: mostrar el detalle' or 'Clic: plegar')
    if d.fase == 'A' then
        c.reloj:setText(mmss(fin - g_clock.seconds()))
        c.reloj:setColor(T.accent)
    else
        c.reloj:setText(string.format('Oleada %d/%d', math.min(d.oleada + (d.fase == 'R' and 1 or 0), d.oleadas), d.oleadas))
        c.reloj:setColor(T.text)
    end
    tic()
    local cuerpo = panel.cuerpo
    cuerpo:setVisible(not plegado and d.fase ~= 'A')
    if not cuerpo:isVisible() then return end
    -- frentes
    local lista = cuerpo.frentes
    if lista:getChildCount() == 0 then
        for i = 1, 4 do
            local f = g_ui.createWidget('InvFrente', lista)
            f.nombre:setText(FRENTES[i][1])
            f:setTooltip(FRENTES[i][2])
            f.nombre:setTooltip(FRENTES[i][2])
        end
    end
    for i = 1, 4 do
        local f = lista:getChildByIndex(i)
        local fr = d.frentes[i] or { 0, 0 }
        local vivos, total = fr[1], fr[2]
        local tuyo = i == d.e
        f.marca:setBackgroundColor(tuyo and T.accent or '#00000000')
        f.nombre:setColor(tuyo and T.text or T.text2)
        if total <= 0 then
            f.cuenta:setText('-')
            f.cuenta:setColor(T.textDisabled)
            barra(f.barra, 0)
        else
            local caidos = math.max(0, total - vivos)
            f.cuenta:setText(caidos .. '/' .. total)
            f.cuenta:setColor(tuyo and T.text or T.text2)
            barra(f.barra, caidos / total)
            f.barra.fill:setBackgroundColor(caidos >= total and T.ok or T.accent)
        end
    end
    -- el Pregonero
    local j = cuerpo.jefe
    j:setVisible(d.jefe ~= nil)
    if d.jefe then
        if d.jefe.vida then
            local frac = d.jefe.max > 0 and d.jefe.vida / d.jefe.max or 0
            j.cab.pct:setText(math.ceil(frac * 100) .. ' %')
            j.barra:setVisible(true)
            j.barra:setHeight(8)
            barra(j.barra, frac)
            j.sitio:setText('En ' .. d.jefe.sitio .. ' · ' .. d.jefe.vida .. ' / ' .. d.jefe.max)
        else
            j.cab.pct:setText('')
            j.barra:setVisible(false)
            j.barra:setHeight(0)
            j.sitio:setText('Aparecerá en el Puerto o en la Ciudad Alta')
        end
    end
    -- tu contribución (en el respiro, la oleada ya se pagó: solo el total)
    if d.fase == 'R' then
        cuerpo.aporte.rotulo:setText('Tu aporte en la invasión')
        cuerpo.aporte.puntos:setText(d.pt .. ' pts')
        cuerpo.aporte.puntos:setColor(T.text)
        cuerpo.escalon:setText('Oleada cobrada: oro y experiencia.')
        return
    end
    cuerpo.aporte.rotulo:setText('Tu aporte en la oleada')
    local u = d.umbrales
    local r = d.pw >= u[3] and 3 or d.pw >= u[2] and 2 or d.pw >= u[1] and 1 or 0
    cuerpo.aporte.puntos:setText(d.pw .. ' pts')
    cuerpo.aporte.puntos:setColor(r >= 3 and T.accent or T.text)
    local partes = {}
    if r == 0 then
        partes[1] = string.format('Sin premio aún · faltan %d para Presente', u[1] - d.pw)
    elseif r < 3 then
        partes[1] = string.format('%s · faltan %d para %s', ESCALON[r], u[r + 1] - d.pw, ESCALON[r + 1])
    else
        partes[1] = 'Oro, lo máximo de la oleada'
    end
    partes[2] = 'En toda la invasión: ' .. d.pt
    cuerpo.escalon:setText(table.concat(partes, '\n'))
end

local function leer(p)
    local n = function(i) return tonumber(p[i]) or 0 end
    local e = {
        fase = p[2], oleada = n(3), oleadas = math.max(1, n(4)), seg = n(5), frentes = {},
        e = math.max(1, math.min(4, n(8))), pw = n(9), pt = n(10), umbrales = { 1, 1, 1 },
    }
    for i, s in ipairs(partir(p[6] or '', '^')) do
        local v, t = s:match('(%d+)/(%d+)')
        e.frentes[i] = { tonumber(v) or 0, tonumber(t) or 0 }
    end
    local j = p[7] or ''
    if j == '~' then
        e.jefe = {}
    elseif j ~= '' then
        local c = partir(j, '^')
        e.jefe = { sitio = c[1] or '', vida = tonumber(c[2]) or 0, max = tonumber(c[3]) or 0 }
    end
    local u = partir(p[11] or '', '^')
    for i = 1, 3 do e.umbrales[i] = tonumber(u[i]) or e.umbrales[i] end
    return e
end

local function cerrar()
    d = nil
    if reloj then removeEvent(reloj); reloj = nil end
    if panel then panel:hide() end
end

local function onOpcode(protocol, opcode, buffer)
    if not panel then return end
    local p = partir(buffer, '|')
    if p[1] == 'C' then
        return cerrar()
    elseif p[1] ~= 'S' or #p < 11 then
        return
    end
    d = leer(p)
    fin = g_clock.seconds() + d.seg
    local nuevo = not panel:isVisible()
    panel:show()
    colocar()
    pintar()
    if nuevo then pintar() end -- las barras necesitan el ancho ya calculado por el layout
    if not reloj then reloj = cycleEvent(tic, 1000) end
end

function plegar()
    plegado = not plegado
    g_settings.set('invasionPlegado', plegado)
    pintar()
end

-- Pruebas sin servidor: modules.game_invasion.probar('S|O|2|3|210|4/30^10/25^0/0^0/0||1|23|61|5^20^50')
function probar(texto)
    onOpcode(nil, OPCODE, texto or 'S|O|3|3|900|3/30^6/25^2/20^4/22|el Puerto^5120^8000|2|34|71|5^20^50')
end

function invasionController:onInit()
    plegado = g_settings.getBoolean('invasionPlegado', false)
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then invasionController:onGameStart() end -- recarga del módulo en partida
end

function invasionController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    cerrar()
    if panel then panel:destroy() end
    panel = nil
end

function invasionController:onGameStart()
    if not panel then
        panel = g_ui.loadUI('invasion', modules.game_interface.getRootPanel())
        panel:hide()
    end
end

function invasionController:onGameEnd()
    cerrar()
end
