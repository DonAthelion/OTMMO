-- OT-MMO: estandartes y colgantes de las fortalezas de las Custodias (16-nov, tercera tanda).
-- Servidor: server/scripts/custodias/fortalezas.lua, opcode 216. Al entrar en una fortaleza (y al cambiar su dueño o
-- su color):
--   «E|emblema|url|x,y,z;...|#rrggbb|x,y,z,h;...»  emblema aprobado del dueño (vacío = sin emblema; «@concejo» = el sello
--                                                 del Concejo, imagen local), estandartes de pie, color de la tela y
--                                                 colgantes de muralla («h» cara sur de un muro, «v» cara este)
--   «X»                                           saliste de la fortaleza: se quita todo
-- En el mapa solo hay una base invisible que no se pisa (2187); el estandarte lo dibuja este módulo con el arte propio de
-- images/ (arte/estandartes/build.py): asta, tela en GRISES teñida con el color del gremio (setImageColor multiplica),
-- 4 cuadros de ondeo, ribete dorado y el emblema bordado en la tela. Cada pieza es un widget del HUD recolocado en cada
-- fotograma con UIMap:getTileRect (attachWidget da coordenadas malas en el cliente web); escala con el zoom, se oculta
-- si la casilla no se ve o está en otro piso, y se vuelve medio transparente si hay una criatura delante (los widgets se
-- pintan por encima de todo: así no tapan a nadie).
local OPCODE = 216
local IMG = '/game_estandartes/images/'
local CONCEJO = IMG .. 'concejo'
-- puntos del arte (arte/estandartes/vistas/puntos.json): centro del emblema en el lienzo
local EMBLEMA = { x = 80, y = 47, lado = 18 }                 -- estandarte, lienzo de 96 (la casilla, abajo a la derecha)
local EMBLEMA_COL = { h = { x = 80, y = 77 }, v = { x = 76, y = 75 }, lado = 12 } -- colgante (vertical, sobre la cara del muro), lienzo de 96
local CUADRO_MS = 180
local TRANSPARENTE = 0.35

estandartesController = Controller:new()

local clave, url, color = '', '', '#4e5f72'
local puntos, colgantes = {}, {}
local piezas = {}   -- { tipo = 'e'|'h'|'v', pos, capas = { asta?, tela, ribete, emblema }, fase, cuadro }
local recolocarEv = nil
local bajando = {}

local function partir(s, sep)
    local t = {}
    for x in ((s or '') .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        t[#t + 1] = x
    end
    return t
end

local function quitar()
    for _, p in ipairs(piezas) do
        for _, w in pairs(p.capas) do w:destroy() end
    end
    piezas = {}
    if recolocarEv then
        removeEvent(recolocarEv)
        recolocarEv = nil
    end
end

local function rutaEmblema(k)
    if k == '@concejo' then return CONCEJO end
    return '/gremios/' .. k .. '-64.png'
end
local function hayEmblema()
    return clave ~= '' and (clave == '@concejo' or g_resources.fileExists(rutaEmblema(clave)))
end

-- ¿Alguien delante (o encima) de la pieza? Casillas de x-a a x+1 y de y-a a y+1.
local function hayCriatura(pos, a)
    for dy = -a, 1 do
        for dx = -a, 1 do
            local t = g_map.getTile({ x = pos.x + dx, y = pos.y + dy, z = pos.z })
            if t and #t:getCreatures() > 0 then return true end
        end
    end
    return false
end

local function recolocar()
    local mapa = modules.game_interface.getMapPanel()
    local yo = g_game.isOnline() and g_game.getLocalPlayer()
    if not mapa or not yo then return end
    local p = yo:getPosition()
    local area = mapa:getRect()
    local ahora = g_clock.millis()
    -- el piso de arriba (azoteas de las torres) se ve desde la calle salvo bajo techo, como lo dibuja el mapa
    local techo = g_map.getTile({ x = p.x, y = p.y, z = p.z - 1 }) ~= nil
    for _, pz in ipairs(piezas) do
        local s = pz.pos
        local piso = s.z == p.z or (s.z == p.z - 1 and not techo)
        local r = p and piso and mapa:isInRange(s) and mapa:getTileRect(s)
        if r and r.width and r.width > 1 then
            local k = r.width / 32
            local lienzo = 96
            local L = math.floor(lienzo * k)
            -- la casilla es el cuadrado de 32 de abajo a la derecha del lienzo
            local x0 = math.floor(r.x - (lienzo - 32) * k)
            local y0 = math.floor(r.y - (lienzo - 32) * k)
            local visible = x0 + L > area.x and y0 + L > area.y and x0 < area.x + area.width and y0 < area.y + area.height
            local opac = hayCriatura(s, 2) and TRANSPARENTE or 1
            local cuadros = pz.tipo == 'e' and 4 or 2
            local f = (math.floor(ahora / (pz.tipo == 'e' and CUADRO_MS or 2 * CUADRO_MS)) + pz.fase) % cuadros + 1
            if f ~= pz.cuadro then
                pz.cuadro = f
                if pz.tipo == 'e' then
                    pz.capas.tela:setImageSource(IMG .. 'tela' .. f)
                    pz.capas.ribete:setImageSource(IMG .. 'ribete' .. f)
                else
                    pz.capas.tela:setImageSource(IMG .. 'colgante_' .. pz.tipo .. f)
                    pz.capas.ribete:setImageSource(IMG .. 'colgante_' .. pz.tipo .. '_ribete' .. f)
                end
            end
            for nombre, w in pairs(pz.capas) do
                if nombre == 'emblema' then
                    local e = pz.tipo == 'e' and EMBLEMA or EMBLEMA_COL[pz.tipo]
                    local lado = math.max(6, math.floor((pz.tipo == 'e' and EMBLEMA.lado or EMBLEMA_COL.lado) * k))
                    w:setSize({ width = lado, height = lado })
                    w:setPosition({ x = math.floor(x0 + e.x * k - lado / 2), y = math.floor(y0 + e.y * k - lado / 2) })
                else
                    w:setSize({ width = L, height = L })
                    w:setPosition({ x = x0, y = y0 })
                end
                w:setOpacity(opac)
                w:setVisible(visible)
            end
        else
            for _, w in pairs(pz.capas) do w:hide() end
        end
    end
end

local function capa(raiz, mapa, imagen)
    local w = g_ui.createWidget('UIWidget', raiz)
    if imagen then w:setImageSource(imagen) end
    w:setPhantom(true)
    w:setFocusable(false)
    w:hide()
    -- justo encima del mapa y debajo del resto del HUD
    if mapa:getParent() == raiz then
        raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1)
    end
    return w
end

local function pintar()
    quitar()
    if #puntos == 0 and #colgantes == 0 then return end
    local raiz = modules.game_interface.getRootPanel()
    local mapa = modules.game_interface.getMapPanel()
    if not raiz or not mapa then return end
    local function nueva(tipo, pos)
        local c = {}
        -- orden de abajo arriba: asta, tela teñida, ribete, emblema (cada capa se sube encima del mapa: la última queda arriba)
        if tipo == 'e' then c.asta = capa(raiz, mapa, IMG .. 'asta') end
        c.tela = capa(raiz, mapa, nil)
        c.tela:setImageColor(color)
        c.ribete = capa(raiz, mapa, nil)
        if hayEmblema() then c.emblema = capa(raiz, mapa, rutaEmblema(clave)) end
        piezas[#piezas + 1] = { tipo = tipo, pos = pos, capas = c, fase = (pos.x + pos.y) % 4, cuadro = 0 }
    end
    for _, pos in ipairs(puntos) do nueva('e', pos) end
    for _, cg in ipairs(colgantes) do nueva(cg.o, cg.pos) end
    -- moveChildToIndex pone cada capa justo encima del mapa: la creada después queda DEBAJO; se reordena al revés
    for i = #piezas, 1, -1 do
        for _, n in ipairs({ 'emblema', 'ribete', 'tela', 'asta' }) do
            local w = piezas[i].capas[n]
            if w and mapa:getParent() == raiz then raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1) end
        end
    end
    recolocarEv = cycleEvent(recolocar, 16)
end

local function bajar()
    if clave == '' or clave == '@concejo' or url == '' or g_resources.fileExists(rutaEmblema(clave)) then return pintar() end
    pintar() -- la tela ya, el emblema cuando llegue
    if bajando[clave] then return end
    local k = clave
    bajando[k] = true
    local op = g_http.post(url .. '/emblema/' .. k .. '-64.png', 'v=64', 20, false)
    if not op or op < 0 then bajando[k] = nil return end
    HTTP.operations[op] = { type = 'post', url = url, callback = function(datos, err)
        bajando[k] = nil
        if not err and datos and datos:sub(1, 8) == '\137PNG\r\n\26\n' then
            pcall(g_resources.makeDir, '/gremios')
            if g_resources.writeFileContents(rutaEmblema(k), datos) and k == clave then pintar() end
        end
    end }
end

local function onOpcode(protocol, opcode, buffer)
    local tipo = buffer:sub(1, 1)
    if tipo == 'X' then
        clave, url, puntos, colgantes = '', '', {}, {}
        quitar()
        return
    end
    if tipo ~= 'E' then return end
    local c = partir(buffer, '|')
    clave = (c[2] or ''):gsub('[^%w%-@]', '')
    url = c[3] or ''
    puntos, colgantes = {}, {}
    for _, t in ipairs(partir(c[4] or '', ';')) do
        local x, y, z = t:match('^(%d+),(%d+),(%d+)$')
        if x then puntos[#puntos + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(z) } end
    end
    color = (c[5] or ''):match('^#%x%x%x%x%x%x$') or '#4e5f72'
    for _, t in ipairs(partir(c[6] or '', ';')) do
        local x, y, z, o = t:match('^(%d+),(%d+),(%d+),([hv])$')
        if x then colgantes[#colgantes + 1] = { pos = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }, o = o } end
    end
    bajar()
end

function estandartesController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function estandartesController:onGameEnd()
    clave, url, puntos, colgantes = '', '', {}, {}
    quitar()
end

function estandartesController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
end
