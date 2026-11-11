--[[
    Efectos del pack «WsT Game Feel VFX» (comprado; arte/wst-gamefeel en el repo, licencia en su README): subida de
    nivel, corona del líder, teletransporte, brillo de botín, marcas de misión, textos emergentes en español, marcas y
    avisos. Los genera scripts/wst_vfx.py: un PNG animado por capa en /images/game/wst/ y la lista wst_datos.lua.

    Cada capa es un efecto adjunto propio (ThingExternalTexture) con su id (los de wst_datos.lua, 300+). El cuadro se
    coloca con el anchor_tile del pack sobre la casilla (offset = anchor × 32) y la capa «back»/«ground» va en la pasada
    de debajo de la criatura y «front»/«main»/«air» en la de encima: así los anillos pasan por detrás y por delante.
    Los de una pasada se quitan solos (loop = 1 y duración); los de bucle (corona, baliza, marcas) hasta que se quiten.

    Quién los pone:
      * el servidor, en una criatura: creature:attachEffectById(id, true) por capa (server/scripts/vfx/vfx.lua, VFX.en);
        lo ven todos los que miran. Los permanentes (corona) sin «true».
      * el servidor, en una casilla: opcode extendido 190 (no hay efectos adjuntos de casilla en el protocolo):
          «C|nombre|x|y|z|ms»  pone el efecto en la casilla (ms = cuánto dura; 0 = lo que dura la animación)
          «Q|nombre|x|y|z»     lo quita
          «E|nombre|idCriatura» lo pone en una criatura solo para este jugador
      * otros módulos del cliente (misiones, crítico, objetivo): modules.game_attachedeffects.wstPoner(...)
]]

local OPCODE = 190
local RUTA = '/images/game/wst/'
if not WST_DATOS then -- datos_wst.lua va antes por orden alfabético; por si acaso
    dofile('datos_wst')
end
local POR_NOMBRE = {} -- nombre -> { datos, ids = { idCapa… } }

-- Corrimiento extra de algunas capas (px de casilla, se suman al offset: y positivo = más arriba, x negativo = más a la
-- derecha) para que lo que se lee no quede debajo del nombre y la barra de vida: OTClient los pinta en otra pasada, encima
-- de todo efecto del mapa, y no hay forma de poner un efecto adjunto por encima. Solo se mueve el cuadro, los píxeles no.
--   nivel: la capa «front» lleva el rótulo LEVEL UP (y la estela); sube entera y la «back» (anillos) sigue en los pies.
--   mision*: el «!» queda centrado encima del nombre del NPC.
-- SUBIR[nombre] = { x, y } para todas sus capas, o { capa = { x, y } } para una sola.
local SUBIR = {
    nivel = { front = { -10, 22 } },
    mision = { -18, 16 }, mision_curso = { -18, 16 }, mision_entrega = { -18, 16 },
}

for _, e in ipairs(WST_DATOS) do
    local ids = {}
    for k, capa in ipairs(e.capas) do
        local s = SUBIR[e.nombre] or {}
        s = s[capa[1]] or s
        local sx, sy = s[1] or 0, s[2] or 0
        local id = e.ids[k]
        ids[#ids + 1] = id
        AttachedEffectManager.register(id, 'WsT ' .. e.nombre .. ' ' .. capa[1], RUTA .. e.nombre .. '_' .. capa[1],
            ThingExternalTexture, {
                offset = { e.dx + sx, e.dy + sy, capa[2] },
                followOwner = true,
                drawOnUI = false,
                loop = (not e.bucle) and 1 or nil,
                duration = (not e.bucle) and (e.ms + 60) or nil,
            })
    end
    POR_NOMBRE[e.nombre] = { datos = e, ids = ids }
end

function wstDatos(nombre)
    local e = POR_NOMBRE[nombre]
    return e and e.datos
end

function wstIds(nombre)
    local e = POR_NOMBRE[nombre]
    return e and e.ids or {}
end

-- Pone el efecto `nombre` en una criatura o una casilla (cosa con attachEffect). ms: duración (bucles con fin).
function wstPoner(cosa, nombre, ms)
    local e = POR_NOMBRE[nombre]
    if not cosa or not e then
        return
    end
    for _, id in ipairs(e.ids) do
        local base = g_attachedEffects.getById(id)
        if base then
            local ef = base:clone()
            if ms and ms > 0 then
                ef:setDuration(ms)
            end
            cosa:attachEffect(ef)
        end
    end
end

function wstQuitar(cosa, nombre)
    local e = POR_NOMBRE[nombre]
    if not cosa or not e then
        return
    end
    for _, id in ipairs(e.ids) do
        while cosa:detachEffectById(id) do end
    end
end

function wstTiene(cosa, nombre)
    local e = POR_NOMBRE[nombre]
    return cosa and e and cosa:getAttachedEffectById(e.ids[1]) ~= nil
end

local function casilla(x, y, z)
    local t = g_map.getTile({ x = tonumber(x) or 0, y = tonumber(y) or 0, z = tonumber(z) or 0 })
    return t
end

local function onOpcode(protocol, opcode, buffer)
    local f = buffer:split('|')
    if f[1] == 'C' then
        wstPoner(casilla(f[3], f[4], f[5]), f[2], tonumber(f[6]) or 0)
    elseif f[1] == 'Q' then
        wstQuitar(casilla(f[3], f[4], f[5]), f[2])
    elseif f[1] == 'E' then
        wstPoner(g_map.getCreatureById(tonumber(f[3]) or 0), f[2])
    end
end

-- Para probar sin servidor (terminal): modules.game_attachedeffects.wstProbar('nivel') pone el efecto en tu personaje;
-- wstProbar('botin', 1, 0) en la casilla de al lado (dx, dy).
function wstProbar(nombre, dx, dy)
    local yo = g_game.getLocalPlayer()
    if not yo then return end
    if dx then
        local p = yo:getPosition()
        return wstPoner(g_map.getTile({ x = p.x + dx, y = p.y + (dy or 0), z = p.z }), nombre, 4000)
    end
    wstPoner(yo, nombre)
end

-- Marca de objetivo (marker_target_select) en la criatura que atacas; sale al dejar de atacarla.
local objetivo = nil
local function onAtacar(creature, anterior)
    if objetivo then
        wstQuitar(objetivo, 'objetivo')
        objetivo = nil
    end
    if creature and not creature:isLocalPlayer() then
        wstPoner(creature, 'objetivo')
        objetivo = creature
    end
end

-- Clic para andar (marker_move_click): en la casilla de destino del camino automático.
local PASO = { [North] = { 0, -1 }, [East] = { 1, 0 }, [South] = { 0, 1 }, [West] = { -1, 0 },
               [NorthEast] = { 1, -1 }, [SouthEast] = { 1, 1 }, [SouthWest] = { -1, 1 }, [NorthWest] = { -1, -1 } }
local function onAndar(jugador, pasos)
    local p = jugador and jugador:getPosition()
    if not p or not pasos or #pasos < 2 then -- un paso suelto (teclado, empujón) no lleva marca
        return
    end
    local x, y = p.x, p.y
    for _, d in ipairs(pasos) do
        local v = PASO[d]
        if v then x, y = x + v[1], y + v[2] end
    end
    wstPoner(g_map.getTile({ x = x, y = y, z = p.z }), 'destino')
end

-- Calavera (marker_skull) sobre los jugadores con calavera de PvP de Canary (blanca, roja, negra…): la misma marca para
-- todas, por encima del nombre, mientras la lleven. El icono pequeño de Tibia junto al nombre sigue saliendo.
function wstCalavera(creature, calavera)
    if not creature or not creature:isPlayer() then return end
    local tiene = wstTiene(creature, 'calavera')
    if calavera and calavera ~= SkullNone and calavera ~= 0 then
        if not tiene then wstPoner(creature, 'calavera') end
    elseif tiene then
        wstQuitar(creature, 'calavera')
    end
end

pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
connect(g_game, { onAttackingCreatureChange = onAtacar, onAutoWalk = onAndar, onGameEnd = function() objetivo = nil end })
connect(Creature, { onSkullChange = wstCalavera })
