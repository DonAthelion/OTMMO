-- Druida (vocación 2): sanador. Cura a un aliado, regenera al grupo y enraíza enemigos.
Druida = Druida or {}

-- Ecos de Savia (Sanación, fila 3): Curación Directa (y la Gran) puede curar también, a la mitad, al aliado herido más
-- cercano (a 4 casillas del curado).
function Druida.ecos(p, t, min, max)
	local r = Talentos.rango(p, "ecos_de_savia")
	if r == 0 or not t or math.random(100) > 10 * r then
		return
	end
	local m = Talentos.mult(p, "manos_templadas", 0.03) * Talentos.mult(p, "manos_firmes", 0.04)
	for _, a in ipairs(Magia.aliados(t:getPosition(), 4)) do
		if a:isPlayer() and a:getId() ~= t:getId() and a:getHealth() < a:getMaxHealth() then
			t:getPosition():sendDistanceEffect(a:getPosition(), CONST_ANI_SMALLEARTH)
			Magia.curar(p, a, min * m / 2, max * m / 2)
			return
		end
	end
end

-- Curación Directa: cura a un aliado por su nombre (o a sí mismo).  Uso: curar "Nombre
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_HEALING)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_GREEN)
	combat:setParameter(COMBAT_PARAM_DISPEL, CONDITION_PARALYZE)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)

	function onGetFormulaValuesCurar(player, level, maglevel) -- talentos: Manos Templadas, Manos Firmes
		local m = Talentos.mult(player, "manos_templadas", 0.03) * Talentos.mult(player, "manos_firmes", 0.04)
		return (25 + level * 3) * m, (35 + level * 4) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesCurar")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7) -- «curar» a secas (botón de la barra) = uno mismo
		if not t then return false end
		variant = Variant(t:getId())
		if creature:isPlayer() and Maestro and Maestro.mejora(creature, "Curaci\243n Directa") then
			return Druida.granCuracion(creature, variant, true) -- ya sabe Gran Curación (al final del archivo)
		end
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then -- Paso Sereno: 2-10 % menos maná en las curas
			Talentos.devolverMana(creature, 15 * 0.02 * Talentos.rango(creature, "paso_sereno"))
			Druida.ecos(creature, t, 25 + creature:getLevel() * 3, 35 + creature:getLevel() * 4)
		end
		return ok
	end
	spell:name("Curaci\243n Directa") -- con tilde desde el 27-oct (talentos/migraciones.lua)
	spell:words("curar")
	spell:group("healing")
	spell:vocation("druida;true")
	spell:id(84)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(15)
	spell:hasParams(true) -- nombre resuelto en Lua (Magia.aliadoDe): con needTarget + hasPlayerNameParam fallaba sin nombre
	spell:allowOnSelf(true)
	spell:isAggressive(false)
	spell:register()
end

-- Regeneración: el druida y los jugadores a su alrededor recuperan vida durante 12 segundos. Tiene carga.
do
	local regen = Condition(CONDITION_REGENERATION)
	regen:setParameter(CONDITION_PARAM_SUBID, 1)
	regen:setParameter(CONDITION_PARAM_TICKS, 12000)
	regen:setParameter(CONDITION_PARAM_HEALTHGAIN, 8)
	regen:setParameter(CONDITION_PARAM_HEALTHTICKS, 2000)
	regen:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_GREEN)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)
	combat:setArea(createCombatArea(AREA_CIRCLE3X3))

	-- Solo jugadores: un área no agresiva también alcanzaría a los monstruos.
	function onTargetCreatureRegenerar(creature, target)
		if target:isPlayer() then
			local r = creature:isPlayer() and Talentos.rango(creature, "raiz_profunda") or 0 -- Raíz Profunda: +2/4/6 s
			local sf = creature:isPlayer() and Talentos.rango(creature, "savia_en_flor") or 0 -- Savia en Flor: +6-30 %
			if r > 0 or sf > 0 then
				local c = regen:clone()
				c:setParameter(CONDITION_PARAM_TICKS, 12000 + 2000 * r)
				c:setParameter(CONDITION_PARAM_HEALTHGAIN, math.floor(8 * (1 + 0.06 * sf)))
				target:addCondition(c)
			else
				target:addCondition(regen)
			end
		end
		return true
	end

	combat:setCallback(CALLBACK_PARAM_TARGETCREATURE, "onTargetCreatureRegenerar")

	-- Con carga de 2 s (server/scripts/lanzamiento.lua): moverse la interrumpe.
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return combat:execute(creature, variant)
		end
		return Lanzamiento.iniciar(player, 160, 25, "Regeneraci\243n", 2000, function(p)
			combat:execute(p, variant)
			Talentos.devolverMana(p, 25 * 0.02 * Talentos.rango(p, "paso_sereno"))
		end)
	end
	spell:name("Regeneraci\243n") -- con tilde desde el 27-oct
	spell:words("regenerar")
	spell:group("healing")
	spell:vocation("druida;true")
	spell:id(160)
	spell:cooldown(10 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(25)
	spell:isAggressive(false)
	spell:register()
end

-- Raíces: el objetivo queda inmóvil 3 segundos.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_EARTHDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 402) -- OTSP «Tierra que brota» (arte/otsp/seleccion.json; antes CONST_ME_PLANTATTACK)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, 100) -- OTSP «Zarcillo» (arte/otsp/seleccion.json; antes CONST_ANI_EARTH)

	-- La inmovilidad se pone en onCastSpell: Raíces Punzantes la alarga 0,5 s por rango.
	local raices = Condition(CONDITION_PARALYZE)
	raices:setParameter(CONDITION_PARAM_TICKS, 3000)
	raices:setFormula(-1, 0, -1, 0)

	function onGetFormulaValuesRaices(player, level, maglevel) -- talentos: Raíces Punzantes, Espinas Afiladas
		local m = Talentos.mult(player, "raices_punzantes", 0.1) * Talentos.mult(player, "espinas_afiladas", 0.1)
		return -(3 + level) * m, -(6 + level) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesRaices")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local target = Creature(variant:getNumber())
		if not combat:execute(creature, variant) then
			return false
		end
		if target and target:getHealth() > 0 then
			local c = raices:clone()
			c:setParameter(CONDITION_PARAM_TICKS, 3000 + 500 * (creature:isPlayer() and Talentos.rango(creature, "raices_punzantes") or 0))
			target:addCondition(c)
			local ev = creature:isPlayer() and Talentos.rango(creature, "espinas_venenosas") or 0 -- fila 3 (Tormenta)
			if ev > 0 then -- veneno: 20/40/60 % del daño medio de Raíces cada 2 s durante 8 s
				local m = Talentos.mult(creature, "raices_punzantes", 0.1) * Talentos.mult(creature, "espinas_afiladas", 0.1)
				local v = (4.5 + creature:getLevel()) * m * 0.2 * ev
				local veneno = Condition(CONDITION_POISON, CONDITIONID_COMBAT)
				veneno:setParameter(CONDITION_PARAM_SUBID, 4996)
				veneno:setParameter(CONDITION_PARAM_OWNER, creature:getId())
				veneno:setParameter(CONDITION_PARAM_DELAYED, true)
				veneno:addDamage(4, 2000, -math.max(1, math.floor(v)))
				target:addCondition(veneno)
			end
		end
		return true
	end
	spell:name("Ra\237ces") -- con tilde desde el 27-oct
	spell:words("raices")
	spell:group("support")
	spell:vocation("druida;true")
	spell:id(113)
	spell:cooldown(12 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(15)
	spell:range(4)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:register()
end

-- Hechizos de clase de nivel 5-100 (tanda 2 del 23-oct; diseño: vault OT-MMO/clases/hechizos-por-nivel.md): muchas formas
-- de curar. Se aprenden con el maestro de clase (needLearn; precios en maestro_precios.lua). Ids 248-259 y Paso del
-- Ciervo 289 (clases/prisa.lua); ramas 300-308 (al final). Cliente: gamelib/spells.lua. Piezas en clases/magia.lua.
-- Los de aliado se lanzan con su nombre («semilla de vida "Nombre») o solos sobre uno mismo.

local function regD(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo or "healing")
	spell:vocation("druida;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel or (Talentos.NIVEL_ESPEC or 10))
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.aliado then -- parámetro = nombre (Magia.aliadoDe); sin él, uno mismo
		spell:hasParams(true)
		spell:isAggressive(false)
	elseif d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
		spell:needWeapon(false)
	else
		spell:isSelfTarget(true)
		spell:isAggressive(false)
	end
	spell:register()
end

local function nv(c)
	return c:getLevel()
end

-- Efectos que viven en el aliado (Semilla de Vida, Escudo de Savia, Renacer, Espinas, Sauce Llorón, Piel de Roble):
-- [playerId] = { hasta, druida, ... }. Los mira el CreatureEvent «DruidaAmparos» del final.
local semillas, savias, renaceres, espinas = {}, {}, {}, {}

local function vivo(t, id)
	local e = t[id]
	if e and systemTime() > e.hasta then
		t[id] = nil
		return nil
	end
	return e
end

-- Reduce el daño que recibe c al pct % durante ms (Sauce Llorón, Piel de Roble, Muralla Verde).
local function amortiguar(c, ms, pct, subid)
	local a = Condition(CONDITION_ATTRIBUTES)
	a:setParameter(CONDITION_PARAM_SUBID, subid)
	a:setParameter(CONDITION_PARAM_TICKS, ms)
	a:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, pct)
	a:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
	c:addCondition(a)
end

-- Quita venenos, fuego, sangrado, maldiciones y ralentizaciones (Purificar, Bendición del Bosque). Devuelve cuántos.
local MALOS = { CONDITION_POISON, CONDITION_FIRE, CONDITION_ENERGY, CONDITION_BLEEDING, CONDITION_CURSED, CONDITION_FREEZING,
	CONDITION_DAZZLED, CONDITION_DROWN, CONDITION_PARALYZE }
local SUBIDS = { 0, 4910, 4960, 4961, 4962 } -- 0 = los de los monstruos; los demás, de nuestros hechizos
function Druida.purificar(t)
	local n = 0
	for _, tipo in ipairs(MALOS) do
		for _, id in ipairs({ CONDITIONID_COMBAT, CONDITIONID_DEFAULT }) do
			for _, sub in ipairs(SUBIDS) do
				if t:getCondition(tipo, id, sub) then
					t:removeCondition(tipo, id, sub, true)
					n = n + 1
				end
			end
		end
	end
	t:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	return n
end

-- 248 Alimento Silvestre (nv 5): 5 manzanas a la mochila.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if not creature:isPlayer() or not creature:addItem(3585, 5, false) then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		return true
	end
	regD(spell, { nombre = "Alimento Silvestre", palabras = "alimento silvestre", grupo = "support", id = 248, nivel = 5, espera = 2, mana = 10 })
end

-- 249 Semilla de Vida (nv 15): 15 s en un aliado; si baja del 30 % de vida, la semilla brota y le cura 30 + 5 por nivel.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then
			return false
		end
		semillas[t:getId()] = { hasta = systemTime() + 15000, druida = creature:getId(), cura = 30 + 5 * nv(creature) }
		t:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
		return true
	end
	regD(spell, { nombre = "Semilla de Vida", palabras = "semilla de vida", id = 249, nivel = 15, espera = 15, mana = 25, aliado = true })
end

-- 250 Círculo de Sanación (nv 20 ✦): cura 20 + 3 por nivel a ti y a los aliados a 3 casillas.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local l = nv(creature)
		for _, a in ipairs(Magia.aliados(creature:getPosition(), 3)) do
			Magia.curar(creature, a, 20 + 3 * l, 26 + 4 * l)
		end
		Magia.pintar(creature:getPosition(), 1, CONST_ME_MAGIC_GREEN)
		return true
	end
	regD(spell, { nombre = "C\237rculo de Sanaci\243n", palabras = "circulo de sanacion", id = 250, nivel = 20, espera = 10, mana = 40 })
end

-- 251 Purificar (nv 25): quita a un aliado venenos, fuego, sangrado, maldiciones y ralentizaciones.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then
			return false
		end
		local n = Druida.purificar(t)
		Talentos.manaBosque(creature, 15) -- Maná del Bosque (Amparo, fila 6)
		logger.info("[Druida] Purificar: {} quita {} estados a {}", creature:getName(), n, t:getName())
		return true
	end
	regD(spell, { nombre = "Purificar", palabras = "purificar", grupo = "support", id = 251, nivel = 25, espera = 8, mana = 15, aliado = true })
end

-- 252 Gran Curación (nv 30): reemplaza a Curación Directa (cura mucho más). La palabra vieja («curar») lanzada por quien
-- sabe esta hace lo mismo y comparten espera (maestro.lua).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_HEALING)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_GREEN)
	combat:setParameter(COMBAT_PARAM_DISPEL, CONDITION_PARALYZE)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)
	function onGetFormulaValuesGranCurar(player, level, maglevel)
		local m = Talentos.mult(player, "manos_templadas", 0.03) * Talentos.mult(player, "manos_firmes", 0.04)
		return (45 + level * 5) * m, (60 + level * 6) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGranCurar")

	function Druida.granCuracion(creature, variant, desdeViejo)
		if desdeViejo and creature:getMana() < 30 then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then
			Talentos.devolverMana(creature, 30 * 0.02 * Talentos.rango(creature, "paso_sereno"))
			Druida.ecos(creature, Creature(variant:getNumber()), 45 + creature:getLevel() * 5, 60 + creature:getLevel() * 6)
			Control.espera(creature, 84, 2000)
			Control.espera(creature, 252, 2000)
			if desdeViejo then
				Control.cobrarMana(creature, 15) -- la vieja cuesta 15; la Gran, 30
			end
		end
		return ok
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then return false end
		return Druida.granCuracion(creature, Variant(t:getId()), false)
	end
	spell:name("Gran Curaci\243n")
	spell:words("gran curacion")
	spell:group("healing")
	spell:vocation("druida;true")
	spell:id(252)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(30)
	spell:mana(30)
	spell:needLearn(true)
	spell:hasParams(true) -- nombre resuelto en Lua (Magia.aliadoDe): con needTarget + hasPlayerNameParam fallaba sin nombre
	spell:allowOnSelf(true)
	spell:isAggressive(false)
	spell:register()
end

-- 253 Enlace Vital (nv 40 ✦): tú y los aliados a 5 casillas quedáis con el mismo porcentaje de vida (la media).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local l = Magia.aliados(creature:getPosition(), 5)
		if #l < 2 then
			creature:sendCancelMessage("No hay aliados cerca con quien enlazarte.")
			return false
		end
		local suma = 0
		for _, a in ipairs(l) do
			suma = suma + a:getHealth() / a:getMaxHealth()
		end
		local media = suma / #l
		for _, a in ipairs(l) do
			local nueva = math.max(1, math.floor(a:getMaxHealth() * media))
			a:addHealth(nueva - a:getHealth())
			creature:getPosition():sendDistanceEffect(a:getPosition(), CONST_ANI_SMALLEARTH)
			a:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
		return true
	end
	regD(spell, { nombre = "Enlace Vital", palabras = "enlace vital", id = 253, nivel = 40, espera = 30, mana = 30 })
end

-- 254 Brote (nv 50): cura 15 + 2 por nivel a un aliado y salta a los 3 aliados más heridos a 4 casillas del anterior.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then
			return false
		end
		local l, hechos, desde = nv(creature), {}, creature:getPosition()
		for _ = 1, 4 do
			Magia.curar(creature, t, 15 + 2 * l, 20 + 3 * l)
			desde:sendDistanceEffect(t:getPosition(), CONST_ANI_SMALLEARTH)
			hechos[t:getId()] = true
			desde = t:getPosition()
			local sig, falta = nil, 0
			for _, a in ipairs(Magia.aliados(desde, 4)) do
				local f = a:getMaxHealth() - a:getHealth()
				if not hechos[a:getId()] and f > falta then
					sig, falta = a, f
				end
			end
			if not sig then
				break
			end
			t = sig
		end
		return true
	end
	regD(spell, { nombre = "Brote", palabras = "brote", id = 254, nivel = 50, espera = 6, mana = 35, aliado = true })
end

-- 255 Revivir (nv 60 ✦): levanta a un aliado que cayó hace menos de 10 min: vuelve al sitio donde cayó (estando tú a
-- 4 casillas de él y fuera de combate) con el 40 % de vida y recupera la mitad de la experiencia que perdió.
-- Uso: revivir "Nombre. No vale con quien sigue vivo desde entonces en otra pelea: se mira solo su última caída.
local caidos = {} -- [guid] = { pos, hasta, exp (antes de caer), perdida }
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Player(variant:getString())
		if t and Abatido and Abatido.es(t) and t:getId() ~= creature:getId() then -- abatido.lua: levanta al abatido, también en combate
			return Abatido.levantarConHechizo(creature, t)
		end
		local c = t and caidos[t:getGuid()]
		if not t or t:getId() == creature:getId() or not c or os.time() > c.hasta then
			creature:sendCancelMessage("No hay nadie con ese nombre a quien levantar.")
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		if Hogar and Hogar.enCombate and Hogar.enCombate(creature) then
			local c = creature:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT)
			logger.info("[Druida] Revivir: {} en combate (pz {}, infight {})", creature:getName(), tostring(creature:isPzLocked()), c and c:getTicks() or 0)
			creature:sendCancelMessage("No puedes revivir a nadie en pleno combate.")
			return false
		end
		local pos = creature:getPosition()
		if pos.z ~= c.pos.z or pos:getDistance(c.pos) > 4 then
			creature:sendCancelMessage("Tienes que estar donde cay\243.")
			return false
		end
		caidos[t:getGuid()] = nil
		local perdida = c.perdida or math.max(0, c.exp - t:getExperience())
		if perdida > 0 then
			t:addExperience(math.floor(perdida / 2), false)
		end
		t:teleportTo(c.pos, false)
		t:addHealth(math.floor(t:getMaxHealth() * 0.4) - t:getHealth())
		c.pos:sendMagicEffect(CONST_ME_HOLYAREA)
		t:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("%s te devuelve a la vida."):format(creature:getName()))
		logger.info("[Druida] Revivir: {} levanta a {} (devuelve {} de experiencia)", creature:getName(), t:getName(), math.floor(perdida / 2))
		return true
	end
	regD(spell, { nombre = "Revivir", palabras = "revivir", id = 255, nivel = 60, espera = 600, mana = 60, aliado = true })

	local caer = CreatureEvent("DruidaCaida")
	function caer.onPrepareDeath(creature, killer)
		local p = creature:getPlayer()
		if p then
			caidos[p:getGuid()] = { pos = p:getPosition(), hasta = os.time() + 600, exp = p:getExperience() }
		end
		return true
	end
	caer:register()
end

-- 256 Arboleda (nv 70): 3×3 a tus pies 8 s; los aliados dentro curan 8 + 1,5 por nivel cada segundo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pid, centro, l = creature:getId(), creature:getPosition(), nv(creature)
		Magia.repetir(8, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 1, CONST_ME_SMALLPLANTS)
			for _, a in ipairs(Magia.aliados(centro, 1)) do
				Magia.curar(p, a, 8 + 1.5 * l, 8 + 1.5 * l, CONST_ME_NONE)
			end
		end, true)
		return true
	end
	regD(spell, { nombre = "Arboleda", palabras = "arboleda", id = 256, nivel = 70, espera = 30, mana = 50 })
end

-- 257 Escudo de Savia (nv 80): escudo en un aliado 10 s que absorbe 40 + 5 por nivel; si se rompe, le cura la mitad.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then
			return false
		end
		local total = 40 + 5 * nv(creature)
		savias[t:getId()] = { hasta = systemTime() + 10000, druida = creature:getId(), resto = total, total = total }
		Talentos.manaBosque(creature, 40)
		t:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		return true
	end
	regD(spell, { nombre = "Escudo de Savia", palabras = "escudo de savia", grupo = "support", id = 257, nivel = 80, espera = 20, mana = 40, aliado = true })
end

-- 258 Renacer (nv 90): 10 s en un aliado; si un golpe lo mataría, se queda en pie con el 40 % de vida.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 7)
		if not t then
			return false
		end
		renaceres[t:getId()] = { hasta = systemTime() + 10000, druida = creature:getId() }
		Talentos.manaBosque(creature, 70)
		t:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		return true
	end
	regD(spell, { nombre = "Renacer", palabras = "renacer", grupo = "support", id = 258, nivel = 90, espera = 180, mana = 70, aliado = true })
end

-- 259 Bendición del Bosque (nv 100 ✦): gasta TODO tu maná (mínimo la mitad): tú y los aliados a 4 casillas curan la
-- mitad de su vida más 10 por nivel y pierden todo efecto malo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if creature:getMana() < creature:getMaxMana() / 2 then
			creature:sendCancelMessage("Necesitas al menos la mitad de tu man\225.")
			return false
		end
		creature:addMana(-creature:getMana())
		local l = nv(creature)
		for _, a in ipairs(Magia.aliados(creature:getPosition(), 4)) do
			local v = a:getMaxHealth() / 2 + 10 * l
			Magia.curar(creature, a, v, v, CONST_ME_MAGIC_GREEN)
			Druida.purificar(a)
		end
		Magia.pintar(creature:getPosition(), 2, CONST_ME_SMALLPLANTS)
		return true
	end
	regD(spell, { nombre = "Bendici\243n del Bosque", palabras = "bendicion del bosque", id = 259, nivel = 100, espera = 180, mana = 0 })
end

-- Ramas (activas del árbol, filas 4/5/7 = los «30/50/70» del diseño; se aprenden al poner el punto: ramas_nuevas.lua) --
Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for id, nombre in pairs({ rocio = "Roc\237o", sauce_lloron = "Sauce Llor\243n", primavera = "Primavera", espinas = "Espinas",
	piel_de_roble = "Piel de Roble", muralla_verde = "Muralla Verde", rayo = "Rayo", granizo = "Granizo", huracan = "Hurac\225n" }) do
	Talentos.ACTIVAS[id] = nombre
end

-- Sanación · 300 Rocío: tú y los aliados a 3 casillas curan 4 + 1 por nivel cada segundo durante 6 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local ids, pid, l = {}, creature:getId(), nv(creature)
		for _, a in ipairs(Magia.aliados(creature:getPosition(), 3)) do
			ids[#ids + 1] = a:getId()
			a:getPosition():sendMagicEffect(CONST_ME_LOSEENERGY)
		end
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			for _, id in ipairs(ids) do
				local a = Player(id)
				if a and a:getHealth() > 0 then
					Magia.curar(p, a, 4 + l, 4 + l, CONST_ME_NONE)
				end
			end
		end)
		return true
	end
	regD(spell, { nombre = "Roc\237o", palabras = "rocio", id = 300, espera = 15, mana = 40 })
end

-- Sanación · 301 Sauce Llorón: aliado 8 s: 10 + 2 por nivel cada 2 s y recibe un 15 % menos de daño.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 5)
		if not t then
			return false
		end
		amortiguar(t, 8000, 85, 4971)
		local pid, tid, l = creature:getId(), t:getId(), nv(creature)
		Magia.repetir(4, 2000, function()
			local p, a = Player(pid), Player(tid)
			if not p or not a or a:getHealth() <= 0 then
				return false
			end
			Magia.curar(p, a, 10 + 2 * l, 10 + 2 * l)
		end)
		t:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
		return true
	end
	regD(spell, { nombre = "Sauce Llor\243n", palabras = "sauce lloron", id = 301, espera = 25, mana = 45, aliado = true })
end

-- Sanación · 302 Primavera: cura 30 + 5 por nivel a los aliados a 5 casillas y les deja 5 + 1 por nivel cada 2 s, 10 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pid, l, ids = creature:getId(), nv(creature), {}
		for _, a in ipairs(Magia.aliados(creature:getPosition(), 5)) do
			Magia.curar(creature, a, 30 + 5 * l, 30 + 5 * l)
			ids[#ids + 1] = a:getId()
		end
		Magia.pintar(creature:getPosition(), 2, CONST_ME_SMALLPLANTS)
		Magia.repetir(5, 2000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			for _, id in ipairs(ids) do
				local a = Player(id)
				if a and a:getHealth() > 0 then
					Magia.curar(p, a, 5 + l, 5 + l, CONST_ME_NONE)
				end
			end
		end)
		return true
	end
	regD(spell, { nombre = "Primavera", palabras = "primavera", id = 302, espera = 120, mana = 70 })
end

-- Amparo · 303 Espinas: aliado 15 s: quien le pega cuerpo a cuerpo recibe 5 + 1 por nivel y el 30 % del golpe (tierra).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 5)
		if not t then
			return false
		end
		espinas[t:getId()] = { hasta = systemTime() + 15000, druida = creature:getId(), base = 5 + nv(creature) }
		Talentos.manaBosque(creature, 30)
		t:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
		return true
	end
	regD(spell, { nombre = "Espinas", palabras = "espinas", grupo = "support", id = 303, espera = 15, mana = 30, aliado = true })
end

-- Amparo · 304 Piel de Roble: aliado 10 s con un 25 % menos de daño (Égida Viva: además cura 2/4/6 % cada 2 s).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.aliadoDe(creature, variant, 5)
		if not t then
			return false
		end
		amortiguar(t, 10000, 75, 4972)
		Talentos.manaBosque(creature, 40)
		t:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		local ev = Talentos.rango(creature, "egida_viva")
		if ev > 0 then
			local pid, tid = creature:getId(), t:getId()
			Magia.repetir(5, 2000, function()
				local p, a = Player(pid), Player(tid)
				if not p or not a or a:getHealth() <= 0 then
					return false
				end
				local v = a:getMaxHealth() * 0.02 * ev
				Magia.curar(p, a, v, v, CONST_ME_NONE)
			end)
		end
		return true
	end
	regD(spell, { nombre = "Piel de Roble", palabras = "piel de roble", grupo = "support", id = 304, espera = 30, mana = 40, aliado = true })
end

-- Amparo · 305 Muralla Verde: 5×5 a tus pies 8 s: los aliados dentro reciben un 30 % menos de daño y curan 1 por nivel/s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		Talentos.manaBosque(creature, 70)
		local pid, centro, l = creature:getId(), creature:getPosition(), nv(creature)
		Magia.repetir(8, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 2, CONST_ME_SMALLPLANTS)
			for _, a in ipairs(Magia.aliados(centro, 2)) do
				amortiguar(a, 1100, 70, 4973)
				Magia.curar(p, a, l, l, CONST_ME_NONE)
			end
		end, true)
		return true
	end
	regD(spell, { nombre = "Muralla Verde", palabras = "muralla verde", grupo = "support", id = 305, espera = 120, mana = 70 })
end

-- Tormenta · Tormenta Viva: Rayo, Granizo y Huracán hacen 5/10/15/20/25 % más.
local function tormenta(p)
	return Talentos.mult(p, "tormenta_viva", 0.05)
end

-- Tormenta · 306 Rayo: 25 + 3 por nivel a 40 + 4 por nivel de energía al objetivo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.objetivo(variant)
		if not t then
			return false
		end
		local l, m = nv(creature), tormenta(creature)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_ENERGY)
		doTargetCombatHealth(creature, t, COMBAT_ENERGYDAMAGE, -math.floor((25 + 3 * l) * m), -math.floor((40 + 4 * l) * m), CONST_ME_BIGCLOUDS)
		return true
	end
	regD(spell, { nombre = "Rayo", palabras = "rayo", grupo = "attack", id = 306, espera = 8, mana = 30, alcance = 5 })
end

-- Tormenta · 307 Granizo: 3 golpes (uno por segundo) de hielo en 3×3 sobre el objetivo; ralentiza un 30 % 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = Magia.objetivo(variant)
		if not t then
			return false
		end
		local pid, centro, l, m = creature:getId(), t:getPosition(), nv(creature), tormenta(creature)
		Magia.repetir(3, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 1, CONST_ME_ICETORNADO)
			Magia.area(p, centro, 1, COMBAT_ICEDAMAGE, (15 + 2 * l) * m, (22 + 3 * l) * m, CONST_ME_ICEATTACK, function(e)
				Control.lento(e, 2000, 0.3)
			end)
		end, true)
		return true
	end
	regD(spell, { nombre = "Granizo", palabras = "granizo", grupo = "attack", id = 307, espera = 15, mana = 40, alcance = 5 })
end

-- Tormenta · 308 Huracán: 6 s de viento en 5×5 a tu alrededor: 15 + 3 por nivel de energía por segundo y ralentiza 50 %.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pid, l, m = creature:getId(), nv(creature), tormenta(creature)
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			local c = p:getPosition()
			Magia.pintar(c, 2, CONST_ME_GROUNDSHAKER)
			Magia.area(p, c, 2, COMBAT_ENERGYDAMAGE, (15 + 3 * l) * m, (15 + 3 * l) * m, CONST_ME_ENERGYHIT, function(e)
				Control.lento(e, 1200, 0.5)
			end)
		end, true)
		return true
	end
	regD(spell, { nombre = "Hurac\225n", palabras = "huracan", grupo = "attack", id = 308, espera = 90, mana = 70 })
end

-- Lo que reciben los aliados: Semilla de Vida, Escudo de Savia, Renacer y Espinas.
do
	local ev = CreatureEvent("DruidaAmparos")
	function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		if ptipo == COMBAT_HEALING or primary + secondary >= 0 then
			return primary, ptipo, secondary, stipo
		end
		local id = creature:getId()
		local s = vivo(savias, id)
		if s then
			local quita = math.min(s.resto, -primary)
			primary, s.resto = primary + quita, s.resto - quita
			if s.resto <= 0 then -- se rompe: cura la mitad de lo que absorbía
				savias[id] = nil
				local d = Player(s.druida) or creature
				local v = math.floor(s.total / 2)
				addEvent(function(cid, did)
					local c, dr = Player(cid), Player(did)
					if c then
						Magia.curar(dr or c, c, v, v)
					end
				end, 0, id, d:getId())
			end
		end
		local e = vivo(espinas, id)
		if e and attacker and attacker:isMonster() and origin == ORIGIN_MELEE then
			local v = math.floor(e.base + 0.3 * -(primary + secondary))
			local d = Player(e.druida)
			if d and v > 0 then
				doTargetCombatHealth(d, attacker, COMBAT_EARTHDAMAGE, -v, -v, CONST_ME_SMALLPLANTS)
			end
		end
		local vida = creature:getHealth()
		local r = vivo(renaceres, id)
		if r and -(primary + secondary) >= vida then
			renaceres[id] = nil
			local cuarenta = math.floor(creature:getMaxHealth() * 0.4)
			logger.info("[Druida] Renacer salva a {} ({} de dano, vida {})", creature:getName(), -(primary + secondary), vida)
			creature:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
			addEvent(function(cid)
				local c = Player(cid)
				if c then
					c:addHealth(cuarenta - c:getHealth())
				end
			end, 0, id)
			return -(vida - 1), ptipo, 0, stipo
		end
		local se = vivo(semillas, id)
		if se and vida + primary + secondary < creature:getMaxHealth() * 0.3 then
			semillas[id] = nil
			addEvent(function(cid, did, cura)
				local c = Player(cid)
				if c and c:getHealth() > 0 then
					Magia.curar(Player(did) or c, c, cura, cura)
					c:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
				end
			end, 0, id, se.druida, se.cura)
		end
		return primary, ptipo, secondary, stipo
	end
	ev:register()

	local entrar = CreatureEvent("DruidaHechizosLogin")
	function entrar.onLogin(player)
		player:registerEvent("DruidaAmparos")
		player:registerEvent("DruidaCaida")
		return true
	end
	entrar:register()
end
