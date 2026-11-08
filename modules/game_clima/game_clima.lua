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
-- Bajo techo o en una cueva (algo en los pisos de arriba, la misma regla con la que el cliente los esconde) el interior
-- queda seco, pero la calle que se ve sigue con su clima: partículas y velo casilla a casilla solo en las casillas de
-- fuera, un velo más flojo en todo el mapa, destellos más débiles y el sonido de ambiente amortiguado (más bajo).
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
    lluvia = { 22, 32, 44, 50 }, -- 8-nov: 36 -> 50 (la lluvia de fuera se leía muy tenue); tormenta, temporal y ceniza x1,39
    tormenta = { 12, 16, 30, 100 },
    temporal = { 18, 28, 40, 67 },
    niebla = { 0, 0, 0, 12 },
    niebla_espesa = { 8, 10, 12, 24 },
    nieve = { 220, 230, 240, 18 },
    ventisca = { 22, 26, 32, 22 },
    ceniza = { 46, 22, 8, 78 },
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
-- Bajo techo: climas que siguen viéndose en las casillas de fuera (la niebla no: dentro no hay), parte del velo que cae
-- también sobre el interior (con tormenta hay menos luz dentro), sonido amortiguado y destellos más débiles.
local FUERA = { lluvia = true, tormenta = true, temporal = true, nieve = true, ventisca = true, ceniza = true }
local VELO_DENTRO = 0.35
local SONIDO_DENTRO = 0.4
local DESTELLO_DENTRO = 0.4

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
    capa.fuera = g_ui.createWidget('ClimaCapa', capa) -- casillas de fuera vistas desde dentro (más abajo)
    capa.fuera:fill('parent')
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
    local gain = volumenAmbiente() * s[2] * FACTOR[intensidad] * (techo and SONIDO_DENTRO or 1)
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
    local dentro = techo and (FUERA[tipo] and VELO_DENTRO or 0) or 1 -- bajo techo, el resto del velo va en las casillas de fuera
    if v and f > 0 and dentro > 0 then
        capa.velo:setBackgroundColor(hex(v[1], v[2], v[3], v[4] * f * dentro))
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
        destello((0.07 + math.random() * 0.05) * (techo and DESTELLO_DENTRO or 1))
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

-- Clima de fuera visto desde dentro ---------------------------------------------------------------------------------------
-- Bajo techo la capa de pantalla completa se apaga (si no, llovería en el suelo de la casa), pero la calle que se ve tiene
-- que seguir con su clima. Las casillas de fuera visibles (con suelo y sin techo encima) llevan UIParticles recortados a
-- ellas, uno por cada tramo de 4 casillas seguidas de una fila y uno por cada casilla suelta, con el efecto
-- «clima-fuera-<tipo>-<nivel>-<lado>x<n>» de clima.otps: la MISMA densidad y las mismas gotas largas inclinadas que la
-- capa completa, más salpicaduras en el suelo; de fondo, el resto del velo (la calle gris de tormenta, el interior sin
-- él). Las partículas las mueve el motor; aquí solo se colocan los tramos:
-- la lista se rehace al moverse y cada 3 s (lo de cada casilla queda en caché: los techos no cambian), y los rectángulos
-- solo cuando el mapa se desplaza (al andar). Los widgets se reciclan y los efectos se quitan al soltarlos (UIParticles
-- no los quita solo al destruirse).
local LADOS = { 32, 40, 48, 56, 64, 80, 96, 128, 160 } -- los de scripts/generar-clima-cliente.py (y tramos de 1 y 4)
local fuera = { celdas = {}, libres = {}, n = 0, efecto = nil, rehecho = 0, ref = nil, lista = false, cache = {}, nc = 0 }

local function veloFuera()
    local v, f = VELO[estado.tipo], FACTOR[intensidad] or 1
    if not v then return '#00000000' end
    -- el velo de todo el mapa ya pone VELO_DENTRO; la casilla pone lo que falta hasta el velo de fuera entero
    local a = math.min(0.95, v[4] * f / 255)
    local ya = a * VELO_DENTRO
    return hex(v[1], v[2], v[3], (1 - (1 - a) / (1 - ya)) * 255)
end

-- ¿Casilla de fuera a cubierto? techoEn (la regla del cliente para esconder los pisos de arriba) cuenta lo que hay encima
-- O en la diagonal (donde se DIBUJA el techo, desplazado arriba a la izquierda); con eso quedaba un marco seco de una
-- casilla alrededor de cada casa. Aquí, solo si hay algo encima Y en la diagonal: el suelo que el techo tapa de verdad.
local function cubierta(p)
    local function hay(q)
        local t = g_map.getTile(q)
        return t and (t:getGround() or t:getThingCount() > 0)
    end
    for d = 1, p.z do
        if hay({ x = p.x, y = p.y, z = p.z - d }) and hay({ x = p.x + d, y = p.y + d, z = p.z - d }) then return true end
    end
    return false
end

-- celdas[clave] = { w = widget, x, y, n, vis } (los datos en una tabla de Lua: los campos de un widget pasan por C++)
local function soltarCelda(k)
    local cel = fuera.celdas[k]
    fuera.celdas[k] = nil
    fuera.n = fuera.n - 1
    cel.w:clearEffects()
    cel.w:hide()
    fuera.libres[#fuera.libres + 1] = cel.w
end

local function pasoFuera()
    local m, j = mapa(), g_game.getLocalPlayer()
    if not (capa and capa.fuera and m and j and FUERA[estado.tipo]) then return end
    local c = j:getPosition()
    local r = m:getTileRect(c)
    if not r or not r.width or r.width <= 0 then return end
    local cr = capa:getRect()
    local lado = LADOS[#LADOS]
    for _, l in ipairs(LADOS) do
        if math.max(r.width, r.height) <= l then lado = l break end
    end
    local efecto = ('clima-fuera-%s-%s-%d'):format(estado.tipo, NIVEL[intensidad] or 'medio', lado)
    if efecto ~= fuera.efecto then
        fuera.efecto = efecto
        local fondo = veloFuera()
        for _, cel in pairs(fuera.celdas) do
            cel.w:setEffect(efecto .. 'x' .. cel.n)
            cel.w:setBackgroundColor(fondo)
        end
    end
    local ahora = g_clock.millis()
    if not fuera.lista or ahora - fuera.rehecho > 3000 then
        fuera.rehecho, fuera.lista, fuera.ref = ahora, true, nil
        -- casillas de la pantalla (la capa entera, no solo el centro), con una de margen
        local x0, x1 = c.x - math.ceil((r.x - cr.x) / r.width) - 1, c.x + math.ceil((cr.x + cr.width - r.x) / r.width)
        local y0, y1 = c.y - math.ceil((r.y - cr.y) / r.height) - 1, c.y + math.ceil((cr.y + cr.height - r.y) / r.height)
        local nuevas, fondo, cache = {}, nil, fuera.cache
        if fuera.nc > 6000 then cache, fuera.nc = {}, 0 fuera.cache = cache end
        for y = y0, y1 do
            local seguidas = 0 -- casillas de fuera seguidas en esta fila: de 4 en 4 forman un tramo
            for x = x0, x1 + 1 do
                local k = x .. ',' .. y .. ',' .. c.z
                local si = cache[k]
                if x > x1 then
                    si = false
                elseif si == nil then
                    local p = { x = x, y = y, z = c.z }
                    local t = g_map.getTile(p)
                    if t then -- sin casilla cargada no se guarda: puede llegar luego
                        si = t:getGround() ~= nil and not cubierta(p)
                        cache[k] = si
                        fuera.nc = fuera.nc + 1
                    end
                end
                if si then
                    seguidas = seguidas + 1
                    if seguidas == 4 then
                        nuevas[(x - 3) .. ',' .. y .. ',' .. c.z .. ',4'] = { x - 3, y, 4 }
                        seguidas = 0
                    end
                else
                    for i = seguidas, 1, -1 do -- las que sobran, sueltas
                        nuevas[(x - i) .. ',' .. y .. ',' .. c.z .. ',1'] = { x - i, y, 1 }
                    end
                    seguidas = 0
                end
            end
        end
        for k in pairs(fuera.celdas) do
            if not nuevas[k] then soltarCelda(k) end
        end
        for k, p in pairs(nuevas) do
            if not fuera.celdas[k] then
                local w = table.remove(fuera.libres) or g_ui.createWidget('ClimaParticulas', capa.fuera)
                fondo = fondo or veloFuera()
                w:setEffect(efecto .. 'x' .. p[3])
                w:setBackgroundColor(fondo)
                w:hide()
                fuera.celdas[k] = { w = w, x = p[1], y = p[2], n = p[3], vis = false }
                fuera.n = fuera.n + 1
            end
        end
    end
    -- rectángulos: solo si el mapa se ha desplazado (casilla del jugador en otro sitio de la pantalla)
    local ref = ('%d,%d,%d,%d,%d,%d'):format(r.x, r.y, r.width, r.height, c.x, c.y)
    if ref == fuera.ref then return end
    fuera.ref = ref
    local cx1, cy1 = cr.x + cr.width, cr.y + cr.height
    for _, cel in pairs(fuera.celdas) do
        local w = cel.w
        local x, y = r.x + (cel.x - c.x) * r.width, r.y + (cel.y - c.y) * r.height
        local x1, y1 = math.min(x + r.width * cel.n, cx1), math.min(y + r.height, cy1)
        x, y = math.max(x, cr.x), math.max(y, cr.y)
        if x1 > x and y1 > y then
            w:setRect({ x = x, y = y, width = x1 - x, height = y1 - y })
            if not cel.vis then w:show() cel.vis = true end
        elseif cel.vis then
            w:hide()
            cel.vis = false
        end
    end
end

local function pararFuera()
    removeEvent(eventos.fuera)
    eventos.fuera = nil
    for k in pairs(fuera.celdas) do soltarCelda(k) end
    fuera.efecto, fuera.ref, fuera.lista = nil, nil, false
end

actualizarFuera = function()
    if not capa then return end
    if techo and intensidad > 0 and FUERA[estado.tipo] then
        fuera.lista, fuera.efecto = false, nil -- clima o intensidad nuevos: efecto y velo otra vez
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
            end, 40)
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
                destello(0.22 * (techo and DESTELLO_DENTRO or 1))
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
        if s and c then c:setGain(volumenAmbiente() * s[2] * (FACTOR[intensidad] or 1) * (techo and SONIDO_DENTRO or 1)) end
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
    local m, j = mapa(), g_game.getLocalPlayer()
    local p = j and j:getPosition()
    local r = (m and p) and m:getTileRect(p)
    local ej
    for _, cel in pairs(fuera.celdas) do ej = cel.w break end
    local txt = ('clima %s en %s | techo %s | intensidad %s | fuera %s | casillas de fuera %d (libres %d) | efecto %s | '
        .. 'casilla del jugador %s | una casilla %s | version 3 | error %s'):format(estado.tipo, estado.region,
        tostring(techo), tostring(intensidad), eventos.fuera and 'activa' or 'parada', fuera.n, #fuera.libres,
        tostring(fuera.efecto), r and ('%d,%d %dx%d'):format(r.x or -1, r.y or -1, r.width or -1, r.height or -1) or 'sin rect',
        ej and (function() local q = ej:getRect(); return ('%d,%d %dx%d'):format(q.x, q.y, q.width, q.height) end)() or '-',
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
    if capa then
        -- UIParticles no quita sus efectos al destruirse: seguirían moviéndose en g_particles
        for _, cel in pairs(fuera.celdas) do cel.w:clearEffects() end
        capa.particulas:clearEffects()
        capa:destroy()
        capa = nil
    end
    fuera = { celdas = {}, libres = {}, n = 0, efecto = nil, rehecho = 0, ref = nil, lista = false, cache = {}, nc = 0 }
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
