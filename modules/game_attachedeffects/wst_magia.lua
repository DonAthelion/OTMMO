--[[
    Efectos de magia del Hechicero (13-nov): packs «WsT Magic VFX» de 32 px (comprados; arte/wst-magia, scripts/wst_magia.py).
    Sustituyen a los efectos de Tibia de sus hechizos. El servidor (server/scripts/vfx/magia.lua) los pide por el opcode 190
    (el de wst.lua, que pasa aquí los que empiezan por «M»), siempre con quien los lanza delante:

      MP|lanz|proy|x,y,z|x,y,z|ms|impacto|idObjetivo|retraso   proyectil: la tira de su dirección vuela de casilla a casilla
                                                              (ms = 0: lo del misil de Tibia, 150 × √distancia) y al llegar
                                                              sale el impacto en el objetivo (si sigue a la vista) o en la casilla
      MI|lanz|impacto|x,y,z|idCriatura|retraso                 impacto en una criatura (si se ve) o en la casilla
      MA|lanz|aura|idCriatura|ms                               estado o aura en bucle (ms = 0: hasta MZ); otra igual alarga
      MZ|lanz|aura|idCriatura                                  la quita
      MC|lanz|circulo|x,y,z|ms                                 círculo en una casilla: start → loop → end a los ms

    Círculo de lanzamiento: game_vitals lo pide al recibir el aviso de carga (opcode 101, quinto campo): wstMagiaCirculo y
    wstMagiaCirculoFin (end si se lanzó; si se interrumpe, se corta).

    Proyectiles: un widget en el panel del mapa (como las marcas de game_misiones) que se recoloca con un único ciclo para
    todos los que vuelan, con la imagen de la fila de su dirección (E, SE, S, SW, W, NW, N, NE). Nada por cuadro más que
    eso: sirve igual en el cliente web (sin LuaJIT).

    Opción «Efectos de magia» (client_options, efectosMagia): 0 Todos · 1 Reducidos (sin auras ni estados ajenos y como
    mucho TOPE efectos de otros a la vez en pantalla) · 2 Mínimos (solo lo tuyo, lo que te cae a ti y lo de tu objetivo).
]]

local RUTA = '/images/game/wst/magia/'
if not WST_MAGIA_DATOS then
    dofile('datos_wst_magia')
end
wstRegistrar(WST_MAGIA_DATOS, RUTA) -- wst.lua (se carga antes: orden alfabético)

local PROY = {}
for _, e in ipairs(WST_MAGIA_DATOS) do
    if e.proyectil then
        PROY[e.nombre] = e
    end
end

-- ── Opción del cliente ──────────────────────────────────────────────────────────────────────────────────────────────
local NIVEL = g_platform.isBrowser() and 1 or 0
local TOPE = 10 -- Reducidos: efectos de una pasada de otros a la vez
local vivos = {} -- fin (ms) de cada efecto de una pasada que se está viendo (para el tope)

function wstMagiaNivel(n)
    NIVEL = tonumber(n) or 0
end

local function yoId()
    local p = g_game.getLocalPlayer()
    return p and p:getId() or 0
end

local function objetivoId()
    local c = g_game.getAttackingCreature()
    return c and c:getId() or 0
end

-- ¿Se pinta? lanz: quien lo lanzó; sobre: criatura que lo recibe (0 = casilla); aura: estado o aura (dura);
-- ms: lo que dura en pantalla (para el tope de Reducidos).
local function mostrar(lanz, sobre, aura, ms)
    local yo = yoId()
    local mio = lanz == yo or (sobre ~= 0 and sobre == yo)
    if not mio and NIVEL == 2 then
        local o = objetivoId()
        if o == 0 or (lanz ~= o and sobre ~= o) then
            return false
        end
    elseif not mio and NIVEL == 1 then
        if aura then
            return false
        end
        local ahora, n = g_clock.millis(), 0
        for i = #vivos, 1, -1 do
            if vivos[i] <= ahora then
                table.remove(vivos, i)
            else
                n = n + 1
            end
        end
        if n >= TOPE then
            return false
        end
    end
    if not aura then
        vivos[#vivos + 1] = g_clock.millis() + (ms or 1000)
        if #vivos > 200 then
            table.remove(vivos, 1)
        end
    end
    return true
end

local function posicion(s)
    local x, y, z = (s or ''):match('^(%d+),(%d+),(%d+)$')
    return x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) } or nil
end

-- la criatura si se ve (tras un teletransporte sigue en la caché sin posición), si no la casilla
local function enCosa(cid, pos)
    local c = cid and cid > 0 and g_map.getCreatureById(cid)
    if c and c:getPosition() then
        return c
    end
    return pos and g_map.getTile(pos) or nil
end

local function msDe(nombre)
    local d = wstDatos(nombre)
    return d and d.ms or 1000
end

local function luego(ms, fn)
    if ms and ms > 0 then
        return scheduleEvent(fn, ms)
    end
    fn()
end

-- ── Efectos por etapas (círculos, escudo): start → loop → end ──────────────────────────────────────────────────────
local etapas = {} -- [clave] = { cosa, nombre, evLoop, evFin }

local function terminarEtapas(clave, conFin)
    local r = etapas[clave]
    if not r then
        return
    end
    etapas[clave] = nil
    removeEvent(r.evLoop)
    removeEvent(r.evFin)
    if r.suelto then -- sin etapas: el bucle solo, sin end
        wstQuitar(r.cosa, r.nombre)
        return
    end
    wstQuitar(r.cosa, r.nombre .. '_start')
    wstQuitar(r.cosa, r.nombre .. '_loop')
    if conFin then
        wstPoner(r.cosa, r.nombre .. '_end')
    end
end

-- ms > 0: termina solo (con su end) a los ms; 0: hasta terminarEtapas
local function ponerEtapas(clave, cosa, nombre, ms)
    terminarEtapas(clave, false)
    if not cosa then
        return
    end
    local r = { cosa = cosa, nombre = nombre, suelto = not wstDatos(nombre .. '_start') }
    etapas[clave] = r
    if r.suelto then -- un efecto en bucle sin etapas (estado o aura) hace de �c�rculo� mientras dura
        wstPoner(cosa, nombre)
    else
        wstPoner(cosa, nombre .. '_start')
    end
    local msStart = r.suelto and ms or msDe(nombre .. '_start')
    if not r.suelto and (ms == 0 or ms > msStart) then
        r.evLoop = scheduleEvent(function()
            r.evLoop = nil
            if etapas[clave] == r then
                wstQuitar(cosa, nombre .. '_start')
                wstPoner(cosa, nombre .. '_loop')
            end
        end, msStart)
    end
    if ms > 0 then
        r.evFin = scheduleEvent(function()
            r.evFin = nil
            if etapas[clave] == r then
                terminarEtapas(clave, true)
            end
        end, ms)
    end
end

-- ── Círculo de lanzamiento (game_vitals, opcode 101) ──────────────────────────────────────────────────────────────
function wstMagiaCirculo(cid, circulo, ms)
    if not (wstDatos(circulo .. '_start') or wstDatos(circulo)) or not mostrar(cid, cid, false, ms) then
        return
    end
    local c = g_map.getCreatureById(cid)
    if not c or not c:getPosition() then
        return
    end
    -- hasta el aviso de fin; si no llega (sale de la vista), se acaba solo un poco después de la carga
    ponerEtapas('c' .. cid, c, circulo, (tonumber(ms) or 1000) + 1500)
end

function wstMagiaCirculoFin(cid, lanzado)
    terminarEtapas('c' .. cid, lanzado)
end

-- ── Impactos ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function impactar(nombre, cid, pos)
    if nombre and nombre ~= '' then
        wstPoner(enCosa(cid, pos), nombre)
    end
end

-- ── Auras y estados ────────────────────────────────────────────────────────────────────────────────────────────────
local auras = {} -- [«id:nombre»] = { cosa, nombre, ev }

local function quitarAura(k)
    local a = auras[k]
    if not a then
        return
    end
    auras[k] = nil
    removeEvent(a.ev)
    if etapas[k] then
        terminarEtapas(k, true)
    else
        wstQuitar(a.cosa, a.nombre)
    end
end

local function ponerAura(lanz, nombre, cid, ms)
    local c = g_map.getCreatureById(cid)
    if not c or not c:getPosition() then
        return
    end
    local k = cid .. ':' .. nombre
    local a = auras[k]
    if not a then
        if not mostrar(lanz, cid, true) then
            return
        end
        a = { cosa = c, nombre = nombre }
        if wstDatos(nombre .. '_start') then
            ponerEtapas(k, c, nombre, 0)
        else
            wstPoner(c, nombre)
        end
        auras[k] = a
    end
    removeEvent(a.ev) -- la misma aura otra vez: solo se alarga
    a.ev = nil
    if ms > 0 then
        a.ev = scheduleEvent(function()
            a.ev = nil
            if auras[k] == a then
                quitarAura(k)
            end
        end, ms)
    end
end

-- ── Proyectiles ────────────────────────────────────────────────────────────────────────────────────────────────────
local DIRS = { 'E', 'SE', 'S', 'SW', 'W', 'NW', 'N', 'NE' }
local CADA = g_platform.isBrowser() and 40 or 25
local vuelos = {}
local ciclo

local function direccion(a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    if dx == 0 and dy == 0 then
        return 'S'
    end
    local ang = (math.atan2 or math.atan)(dy, dx) -- y hacia abajo: SE = +45°
    return DIRS[math.floor(ang / (math.pi / 4) + 0.5) % 8 + 1]
end

local function moverVuelos()
    local mapa = modules.game_interface.getMapPanel()
    local ahora = g_clock.millis()
    for i = #vuelos, 1, -1 do
        local v = vuelos[i]
        local f = (ahora - v.inicio) / v.ms
        if f >= 1 or not mapa then
            table.remove(vuelos, i)
            v.w:destroy()
            impactar(v.impacto, v.obj, v.hasta)
        elseif f >= 0 then
            local hasta = v.hasta
            local oc = v.obj > 0 and g_map.getCreatureById(v.obj)
            local op = oc and oc:getPosition()
            if op and op.z == hasta.z then
                hasta = op
                v.hasta = op
            end
            local a, b = mapa:getTileRect(v.desde), mapa:getTileRect(hasta)
            if a and b and a.width > 0 and b.width > 0 then
                -- el cuerpo se dibuja un cuarto de casilla arriba a la izquierda de su casilla: el misil va de cuerpo a cuerpo
                local e = a.width / 32
                local lado = math.floor(v.ancho * e)
                local x = a.x + (b.x - a.x) * f + a.width / 4
                local y = a.y + (b.y - a.y) * f + a.width / 4
                v.w:resize(lado, lado)
                v.w:setPosition({ x = math.floor(x - lado / 2), y = math.floor(y - lado / 2) })
                v.w:show()
            else
                v.w:hide()
            end
        end
    end
    if #vuelos == 0 and ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
end

local function lanzarProyectil(lanz, proy, desde, hasta, ms, impacto, obj, retraso)
    local d = PROY[proy]
    local mapa = modules.game_interface.getMapPanel()
    if not d or not mapa or not desde or not hasta then
        return
    end
    local dx, dy = hasta.x - desde.x, hasta.y - desde.y
    if ms <= 0 then
        ms = math.max(80, math.floor(150 * math.sqrt(math.sqrt(dx * dx + dy * dy))))
    end
    if not mostrar(lanz, obj, false, retraso + ms + msDe(impacto)) then
        return
    end
    if dx == 0 and dy == 0 then -- en la misma casilla: solo el impacto
        return luego(retraso, function() impactar(impacto, obj, hasta) end)
    end
    local w = g_ui.createWidget('UIWidget', mapa)
    w:setPhantom(true)
    w:setFocusable(false)
    w:setImageSource(RUTA .. proy .. '_' .. direccion(desde, hasta))
    w:hide()
    vuelos[#vuelos + 1] = { w = w, desde = desde, hasta = hasta, obj = obj, impacto = impacto, ms = ms, ancho = d.ancho,
                            inicio = g_clock.millis() + retraso }
    if not ciclo then
        ciclo = cycleEvent(moverVuelos, CADA)
    end
end

-- ── Opcode ─────────────────────────────────────────────────────────────────────────────────────────────────────────
function wstMagiaOpcode(f)
    local tipo, lanz = f[1], tonumber(f[2]) or 0
    if tipo == 'MP' then
        lanzarProyectil(lanz, f[3], posicion(f[4]), posicion(f[5]), tonumber(f[6]) or 0, f[7], tonumber(f[8]) or 0,
            tonumber(f[9]) or 0)
    elseif tipo == 'MI' then
        local nombre, pos, cid = f[3], posicion(f[4]), tonumber(f[5]) or 0
        if mostrar(lanz, cid, false, (tonumber(f[6]) or 0) + msDe(nombre)) then
            luego(tonumber(f[6]) or 0, function() impactar(nombre, cid, pos) end)
        end
    elseif tipo == 'MA' then
        ponerAura(lanz, f[3], tonumber(f[4]) or 0, tonumber(f[5]) or 0)
    elseif tipo == 'MZ' then
        quitarAura((tonumber(f[4]) or 0) .. ':' .. f[3])
    elseif tipo == 'MC' then
        local pos, ms = posicion(f[4]), tonumber(f[5]) or 0
        if pos and mostrar(lanz, 0, false, ms) then
            ponerEtapas('t' .. f[4] .. f[3], g_map.getTile(pos), f[3], math.max(1, ms))
        end
    elseif tipo == 'MQ' then -- 13-nov: quita antes de tiempo un c�rculo de casilla (faroles del Velador)
        terminarEtapas('t' .. f[4] .. f[3], true)
    end
end

-- Para probar sin servidor (terminal): modules.game_attachedeffects.wstMagiaProbar('p_bola_fuego', 'i_llamarada', 4, 0)
-- dispara desde tu personaje a la casilla a (dx, dy).
function wstMagiaProbar(proy, impacto, dx, dy)
    local yo = g_game.getLocalPlayer()
    local p = yo and yo:getPosition()
    if p then
        lanzarProyectil(yo:getId(), proy, p, { x = p.x + (dx or 4), y = p.y + (dy or 0), z = p.z }, 0, impacto, 0, 0)
    end
end

local function limpiar()
    for _, v in ipairs(vuelos) do
        v.w:destroy()
    end
    vuelos = {}
    removeEvent(ciclo)
    ciclo = nil
    for k in pairs(etapas) do
        terminarEtapas(k, false)
    end
    for k, a in pairs(auras) do
        removeEvent(a.ev)
        auras[k] = nil
    end
    vivos = {}
end

connect(g_game, { onGameEnd = limpiar })

-- Montar, desmontar o cambiar de atuendo mueve el cuerpo (wst.lua coloca cada capa seg�n el displacement y la montura
-- al ponerla): las auras y estados que lleva la criatura se vuelven a poner para que sigan centrados en ella.
local function reubicar(creature, outfit, viejo)
    if not creature or not outfit or not viejo or ((outfit.mount or 0) == (viejo.mount or 0) and outfit.type == viejo.type) then
        return
    end
    local pre = creature:getId() .. ':'
    for k, a in pairs(auras) do
        if k:sub(1, #pre) == pre then
            if etapas[k] then
                removeEvent(etapas[k].evLoop) -- ya va al bucle
                etapas[k].evLoop = nil
                wstQuitar(a.cosa, a.nombre .. '_start')
                wstQuitar(a.cosa, a.nombre .. '_loop')
                wstPoner(a.cosa, a.nombre .. '_loop')
            else
                wstQuitar(a.cosa, a.nombre)
                wstPoner(a.cosa, a.nombre)
            end
        end
    end
end
connect(Creature, { onOutfitChange = reubicar })
connect(LocalPlayer, { onOutfitChange = reubicar })

-- la opción guardada (client_options la aplica al arrancar; aquí por si este módulo se recarga después)
if modules.client_options and modules.client_options.getOption then
    local ok, v = pcall(modules.client_options.getOption, 'efectosMagia')
    if ok and v ~= nil then
        wstMagiaNivel(v)
    end
end
