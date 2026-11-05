-- OT-MMO: clima por región (diseño: vault OT-MMO/mundo/clima.md; servidor: server/scripts/clima.lua, opcode 151).
-- El servidor decide el clima de cada región y lo manda al entrar en ella o al cambiar: «C|tipo|región|segundos». Cuando
-- cae un rayo cerca, «R|x|y|z». Aquí solo se dibuja y se oye:
--   · partículas sobre el mapa (clima.otps, generado por scripts/generar-clima-cliente.py) en un UIParticles: el motor
--     las mueve en C++, sin widgets por gota (barato también en el cliente web);
--   · un velo de color (tormenta más oscura) y, en niebla y ventisca, un velo lechoso más espeso en los bordes;
--   · el destello y el relámpago del rayo; destellos lejanos sueltos en tormenta;
--   · el sonido de ambiente en bucle (data/sounds/clima, CC0) en su propio canal, al volumen de Opciones > Sonido > «Clima»;
--   · un icono del clima junto al nombre de la zona del minimapa (el asa «moverMapa» que rotula game_zonas).
-- Opción (Opciones > Gráficos > Efectos > Clima): 0 apagado, 1 bajo, 2 medio, 3 alto. Apagado solo quita lo que se ve y
-- se oye: los efectos de juego (ventisca, rayos, niebla) los aplica el servidor igual.
-- Bajo techo o en una cueva (algo en los pisos de arriba, la misma regla con la que el cliente los esconde) no hay
-- clima: ni partículas, ni velo, ni bordes, ni destellos, ni sonido de ambiente; solo se oyen los truenos, lejos.
-- Todo protegido con pcall: un error en onPositionChange cortaría la cadena (lección de game_zonas).
local OPCODE = 151
local CANAL = 12 -- SoundChannels.secundaryChannel: libre (el de Ambient lo usa el servidor para los sonidos del mapa)

climaController = Controller:new()

local NOMBRE = {
    despejado = 'Despejado', lluvia = 'Lluvia', tormenta = 'Tormenta', temporal = 'Temporal', niebla = 'Niebla',
    niebla_espesa = 'Niebla espesa', nieve = 'Nieve', ventisca = 'Ventisca', ceniza = 'Lluvia de ceniza',
}
-- velo: r, g, b, alfa (las maquetas: oscurecer + tinte, en una sola capa)
local VELO = {
    lluvia = { 22, 32, 44, 36 },
    tormenta = { 12, 16, 30, 72 },
    temporal = { 18, 28, 40, 48 },
    niebla = { 0, 0, 0, 12 },
    niebla_espesa = { 8, 10, 12, 24 },
    nieve = { 220, 230, 240, 18 },
    ventisca = { 22, 26, 32, 22 },
    ceniza = { 46, 22, 8, 56 },
}
-- bordes lechosos: color y opacidad (se ve menos lejos)
local BORDES = {
    niebla = { '#CDD4DA', 0.38 },
    niebla_espesa = { '#C8D0D6', 0.52 },
    ventisca = { '#E1E8F0', 0.44 },
}
-- sonido: archivo y volumen relativo
local SONIDO = {
    lluvia = { 'lluvia', 0.22 }, tormenta = { 'lluvia', 0.32 }, temporal = { 'temporal', 0.3 }, niebla = { 'brisa', 0.14 },
    niebla_espesa = { 'brisa', 0.18 }, nieve = { 'brisa', 0.16 }, ventisca = { 'viento', 0.32 }, ceniza = { 'brisa', 0.18 },
}
local NIVEL = { [1] = 'bajo', [2] = 'medio', [3] = 'alto' }
local FACTOR = { [0] = 0, 0.65, 1.0, 1.15 } -- velo y sonido por intensidad

local estado = { tipo = 'despejado', region = '', fin = 0 }
local intensidad = 2
local techo = false
local capa, icono = nil, nil
local efectoActual, sonidoActual = nil, nil
local eventos = {}
local actualizarFuera -- lluvia de fuera vista desde dentro (más abajo)

local function log(err)
    ultimoError = tostring(err) -- visible desde la terminal: modules.game_clima.ultimoError
    g_logger.error('[game_clima] ' .. tostring(err))
end

local function mapa()
    return modules.game_interface and modules.game_interface.getMapPanel()
end

-- Capas ------------------------------------------------------------------------------------------------------------
local function crearCapa()
    if capa then return capa end
    local m = mapa()
    if not m then return nil end
    g_ui.importStyle('clima')
    capa = g_ui.createWidget('ClimaCapa')
    m:insertChild(1, capa) -- debajo del cartel de zona y de lo demás que cuelga del mapa
    capa:fill('parent')
    capa.velo = g_ui.createWidget('ClimaCapa', capa)
    capa.velo:fill('parent')
    capa.particulas = g_ui.createWidget('ClimaParticulas', capa)
    capa.particulas:fill('parent')
    capa.bordes = g_ui.createWidget('ClimaCapa', capa)
    capa.bordes:fill('parent')
    capa.bordes:setImageSource('/game_clima/images/bordes')
    capa.destello = g_ui.createWidget('ClimaCapa', capa)
    capa.destello:fill('parent')
    capa.destello:setBackgroundColor('#DCE6FF')
    capa.rayo = g_ui.createWidget('ClimaCapa', capa)
    for _, w in ipairs({ capa.velo, capa.particulas, capa.bordes, capa.destello, capa.rayo }) do
        w:hide()
    end
    return capa
end

local function hex(r, g, b, a)
    return string.format('#%02X%02X%02X%02X', r, g, b, math.max(0, math.min(255, math.floor(a))))
end

-- Sonido -----------------------------------------------------------------------------------------------------------
local function volumenAmbiente()
    local ok, v = pcall(function()
        local o = modules.client_options
        return (o.getOption('soundClima') or 100) / 100 * (o.getOption('soundMaster') or 100) / 100
    end)
    return ok and v or 1
end

local function canal()
    if not g_sounds then return nil end
    local ok, c = pcall(g_sounds.getChannel, CANAL)
    return ok and c or nil
end

local function pararSonido()
    local c = canal()
    if c then pcall(function() c:stop(1.0) end) end
    sonidoActual = nil
end

local function sonar()
    local s = SONIDO[estado.tipo]
    if not s or intensidad == 0 then return pararSonido() end
    local c = canal()
    if not c then return end
    if techo then return pararSonido() end
    local gain = volumenAmbiente() * s[2] * FACTOR[intensidad]
    if gain <= 0.01 then return pararSonido() end
    c:setGain(gain)
    if sonidoActual ~= s[1] then
        -- bucle de la propia fuente (sin huecos); la cola del canal lo volvía a empezar con fundido de entrada
        local src = c:play('/sounds/clima/' .. s[1] .. '.ogg', 1.5, 1.0)
        if src then src:setLooping(true) end
        sonidoActual = s[1]
    end
end

local function trueno(fuerza)
    if not g_sounds or intensidad == 0 then return end
    pcall(function()
        g_sounds.play('/sounds/clima/trueno.ogg', 0, math.max(0.02, volumenAmbiente() * fuerza * 0.5 * FACTOR[intensidad] * (techo and 0.4 or 1)), 1.0)
    end)
end

-- Dibujo -----------------------------------------------------------------------------------------------------------
local function pintar()
    if not crearCapa() then return end
    local tipo = estado.tipo
    local f = FACTOR[intensidad] or 1
    local v = VELO[tipo]
    if v and f > 0 and not techo then
        capa.velo:setBackgroundColor(hex(v[1], v[2], v[3], v[4] * f))
        capa.velo:show()
    else
        capa.velo:hide()
    end
    local b = BORDES[tipo]
    if b and f > 0 and not techo then
        capa.bordes:setImageColor(b[1])
        capa.bordes:setOpacity(b[2] * math.min(1, f + 0.1))
        capa.bordes:show()
    else
        capa.bordes:hide()
    end
    local efecto = (f > 0 and not techo and tipo ~= 'despejado') and ('clima-' .. tipo .. '-' .. NIVEL[intensidad]) or nil
    if efecto ~= efectoActual then
        capa.particulas:clearEffects()
        if efecto then
            capa.particulas:setEffect(efecto)
            capa.particulas:show()
        else
            capa.particulas:hide()
        end
        efectoActual = efecto
    end
    sonar()
    if actualizarFuera then actualizarFuera() end
end

local function destello(fuerza)
    if not capa or intensidad == 0 then return end
    removeEvent(eventos.destello)
    local o = fuerza
    capa.destello:setOpacity(o)
    capa.destello:show()
    local function paso()
        o = o * 0.72
        if o < 0.02 or not capa then
            if capa then capa.destello:hide() end
            eventos.destello = nil
            return
        end
        capa.destello:setOpacity(o)
        eventos.destello = scheduleEvent(paso, 30)
    end
    eventos.destello = scheduleEvent(paso, 40)
end

-- Relámpago sobre la casilla: de lo alto del mapa a su centro, 180 ms.
local function relampago(pos)
    local m = mapa()
    if not (capa and m) then return end
    local r = m:getTileRect(pos)
    if not r or not r.width or r.width <= 0 then return end
    local k = r.width / 32
    local cx, abajo, arriba = r.x + r.width / 2, r.y + r.height / 2, capa:getY()
    local alto = abajo - arriba
    if alto < 40 then return end
    local ancho = math.floor(48 * k)
    capa.rayo:setImageSource('/game_clima/images/rayo' .. math.random(3))
    capa.rayo:setRect({ x = math.floor(cx - ancho / 2), y = arriba, width = ancho, height = alto })
    capa.rayo:show()
    removeEvent(eventos.rayo)
    eventos.rayo = scheduleEvent(function()
        if capa then capa.rayo:hide() end
        eventos.rayo = nil
    end, 180)
end

-- Destellos lejanos sueltos mientras dura la tormenta.
local function lejanos()
    removeEvent(eventos.lejanos)
    eventos.lejanos = scheduleEvent(function()
        eventos.lejanos = nil
        if estado.tipo ~= 'tormenta' then return end
        if not techo then destello(0.07 + math.random() * 0.05) end
        if math.random() < 0.6 then
            scheduleEvent(function() trueno(0.35) end, math.random(400, 1800))
        end
        lejanos()
    end, math.random(9000, 22000))
end

-- Icono junto al nombre de la zona ---------------------------------------------------------------------------------
local function colocarIcono()
    local raiz = g_ui.getRootWidget()
    local asa = raiz and raiz:recursiveGetChildById('moverMapa')
    if not asa then return end
    if not icono or icono:getParent() ~= asa then
        if icono then icono:destroy() end
        g_ui.importStyle('clima')
        icono = g_ui.createWidget('ClimaIcono', asa)
        icono:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        icono:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    end
    local texto = asa:getText() or ''
    local tw = asa:getTextSize().width
    local hay = estado.region ~= '' and texto == estado.region
    icono:setVisible(hay)
    if not hay then return end
    icono:setImageSource('/images/game/hud/iconos/clima/' .. estado.tipo)
    icono:setMarginLeft(math.max(2, math.floor((asa:getWidth() - tw) / 2) - 20))
    local resto = math.max(0, estado.fin - os.time())
    icono:setTooltip(('%s en %s%s'):format(NOMBRE[estado.tipo] or estado.tipo, estado.region,
        resto > 60 and (' (unos ' .. math.ceil(resto / 60) .. ' min m\225s)') or ''))
end

-- Estado -----------------------------------------------------------------------------------------------------------
local function techoEn(pos)
    if not pos then return false end
    for d = 1, pos.z do
        for _, q in ipairs({ { x = pos.x, y = pos.y, z = pos.z - d }, { x = pos.x + d, y = pos.y + d, z = pos.z - d } }) do
            local t = g_map.getTile(q)
            if t and (t:getGround() or t:getThingCount() > 0) then return true end
        end
    end
    return false
end

-- Lluvia de fuera vista desde dentro ---------------------------------------------------------------------------------------
-- Bajo techo la capa de pantalla completa se apaga, pero por puertas y ventanas se ve la calle: ahí caen gotas sueltas
-- con su salpicadura (o copos, o ceniza) casilla a casilla, solo en las casillas sin nada encima. Un puñado de widgets
-- que se reciclan y un ciclo de 50 ms; la lista de casillas de fuera se rehace cada segundo y al moverse.
local FUERA = { -- imagen, gotas por segundo (en Medio), cae (true) o deriva despacio
    lluvia = { 'gota', 18, true }, tormenta = { 'gota-tormenta', 28, true }, temporal = { 'gota-temporal', 24, true },
    nieve = { 'copo', 7, false }, ventisca = { 'copo', 12, false }, ceniza = { 'ceniza', 6, false },
}
local MAX_GOTAS = 48
local fuera = { casillas = {}, gotas = {}, libres = {}, acum = 0, rehecho = 0 }

local function casillasFuera()
    local m, j = mapa(), g_game.getLocalPlayer()
    if not (m and j) then return {} end
    local c = j:getPosition()
    local ok, dim = pcall(m.getVisibleDimension, m)
    local hw, hh = 8, 6
    if ok and dim and dim.width then hw, hh = math.floor(dim.width / 2), math.floor(dim.height / 2) end
    local L = {}
    for y = c.y - hh, c.y + hh do
        for x = c.x - hw, c.x + hw do
            local p = { x = x, y = y, z = c.z }
            local t = g_map.getTile(p)
            if t and t:getGround() and not techoEn(p) then
                local okW, andable = pcall(t.isWalkable, t)
                if not okW or andable then L[#L + 1] = p end
            end
        end
    end
    return L
end

local function soltarGota(g)
    g.w:hide()
    fuera.gotas[g] = nil
    fuera.libres[#fuera.libres + 1] = g.w
end

local function pasoFuera()
    local def = FUERA[estado.tipo]
    local m = mapa()
    if not (def and capa and m) then return end
    local ahora = g_clock.millis()
    if ahora - fuera.rehecho > 1000 then
        fuera.casillas = casillasFuera()
        fuera.rehecho = ahora
    end
    -- nuevas
    fuera.acum = fuera.acum + def[2] * (FACTOR[intensidad] or 1) * 0.05
    local activas = 0
    for _ in pairs(fuera.gotas) do activas = activas + 1 end
    while fuera.acum >= 1 do
        fuera.acum = fuera.acum - 1
        if #fuera.casillas > 0 and activas < MAX_GOTAS then
            local p = fuera.casillas[math.random(#fuera.casillas)]
            local w = table.remove(fuera.libres) or g_ui.createWidget('ClimaCapa', capa.fuera)
            fuera.gotas[{ w = w, p = p, t0 = ahora, dx = math.random(), dy = math.random(), cae = def[3], img = def[1] }] = true
            activas = activas + 1
        end
    end
    -- animar
    for g in pairs(fuera.gotas) do
        local r = m:getTileRect(g.p)
        local t = ahora - g.t0
        if not r or not r.width or r.width <= 0 then
            soltarGota(g)
        elseif g.cae then
            local k = r.width / 32
            if t < 140 then -- la gota cae dentro de la casilla
                local f = t / 140
                g.w:setImageSource('/game_clima/images/' .. g.img)
                g.w:setOpacity(0.55)
                g.w:setRect({ x = math.floor(r.x + (4 + g.dx * 22) * k), y = math.floor(r.y + (-14 + f * 26 + g.dy * 4) * k),
                    width = math.max(2, math.floor(4 * k)), height = math.max(8, math.floor(16 * k)) })
                g.w:show()
            elseif t < 340 then -- salpicadura que se desvanece
                g.w:setImageSource('/game_clima/images/salpicadura')
                g.w:setOpacity(0.5 * (1 - (t - 140) / 200))
                g.w:setRect({ x = math.floor(r.x + (g.dx * 22) * k), y = math.floor(r.y + (14 + g.dy * 4) * k),
                    width = math.floor(12 * k), height = math.floor(7 * k) })
            else
                soltarGota(g)
            end
        else
            local dur = 1400
            if t >= dur then
                soltarGota(g)
            else
                local f, k = t / dur, r.width / 32
                g.w:setImageSource('/game_clima/images/' .. g.img)
                g.w:setOpacity(0.7 * math.sin(math.pi * f))
                g.w:setRect({ x = math.floor(r.x + (4 + g.dx * 20 + math.sin(f * 6 + g.dy * 6) * 3) * k),
                    y = math.floor(r.y + (f * 28) * k), width = math.max(2, math.floor(3 * k)), height = math.max(2, math.floor(3 * k)) })
                g.w:show()
            end
        end
    end
end

local function pararFuera()
    removeEvent(eventos.fuera)
    eventos.fuera = nil
    for g in pairs(fuera.gotas) do soltarGota(g) end
    fuera.acum = 0
end

actualizarFuera = function()
    if not capa then return end
    if not capa.fuera then
        capa.fuera = g_ui.createWidget('ClimaCapa', capa)
        capa.fuera:fill('parent')
    end
    if techo and intensidad > 0 and FUERA[estado.tipo] then
        fuera.rehecho = 0
        if not eventos.fuera then
            removeEvent(eventos.diag)
            eventos.diag = scheduleEvent(function()
                eventos.diag = nil
                local protocol = g_game.getProtocolGame()
                if protocol and diag then pcall(function() protocol:sendExtendedOpcode(OPCODE, 'D|' .. diag()) end) end
            end, 3000)
            eventos.fuera = cycleEvent(function()
                local ok, err = pcall(pasoFuera)
                if not ok then log(err) pararFuera() end
            end, 50)
        end
    else
        pararFuera()
    end
end

local function alMoverse(_, pos)
    local ok, err = pcall(function()
        local t = techoEn(pos)
        fuera.rehecho = 0
        if t ~= techo then
            techo = t
            pintar()
        end
    end)
    if not ok then log(err) end
end

local function onOpcode(protocol, opcode, buffer)
    local ok, err = pcall(function()
        local tipo = buffer:sub(1, 2)
        if tipo == 'C|' then
            local t, region, seg = buffer:sub(3):match('^([%w_]*)|([^|]*)|(%d*)$')
            if not t then return end
            estado.tipo = NOMBRE[t] and t or 'despejado'
            estado.region = region
            estado.fin = os.time() + (tonumber(seg) or 0)
            local jugador = g_game.getLocalPlayer()
            techo = jugador and techoEn(jugador:getPosition()) or false
            pintar()
            colocarIcono()
            if estado.tipo == 'tormenta' then lejanos() else removeEvent(eventos.lejanos) end
        elseif tipo == 'R|' then
            local x, y, z = buffer:sub(3):match('^(%d+)|(%d+)|(%d+)$')
            if not x then return end
            local pos = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
            local jugador = g_game.getLocalPlayer()
            if intensidad > 0 and jugador and jugador:getPosition().z == pos.z then
                relampago(pos)
                if not techo then destello(0.22) end
                scheduleEvent(function() trueno(0.85) end, 120)
            end
        end
    end)
    if not ok then log(err) end
end

-- Para pruebas desde la terminal: modules.game_clima.probar('C|tormenta|Bosque del Tuerto|600')
function probar(buffer)
    onOpcode(nil, OPCODE, buffer)
end

-- Opciones > Sonido > Clima (y el volumen general): vuelve a aplicar el volumen del bucle.
function actualizarVolumen()
    local ok, err = pcall(function()
        if not sonidoActual then return sonar() end
        local s, c = SONIDO[estado.tipo], canal()
        if s and c and not techo then c:setGain(volumenAmbiente() * s[2] * (FACTOR[intensidad] or 1)) end
        if (FACTOR[intensidad] or 0) == 0 or volumenAmbiente() <= 0.001 then pararSonido() end
    end)
    if not ok then log(err) end
end

function setIntensidad(v)
    intensidad = math.max(0, math.min(3, math.floor(tonumber(v) or 2)))
    if g_game.isOnline() then
        local ok, err = pcall(pintar)
        if not ok then log(err) end
    end
end

-- Para la terminal (Ctrl+T): modules.game_clima.diag()
function diag()
    local n, ej = 0, nil
    for g in pairs(fuera.gotas) do n = n + 1; ej = ej or g end
    local m, j = mapa(), g_game.getLocalPlayer()
    local p = j and j:getPosition()
    local r = (m and p) and m:getTileRect(p)
    local txt = ('clima %s en %s | techo %s | intensidad %s | lluvia de fuera %s | casillas de fuera %d | gotas %d | '
        .. 'casilla del jugador %s | gota %s | version 2 | error %s'):format(estado.tipo, estado.region, tostring(techo),
        tostring(intensidad), eventos.fuera and 'activa' or 'parada', #fuera.casillas, n,
        r and ('%d,%d %dx%d'):format(r.x or -1, r.y or -1, r.width or -1, r.height or -1) or 'sin rect',
        ej and ej.w.getRect and (function() local q = ej.w:getRect(); return ('%d,%d %dx%d'):format(q.x, q.y, q.width, q.height) end)() or '-',
        tostring(ultimoError))
    print(txt)
    return txt
end

function actual()
    return estado.tipo, estado.region
end

function climaController:onInit()
    pcall(g_particles.importParticle, '/game_clima/clima')
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    local ok, v = pcall(function() return modules.client_options.getOption('climaIntensidad') end)
    if ok and tonumber(v) then intensidad = tonumber(v) end
    if g_game.isOnline() then -- recargado a mitad de partida
        self:onGameStart()
    end
end

local function limpiar()
    for k, e in pairs(eventos) do
        removeEvent(e)
        eventos[k] = nil
    end
    pararSonido()
    if capa then capa:destroy() capa = nil end
    fuera = { casillas = {}, gotas = {}, libres = {}, acum = 0, rehecho = 0 }
    if icono then icono:destroy() icono = nil end
    efectoActual = nil
    estado = { tipo = 'despejado', region = '', fin = 0 }
    techo = false
end

function climaController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    limpiar()
end

function climaController:onGameStart()
    limpiar()
    crearCapa()
    climaController:registerEvents(LocalPlayer, { onPositionChange = alMoverse })
    -- el icono sigue al nombre de la zona (lo cambia game_zonas al moverse)
    eventos.icono = cycleEvent(function()
        local ok, err = pcall(colocarIcono)
        if not ok then log(err) end
    end, 1000)
    scheduleEvent(function()
        local protocol = g_game.getProtocolGame()
        if protocol then protocol:sendExtendedOpcode(OPCODE, 'P') end
    end, 800)
end

function climaController:onGameEnd()
    limpiar()
end
