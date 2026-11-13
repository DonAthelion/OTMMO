-- OT-MMO: marco de banda (servidor: server/scripts/banda.lua). Solo dibuja lo que manda el servidor.        opcode 144
--   «B|id|nombre|subgrupos»  subgrupos separados por «~», miembros por «;»;
--   miembro = nombre^vocación^vida%^maná%^en línea (1/0)^líder del subgrupo (1/0)  ·  «C» lo cierra
-- Para no ocupar la pantalla: clic en el nombre pliega/despliega y «…» elige Toda la banda / Solo mi grupo / Plegado.
-- La elección se guarda (g_settings otmmoBandaModo) y vale para las siguientes partidas.
local OP = 144
local ORO = '#C7A86B'
local CLASE = { [1] = 'Hechicero', [2] = 'Druida', [3] = 'Cazador', [4] = 'Guardián', [11] = 'Brujo', [12] = 'Bardo', [13] = 'Gunslinger', [9] = 'Monje del Eco', [14] = 'Velador', [15] = 'Ladrón' }
local LETRA = { [1] = 'H', [2] = 'D', [3] = 'C', [4] = 'G', [11] = 'B', [12] = 'T', [13] = 'P' } -- como game_pvp
local MODOS = { { 'todo', 'Toda la banda' }, { 'mio', 'Solo mi grupo' }, { 'plegado', 'Plegado' } }

bandaController = Controller:new()

local marco = nil
local ultimo = nil -- { nombre, subs } del último «B», para repintar al cambiar de modo
local modo = 'todo'
local antesDePlegar = 'todo'

local function partir(s, sep)
    local t = {}
    for x in ((s or '') .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        t[#t + 1] = x
    end
    return t
end

local function claseDe(voc)
    voc = tonumber(voc) or 0
    if CLASE[voc] then return voc end
    if voc >= 5 and voc <= 8 then return voc - 4 end
    return 0
end

local function yo()
    local p = g_game.getLocalPlayer()
    return p and p:getName() or ''
end

local function pintarGrupo(n, miembros, mio)
    local g = g_ui.createWidget('BandaGrupo', marco.grupos)
    local esMio = false
    for _, c in ipairs(miembros) do
        local voc, vida, mana, enLinea, lider = claseDe(c[2]), tonumber(c[3]) or 0, tonumber(c[4]) or 0, c[5] == '1', c[6] == '1'
        esMio = esMio or c[1] == mio
        local f = g_ui.createWidget('BandaFila', g.filas)
        f.clase:setText(LETRA[voc] or '?')
        f.nombre:setText(c[1])
        f.nombre:setColor(lider and ORO or OtmmoTheme.color.text)
        f:setTooltip(c[1] .. (CLASE[voc] and ('  ·  ' .. CLASE[voc]) or '') .. (lider and '  ·  líder del grupo' or '')
            .. (enLinea and '' or '  ·  desconectado'))
        f.vida.fill:setWidth(math.floor(f.vida:getWidth() * vida / 100))
        f.mana.fill:setWidth(math.floor(f.mana:getWidth() * mana / 100))
        f:setOpacity(enLinea and 1 or 0.35)
        f:setBorderColor(enLinea and vida <= 30 and '#C9424299' or (c[1] == mio and '#C7A86B80' or OtmmoTheme.color.border))
    end
    g.titulo:setText('Grupo ' .. n)
    g.titulo:setColor(esMio and ORO or OtmmoTheme.color.text2)
end

local function pintar()
    if not marco or not ultimo then return end
    local mio = yo()
    local grupos, enLinea, total, miGrupo = {}, 0, 0, nil
    for n, txt in ipairs(ultimo.subs) do
        local miembros = {}
        for _, m in ipairs(partir(txt, ';')) do
            local c = partir(m, '^')
            miembros[#miembros + 1] = c
            total = total + 1
            if c[5] == '1' then enLinea = enLinea + 1 end
            if c[1] == mio then miGrupo = n end
        end
        grupos[n] = miembros
    end
    marco.cabecera.nombre:setText(ultimo.nombre)
    marco.cabecera.cuenta:setText(string.format('%d/%d', enLinea, total))
    marco.cabecera:setTooltip(modo == 'plegado' and 'Clic para desplegar' or 'Clic para plegar')
    marco.grupos:destroyChildren() -- ponytail: se rehace entero (llega como mucho 1 vez por segundo y son 40 filas como mucho)
    local visibles = 0
    if modo ~= 'plegado' then
        for n, miembros in ipairs(grupos) do
            if modo == 'todo' or n == miGrupo or not miGrupo then -- sin grupo propio (no debería pasar), se ven todos
                pintarGrupo(n, miembros, mio)
                visibles = visibles + 1
            end
        end
    end
    marco.grupos:setVisible(visibles > 0)
    marco:setHeight(22 + math.ceil(visibles / 4) * 184)
    marco:show()
end

function ponerModo(m)
    if modo ~= 'plegado' then antesDePlegar = modo end
    modo = m
    g_settings.set('otmmoBandaModo', modo)
    pintar()
end

--- Clic en la cabecera: pliega o vuelve a como estaba.
function alternar()
    ponerModo(modo == 'plegado' and antesDePlegar or 'plegado')
end

function menu(boton)
    local m = g_ui.createWidget('PopupMenu')
    for _, x in ipairs(MODOS) do
        m:addCheckBox(x[2], x[1] == modo, function() ponerModo(x[1]) end)
    end
    m:display(boton:getPosition())
end

local function onBanda(protocol, opcode, buffer)
    if not marco then return end
    if buffer == 'C' then
        ultimo = nil
        marco:hide()
        marco.grupos:destroyChildren()
        return
    end
    local p = partir(buffer, '|')
    if p[1] ~= 'B' then return end
    ultimo = { nombre = p[3] or '', subs = partir(p[4] or '', '~') }
    pintar()
end

function bandaController:onInit()
    modo = g_settings.getString('otmmoBandaModo')
    if modo ~= 'todo' and modo ~= 'mio' and modo ~= 'plegado' then modo = 'todo' end
    antesDePlegar = modo == 'plegado' and 'todo' or modo
    marco = g_ui.loadUI('banda', modules.game_interface.getRootPanel())
    marco:hide()
    ProtocolGame.registerExtendedOpcode(OP, onBanda)
end

function bandaController:onGameEnd()
    ultimo = nil
    if marco then
        marco:hide()
        marco.grupos:destroyChildren()
    end
end

function bandaController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OP)
    if marco then marco:destroy() end
    marco = nil
end
