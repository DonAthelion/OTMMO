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

local TIZON, CARCELERO, SIERVO = "Tizon del Pozo", "Carcelero del Pozo", "Siervo del Pozo" -- Siervo: Segundo Siervo (Vínculo)
Mascota.NOMBRES[TIZON], Mascota.NOMBRES[CARCELERO], Mascota.NOMBRES[SIERVO] = true, true, true
local OPCODE = 120

-- Reserva de Ceniza -------------------------------------------------------------------------------------------------
local reserva = {} -- [playerId] = n

function Brujo.reservaMax(p) -- Pozo Abierto (Brasa, fila 6): guarda un 4-20 % más
	return math.floor(p:getMaxHealth() * 0.3 * Talentos.mult(p, "pozo_abierto", 0.04))
end

function Brujo.esCarcelero(n)
	return n == CARCELERO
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
	if n ~= TIZON and n ~= CARCELERO and n ~= SIERVO then
		return nil
	end
	local f = (1 + amo:getLevel() / 9) * Talentos.mult(amo, "lazo_ceniza", 0.04)
	if Magia and Magia.conBono(amo, "furia_siervo") then
		f = f * 2 -- Furia del Siervo
	end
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
-- crece (Agonía): cada golpe vale «crece» veces el anterior. restan = golpes que faltan (Podredumbre los hace de golpe).
local dots = {} -- [clave «pid:mid:tipo»] = { golpes, restan, valor, salta, crece, pid, mid } mientras dure
Brujo.dots = dots

-- ¿Lleva m tu Marca de Ceniza (Marca o Plaga)? Tierra Muerta y Cosecha (talentos/efectos.lua).
function Brujo.marcado(p, m)
	return dots[p:getId() .. ":" .. m:getId() .. ":marca"] ~= nil
end
function Brujo.dot(p, objetivo, tipo, golpes, valor, salta, crece)
	local pid, mid = p:getId(), objetivo:getId()
	local clave = pid .. ":" .. mid .. ":" .. tipo
	dots[clave] = { golpes = golpes, restan = golpes, valor = valor, salta = salta, crece = crece, pid = pid, mid = mid }
	local function golpe(restan)
		local pl, ob, d = Player(pid), Creature(mid), dots[clave]
		if not d then
			return
		end
		if not pl or not ob or ob:getHealth() <= 0 then
			dots[clave] = nil
			if pl and d.salta and ob == nil then
				-- el objetivo murió: la peste busca al enemigo más cercano a 4 casillas (getSpectators devolvía monstruos
				-- más lejos del radio pedido: Control.enemigos filtra la distancia a mano)
				-- Contagio Gris (Marchitez, fila 5): la Peste Gris salta a 1-5 enemigos más
				local n = 1 + (tipo == "peste" and Talentos.rango(pl, "contagio_gris") or 0)
				for i, cerca in ipairs(Control.enemigos(pl:getPosition(), 4, { [mid] = true })) do
					if i > n then
						break
					end
					cerca:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
					Brujo.dot(pl, cerca, tipo, d.golpes, d.valor, tipo == "contagio") -- Ceniza Contagiosa sigue saltando
				end
			end
			return
		end
		local v = math.max(1, math.floor(d.valor))
		Talentos.conCritico(pl, Talentos.rango(pl, "pudricion"), function() -- Pudrición (fila 3): crítico en el tiempo
			doTargetCombatHealth(pl, ob, COMBAT_DEATHDAMAGE, -v, -v, CONST_ME_SMALLCLOUDS)
		end)
		Brujo.sumarReserva(pl, v * 0.25)
		d.restan = restan - 1
		if d.crece then
			d.valor = d.valor * d.crece
		end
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
					for _, c in ipairs(Control.enemigos(d:getPosition(), 1)) do -- solo los de al lado (filtra la distancia)
						Amenaza.sumar(c, p, 20 + p:getLevel() * 3)
						Amenaza.reevaluar(c)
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
		if Maestro and Maestro.mejora(player, "Saeta de Ceniza") then
			return Brujo.granSaeta(player, variant, true) -- ya sabe Gran Saeta de Ceniza (al final del archivo)
		end
		local id = variant:getNumber()
		local carga = 1500 - 100 * Talentos.rango(player, "mano_presta")
		Talentos.devolverMana(player, 15 * 0.04 * Talentos.rango(player, "combustible_gris")) -- Combustible Gris (fila 4)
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
		Talentos.devolverMana(player, 20 * 0.04 * Talentos.rango(player, "aliento_hondo")) -- Aliento Hondo (fila 4)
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
		local ph = Talentos.rango(p, "pacto_hondo") -- Pacto Hondo (Vínculo, fila 3): también cura a tu invocación
		local d = ph > 0 and demonioDe(p)
		if d then
			d:addHealth(math.floor(d:getMaxHealth() * 0.10 * ph))
			d:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		end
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
			if invocar(pl, CARCELERO) then
				Brujo.legion(pl)
			end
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
			local centro = ob:getPosition()
			combat:execute(pl, Variant(centro))
			extra[pl:getId()] = nil
			local av = Talentos.rango(pl, "ascuas_vivas") -- Ascuas Vivas (fila 5): el suelo arde 1-5 s
			if av > 0 then
				local pid, l = pl:getId(), pl:getLevel()
				Magia.repetir(av, 1000, function()
					local q = Player(pid)
					if not q then return false end
					Magia.pintar(centro, 1, CONST_ME_HITBYFIRE)
					Magia.area(q, centro, 1, COMBAT_FIREDAMAGE, 8 + l, 8 + l, CONST_ME_NONE)
				end)
			end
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
demonio(SIERVO, "un siervo del pozo", 2010, -- Segundo Siervo (Vínculo): un Tizón más, 60 s
	{ { name = "combat", interval = 2000, chance = 100, type = COMBAT_FIREDAMAGE, minDamage = -5, maxDamage = -13, range = 5,
		shootEffect = CONST_ANI_FIRE, effect = CONST_ME_HITBYFIRE, target = true } },
	{ defense = 4, armor = 4 }, 3, "Ceniza... ceniza...")

-- Legión (Vínculo, fila 5): al llamar al Carcelero aparecen 1/1/2/2/3 Siervos menores 15 s.
function Brujo.legion(p)
	local n = ({ 1, 1, 2, 2, 3 })[Talentos.rango(p, "legion")] or 0
	for _ = 1, n do
		local d = Game.createMonster(SIERVO, p:getPosition(), true, false, p)
		if d then
			Brujo.ajustarDemonio(d, p)
			d:setMaxHealth(math.floor(d:getMaxHealth() / 2))
			d:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			local sid = d:getId()
			addEvent(function()
				local s2 = Creature(sid)
				if s2 then
					s2:getPosition():sendMagicEffect(CONST_ME_POFF)
					s2:remove()
				end
			end, 15000)
		end
	end
end

-- Hechizos de clase de nivel 15-100 (tanda 2 del 23-oct; diseño: vault OT-MMO/clases/hechizos-por-nivel.md):
-- maldiciones, daño en el tiempo e invocaciones. Se aprenden con el maestro de clase (needLearn; precios en
-- maestro_precios.lua). Ids 260-270 y Zancada del Pozo 290 (clases/prisa.lua); ramas 309-317 (más abajo).
-- Cliente: gamelib/spells.lua. Piezas en clases/magia.lua y clases/control.lua.

local function regB(spell, d)
	spell:needLearn(true)
	if not d.nivel then
		d.nivel = Talentos and Talentos.NIVEL_ESPEC or 10
	end
	base(spell, d)
end

local function ob(variant)
	return Magia.objetivo(variant)
end

-- 260 Maldición de Debilidad (nv 15): el objetivo hace un 20 % menos de daño durante 10 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		Magia.debilitar(t, 10000, 0.8)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_DEATH)
		t:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
		return true
	end
	regB(spell, { nombre = "Maldici\243n de Debilidad", palabras = "maldicion de debilidad", grupo = "support", id = 260, nivel = 15, espera = 15, mana = 20, alcance = 5 })
end

-- 261 Miedo (nv 20 ✦): el objetivo huye 4 s (8 pasos alejándose de ti). No en jefes.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		if Control.esJefe(t) then
			creature:sendCancelMessage(Cine.limpio("No tiene miedo de nada."))
			return false
		end
		Control.huir(t, creature:getPosition(), 8)
		t:getPosition():sendMagicEffect(CONST_ME_SOUND_PURPLE)
		return true
	end
	regB(spell, { nombre = "Miedo", palabras = "miedo", grupo = "support", id = 261, nivel = 20, espera = 25, mana = 25, alcance = 5 })
end

-- 262 Ceniza Contagiosa (nv 25): una Marca de Ceniza que, al morir el objetivo, salta al enemigo más cercano (y sigue).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local v = (3 + creature:getLevel() * 0.6) * Talentos.mult(creature, "ceniza_densa", 0.03)
		Brujo.dot(creature, t, "contagio", 6 + Talentos.rango(creature, "raices_pozo"), v, true)
		t:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
		return true
	end
	regB(spell, { nombre = "Ceniza Contagiosa", palabras = "ceniza contagiosa", grupo = "attack", id = 262, nivel = 25, espera = 12, mana = 30, alcance = 5 })
end

-- 263 Gran Saeta de Ceniza (nv 30): reemplaza a Saeta de Ceniza (más daño, misma carga). La palabra vieja lanzada por
-- quien sabe esta hace lo mismo y comparten espera (maestro.lua).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_DEATHDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 400)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, 102)
	function onGetFormulaValuesGranSaeta(player, level, maglevel)
		local m = Talentos.mult(player, "saeta_ardiente", 0.03)
		return -(30 + level * 4.2) * m, -(45 + level * 5.5) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGranSaeta")

	function Brujo.granSaeta(player, variant, desdeViejo)
		if desdeViejo and player:getMana() < 22 then
			player:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		local id = variant:getNumber()
		local carga = 1500 - 100 * Talentos.rango(player, "mano_presta")
		if desdeViejo then
			Control.cobrarMana(player, 7) -- la vieja cuesta 15; la Gran, 22
		end
		Talentos.devolverMana(player, 22 * 0.04 * Talentos.rango(player, "combustible_gris")) -- Combustible Gris
		Control.espera(player, 216, 2000)
		Control.espera(player, 263, 2000)
		return Lanzamiento.iniciar(player, desdeViejo and 216 or 263, 22, "Gran Saeta de Ceniza", carga, function(p)
			if Creature(id) then
				combat:execute(p, Variant(id))
			end
		end)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return combat:execute(creature, variant)
		end
		return Brujo.granSaeta(p, variant, false)
	end
	regB(spell, { nombre = "Gran Saeta de Ceniza", palabras = "gran saeta de ceniza", grupo = "attack", id = 263, nivel = 30, espera = 2, mana = 22, alcance = 5 })
end

-- 264 Pacto de Sangre (nv 40 ✦): entregas el 15 % de tu vida (no mata) y haces un 30 % más de daño durante 10 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local coste = math.floor(creature:getMaxHealth() * 0.15)
		if creature:getHealth() <= coste then
			creature:sendCancelMessage(Cine.limpio("No te queda vida para el pacto."))
			return false
		end
		creature:addHealth(-coste)
		Magia.bono(creature, "pacto", 10000, 1.3)
		creature:getPosition():sendMagicEffect(CONST_ME_DRAWBLOOD)
		return true
	end
	regB(spell, { nombre = "Pacto de Sangre", palabras = "pacto de sangre", grupo = "support", id = 264, nivel = 40, espera = 60, mana = 0, solo = true })
end

-- 265 Maldición de Lentitud (nv 50): el objetivo y los enemigos a 2 casillas de él, 8 s: andan un 30 % más despacio y
-- (al atacar más despacio) hacen un 30 % menos de daño. Canary no deja cambiar el ritmo de ataque de un monstruo: se
-- traduce en daño.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		for _, m in ipairs(Control.enemigos(t:getPosition(), 2)) do
			Control.lento(m, 8000, 0.3)
			Magia.debilitar(m, 8000, 0.7)
			m:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
		end
		return true
	end
	regB(spell, { nombre = "Maldici\243n de Lentitud", palabras = "maldicion de lentitud", grupo = "support", id = 265, nivel = 50, espera = 20, mana = 35, alcance = 5 })
end

-- 266 Puerta del Pozo (nv 60 ✦): la primera vez marca el sitio (5 min); la segunda, fuera de combate, te lleva a ti y a
-- los aliados a 2 casillas de vuelta a la marca. No en dungeons. La espera de 5 min corre solo tras el viaje.
local puertas = {} -- [playerId] = { pos, hasta (s) }
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pos = creature:getPosition()
		if Instancias and Instancias.enRegion and Instancias.enRegion(pos) then
			creature:sendCancelMessage(Cine.limpio("El Pozo no abre puertas aquí dentro."))
			return false
		end
		local m = puertas[creature:getId()]
		if not m or os.time() > m.hasta then
			puertas[creature:getId()] = { pos = pos, hasta = os.time() + 300 }
			pos:sendMagicEffect(CONST_ME_MORTAREA)
			creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Marcas este sitio. Vuelve a abrir la Puerta del Pozo para regresar (5 min).")
			Control.espera(creature, 266, 2000)
			return true
		end
		if Hogar and Hogar.enCombate and Hogar.enCombate(creature) then
			creature:sendCancelMessage(Cine.limpio("No puedes abrir la Puerta en pleno combate."))
			Control.espera(creature, 266, 1000)
			return false
		end
		puertas[creature:getId()] = nil
		for _, a in ipairs(Magia.aliados(pos, 2)) do
			a:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			a:teleportTo(m.pos, false)
		end
		m.pos:sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end
	regB(spell, { nombre = "Puerta del Pozo", palabras = "puerta del pozo", grupo = "support", id = 266, nivel = 60, espera = 300, mana = 50, solo = true })
end

-- 267 Alma Encadenada (nv 70): une al objetivo con el enemigo más cercano a él (4 casillas) 10 s: la mitad del daño que
-- le hagas a uno lo recibe también el otro.
local almas = {} -- [monsterId] = { otro, hasta, de (playerId) }
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		local otro = Control.enemigos(t:getPosition(), 4, { [t:getId()] = true })[1]
		if not otro then
			creature:sendCancelMessage("No hay otro enemigo cerca al que encadenarlo.")
			return false
		end
		local hasta = systemTime() + 10000
		almas[t:getId()] = { otro = otro:getId(), hasta = hasta }
		almas[otro:getId()] = { otro = t:getId(), hasta = hasta }
		t:registerEvent("BrujoAlma")
		otro:registerEvent("BrujoAlma")
		t:getPosition():sendDistanceEffect(otro:getPosition(), CONST_ANI_DEATH)
		return true
	end
	regB(spell, { nombre = "Alma Encadenada", palabras = "alma encadenada", grupo = "attack", id = 267, nivel = 70, espera = 30, mana = 40, alcance = 5 })

	local pasando = false
	local ev = CreatureEvent("BrujoAlma")
	function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local a = almas[creature:getId()]
		if pasando or not a or ptipo == COMBAT_HEALING or not attacker or not attacker:isPlayer() then
			return primary, ptipo, secondary, stipo
		end
		if systemTime() > a.hasta then
			almas[creature:getId()] = nil
			return primary, ptipo, secondary, stipo
		end
		local otro = Creature(a.otro)
		local v = math.floor(-(primary + secondary) / 2)
		if otro and otro:getHealth() > 0 and v > 0 then
			pasando = true
			doTargetCombatHealth(attacker, otro, COMBAT_DEATHDAMAGE, -v, -v, CONST_ME_SMALLCLOUDS)
			pasando = false
		end
		return primary, ptipo, secondary, stipo
	end
	ev:register()
end

-- 268 Lluvia de Ceniza (nv 80): 5×5 sobre el objetivo durante 6 s: 8 + 1 por nivel de muerte por segundo a los enemigos.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local pid, centro, l = creature:getId(), t:getPosition(), creature:getLevel()
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 2, CONST_ME_SMALLCLOUDS)
			local n = Magia.area(p, centro, 2, COMBAT_DEATHDAMAGE, 8 + l, 8 + l, CONST_ME_NONE)
			Brujo.sumarReserva(p, n * (8 + l) * 0.1)
		end, true)
		return true
	end
	regB(spell, { nombre = "Lluvia de Ceniza", palabras = "lluvia de ceniza", grupo = "attack", id = 268, nivel = 80, espera = 25, mana = 70, alcance = 6 })
end

-- 269 Drenaje Total (nv 90): roba 20 + 2 por nivel a 30 + 3 por nivel a cada enemigo a 3 casillas y te cura la mitad de
-- lo que hace (lo que sobra va a la Reserva).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local l, hecho = creature:getLevel(), 0
		for _, m in ipairs(Control.enemigos(creature:getPosition(), 3)) do
			local antes = m:getHealth()
			doTargetCombatHealth(creature, m, COMBAT_DEATHDAMAGE, -(20 + 2 * l), -(30 + 3 * l), CONST_ME_DRAWBLOOD)
			hecho = hecho + math.max(0, antes - m:getHealth())
			m:getPosition():sendDistanceEffect(creature:getPosition(), CONST_ANI_SUDDENDEATH)
		end
		if hecho == 0 then
			creature:sendCancelMessage("No hay enemigos cerca.")
			return true
		end
		local cura = math.floor(hecho / 2)
		local falta = creature:getMaxHealth() - creature:getHealth()
		creature:addHealth(math.min(cura, falta))
		Brujo.sumarReserva(creature, cura - math.min(cura, falta))
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end
	regB(spell, { nombre = "Drenaje Total", palabras = "drenaje total", grupo = "attack", id = 269, nivel = 90, espera = 45, mana = 60, solo = true })
end

-- 270 Despertar del Pozo (nv 100 ✦): 15 s transformado: el maná que gastas vuelve y lo paga tu vida (nunca baja de 1) y
-- haces un 20 % más de daño.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pid, mana = creature:getId(), creature:getMana()
		Magia.bono(creature, "despertar", 15000, 1.2)
		creature:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Despiertas al Pozo: 15 s en los que tus hechizos cuestan vida.")
		Magia.repetir(75, 200, function()
			local p = Player(pid)
			if not p or not Magia.conBono(p, "despertar") then
				return false
			end
			local gastado = mana - p:getMana()
			if gastado > 0 then
				local paga = math.min(gastado, p:getHealth() - 1)
				p:addMana(paga)
				p:addHealth(-paga)
			end
			mana = p:getMana()
		end)
		return true
	end
	regB(spell, { nombre = "Despertar del Pozo", palabras = "despertar del pozo", grupo = "support", id = 270, nivel = 100, espera = 180, mana = 0, solo = true })
end

-- Ramas (activas del árbol, filas 4/5/7 = los «30/50/70» del diseño; se aprenden al poner el punto: ramas_nuevas.lua) --
Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for id, nombre in pairs({ agonia = "Agon\237a", plaga = "Plaga", podredumbre = "Podredumbre", sacrificio_siervo = "Sacrificio del Siervo",
	segundo_siervo = "Segundo Siervo", furia_siervo = "Furia del Siervo", lengua_brasa = "Lengua de Brasa",
	suelo_ardiente = "Suelo Ardiente", estallido_brasa = "Estallido de Brasa" }) do
	Talentos.ACTIVAS[id] = nombre
end

-- Marchitez · 309 Agonía: 6 golpes de muerte, uno cada 2 s, que crecen un tercio cada vez (el primero 3 + 1 cada 2 niveles).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		Brujo.dot(creature, t, "agonia", 6, 3 + creature:getLevel() / 2, false, 4 / 3)
		t:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
		return true
	end
	regB(spell, { nombre = "Agon\237a", palabras = "agonia", grupo = "attack", id = 309, espera = 12, mana = 30, alcance = 5 })
end

-- Marchitez · 310 Plaga: Marca de Ceniza (6 golpes) al objetivo y a todos los enemigos a 2 casillas de él.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local v = (3 + creature:getLevel() * 0.6) * Talentos.mult(creature, "ceniza_densa", 0.03)
		for _, m in ipairs(Control.enemigos(t:getPosition(), 2)) do
			Brujo.dot(creature, m, "marca", 6 + Talentos.rango(creature, "raices_pozo"), v, false)
			m:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
		end
		return true
	end
	regB(spell, { nombre = "Plaga", palabras = "plaga", grupo = "attack", id = 310, espera = 20, mana = 40, alcance = 5 })
end

-- Marchitez · 311 Podredumbre: carga 1,5 s; tus daños en el tiempo sobre enemigos a 6 casillas hacen ya lo que les
-- queda, un 50 % más, y se acaban.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		return Lanzamiento.iniciar(p, 311, 60, "Podredumbre", 1500, function(pl)
			local pos, n = pl:getPosition(), 0
			for clave, d in pairs(dots) do
				local m = d.pid == pl:getId() and Creature(d.mid)
				if m and m:getHealth() > 0 and m:getPosition().z == pos.z and m:getPosition():getDistance(pos) <= 6 and (d.restan or 0) > 0 then
					local total, v = 0, d.valor
					for _ = 1, d.restan do
						total = total + v
						v = v * (d.crece or 1)
					end
					dots[clave] = nil
					local x = math.floor(total * 1.5)
					doTargetCombatHealth(pl, m, COMBAT_DEATHDAMAGE, -x, -x, CONST_ME_MORTAREA)
					n = n + 1
				end
			end
			logger.info("[Brujo] Podredumbre de {}: {} danos en el tiempo detonados", pl:getName(), n)
		end)
	end
	regB(spell, { nombre = "Podredumbre", palabras = "podredumbre", grupo = "attack", id = 311, espera = 90, mana = 60, solo = true })
end

-- Vínculo · 312 Sacrificio del Siervo: quita tu demonio; su vida restante va a la Reserva y la mitad a tu maná.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local d = demonioDe(creature)
		if not d then
			creature:sendCancelMessage("No tienes ning\250n demonio que sacrificar.")
			return false
		end
		local v = d:getHealth()
		d:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		d:remove()
		Brujo.sumarReserva(creature, v)
		creature:addMana(math.floor(v / 2))
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end
	regB(spell, { nombre = "Sacrificio del Siervo", palabras = "sacrificio del siervo", grupo = "support", id = 312, espera = 60, mana = 0, solo = true })
end

-- Vínculo · 313 Segundo Siervo: un Siervo del Pozo (como un Tizón) a tu lado 60 s, junto al demonio que ya tengas.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local tile = Tile(creature:getPosition())
		if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
			creature:sendCancelMessage(Cine.limpio("El Pozo no responde en una zona protegida: llámalo fuera."))
			return false
		end
		for _, s in ipairs(creature:getSummons()) do
			if s:getName() == SIERVO then
				s:remove()
			end
		end
		local d = Game.createMonster(SIERVO, creature:getPosition(), true, false, creature)
		if not d then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		Brujo.ajustarDemonio(d, creature)
		d:changeSpeed(math.max(creature:getSpeed() - d:getBaseSpeed(), 0))
		d:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		local sid = d:getId()
		addEvent(function()
			local s = Creature(sid)
			if s then
				s:getPosition():sendMagicEffect(CONST_ME_POFF)
				s:remove()
			end
		end, 60000)
		return true
	end
	regB(spell, { nombre = "Segundo Siervo", palabras = "segundo siervo", grupo = "support", id = 313, espera = 90, mana = 50, solo = true })
end

-- Vínculo · 314 Furia del Siervo: carga 1,5 s; 10 s en los que tus demonios hacen el doble de daño y ningún golpe los
-- baja de 1 de vida.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or #p:getSummons() == 0 then
			creature:sendCancelMessage("No tienes ning\250n demonio.")
			return false
		end
		return Lanzamiento.iniciar(p, 314, 60, "Furia del Siervo", 1500, function(pl)
			Magia.bono(pl, "furia_siervo", 10000, 1) -- lo lee Brujo.factorDemonio (×2); al Brujo no le sube nada
			for _, s in ipairs(pl:getSummons()) do
				s:registerEvent("BrujoFuria")
				s:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
			end
		end)
	end
	regB(spell, { nombre = "Furia del Siervo", palabras = "furia del siervo", grupo = "support", id = 314, espera = 120, mana = 60, solo = true })

	local ev = CreatureEvent("BrujoFuria")
	function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local amo = creature:getMaster()
		if ptipo ~= COMBAT_HEALING and amo and amo:isPlayer() and Magia.conBono(amo, "furia_siervo") then
			local vida = creature:getHealth()
			if -(primary + secondary) >= vida then
				return -(vida - 1), ptipo, 0, stipo
			end
		end
		return primary, ptipo, secondary, stipo
	end
	ev:register()
end

-- Brasa · 315 Lengua de Brasa: línea de 5 casillas hacia el objetivo: 20 + 3 por nivel a 32 + 4 por nivel de fuego.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local l, desde = creature:getLevel(), creature:getPosition()
		local golpeados = {}
		for _, c in ipairs(Control.linea(desde, t:getPosition(), 5)) do
			c:sendMagicEffect(CONST_ME_FIREAREA)
			local tile = Tile(c)
			for _, m in ipairs(tile and tile:getCreatures() or {}) do
				if m:isMonster() and not m:getMaster() and not golpeados[m:getId()] then
					golpeados[m:getId()] = true
					doTargetCombatHealth(creature, m, COMBAT_FIREDAMAGE, -(20 + 3 * l), -(32 + 4 * l), CONST_ME_HITBYFIRE)
				end
			end
		end
		return true
	end
	regB(spell, { nombre = "Lengua de Brasa", palabras = "lengua de brasa", grupo = "attack", id = 315, espera = 18, mana = 40, alcance = 5 })
end

-- Brasa · 316 Suelo Ardiente: el 3×3 sobre el objetivo arde 6 s: 8 + 1 por nivel de fuego por segundo a quien esté dentro.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local pid, centro, l = creature:getId(), t:getPosition(), creature:getLevel()
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 1, CONST_ME_HITBYFIRE)
			Magia.area(p, centro, 1, COMBAT_FIREDAMAGE, 8 + l, 8 + l, CONST_ME_NONE)
		end, true)
		return true
	end
	regB(spell, { nombre = "Suelo Ardiente", palabras = "suelo ardiente", grupo = "attack", id = 316, espera = 20, mana = 45, alcance = 5 })
end

-- Brasa · 317 Estallido de Brasa: carga 2 s; 50 + 5 por nivel a 80 + 7 por nivel de fuego en 5×5 a tu alrededor y
-- llena la Reserva de Ceniza.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		return Lanzamiento.iniciar(p, 317, 70, "Estallido de Brasa", 2000, function(pl)
			local l, c = pl:getLevel(), pl:getPosition()
			Magia.pintar(c, 2, CONST_ME_FIREAREA)
			Magia.area(pl, c, 2, COMBAT_FIREDAMAGE, 50 + 5 * l, 80 + 7 * l, CONST_ME_HITBYFIRE)
			Brujo.sumarReserva(pl, Brujo.reservaMax(pl))
		end)
	end
	regB(spell, { nombre = "Estallido de Brasa", palabras = "estallido de brasa", grupo = "attack", id = 317, espera = 120, mana = 70, solo = true })
end
