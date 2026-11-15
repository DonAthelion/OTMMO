-- OT-MMO: el EMBLEMA del gremio dueño sobre los estandartes de las fortalezas de las Custodias (16-nov).
-- Servidor: server/scripts/custodias/fortalezas.lua, opcode 216. Al entrar en una fortaleza (y al cambiar su dueño):
--   «E|clave|url|x,y,z;x,y,z;...»  clave del emblema aprobado (vacía = nada que dibujar; «@concejo» = el sello del
--                                   Concejo, imagen local images/concejo.png sacada del logo) y las casillas de los estandartes
--   «X»                             saliste de la fortaleza: se quita todo
-- La imagen es la del servicio de fotos (como game_gremio): url .. '/emblema/' .. clave .. '-64.png', guardada en
-- /gremios/ (la misma cache que la ventana G). Cada emblema es un widget del HUD que se recoloca en cada fotograma sobre
-- su casilla con UIMap:getTileRect (attachWidget da coordenadas malas en el cliente web), escala con el zoom y se oculta
-- si la casilla no se ve o esta en otro piso.
local OPCODE = 216
local LADO = 20 -- px del emblema a zoom 1 (una casilla son 32)
local CONCEJO = '/game_estandartes/images/concejo'

estandartesController = Controller:new()

local clave, url = '', ''
local puntos = {}   -- { {x, y, z}, ... }
local widgets = {}  -- [i] = widget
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
    for _, w in pairs(widgets) do w:destroy() end
    widgets = {}
    if recolocarEv then
        removeEvent(recolocarEv)
        recolocarEv = nil
    end
end

local function ruta(k)
    if k == '@concejo' then return CONCEJO end
    return '/gremios/' .. k .. '-64.png'
end
local function existe(k)
    return k == '@concejo' or g_resources.fileExists(ruta(k))
end

local function recolocar()
    local mapa = modules.game_interface.getMapPanel()
    local yo = g_game.isOnline() and g_game.getLocalPlayer()
    if not mapa or not yo then return end
    local p = yo:getPosition()
    local area = mapa:getRect()
    for i, w in pairs(widgets) do
        local s = puntos[i]
        local r = s and p and s.z == p.z and mapa:isInRange(s) and mapa:getTileRect(s)
        if r and r.width and r.width > 1 then
            local k = r.width / 32
            local lado = math.max(8, math.floor(LADO * k))
            w:setSize({ width = lado, height = lado })
            -- sobre la tela del estandarte: el dibujo (64 px) sube y se va a la izquierda; el centro de la tela queda
            -- unos 22 px a la izquierda y 24 px por encima del centro de su casilla (medido en el render de los sprites)
            local x = math.floor(r.x + r.width / 2 - 22 * k - lado / 2)
            local y = math.floor(r.y + r.height / 2 - 24 * k - lado / 2)
            w:setPosition({ x = x, y = y })
            w:setVisible(x >= area.x and y >= area.y and x + lado <= area.x + area.width and y + lado <= area.y + area.height)
        else
            w:hide()
        end
    end
end

local function pintar()
    quitar()
    if clave == '' or #puntos == 0 or not existe(clave) then return end
    local raiz = modules.game_interface.getRootPanel()
    local mapa = modules.game_interface.getMapPanel()
    if not raiz or not mapa then return end
    for i, _ in ipairs(puntos) do
        local w = g_ui.createWidget('UIWidget', raiz)
        w:setImageSource(ruta(clave))
        w:setPhantom(true)
        w:setFocusable(false)
        w:hide()
        -- justo encima del mapa y debajo del resto del HUD
        if mapa:getParent() == raiz then
            raiz:moveChildToIndex(w, raiz:getChildIndex(mapa) + 1)
        end
        widgets[i] = w
    end
    recolocarEv = cycleEvent(recolocar, 16)
end

local function bajar()
    if clave == '' or clave == '@concejo' or url == '' then return pintar() end
    if existe(clave) then return pintar() end
    if bajando[clave] then return end
    local k = clave
    bajando[k] = true
    local op = g_http.post(url .. '/emblema/' .. k .. '-64.png', 'v=64', 20, false)
    if not op or op < 0 then bajando[k] = nil return end
    HTTP.operations[op] = { type = 'post', url = url, callback = function(datos, err)
        bajando[k] = nil
        if not err and datos and datos:sub(1, 8) == '\137PNG\r\n\26\n' then
            pcall(g_resources.makeDir, '/gremios')
            if g_resources.writeFileContents(ruta(k), datos) and k == clave then pintar() end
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
