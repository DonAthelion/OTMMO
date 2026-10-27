-- Sonda de TALENTOS para el Canary aislado (tools/map-editor/probar-juego.sh; NUNCA va al servidor real). Mide el
-- antes y el después de cada talento: muñecos que registran cada golpe que reciben («[QT] D …») y jugadores «Qa …» que
-- registran lo que reciben («[QT] R …»). Los escenarios cambian la rama y los rangos con «!qt fijar» (sin las reglas del
-- árbol: Talentos.fijarPrueba, solo con PRUEBA_JUEGO) y lanzan los hechizos con sus palabras, como el cliente.
--   !qt fijar rama base|todo|id:n,id:n   base = filas 1-2 y las activas (filas 4/5/7) al máximo, sin las pasivas de las filas 3-7; todo = las 7 filas al máximo
--   !qt muneco n [dx dy] [vida]          n muñecos quietos («Muneco QA», sin ataques ni armadura) a (dx, dy)
--   !qt vidamuneco pct                   los muñecos a 10 casillas quedan al pct % de su vida
--   !qt marca texto                      separador en el log («[QT] MARCA texto»): lo que viene después es de eso
--   !qt recibir n fisico|fuego|energia|tierra|muerte cuerpo|hechizo   el muñeco más cercano te pega n
--   !qt vida pct                         tu vida al pct %
--   !qt estado                           vida y maná máximos, escudo, velocidad, habilidades, Reserva, invocaciones
--   !qt amenaza                          tu amenaza en el muñeco más cercano
--   !qt matar                            matas al muñeco más cercano (para los «al matar»)
--   !qt reserva n                        Reserva de Ceniza del Brujo en n
--   !qt espera id                        ms que le quedan a la espera de ese hechizo
--   !qt quitar                           borra los muñecos y las invocaciones
local function log(fmt, ...)
	logger.info("[QT] " .. fmt, ...)
end

local MUNECO = "Muneco QA"
local TIPOS = { fisico = COMBAT_PHYSICALDAMAGE, fuego = COMBAT_FIREDAMAGE, energia = COMBAT_ENERGYDAMAGE, tierra = COMBAT_EARTHDAMAGE,
	muerte = COMBAT_DEATHDAMAGE, hielo = COMBAT_ICEDAMAGE }
local NTIPO = {}
for k, v in pairs(TIPOS) do NTIPO[v] = k end
NTIPO[COMBAT_HEALING] = "cura"

do
	local op = Player.sendExtendedOpcode
	function Player.sendExtendedOpcode(self, opcode, buffer, ...)
		if opcode == 110 and tostring(buffer):sub(1, 1) == "K" then
			log("{} CRITICO {}", self:getName(), tostring(buffer))
		end
		return op(self, opcode, buffer, ...)
	end
end

local danoM = CreatureEvent("QTDano")
function danoM.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	log("D {} {} {} o{} vida {}", attacker and attacker:getName() or "-", -(primary + secondary), NTIPO[ptipo] or tostring(ptipo), origin, creature:getHealth())
	return primary, ptipo, secondary, stipo
end
danoM:register()

local danoJ = CreatureEvent("QTJugador")
function danoJ.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	log("R {} {} {} de {} vida {}/{}", creature:getName(), -(primary + secondary), NTIPO[ptipo] or tostring(ptipo),
		attacker and attacker:getName() or "-", creature:getHealth(), creature:getMaxHealth())
	return primary, ptipo, secondary, stipo
end
danoJ:register()

do
	local mType = Game.createMonsterType(MUNECO)
	mType:register({
		description = "un muneco de prueba", experience = 0, outfit = { lookType = 17 }, health = 1000000, maxHealth = 1000000,
		race = "blood", corpse = 0, speed = 0, manaCost = 0, changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = { summonable = false, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = false, canPushCreatures = false, staticAttackChance = 100, targetDistance = 1,
			runHealth = 0, healthHidden = false, isBlockable = false, canWalkOnEnergy = true, canWalkOnFire = true, canWalkOnPoison = true },
		light = { level = 0, color = 0 }, voices = {}, loot = {}, attacks = {}, defenses = { defense = 0, armor = 0 },
		elements = {}, immunities = {}, events = { "Amenaza", "AmenazaMuerte", "QTDano" },
	})
end

local function munecos(player, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(player:getPosition(), false, false, r, r, r, r)) do
		if c:isMonster() and c:getName() == MUNECO then
			l[#l + 1] = c
		end
	end
	table.sort(l, function(a, b) return a:getPosition():getDistance(player:getPosition()) < b:getPosition():getDistance(player:getPosition()) end)
	return l
end

local function plan(player, espec, que)
	local rangos = {}
	if que == "base" or que == "todo" then
		for _, r in ipairs(Talentos.RAMAS[Talentos.clase(player)] or {}) do
			if r.id == espec then
				for _, t in ipairs(r.talentos) do
					if que == "todo" or t.fila <= 2 or t.tipo == "activa" then
						rangos[t.id] = t.rangos
					end
				end
			end
		end
	else
		for id, n in que:gmatch("([%w_]+):(%d+)") do
			rangos[id] = tonumber(n)
		end
	end
	return rangos
end

local qt = TalkAction("!qt")
function qt.onSay(player, words, param)
	if not player:getName():find("^Qa ") then
		return true
	end
	local a = {}
	for w in param:gmatch("%S+") do a[#a + 1] = w end
	local c = a[1]
	player:registerEvent("QTJugador")
	if c == "fijar" then
		local ok = Talentos.fijarPrueba(player, a[2], plan(player, a[2], a[3] or "base"))
		player:addHealth(player:getMaxHealth())
		player:addMana(player:getMaxMana())
		log("{} fijar {} {} -> {} (vida {}, mana {})", player:getName(), a[2], a[3] or "base", tostring(ok), player:getMaxHealth(), player:getMaxMana())
	elseif c == "muneco" then
		local pos = player:getPosition()
		local n, dx, dy = tonumber(a[2]) or 1, tonumber(a[3]) or 1, tonumber(a[4]) or 0
		local hechos = 0
		for i = 1, n do
			local p = Position(pos.x + dx, pos.y + dy + (i - 1), pos.z)
			local m = Game.createMonster(MUNECO, p, false, true)
			if m then
				hechos = hechos + 1
				if a[5] then m:setMaxHealth(tonumber(a[5])) m:addHealth(tonumber(a[5])) end
			end
		end
		log("{} muneco {} en {}", player:getName(), hechos, pos:toString())
	elseif c == "vidamuneco" then
		for _, m in ipairs(munecos(player, 10)) do
			m:addHealth(math.floor(m:getMaxHealth() * tonumber(a[2]) / 100) - m:getHealth())
		end
	elseif c == "marca" then
		log("{} MARCA {}", player:getName(), table.concat(a, " ", 2))
	elseif c == "recibir" then
		local m = munecos(player, 10)[1]
		local n = tonumber(a[2]) or 100
		local ok = doTargetCombatHealth(m and m:getId() or 0, player, TIPOS[a[3] or "fisico"] or COMBAT_PHYSICALDAMAGE, -n, -n, CONST_ME_NONE,
			(a[4] == "cuerpo") and ORIGIN_MELEE or ORIGIN_SPELL)
		log("{} recibir {} {} {} -> vida {}/{}", player:getName(), n, a[3] or "fisico", a[4] or "hechizo", player:getHealth(), player:getMaxHealth())
	elseif c == "vida" then
		player:addHealth(math.floor(player:getMaxHealth() * tonumber(a[2]) / 100) - player:getHealth())
	elseif c == "estado" then
		local e = Talentos.escudoDe and Talentos.escudoDe(player)
		local inv = {}
		for _, s in ipairs(player:getSummons()) do inv[#inv + 1] = ("%s %d/%d"):format(s:getName(), s:getHealth(), s:getMaxHealth()) end
		log("{} estado vida {}/{} mana {}/{} escudo {} vel {} escudoSk {} maza {} dist {} reserva {}/{} cargas {} inv [{}]", player:getName(),
			player:getHealth(), player:getMaxHealth(), player:getMana(), player:getMaxMana(), e and (e.clave .. ":" .. e.resto) or "-",
			player:getSpeed(), player:getEffectiveSkillLevel(SKILL_SHIELD), player:getEffectiveSkillLevel(SKILL_CLUB),
			player:getEffectiveSkillLevel(SKILL_DISTANCE), Brujo and Brujo.reserva(player) or 0, Brujo and Brujo.reservaMax(player) or 0,
			Talentos.cargasArcanas and Talentos.cargasArcanas(player) or 0, table.concat(inv, ", "))
	elseif c == "amenaza" then
		local m = munecos(player, 10)[1]
		for _, f in ipairs(m and Amenaza.tabla(m) or {}) do
			log("{} amenaza {}: {}", player:getName(), f.nombre, f.valor)
		end
	elseif c == "matar" then
		local m = munecos(player, 10)[1]
		if m then
			doTargetCombatHealth(player, m, COMBAT_PHYSICALDAMAGE, -(m:getHealth() + 10), -(m:getHealth() + 10), CONST_ME_NONE)
		end
		log("{} matar -> vida {}/{} mana {}", player:getName(), player:getHealth(), player:getMaxHealth(), player:getMana())
	elseif c == "reserva" then
		Brujo.gastarReserva(player, Brujo.reserva(player))
		Brujo.sumarReserva(player, tonumber(a[2]) or 0)
	elseif c == "espera" then
		local cd = player:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, tonumber(a[2]))
		log("{} espera {}: {}", player:getName(), a[2], cd and cd:getTicks() or 0)
	elseif c == "limpiar" then -- borra los monstruos salvajes de alrededor (ratas que se meten en la medida)
		local r = tonumber(a[2]) or 9
		for _, m in ipairs(Game.getSpectators(player:getPosition(), false, false, r, r, r, r)) do
			if m:isMonster() and not m:getMaster() and m:getName() ~= MUNECO then m:remove() end
		end
	elseif c == "quitar" then
		for _, m in ipairs(munecos(player, 12)) do m:remove() end
		for _, s in ipairs(player:getSummons()) do s:remove() end
	end
	return false
end
qt:separator(" ")
qt:groupType("normal")
qt:register()
