-- OT-MMO: estandartes de pie de las fortalezas de las Custodias (17-nov: sobre el sprite REAL de Tibia).
-- Servidor: server/scripts/custodias/fortalezas.lua, opcode 216. Al entrar en una fortaleza (y al cambiar su dueño o
-- su color):
--   «E|emblema|url|x,y,z;...|#rrggbb|»  emblema aprobado del dueño (vacío = sin emblema; «@concejo» = el sello del
--                                       Concejo, imagen local), casillas de los estandartes y color de la tela
--                                       (el último campo, los colgantes, va vacío: los colgantes son tapices de Tibia en el mapa)
--   «X»                                 saliste de la fortaleza: se quita todo
-- En el mapa solo hay una base invisible que no se pisa (2187). Este módulo dibuja encima el estandarte de pie 10037 de
-- Tibia (images/asta.png: asta, punta y remates con sus colores; images/tela.png: la tela en GRISES, que setImageColor
-- tiñe con el color del gremio; arte/estandartes/tibia_base.py), sin animación como el original, y el emblema (14 px)
-- en la parte plana de la tela, girado como ella. Mismo lienzo y desplazamiento que el objeto de Tibia (64 × 64,
-- 8 px arriba y a la izquierda). Cada capa es un widget del HUD recolocado en cada fotograma con UIMap:getTileRect
-- (attachWidget da coordenadas malas en el cliente web); escala con el zoom, se oculta si la casilla no se ve o está en
-- otro piso, y se vuelve medio transparente si hay una criatura delante (los widgets se pintan encima de todo).
local OPCODE = 216
local IMG = '/game_estandartes/images/'
local CONCEJO = IMG .. 'concejo'
-- arte/estandartes/vistas/puntos.json
local LIENZO, DESPL = 64, 8
local EMBLEMA = { x = 33, y = 31, lado = 14, angulo = -42.1 }
local TRANSPARENTE = 0.35

estandartesController = Controller:new()

local clave, url, color = '', '', '#4e5f72'
local puntos = {}
local piezas = {}   -- { pos, capas = { asta, tela, emblema? } }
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

-- ¿Alguien delante (o encima) del estandarte? Casillas de x-2 a x+1 y de y-2 a y+1.
local function hayCriatura(pos)
    for dy = -2, 1 do
        for dx = -2, 1 do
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
    -- el piso de arriba (azoteas de las torres) se ve desde la calle salvo bajo techo, como lo dibuja el mapa
    local techo = g_map.getTile({ x = p.x, y = p.y, z = p.z - 1 }) ~= nil
    for _, pz in ipairs(piezas) do
        local s = pz.pos
        local piso = s.z == p.z or (s.z == p.z - 1 and not techo)
        local r = p and piso and mapa:isInRange(s) and mapa:getTileRect(s)
        if r and r.width and r.width > 1 then
            local k = r.width / 32
            local L = math.floor(LIENZO * k)
            -- como un objeto de Tibia de 64 × 64: la casilla es el cuadrado de abajo a la derecha, desplazado 8 px
            local x0 = math.floor(r.x - (LIENZO - 32 + DESPL) * k)
            local y0 = math.floor(r.y - (LIENZO - 32 + DESPL) * k)
            local visible = x0 + L > area.x and y0 + L > area.y and x0 < area.x + area.width and y0 < area.y + area.height
            local opac = hayCriatura(s) and TRANSPARENTE or 1
            for nombre, w in pairs(pz.capas) do
                if nombre == 'emblema' then
                    local lado = math.max(6, math.floor(EMBLEMA.lado * k))
                    w:setSize({ width = lado, height = lado })
                    w:setPosition({ x = math.floor(x0 + EMBLEMA.x * k - lado / 2), y = math.floor(y0 + EMBLEMA.y * k - lado / 2) })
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

local function capa(raiz, imagen)
    local w = g_ui.createWidget('UIWidget', raiz)
    w:setImageSource(imagen)
    w:setPhantom(true)
    w:setFocusable(false)
    w:hide()
    return w
end

local function pintar()
    quitar()
    if #puntos == 0 then return end
    local raiz = modules.game_interface.getRootPanel()
    local mapa = modules.game_interface.getMapPanel()
    if not raiz or not mapa then return end
    for _, pos in ipairs(puntos) do
        local c = { asta = capa(raiz, IMG .. 'asta'), tela = capa(raiz, IMG .. 'tela') }
        c.tela:setImageColor(color)
        if hayEmblema() then
            c.emblema = capa(raiz, rutaEmblema(clave))
            -- girado como la tela (el eje de la tela baja a la derecha): la rotación del widget va en grados, horaria
            if c.emblema.setRotation then c.emblema:setRotation(EMBLEMA.angulo) end
        end
        piezas[#piezas + 1] = { pos = pos, capas = c }
    end
    -- justo encima del mapa y debajo del resto del HUD, en orden: asta, tela, emblema
    if mapa:getParent() == raiz then
        for i = #piezas, 1, -1 do
            for _, n in ipairs({ 'emblema', 'tela', 'asta' }) do
                local w = piezas[i].capas[n]
                if w then raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1) end
            end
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
        clave, url, puntos = '', '', {}
        quitar()
        return
    end
    if tipo ~= 'E' then return end
    local c = partir(buffer, '|')
    clave = (c[2] or ''):gsub('[^%w%-@]', '')
    url = c[3] or ''
    puntos = {}
    for _, t in ipairs(partir(c[4] or '', ';')) do
        local x, y, z = t:match('^(%d+),(%d+),(%d+)$')
        if x then puntos[#puntos + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(z) } end
    end
    color = (c[5] or ''):match('^#%x%x%x%x%x%x$') or '#4e5f72'
    bajar()
end

function estandartesController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function estandartesController:onGameEnd()
    clave, url, puntos = '', '', {}
    quitar()
end

function estandartesController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
end
