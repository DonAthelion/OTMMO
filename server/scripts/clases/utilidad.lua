-- Hechizos de utilidad (4-nov): Luz pequeña / Luz grande, Torbellino (magos) y Rastrear (Cazador).
-- Luz pequeña: Guardián (Antorcha), Cazador (Yesca), Gunslinger (Bengala), Bardo sin rama de magia (Nota de Luz).
-- Luz grande: Druida (Luz del Bosque), Brujo (Fuego Fatuo), Hechicero (Luz Arcana), Bardo de Disonancia o Himno.
-- Las tres luces viejas (Bengala, Nota de Luz, Luz Arcana) siguen en su archivo y llaman a Utilidad.luz.
-- Precios: maestro_precios.lua. Cliente: gamelib/spells.lua (ids 417-422). Textos al jugador sin acentos o con \ddd (cp1252).

Utilidad = Utilidad or {}
local U = Utilidad

function U.luz(p, grande, color, efecto)
	local c = Condition(CONDITION_LIGHT)
	c:setParameter(CONDITION_PARAM_LIGHT_LEVEL, grande and 9 or 6)
	c:setParameter(CONDITION_PARAM_LIGHT_COLOR, color)
	c:setParameter(CONDITION_PARAM_TICKS, (grande and 20 or 10) * 60 * 1000)
	p:addCondition(c)
	p:getPosition():sendMagicEffect(efecto)
	return true
end

-- Fuera de la isla (instancias, dungeons), en zona protegida (ciudades) o en una casa no hay Torbellino ni rastro.
local function vedado(pos)
	if Instancias and Instancias.enRegion and Instancias.enRegion(pos) then return true end
	if Hogar and Hogar.enIsla and not Hogar.enIsla(pos) then return true end
	local t = Tile(pos)
	return not t or t:hasFlag(TILESTATE_PROTECTIONZONE) or t:getHouse() ~= nil
end

local function registrar(d)
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return d.f(creature, variant)
	end
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group("support")
	for _, v in ipairs(d.voc) do
		spell:vocation(v .. ";true")
	end
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel)
	spell:mana(d.mana)
	spell:needLearn(true)
	spell:isAggressive(false) -- por defecto lo son, y en zona protegida (ciudades) no se lanzarían
	if d.nombreJugador then
		spell:hasParams(true)
		spell:hasPlayerNameParam(true)
	end
	spell:register()
end

-- Luces nuevas ---------------------------------------------------------------------------------------------------
registrar({ id = 417, nombre = "Antorcha", palabras = "antorcha", voc = { "guardian" }, nivel = 5, mana = 10, espera = 2,
	f = function(p) return U.luz(p, false, 206, CONST_ME_FIREAREA) end })
registrar({ id = 418, nombre = "Yesca", palabras = "yesca", voc = { "cazador" }, nivel = 5, mana = 10, espera = 2,
	f = function(p) return U.luz(p, false, 206, CONST_ME_HITBYFIRE) end })
registrar({ id = 419, nombre = "Luz del Bosque", palabras = "luz del bosque", voc = { "druida" }, nivel = 5, mana = 10, espera = 2,
	f = function(p) return U.luz(p, true, 30, CONST_ME_MAGIC_GREEN) end })
registrar({ id = 420, nombre = "Fuego Fatuo", palabras = "fuego fatuo", voc = { "brujo" }, nivel = 5, mana = 10, espera = 2,
	f = function(p) return U.luz(p, true, 155, CONST_ME_MORTAREA) end })

-- Torbellino (nv 15, magos): un remolino en tu casilla durante 30 s. Cualquiera que esté encima mirando a un
-- desnivel salta un piso: SUBE si delante no se pasa, encima de él está abierto y delante un piso más arriba se puede
-- pisar; BAJA si delante no hay suelo y un piso más abajo sí. Como el levitar de Tibia, pero lo usa quien pase.
local DIR = { [DIRECTION_NORTH] = { 0, -1 }, [DIRECTION_EAST] = { 1, 0 }, [DIRECTION_SOUTH] = { 0, 1 }, [DIRECTION_WEST] = { -1, 0 } }
local DURA, CADA = 30, 500
local ultimoSalto = {} -- guid -> os.mtime del último salto (no rebotar)

local function pisable(pos, pl)
	local t = Tile(pos)
	return t and t:getGround() and t:queryAdd(pl) == RETURNVALUE_NOERROR and not vedado(pos)
end

local function destino(pl, pos)
	local d = DIR[pl:getDirection()]
	if not d then return nil end
	local x, y, z = pos.x + d[1], pos.y + d[2], pos.z
	local delante = Tile(Position(x, y, z))
	-- k = 1 o 2: en los montes el borde de roca (piso z) es una casilla más ancho que el suelo de arriba (piso z-1)
	if z > 0 and not (delante and delante:getGround() and delante:queryAdd(pl) == RETURNVALUE_NOERROR) then
		local techo = Tile(Position(pos.x, pos.y, z - 1))
		if not (techo and techo:getGround()) then
			for k = 1, 2 do
				local arriba = Position(pos.x + d[1] * k, pos.y + d[2] * k, z - 1)
				if pisable(arriba, pl) then return arriba end
			end
		end
	end
	if z < 15 and not (delante and delante:getGround()) then
		for k = 1, 2 do
			local abajo = Position(pos.x + d[1] * k, pos.y + d[2] * k, z + 1)
			if pisable(abajo, pl) then return abajo end
		end
	end
	return nil
end

local function girar(x, y, z, fin, n) -- números, no Position: addEvent no copia bien las tablas con metatabla
	if os.time() >= fin then return end
	local pos = Position(x, y, z)
	if n % 2 == 0 then pos:sendMagicEffect(CONST_ME_WHIRLWIND_BLOW_WHITE) end
	local t = Tile(pos)
	for _, c in ipairs(t and t:getCreatures() or {}) do
		if c:isPlayer() and (ultimoSalto[c:getGuid()] or 0) + 2 <= os.time() then
			local a = destino(c, pos)
			if a then
				ultimoSalto[c:getGuid()] = os.time()
				c:teleportTo(a)
				a:sendMagicEffect(CONST_ME_BIGCLOUDS)
			end
		end
	end
	addEvent(girar, CADA, x, y, z, fin, n + 1)
end

registrar({ id = 421, nombre = "Torbellino", palabras = "torbellino", voc = { "hechicero", "druida", "brujo", "bardo" },
	nivel = 15, mana = 60, espera = 60,
	f = function(p)
		if p:getVocation():getId() == 12 and not (Bardo and ({ disonancia = 1, himno = 1 })[Bardo.familiaRama(p) or ""]) then
			p:sendCancelMessage("Solo los bardos de Disonancia o Himno saben tocar el Torbellino.")
			return false
		end
		local pos = p:getPosition()
		if vedado(pos) then
			p:sendCancelMessage("Aqui no se levanta el viento.")
			return false
		end
		girar(pos.x, pos.y, pos.z, os.time() + DURA, 0)
		return true
	end })

-- Rastrear (nv 12, Cazador): 6 s de huellas desde ti hacia ese jugador (solo las ves tú) y cuánto queda.
local RUMBO = { "este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste" }

local function huellas(cid, tid, n)
	local p, t = Player(cid), Player(tid)
	if not p or not t or n <= 0 then return end
	local a, b = p:getPosition(), t:getPosition()
	local dx, dy = b.x - a.x, b.y - a.y
	local dist = math.max(math.abs(dx), math.abs(dy))
	for s = 1, math.min(7, dist) do
		Position(a.x + math.floor(dx * s / dist + 0.5), a.y + math.floor(dy * s / dist + 0.5), a.z):sendMagicEffect(CONST_ME_YELLOW_RINGS, p)
	end
	addEvent(huellas, 1000, cid, tid, n - 1)
end

registrar({ id = 422, nombre = "Rastrear", palabras = "rastrear", voc = { "cazador" }, nivel = 12, mana = 30, espera = 120,
	nombreJugador = true,
	f = function(p, variant)
		local t = Player(variant:getString())
		if not t or t == p or t:getGroup():getAccess() or vedado(t:getPosition()) or vedado(p:getPosition()) then
			p:sendCancelMessage("No encuentras su rastro.")
			return false
		end
		local a, b = p:getPosition(), t:getPosition()
		local dx, dy = b.x - a.x, b.y - a.y
		local dist = math.max(math.abs(dx), math.abs(dy))
		local lejos = dist < 10 and "muy cerca" or dist < 100 and "cerca" or dist < 300 and "lejos" or "muy lejos"
		local rumbo = dist == 0 and "" or (" hacia el " .. RUMBO[math.floor(math.deg(math.atan2(dy, dx)) / 45 + 0.5) % 8 + 1])
		local piso = b.z < a.z and ", mas arriba" or b.z > a.z and ", mas abajo" or ""
		p:sendTextMessage(MESSAGE_LOOK, t:getName() .. " esta " .. lejos .. rumbo .. piso .. ".")
		huellas(p:getId(), t:getId(), 6)
		return true
	end })
