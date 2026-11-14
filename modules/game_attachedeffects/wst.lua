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
          «M…»                  efectos de magia del Hechicero (wst_magia.lua: proyectiles, impactos, auras, círculos)
      * otros módulos del cliente (misiones, crítico, game_apuntar): modules.game_attachedeffects.wstPoner(...)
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
--   flecha: un poco más arriba a la izquierda (sigue apuntando a la casilla).
-- SUBIR[nombre] = { x, y } para todas sus capas, o { capa = { x, y } } para una sola.
local SUBIR = {
    nivel = { front = { -10, 22 } },
    mision = { -18, 16 }, mision_curso = { -18, 16 }, mision_entrega = { -18, 16 },
    flecha = { 8, 4 }, -- la flecha de la ruta en la casilla de un NPC: que su punta no toque el nombre
}

-- Registra una lista generada (WST_DATOS aquí; WST_MAGIA_DATOS en wst_magia.lua) con las imágenes en `ruta`. Las
-- entradas sin capas (proyectiles de la magia) no son efectos adjuntos: solo se guardan sus datos.
-- 14-nov (pedido del usuario): las marcas y avisos (WST_DATOS: misi�n, charla, flecha, objetivo, baliza, textos...) se ve�an
-- demasiado grandes; se dibujan al 75 %, escalados alrededor de su anclaje (centro de la casilla, o px/py) para que no se
-- muevan de sitio. Las magias (WST_MAGIA_DATOS) quedan a su tama�o.
WST_ESCALA = 0.75
local function escalar(v, f) return math.floor((v + 16) * f - 16 + 0.5) end

function wstRegistrar(lista, ruta, escala)
    escala = escala or 1
    for _, e in ipairs(lista) do
        e.escala = escala
        local ids = {}
        for k, capa in ipairs(e.capas or {}) do
            local s = SUBIR[e.nombre] or {}
            s = s[capa[1]] or s
            local sx, sy = s[1] or 0, s[2] or 0
            local id = e.ids[k]
            ids[#ids + 1] = id
            AttachedEffectManager.register(id, 'WsT ' .. e.nombre .. ' ' .. capa[1], ruta .. e.nombre .. '_' .. capa[1],
                ThingExternalTexture, {
                    offset = { escalar(e.dx + sx, escala), escalar(e.dy + sy, escala), capa[2] },
                    size = (escala ~= 1 and e.ancho) and { math.floor(e.ancho * escala), math.floor((e.alto or e.ancho) * escala) } or nil,
                    followOwner = true,
                    drawOnUI = false,
                    loop = (not e.bucle) and 1 or nil,
                    duration = (not e.bucle) and (e.ms + 60) or nil,
                })
        end
        POR_NOMBRE[e.nombre] = { datos = e, ids = ids }
    end
end
wstRegistrar(WST_DATOS, RUTA, WST_ESCALA)

function wstDatos(nombre)
    local e = POR_NOMBRE[nombre]
    return e and e.datos
end

function wstIds(nombre)
    local e = POR_NOMBRE[nombre]
    return e and e.ids or {}
end

-- Magia (13-nov, arreglo): el pivot del pack (px, py) va donde se dibuja la criatura, no a la esquina de la casilla +
-- anchor_tile. Tibia pinta el cuerpo desplazado arriba a la izquierda (displacement de su sprite, 8 px) y con
-- anchor_tile las auras de 3×3 (pivot a ¾ de casilla) quedaban abajo a la derecha del cuerpo.
-- Punto = esquina de la casilla + PIES − displacement (medido en el arnés: a pie, el escudo queda centrado en el cuerpo).
-- Montado, el cuerpo (la montura) queda más arriba a la izquierda: MONTADO más (medido en el arnés con el Escudo Arcano
-- y la montura 437; otras monturas pueden quedar algo distintas). Al montar o desmontar, wst_magia.lua recoloca las auras.
-- En una casilla, como si hubiera alguien de pie.
local PIES = { x = 24, y = 24 }
-- 13-nov (noche), medido con capturas en el arn�s (atuendo 128 mirando al sur, el mismo anillo puesto de las dos formas):
-- en la criatura el pivote cae ~6 px de arte por encima de los pies; en la casilla de la esquina, ~2 px. Los c�rculos (c_*)
-- y los impactos (i_*) tienen la capa de suelo en la casilla y las dem�s en la criatura, as� que esas otras capas quedaban
-- 4 px m�s altas que su suelo: se bajan CAPA_BAJA px. Las auras y estados (e_*) siguen igual: rodean el cuerpo.
local CAPA_BAJA = 4
local function bajar(nombre)
    local p = nombre:sub(1, 2)
    return (p == 'c_' or p == 'i_') and CAPA_BAJA or 0
end
local MONTADO = { x = 11, y = 21 }
-- Capa «ground» de la magia (suelo de círculos, campos e impactos): se pega a la casilla de la ESQUINA de arriba a la
-- izquierda de lo que ocupa (5×5: dos casillas arriba y dos a la izquierda), no a la criatura. El mapa se pinta por
-- diagonales y con la capa en la criatura un círculo de 5×5 se pintaba después de las criaturas del norte y del oeste
-- y las tapaba; desde la esquina sale antes que todas las de su área (sigue en la pasada de las criaturas, así que los
-- bordes del suelo no lo cortan y los árboles y muros sí lo tapan, como debe ser). Las auras y estados en bucle siguen
-- pegados a la criatura (la acompañan al andar).
local enEsquina = {} -- [clave de cosa:nombre] = { casilla… } donde quedó la capa de suelo (para quitarla)

local function claveCosa(cosa, nombre)
    if cosa.isCreature and cosa:isCreature() then
        return 'c' .. cosa:getId() .. ':' .. nombre
    end
    local p = cosa:getPosition()
    return ('t%d,%d,%d:%s'):format(p.x, p.y, p.z, nombre)
end

-- displacement con el que se coloca (el del atuendo; montado, más MONTADO)
local function desplazamientos(cosa)
    local dx, dy = 8, 8
    if cosa and cosa.isCreature and cosa:isCreature() then
        local o = cosa:getOutfit() or {}
        local t = o.type and o.type > 0 and g_things.getThingType(o.type, ThingCategoryCreature)
        if t then
            dx, dy = t:getDisplacementX(), t:getDisplacementY()
        end
        if o.mount and o.mount > 0 then
            dx, dy = dx + MONTADO.x, dy + MONTADO.y
        end
    end
    return dx, dy
end

-- Pone el efecto `nombre` en una criatura o una casilla (cosa con attachEffect). ms: duración (bucles con fin).
function wstPoner(cosa, nombre, ms)
    local e = POR_NOMBRE[nombre]
    if not cosa or not e then
        return
    end
    local d = e.datos
    local ox, oy
    if d.px then
        ox, oy = desplazamientos(cosa)
    end
    local esCriatura = cosa.isCreature and cosa:isCreature()
    for k, id in ipairs(e.ids) do
        local base = g_attachedEffects.getById(id)
        if base then
            local ef = base:clone()
            if ms and ms > 0 then
                ef:setDuration(ms)
            end
            local donde = cosa
            if d.px then
                local px, py = d.px * (d.escala or 1), d.py * (d.escala or 1)
                local offX, offY = px - (PIES.x - ox), py - (PIES.y + bajar(nombre) - oy)
                -- suelo: a la casilla de la esquina, salvo las auras en bucle de una criatura (la siguen al andar)
                if d.capas[k][1] == 'ground' and not (esCriatura and d.bucle and nombre:sub(1, 2) == 'e_') then
                    local p = cosa:getPosition()
                    local ax, ay = math.floor(d.dx / 32), math.floor(d.dy / 32)
                    local t = p and g_map.getTile({ x = p.x - ax, y = p.y - ay, z = p.z })
                    if t then
                        donde = t -- en el suelo: donde pisa, como alguien de pie aunque vaya montado
                        offX, offY = px - (PIES.x - 8) - ax * 32, py - (PIES.y - 8) - ay * 32
                        local c = claveCosa(cosa, nombre)
                        enEsquina[c] = enEsquina[c] or {}
                        table.insert(enEsquina[c], t)
                        if #enEsquina[c] > 8 then -- los de una pasada se quitan solos: no se guardan para siempre
                            table.remove(enEsquina[c], 1)
                        end
                    end
                end
                ef:setOffset(offX, offY)
            end
            donde:attachEffect(ef)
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
    local c = e.datos.px and claveCosa(cosa, nombre)
    if c and enEsquina[c] then
        for _, t in ipairs(enEsquina[c]) do
            for _, id in ipairs(e.ids) do
                while t:detachEffectById(id) do end
            end
        end
        enEsquina[c] = nil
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

local fijos = {} -- [nombre] = { {x, y, z}… }: efectos fijos en casillas que manda el servidor al entrar («F»)

local function onOpcode(protocol, opcode, buffer)
    local f = buffer:split('|')
    if f[1] == 'F' then
        local l = {}
        for _, q in ipairs((f[3] or ''):split(';')) do
            local c = q:split(',')
            if #c == 3 then l[#l + 1] = { x = tonumber(c[1]), y = tonumber(c[2]), z = tonumber(c[3]) } end
        end
        fijos[f[2]] = l
    elseif f[1] == 'C' then
        wstPoner(casilla(f[3], f[4], f[5]), f[2], tonumber(f[6]) or 0)
    elseif f[1] == 'Q' then
        wstQuitar(casilla(f[3], f[4], f[5]), f[2])
    elseif f[1] == 'E' then
        wstPoner(g_map.getCreatureById(tonumber(f[3]) or 0), f[2])
    elseif f[1]:sub(1, 1) == 'M' and wstMagiaOpcode then -- magia del Hechicero (MP, MI, MA, MZ, MC): wst_magia.lua
        wstMagiaOpcode(f)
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

-- La marca del objetivo (marker_target_select: «objetivo», «objetivo_jefe», «seguir») la pone game_apuntar, que lleva
-- también los aros de foco y ratón y quita el cuadrado de color de OTClient.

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
    -- 14-nov: la verde es la de grupo (no PvP): esa no lleva calavera encima, solo la marca dorada junto al nombre
    if calavera and calavera ~= SkullNone and calavera ~= 0 and calavera ~= SkullGreen then
        if not tiene then wstPoner(creature, 'calavera') end
    elseif tiene then
        wstQuitar(creature, 'calavera')
    end
end

-- Efectos en bucle que viven en casillas (fase 3, 11-nov). El cliente borra las casillas que salen de la vista, y con
-- ellas sus efectos: cada segundo se vuelven a poner en las que se ven y no lo tienen.
--   portal: fx_portal (etapa en bucle) bajo los portales que quedan: las entradas de dungeon (43691, el 1949 convertido;
--           viaje.lua) y los portales de salida y de paso que crean los scripts (1949).
--   fijos:  lo que manda el servidor en «F» (vfx/vfx.lua): la baliza (fx_waypoint_beacon) en las paradas de la Liga.
-- id → casilla del efecto respecto a la del objeto: el 43691 se dibuja una casilla arriba a la izquierda de la suya (2×2),
-- así el remolino queda debajo de su arco y no al lado; el 1949 es de una casilla
local PORTALES = { [43691] = { -1, -1 }, [1949] = { 0, 0 } }
local function revisarCasillas()
    if not g_game.isOnline() then return end
    for id, d in pairs(PORTALES) do
        for pos, _ in pairs(g_map.findItemsById(id, 30) or {}) do
            local t = g_map.getTile({ x = pos.x + d[1], y = pos.y + d[2], z = pos.z })
            if t and not wstTiene(t, 'portal') then wstPoner(t, 'portal') end
        end
    end
    local yo = g_game.getLocalPlayer()
    local p = yo and yo:getPosition()
    if not p then return end
    for nombre, l in pairs(fijos) do
        for _, q in ipairs(l) do
            if q.z == p.z and math.abs(q.x - p.x) <= 10 and math.abs(q.y - p.y) <= 8 then
                local t = g_map.getTile(q)
                if t and not wstTiene(t, nombre) then wstPoner(t, nombre) end
            end
        end
    end
end
local cicloCasillas = cycleEvent(revisarCasillas, 1000)

-- MISS / DODGE / BLOCK / IMMUNE (textos del pack, 11-nov). Canary no avisa a Lua, pero el cliente ya recibe lo que pasó:
-- Game::combatBlockHit manda el efecto de Tibia y, justo detrás, el sonido «sin daño» (NO_DAMAGE, 20) en la misma casilla;
-- un disparo fallado manda el humo (POFF) y el sonido PHYSICAL_RANGE_MISS (12). Se mira el paquete 0x83 (efecto) y el
-- siguiente: si es esa pareja, el efecto de Tibia se cambia por el texto del pack sobre quien está en la casilla (o en la
-- casilla, si el disparo cayó al lado). Si no, el paquete sigue su camino normal (devuelve false: lo lee el C++).
--   esquiva (DODGE 231) → DODGE · escudo (POFF 3) y armadura (BLOCKHIT 4) → BLOCK · inmune a tierra (GREEN_RINGS 9) y
--   a sagrado (HOLYDAMAGE 40) → IMMUNE (la inmunidad física o de fuego llega como BLOCKHIT: sale BLOCK) · POFF + fallo → MISS
-- Como mucho un texto cada TEXTO_MS por criatura o casilla: en un combate cuerpo a cuerpo se bloquea mucho.
local EF_GRAFICO, EF_SONIDO, EF_FIN = 3, 6, 0
local SONIDO_SIN_DANIO, SONIDO_FALLO = 20, 12
local POR_BLOQUEO = { [231] = 't_esquiva', [3] = 't_bloqueo', [4] = 't_bloqueo', [9] = 't_inmune', [40] = 't_inmune' }
local TEXTO_MS = 1500
local ultimo = {}

local function atras(msg, n) -- InputMessage no tiene setReadPos en Lua: la posición es de 16 bits y da la vuelta
    if n > 0 then msg:skipBytes(65536 - n) end
end

local function onEfecto(protocol, msg)
    local u16 = g_game.getFeature(GameEffectU16)
    local fuente = g_game.getFeature(GameEffectSource)
    local largo = 5 + 1 + (u16 and 2 or 1) + (fuente and 1 or 0) + 1 -- pos, tipo, id, fuente, fin
    if g_game.getProtocolVersion() < 1203 or msg:getUnreadSize() < largo + 11 then return false end
    local x, y, z = msg:getU16(), msg:getU16(), msg:getU8()
    if msg:getU8() ~= EF_GRAFICO then return false end
    local id = u16 and msg:getU16() or msg:getU8()
    if fuente then msg:getU8() end
    if msg:getU8() ~= EF_FIN then return false end
    if not (POR_BLOQUEO[id] or id == 3) then return false end
    -- el paquete siguiente: 0x83, la misma casilla, un sonido y fin
    if msg:getU8() ~= 0x83 or msg:getU16() ~= x or msg:getU16() ~= y or msg:getU8() ~= z or msg:getU8() ~= EF_SONIDO then
        return false
    end
    msg:getU8() -- fuente del sonido
    local sonido = msg:getU16()
    if msg:getU8() ~= EF_FIN then return false end
    local nombre
    if sonido == SONIDO_SIN_DANIO then
        nombre = POR_BLOQUEO[id]
    elseif sonido == SONIDO_FALLO and id == 3 then
        nombre = 't_fallo'
    end
    if not nombre then return false end
    atras(msg, 11) -- el sonido se queda para el C++ (que lo lee justo después de este paquete)
    local pos = { x = x, y = y, z = z }
    local t = g_map.getTile(pos)
    local c = t and t:getTopCreature()
    local cosa = c or t
    if cosa then
        local k = c and ('c' .. c:getId()) or (x .. ':' .. y .. ':' .. z)
        local ahora = g_clock.millis()
        if (ultimo[k] or 0) + TEXTO_MS <= ahora then
            ultimo[k] = ahora
            wstPoner(cosa, nombre)
        end
    end
    return true -- el efecto de Tibia no se pinta: lo sustituye el texto (o nada, si acaba de salir otro)
end

pcall(ProtocolGame.unregisterOpcode, 0x83)
ProtocolGame.registerOpcode(0x83, onEfecto)
-- la tabla de «ultimo» no crece sin fin: se vacía al salir
connect(g_game, { onGameEnd = function() ultimo = {} fijos = {} end })

pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
connect(g_game, { onAutoWalk = onAndar })
connect(Creature, { onSkullChange = wstCalavera })
