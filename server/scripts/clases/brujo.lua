-- Brujo (vocación 11): contrato con manifestaciones del Pozo (Biblia §3; el Pozo no es una criatura y su sitio no se revela antes del nivel 20). Daño de ceniza en el tiempo, roba vida,
-- cambia vida por maná y llama a demonios del Pozo. Diseño: vault OT-MMO/clases/brujo.md (inspirado en el brujo de WoW
-- y en el warlock de D&D, con nombres y mecánica propios).
--
-- Mecánica propia: la Reserva de Ceniza. La vida que el Brujo roba y no necesita (Beber Aliento con la vida llena) y
-- una parte del daño de sus marcas se guarda como ceniza, hasta el 30 % de su vida máxima. Tributo Gris la gasta
-- antes que la vida, el demonio se cura con ella (y pega más si está por encima de la mitad) y la Erupción del Pozo
-- (rama Brasa) la quema entera como daño. Fuera de combate se apaga poco a poco. El cliente la ve por el opcode 120
-- «R|actual|máximo» (client/otclient/modules/game_vitals).
-- Canary no carga los scripts en orden: Talentos, Lanzamiento, Mascota, Amenaza y Hogar solo se usan dentro de funciones.

Brujo = Brujo or {}
Mascota = Mascota or {}
Mascota.NOMBRES = Mascota.NOMBRES or {}

local TIZON, CARCELERO = "Tizon del Pozo", "Carcelero del Pozo"
Mascota.NOMBRES[TIZON], Mascota.NOMBRES[CARCELERO] = true, true
local OPCODE = 120

-- Reserva de Ceniza -------------------------------------------------------------------------------------------------
local reserva = {} -- [playerId] = n

function Brujo.reservaMax(p)
	return math.floor(p:getMaxHealth() * 0.3)
end

function Brujo.reserva(p)
	return reserva[p:getId()] or 0
end

local function enviar(p)
	p:sendExtendedOpcode(OPCODE, ("R|%d|%d"):format(Brujo.reserva(p), Brujo.reservaMax(p)))
end

function Brujo.sumarReserva(p, n)
	n = math.floor(n)
	if n <= 0 then
		return
	end
	reserva[p:getId()] = math.min(Brujo.reservaMax(p), Brujo.reserva(p) + n)
	enviar(p)
end

-- Gasta hasta n de la reserva; devuelve lo gastado.
function Brujo.gastarReserva(p, n)
	local g = math.min(Brujo.reserva(p), math.floor(n))
	if g > 0 then
		reserva[p:getId()] = Brujo.reserva(p) - g
		enviar(p)
	end
	return g
end

local function esBrujo(p)
	return p and p:isPlayer() and p:getVocation():getBaseId() == 11
end

local function demonioDe(p)
	for _, s in ipairs(p:getSummons()) do
		local n = s:getName()
		if n == TIZON or n == CARCELERO then
			return s
		end
	end
end
Brujo.demonioDe = demonioDe

-- Daño del demonio: crece con el nivel del amo (como el lobo) y con la Reserva alta. Lo usa amenaza.lua al golpear.
function Brujo.factorDemonio(demonio, amo)
	local n = demonio:getName()
	if n ~= TIZON and n ~= CARCELERO then
		return nil
	end
	local f = (1 + amo:getLevel() / 9) * Talentos.mult(amo, "lazo_ceniza", 0.04)
	if Brujo.reserva(amo) * 2 >= Brujo.reservaMax(amo) and Brujo.reservaMax(amo) > 0 then
		f = f * 1.25 -- alimentado
	end
	if n == CARCELERO then
		f = f * 0.8
	end
	return f
end

function Brujo.ajustarDemonio(d, p)
	local base = d:getName() == CARCELERO and (120 + p:getLevel() * 20) or (50 + p:getLevel() * 9)
	local vida = math.floor(base * Talentos.mult(p, "carne_prestada", 0.06))
	d:setMaxHealth(vida)
	d:addHealth(vida)
end

-- Daño en el tiempo propio (Marca de Ceniza, Peste Gris): cada golpe pasa por doTargetCombatHealth, así cuenta como
-- daño del Brujo (amenaza, críticos) y una parte va a la Reserva. salta = true: si muere, pasa al enemigo más cercano.
local dots = {} -- [clave «pid:mid:tipo»] = true mientras dure
function Brujo.dot(p, objetivo, tipo, golpes, valor, salta)
	local pid, mid = p:getId(), objetivo:getId()
	local clave = pid .. ":" .. mid .. ":" .. tipo
	dots[clave] = { golpes = golpes, valor = valor, salta = salta }
	local function golpe(restan)
		local pl, ob, d = Player(pid), Creature(mid), dots[clave]
		if not d then
			return
		end
		if not pl or not ob or ob:getHealth() <= 0 then
			dots[clave] = nil
			if pl and d.salta and ob == nil then
				-- el objetivo murió: la peste busca a otro a 4 casillas
				local cerca, dist = nil, 99
				for _, c in ipairs(Game.getSpectators(pl:getPosition(), false, false, 6, 6, 6, 6)) do
					if c:isMonster() and not c:getMaster() and c:getId() ~= mid then
						local dd = c:getPosition():getDistance(pl:getPosition())
						if dd < dist then
							cerca, dist = c, dd
						end
					end
				end
				if cerca then
					cerca:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
					Brujo.dot(pl, cerca, tipo, d.golpes, d.valor, false)
				end
			end
			return
		end
		local v = math.max(1, math.floor(d.valor))
		doTargetCombatHealth(pl, ob, COMBAT_DEATHDAMAGE, -v, -v, CONST_ME_SMALLCLOUDS)
		Brujo.sumarReserva(pl, v * 0.25)
		if restan > 1 then
			addEvent(golpe, 2000, restan - 1)
		else
			dots[clave] = nil
		end
	end
	addEvent(golpe, 2000, golpes)
end

local gritos = {} -- [id del Carcelero] = os.time() del último grito

-- Repaso cada 2 s: la reserva se apaga fuera de combate (5 % del máximo) y el demonio se cura con ella.
local repaso = GlobalEvent("BrujoRepaso")
function repaso.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		if esBrujo(p) then
			local d = demonioDe(p)
			if d and d:getHealth() < d:getMaxHealth() and Brujo.reserva(p) > 0 then
				local falta = d:getMaxHealth() - d:getHealth()
				local g = Brujo.gastarReserva(p, math.min(falta / 4, 3 + p:getLevel() / 2))
				d:addHealth(math.floor(g * 2 * Talentos.mult(p, "alimentar", 0.1)))
			end
			local enCombate = Hogar and Hogar.enCombate and Hogar.enCombate(p)
			if not enCombate and Brujo.reserva(p) > 0 then
				Brujo.gastarReserva(p, math.max(1, Brujo.reservaMax(p) * 0.05))
			end
			-- el Carcelero atrae a los monstruos que tiene al lado (rama Vínculo)
			if d and d:getName() == CARCELERO and Amenaza then
				local cada = 6 - 0.2 * Talentos.rango(p, "grito_carcelero")
				local t = os.time()
				gritos[d:getId()] = gritos[d:getId()] or 0
				if t - gritos[d:getId()] >= cada then
					gritos[d:getId()] = t
					for _, c in ipairs(Game.getSpectators(d:getPosition(), false, false, 1, 1, 1, 1)) do
						if c:isMonster() and not c:getMaster() then
							Amenaza.sumar(c, p, 20 + p:getLevel() * 3)
							Amenaza.reevaluar(c)
						end
					end
					d:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
				end
			end
		end
	end
	return true
end
repaso:interval(2000)
repaso:register()

local entrar = CreatureEvent("BrujoLogin")
function entrar.onLogin(player)
	if esBrujo(player) then
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				enviar(p)
			end
		end, 1500, player:getId())
	end
	return true
end
entrar:register()

local salir = CreatureEvent("BrujoLogout")
function salir.onLogout(player)
	reserva[player:getId()] = nil
	return true
end
salir:register()

-- Habilidades base -------------------------------------------------------------------------------------------------
local function base(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo)
	spell:vocation("brujo;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel or 1)
	spell:mana(d.mana)
	if d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
	end
	if d.solo then
		spell:isSelfTarget(true)
		spell:isAggressive(false)
	end
	spell:register()
end

-- 216 Saeta de Ceniza: proyectil de ceniza con carga de 1,5 s; el daño principal.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_DEATHDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 400) -- OTSP «Brasa que se hace ceniza» (arte/otsp/seleccion.json; antes CONST_ME_MORTAREA)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, 102) -- OTSP «Saeta de fuego» (arte/otsp/seleccion.json; antes CONST_ANI_DEATH)
	function onGetFormulaValuesSaeta(player, level, maglevel) -- talento: Saeta Ardiente
		local m = Talentos.mult(player, "saeta_ardiente", 0.03)
		return -(18 + level * 3) * m, -(28 + level * 4) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesSaeta")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return combat:execute(creature, variant)
		end
		local id = variant:getNumber()
		local carga = 1500 - 100 * Talentos.rango(player, "mano_presta")
		return Lanzamiento.iniciar(player, 216, 15, "Saeta de Ceniza", carga, function(p)
			if Creature(id) then
				combat:execute(p, Variant(id))
			end
		end)
	end
	base(spell, { nombre = "Saeta de Ceniza", palabras = "saeta de ceniza", grupo = "attack", id = 216, espera = 2, mana = 15, alcance = 5 })
end

-- 217 Marca de Ceniza: daño en el tiempo, 6 golpes cada 2 s; un cuarto va a la Reserva.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		local ob = player and Creature(variant:getNumber())
		if not ob then
			return false
		end
		local v = (3 + player:getLevel() * 0.6) * Talentos.mult(player, "ceniza_densa", 0.03)
		Brujo.dot(player, ob, "marca", 6 + Talentos.rango(player, "raices_pozo"), v, false)
		ob:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
		player:getPosition():sendDistanceEffect(ob:getPosition(), CONST_ANI_DEATH)
		return true
	end
	base(spell, { nombre = "Marca de Ceniza", palabras = "marca de ceniza", grupo = "attack", id = 217, espera = 6, mana = 20, alcance = 5 })
end

-- 218 Beber Aliento: canalizada 3 s, 3 golpes; se cura la mitad de lo que hace. Con la vida llena, va a la Reserva.
do
	local function sorbo(p, ob)
		local l = p:getLevel()
		local v = math.random(math.floor(6 + l * 1.2), math.floor(10 + l * 1.6))
		local antes = ob:getHealth()
		doTargetCombatHealth(p, ob, COMBAT_DEATHDAMAGE, -v, -v, CONST_ME_DRAWBLOOD)
		local hecho = math.max(0, antes - ob:getHealth())
		local cura = math.floor(hecho * 0.5 * Talentos.mult(p, "hambre_lenta", 0.06))
		local falta = p:getMaxHealth() - p:getHealth()
		if cura > 0 then
			p:addHealth(math.min(cura, falta))
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
			Brujo.sumarReserva(p, cura - math.min(cura, falta))
		end
		p:getPosition():sendDistanceEffect(ob:getPosition(), CONST_ANI_SUDDENDEATH)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		local id = variant:getNumber()
		if not player or not Creature(id) then
			return false
		end
		local pid = player:getId()
		for _, ms in ipairs({ 1000, 2000 }) do
			addEvent(function()
				local p, ob = Player(pid), Creature(id)
				if p and ob and Lanzamiento.cargando(p) and ob:getHealth() > 0 then
					sorbo(p, ob)
				end
			end, ms)
		end
		return Lanzamiento.iniciar(player, 218, 20, "Beber Aliento", 3000, function(p)
			local ob = Creature(id)
			if ob and ob:getHealth() > 0 then
				sorbo(p, ob)
			end
		end)
	end
	base(spell, { nombre = "Beber Aliento", palabras = "beber aliento", grupo = "attack", id = 218, espera = 8, mana = 20, alcance = 4 })
end

-- 219 Tributo Gris: entrega el 10 % de la vida (de la Reserva si alcanza) y recibe el 15 % del maná. No mata.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		if p:getMana() >= p:getMaxMana() then
			p:sendCancelMessage(Cine.limpio("Tu maná ya está lleno."))
			return false
		end
		local coste = math.floor(p:getMaxHealth() * 0.10)
		local deReserva = Brujo.gastarReserva(p, coste)
		local deVida = coste - deReserva
		if deVida > 0 and p:getHealth() <= deVida then
			p:sendCancelMessage(Cine.limpio("No te queda vida para el tributo."))
			Brujo.sumarReserva(p, deReserva)
			return false
		end
		if deVida > 0 then
			p:addHealth(-deVida)
		end
		p:addMana(math.floor(p:getMaxMana() * 0.15))
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end
	base(spell, { nombre = "Tributo Gris", palabras = "tributo gris", grupo = "support", id = 219, espera = 15, mana = 0, solo = true })
end

-- Invocar un demonio (uno solo: el nuevo sustituye al anterior). Lo usan el Tizón (base) y el Carcelero (Vínculo).
local function invocar(p, nombre)
	local d = demonioDe(p)
	if d and d:getName() == nombre then
		d:addHealth(math.floor(d:getMaxHealth() * 0.4))
		if d:getPosition():getDistance(p:getPosition()) > 2 then
			d:teleportTo(p:getPosition(), true)
		end
		d:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end
	local tile = Tile(p:getPosition())
	if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
		p:sendCancelMessage(Cine.limpio("El Pozo no responde en una zona protegida: llámalo fuera."))
		return false
	end
	if d then
		d:getPosition():sendMagicEffect(CONST_ME_POFF)
		d:remove()
	end
	d = Game.createMonster(nombre, p:getPosition(), true, false, p)
	if not d then
		p:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
		return false
	end
	Brujo.ajustarDemonio(d, p)
	if Mascota.aplicar then
		Mascota.aplicar(p, d)
	end
	d:changeSpeed(math.max(p:getSpeed() - d:getBaseSpeed(), 0))
	d:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
	return true
end
Brujo.invocar = invocar

-- 220 Llamar al Tizón: diablillo de brasa que lanza ascuas a lo que atacas.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		return p and invocar(p, TIZON) or false
	end
	base(spell, { nombre = "Llamar al Tiz\243n", palabras = "llamar al tizon", grupo = "support", id = 220, espera = 20, mana = 40, solo = true })
end

-- 221 Visión del Pozo: el objetivo ve lo que hay bajo el faro y huye 4 s. No funciona en jefes ni élites.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local ob = p and Creature(variant:getNumber())
		if not ob or not ob:isMonster() then
			return false
		end
		local t = ob:getType()
		if ob:getMaxHealth() >= 800 or (t and t:isRewardBoss()) then
			p:sendCancelMessage(Cine.limpio("No tiene miedo de nada."))
			return false
		end
		-- Canary no tiene miedo para monstruos: 8 pasos de 0,5 s alejándose del Brujo, sin objetivo ni a quién seguir
		-- (si no, la persecución lo devuelve al instante). Si no puede moverse, se queda quieto.
		local pid, mid = p:getId(), ob:getId()
		local function huir(n)
			local pl, m = Player(pid), Monster(mid)
			if not pl or not m or n <= 0 then
				return
			end
			m:setTarget(nil)
			m:setFollowCreature(nil)
			local a, b = m:getPosition(), pl:getPosition()
			local sx = a.x > b.x and 1 or a.x < b.x and -1 or 0
			local sy = a.y > b.y and 1 or a.y < b.y and -1 or 0
			-- el paso que más aleja primero, con las reglas normales de movimiento (flags 0: ni muros ni PZ)
			for _, d in ipairs({ { sx, sy }, { sx, 0 }, { 0, sy }, { sx ~= 0 and sx or 1, sy ~= 0 and sy or 1 } }) do
				if d[1] ~= 0 or d[2] ~= 0 then
					local t = Tile(Position(a.x + d[1], a.y + d[2], a.z))
					if t and not t:hasFlag(TILESTATE_PROTECTIONZONE) and m:move(t, 0) == RETURNVALUE_NOERROR then
						break
					end
				end
			end
			if n % 2 == 0 then
				m:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
			end
			addEvent(huir, 500, n - 1)
		end
		huir(8)
		return true
	end
	base(spell, { nombre = "Visi\243n del Pozo", palabras = "vision del pozo", grupo = "support", id = 221, espera = 20, mana = 25, alcance = 4 })
end

-- Firmas de las ramas (needLearn; se aprenden al elegir la rama en talentos.lua; nombres = datos.lua) -----------------
local function deRama(p, espec)
	if Talentos.espec(p) ~= espec then
		p:sendCancelMessage("No conoces esa habilidad.")
		return false
	end
	return true
end

local function firma(spell, d)
	base(spell, d)
end

-- 213 Marchitez · Peste Gris: daño en el tiempo que salta al morir el objetivo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local ob = p and Creature(variant:getNumber())
		if not ob or not deRama(p, "marchitez") then
			return false
		end
		local v = (4 + p:getLevel() * 0.5) * Talentos.mult(p, "sed_gris", 0.05)
		Brujo.dot(p, ob, "peste", 6 + Talentos.rango(p, "raices_pozo"), v, true)
		ob:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
		return true
	end
	spell:needLearn(true)
	firma(spell, { nombre = "Peste Gris", palabras = "peste gris", grupo = "attack", id = 213, espera = 8, mana = 25, alcance = 5, nivel = 10 })
end

-- 214 Vínculo · Llamar al Carcelero: demonio que aguanta y atrae enemigos; sustituye al Tizón. Carga de 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "vinculo") then
			return false
		end
		return Lanzamiento.iniciar(p, 214, 50, "Llamar al Carcelero", 2000, function(pl)
			invocar(pl, CARCELERO)
		end)
	end
	spell:needLearn(true)
	firma(spell, { nombre = "Llamar al Carcelero", palabras = "llamar al carcelero", grupo = "support", id = 214, espera = 30, mana = 50, solo = true, nivel = 10 })
end

-- 215 Brasa · Erupción del Pozo: estalla el suelo 3×3 bajo el objetivo; gasta la Reserva entera (+1 de daño por punto).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_FIREDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 401) -- OTSP «Llamarada» (arte/otsp/seleccion.json; antes CONST_ME_FIREAREA)
	combat:setArea(createCombatArea(AREA_SQUARE1X1))
	local extra = {} -- [playerId] = reserva gastada en este lanzamiento
	function onGetFormulaValuesErupcion(player, level, maglevel)
		local m = Talentos.mult(player, "brasa_viva", 0.05)
		local e = extra[player:getId()] or 0
		return -((20 + level * 3) * m + e), -((32 + level * 4) * m + e)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesErupcion")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local id = variant:getNumber()
		if not p or not Creature(id) or not deRama(p, "brasa") then
			return false
		end
		return Lanzamiento.iniciar(p, 215, 35, "Erupci\243n del Pozo", 1500, function(pl)
			local ob = Creature(id)
			if not ob then
				return
			end
			extra[pl:getId()] = Brujo.gastarReserva(pl, Brujo.reserva(pl))
			combat:execute(pl, Variant(ob:getPosition()))
			extra[pl:getId()] = nil
		end)
	end
	spell:needLearn(true)
	firma(spell, { nombre = "Erupci\243n del Pozo", palabras = "erupcion del pozo", grupo = "attack", id = 215, espera = 10, mana = 35, alcance = 5, nivel = 10 })
end

-- Demonios ---------------------------------------------------------------------------------------------------------
local function demonio(nombre, desc, look, ataques, defensa, distancia, voz)
	local mType = Game.createMonsterType(nombre)
	mType:register({
		description = desc, experience = 0, outfit = { lookType = look }, health = 100, maxHealth = 100,
		race = "fire", corpse = 0, speed = 110, manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = true, attackable = true, hostile = true, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = false, canPushCreatures = false,
			staticAttackChance = 90, targetDistance = distancia, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = true, canWalkOnFire = true, canWalkOnPoison = true,
		},
		light = { level = 2, color = 206 },
		voices = { interval = 8000, chance = 8, { text = voz, yell = false } },
		loot = {}, attacks = ataques, defenses = defensa, elements = {}, immunities = {}, events = {},
	})
end

demonio(TIZON, "un tizon del pozo", 2010, -- arte propio (arte/criaturas/tizon)
	{ { name = "combat", interval = 2000, chance = 100, type = COMBAT_FIREDAMAGE, minDamage = -5, maxDamage = -13, range = 5,
		shootEffect = CONST_ANI_FIRE, effect = CONST_ME_HITBYFIRE, target = true } },
	{ defense = 4, armor = 4 }, 3, "Ceniza... ceniza...")
demonio(CARCELERO, "el carcelero del pozo", 2011, -- arte propio (arte/criaturas/carcelero)
	{ { name = "melee", interval = 2000, chance = 100, minDamage = -6, maxDamage = -16 } },
	{ defense = 18, armor = 16 }, 1, "Nadie sale del Pozo.")
