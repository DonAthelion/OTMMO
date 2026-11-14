-- OT-MMO: «Tu cuerpo» (pedido del usuario, 14-nov). El servidor (server/scripts/cuerpo.lua) manda donde quedo tu
-- cadaver al morir; aqui se marca con la calavera del pack WsT (marker_skull «bone», recorte de 23x23 hecho por
-- scripts/wst_vfx.py: /images/game/wst/minimapa_cuerpo) en el minimapa de la esquina y en el mapa (M), y con la flecha
-- de objetivo WsT («flecha», marker_objective_arrow) sobre la casilla cuando se ve. El servidor decide cuando se quita
-- (llegar, vaciarlo, pudrirse, volver a morir): aqui solo se pinta lo ultimo que llego.
-- Opcode 213:  servidor -> cliente  "C|x|y|z|lugar|segundos"  marca     "Q"  sin marca
--              cliente -> servidor  "P"  pedir estado (al cargar el modulo a mitad de partida)
-- En otro piso la calavera sigue en el mapa (mas tenue) en su x/y, con el piso en el texto: si no, quien muere bajo
-- tierra no veria desde la superficie hacia donde ir.
-- Archivo en ASCII: los acentos van como escapes de Lua (cp1252).
local OPCODE = 213
local ICONO = '/images/game/wst/minimapa_cuerpo'
local LADO = 23
local VISTA_X, VISTA_Y = 6, 4 -- como game_misiones: la ultima casilla que se ve entera (mapa de 15x11)

cuerpoController = Controller:new()

local marca = nil      -- { x, y, z, lugar, fin (g_clock.millis) }
local widgets = {}     -- [minimapa] = { w, z }
local flecha = nil     -- { casilla, clave }
local ciclo = nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function minimapas()
    local l = {}
    local m1 = modules.game_minimap and modules.game_minimap.getMiniMapUi and modules.game_minimap.getMiniMapUi()
    if m1 then
        table.insert(l, { mm = m1, redondo = true })
    end
    local m2 = modules.game_mapa and modules.game_mapa.getMapa and modules.game_mapa.getMapa()
    if m2 then
        table.insert(l, { mm = m2, redondo = false })
    end
    return l
end

local function textoPiso(z, camZ)
    if z == camZ then
        return ''
    end
    local d = z - camZ
    return d > 0 and ('\n' .. d .. (d == 1 and ' piso' or ' pisos') .. ' m\225s abajo')
        or ('\n' .. -d .. (d == -1 and ' piso' or ' pisos') .. ' m\225s arriba')
end

local function quitarFlecha()
    local A = modules.game_attachedeffects
    if flecha and A and A.wstQuitar then
        A.wstQuitar(flecha.casilla, 'flecha')
    end
    flecha = nil
end

local function quitarWidgets()
    for _, e in pairs(widgets) do
        if e.w and not e.w:isDestroyed() then
            e.w:destroy()
        end
    end
    widgets = {}
end

local function quitarTodo()
    quitarWidgets()
    quitarFlecha()
end

-- Minimapas: crea la calavera si falta (el mapa M o el HUD pueden rehacer su widget), la pone en el piso que mira la
-- camara y esconde lo que cae fuera del circulo del minimapa de la esquina.
local function ajustarMapas()
    if not marca then
        return
    end
    local vistos = {}
    for _, m in ipairs(minimapas()) do
        local mm = m.mm
        vistos[mm] = true
        local cam = mm:getCameraPosition()
        local e = widgets[mm]
        if not e or e.w:isDestroyed() or e.w:getParent() ~= mm then
            local w = g_ui.createWidget('UIWidget', mm)
            w:setImageSource(ICONO)
            w:setSize({ width = LADO, height = LADO })
            w:setFocusable(false)
            e = { w = w, z = nil }
            widgets[mm] = e
        end
        if cam then
            if e.z ~= cam.z then
                e.z = cam.z
                mm:centerInPosition(e.w, { x = marca.x, y = marca.y, z = cam.z })
                e.w:setOpacity(cam.z == marca.z and 1 or 0.55)
                local min = math.max(1, math.ceil((marca.fin - g_clock.millis()) / 60000))
                e.w:setTooltip('Tu cuerpo\n' .. marca.lugar .. textoPiso(marca.z, cam.z) .. '\nSe pudre en ' .. min .. ' min')
            end
            local ver = true
            if m.redondo then
                local a, b = mm:getRect(), e.w:getRect()
                local dx = (b.x + b.width / 2) - (a.x + a.width / 2)
                local dy = (b.y + b.height / 2) - (a.y + a.height / 2)
                ver = dx * dx + dy * dy <= (a.width / 2) * (a.width / 2)
            end
            e.w:setVisible(ver)
            e.w:raise()
        else
            e.w:setVisible(false)
        end
    end
    for mm, e in pairs(widgets) do
        if not vistos[mm] then
            if not e.w:isDestroyed() then e.w:destroy() end
            widgets[mm] = nil
        end
    end
end

-- Flecha de objetivo WsT sobre la casilla del cuerpo cuando se ve (mismo piso, dentro de la vista).
local function ajustarFlecha()
    local yo = g_game.getLocalPlayer()
    local p = yo and yo:getPosition()
    local A = modules.game_attachedeffects
    if not marca or not p or not A or not A.wstPoner then
        return quitarFlecha()
    end
    if p.z ~= marca.z or math.abs(marca.x - p.x) > VISTA_X or math.abs(marca.y - p.y) > VISTA_Y then
        return quitarFlecha()
    end
    local t = g_map.getTile({ x = marca.x, y = marca.y, z = marca.z })
    local clave = marca.x .. ':' .. marca.y .. ':' .. marca.z
    -- tambien si la casilla se rehizo (el cliente borra las que salen de la vista, con sus efectos)
    if t and (not flecha or flecha.clave ~= clave or flecha.casilla ~= t or not (A.wstTiene and A.wstTiene(t, 'flecha'))) then
        quitarFlecha()
        A.wstPoner(t, 'flecha')
        flecha = { casilla = t, clave = clave }
    end
end

local function cadaRato()
    if not marca then
        return
    end
    if g_clock.millis() >= marca.fin then -- el servidor tambien lo quita; por si no llega
        marca = nil
        return quitarTodo()
    end
    ajustarMapas()
    ajustarFlecha()
end

local function onOpcode(protocol, opcode, buffer)
    local f = buffer:split('|')
    if f[1] == 'C' then
        quitarTodo()
        marca = { x = tonumber(f[2]) or 0, y = tonumber(f[3]) or 0, z = tonumber(f[4]) or 7, lugar = f[5] or '',
                  fin = g_clock.millis() + (tonumber(f[6]) or 0) * 1000 }
        cadaRato()
    elseif f[1] == 'Q' then
        marca = nil
        quitarTodo()
    end
end

-- Para probar sin servidor: modules.game_cuerpo.probar('C|1512|1400|7|Plaza del Faro|600')
function probar(texto)
    onOpcode(nil, OPCODE, texto)
end

function getMarca()
    return marca
end

function cuerpoController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function cuerpoController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
    marca = nil
    quitarTodo()
end

function cuerpoController:onGameStart()
    if ciclo then
        removeEvent(ciclo)
    end
    ciclo = cycleEvent(cadaRato, 250)
    enviar('P')
end

function cuerpoController:onGameEnd()
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
    marca = nil
    quitarTodo()
end
