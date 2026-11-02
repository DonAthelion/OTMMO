-- OT-MMO: marco de banda (servidor: server/scripts/banda.lua). Solo dibuja lo que manda el servidor.        opcode 144
--   «B|id|nombre|subgrupos»  subgrupos separados por «~», miembros por «;»;
--   miembro = nombre^vocación^vida%^maná%^en línea (1/0)^líder del subgrupo (1/0)  ·  «C» lo cierra
local OP = 144
local ORO = '#C7A86B'
local CLASE = { [1] = 'Hechicero', [2] = 'Druida', [3] = 'Cazador', [4] = 'Guardián', [11] = 'Brujo', [12] = 'Bardo', [13] = 'Gunslinger' }
local LETRA = { [1] = 'H', [2] = 'D', [3] = 'C', [4] = 'G', [11] = 'B', [12] = 'T', [13] = 'P' } -- como game_pvp

bandaController = Controller:new()

local marco = nil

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

local function pintar(nombre, subs)
    marco.nombre:setText(nombre)
    marco.grupos:destroyChildren() -- ponytail: se rehace entero (llega como mucho 1 vez por segundo y son 40 filas como mucho)
    local mio = yo()
    for n, txt in ipairs(subs) do
        local g = g_ui.createWidget('BandaGrupo', marco.grupos)
        local esMio = false
        local miembros = partir(txt, ';')
        for _, m in ipairs(miembros) do
            local c = partir(m, '^')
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
    local filasDeGrupos = math.ceil(#subs / 4)
    marco:setHeight(20 + filasDeGrupos * 184)
    marco:show()
    marco:raise()
end

local function onBanda(protocol, opcode, buffer)
    if not marco then return end
    if buffer == 'C' then
        marco:hide()
        marco.grupos:destroyChildren()
        return
    end
    local p = partir(buffer, '|')
    if p[1] ~= 'B' then return end
    pintar(p[3] or '', partir(p[4] or '', '~'))
end

function bandaController:onInit()
    marco = g_ui.loadUI('banda', modules.game_interface.getRootPanel())
    marco:hide()
    ProtocolGame.registerExtendedOpcode(OP, onBanda)
end

function bandaController:onGameEnd()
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
