-- Habilidades FIJAS (decisión del usuario, 3-nov; plan: vault OT-MMO/equipo/plan-estadisticas-gemas-almas.md §1).
-- Ya no se entrena: rateSkill = 0 y rateMagic = 0 en deploy/server/config.lua. Cada personaje tiene la base de su clase y
-- nivel (+1 cada 10 niveles) y el poder lo da el equipo (y después las gemas y las almas).
--   · Al entrar y al subir de nivel, las habilidades base quedan EXACTAMENTE en la tabla (quien entrenó de más baja; una
--     vez, carta de la Liga explicándolo).
--   · Los hechizos de la clase crecen con lo que el equipo (y talentos) suma a su habilidad: +1,5 % por punto por encima de
--     la base. Magos y Bardo: también la varita (el Bardo no usa arcos). Gunslinger no: su disparo ya usa la distancia (G.danio).
-- Los personajes con grupo > 1 (administradores) no se tocan: pueden fijarse habilidades con el panel de admin.

Habilidad = Habilidad or {}
local H = Habilidad

H.PCT = 0.015 -- por punto de habilidad por encima de la base (aprobado 3-nov; recalibrar con bots)
H.ST_AVISADO = 47990 -- 1 = ya recibió la carta del ajuste

local MAGO, CAZADOR, GUARDIAN, BARDO, GUNSLINGER = 1, 3, 4, 12, 13
local MELEE = { SKILL_SWORD, SKILL_AXE, SKILL_CLUB }

--- Clase sin promoción (5-8 son las promociones de Tibia de 1-4).
function H.clase(player)
	local v = player:getVocation():getId()
	if v >= 5 and v <= 8 then v = v - 4 end
	return v
end

local function esMago(c) return c == 1 or c == 2 or c == 11 end

--- Base de la clase a ese nivel: { [skill] = valor, ml = valor }. Lo que no es de la clase: 10 (nivel mágico 0).
function H.base(player)
	local c, sube = H.clase(player), math.floor(player:getLevel() / 10)
	local b = { ml = 0 }
	for s = SKILL_FIST, SKILL_SHIELD do b[s] = 10 end
	if esMago(c) or c == BARDO then b.ml = sube end
	if c == CAZADOR or c == GUNSLINGER then b[SKILL_DISTANCE] = 10 + sube end
	if c == BARDO then b[SKILL_CLUB] = 10 + sube end -- instrumentos de Guerra = maza
	if c == GUARDIAN then
		for _, s in ipairs(MELEE) do b[s] = 10 + sube end
		b[SKILL_SHIELD] = 10 + sube
	end
	return b
end

--- Si la clase usa esa habilidad (col de equipo: nivel_magico, distancia, cuerpo, escudo). Gemas: solo se ponen y cuentan así.
local USA = {
	[1] = { nivel_magico = true }, [2] = { nivel_magico = true }, [11] = { nivel_magico = true },
	[CAZADOR] = { distancia = true }, [GUNSLINGER] = { distancia = true },
	[GUARDIAN] = { cuerpo = true, escudo = true }, [BARDO] = { nivel_magico = true, cuerpo = true },
}
function H.usa(player, col)
	local u = USA[H.clase(player)]
	return u ~= nil and u[col] == true
end

local function admin(player)
	return player:getGroup():getId() > 1
end

--- Deja las habilidades base en la tabla. Devuelve true si bajó alguna.
function H.ajustar(player)
	if admin(player) or player:getVocation():getId() == 0 then return false end
	local b, bajo = H.base(player), false
	if player:getBaseMagicLevel() ~= b.ml then
		bajo = bajo or player:getBaseMagicLevel() > b.ml
		player:setMagicLevel(b.ml, 0)
	end
	for s = SKILL_FIST, SKILL_SHIELD do
		if player:getSkillLevel(s) ~= b[s] then
			bajo = bajo or player:getSkillLevel(s) > b[s]
			player:setSkillLevel(s, b[s], 0)
		end
	end
	return bajo
end

local CARTA = "Desde hoy las habilidades ya no se entrenan: cada clase tiene las suyas según su nivel y el poder lo da el equipo "
	.. "(nivel mágico, distancia, cuerpo a cuerpo y escudo). Tus habilidades se han ajustado a las de tu clase y nivel.\n\n"
	.. "Los hechizos de tu clase ahora crecen con lo que tu equipo suma a tu habilidad principal: busca piezas de mejor calidad "
	.. "en las dungeons."

local function carta(player)
	if player:getStorageValue(H.ST_AVISADO) == 1 or not (Correo and Correo.cartaSistema) then return end
	if Correo.cartaSistema(player:getGuid(), player:getName(), Texto.cp1252("Tus habilidades"), Texto.cp1252(CARTA), {}, 0) then
		player:setStorageValue(H.ST_AVISADO, 1)
	end
end

--- Puntos que el equipo y los talentos suman a la habilidad que manda en los hechizos de su clase (0 si no aplica).
function H.extra(player)
	local c = H.clase(player)
	if esMago(c) then
		return player:getMagicLevel() - player:getBaseMagicLevel()
	elseif c == CAZADOR then
		return player:getEffectiveSkillLevel(SKILL_DISTANCE) - player:getSkillLevel(SKILL_DISTANCE)
	elseif c == GUARDIAN then
		local m = 0
		for _, s in ipairs(MELEE) do m = math.max(m, player:getEffectiveSkillLevel(s) - player:getSkillLevel(s)) end
		return m
	elseif c == BARDO then
		return math.max(player:getMagicLevel() - player:getBaseMagicLevel(),
			player:getEffectiveSkillLevel(SKILL_CLUB) - player:getSkillLevel(SKILL_CLUB))
	end
	return 0
end

function H.factor(player)
	return 1 + H.PCT * math.max(0, H.extra(player))
end

local entrar = CreatureEvent("HabilidadLogin")
function entrar.onLogin(player)
	player:registerEvent("HabilidadAvance")
	if H.ajustar(player) then carta(player) end
	return true
end
entrar:register()

local avance = CreatureEvent("HabilidadAvance")
function avance.onAdvance(player, skill, antes, despues)
	if skill == SKILL_LEVEL then
		addEvent(function(id) -- después de que Canary termine de subir el nivel
			local p = Player(id)
			if p then H.ajustar(p) end
		end, 0, player:getId())
	end
	return true
end
avance:register()

-- Hechizos (y la varita de los magos) × factor. Antes de la armadura, como heroicas/pvp.
local golpe = EventCallback("HabilidadHechizos")
function golpe.creatureOnCombat(caster, target, damage)
	if not (caster and damage) or not caster:isPlayer() then return end
	local o = damage.origin
	if o ~= ORIGIN_SPELL and not (o == ORIGIN_RANGED and (esMago(H.clase(caster)) or H.clase(caster) == BARDO)) then return end
	local f = H.factor(caster)
	if f == 1 then return end
	for _, e in ipairs({ damage.primary, damage.secondary }) do
		if e and tonumber(e.value) and e.value ~= 0 then
			local v = math.floor(math.abs(e.value) * f + 0.5)
			e.value = e.value < 0 and -v or v
		end
	end
end
golpe:register()
