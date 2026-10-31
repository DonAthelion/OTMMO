-- Prisa (pedido del 23-oct): un hechizo de velocidad, como el «utani hur» de Tibia, para TODAS las clases desde el nivel
-- 20, comprado a Corvo (maestro_precios.lua). Solo para quien lo lanza, 30 s; no es agresivo (no marca en PvP). Las
-- clases mágicas tienen la versión rápida (como «utani gran hur»); el Guardián, una más suave. El Cazador y el Gunslinger
-- tienen la suya desde el 31-oct (vault OT-MMO/clases/cazador.md): Paso del Rastreador (clases/cazador.lua, más rápido
-- mientras no golpea) y Carrera del Forajido (clases/gunslinger.lua, un arranque corto que da la recarga dorada).
-- Subid propio: no pisa ni lo pisan la velocidad del equipo (equipo.lua) ni la de los talentos (Corteza Ligera, 4921).
-- Ids 288-291 y 362 (cliente: gamelib/spells.lua; icono propio en la barra y el libro). No hay pociones de velocidad.
local SUB_PRISA = 4977

local function prisa(d)
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local c = Condition(CONDITION_HASTE)
		c:setParameter(CONDITION_PARAM_SUBID, SUB_PRISA)
		c:setParameter(CONDITION_PARAM_TICKS, 30000)
		-- la velocidad que se SUMA, en proporción a la base (setFormula da la velocidad nueva como a × (base − 40) + b
		-- y con nuestras velocidades bajas la «utani hur» de Canary hasta frenaba)
		c:setParameter(CONDITION_PARAM_SPEED, math.floor(creature:getBaseSpeed() * d.f))
		creature:addCondition(c)
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		return true
	end
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group("support")
	for _, v in ipairs(d.voc) do
		spell:vocation(v .. ";true")
	end
	spell:id(d.id)
	spell:cooldown(2000)
	spell:groupCooldown(1000)
	spell:level(20)
	spell:mana(d.mana)
	spell:needLearn(true)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:register()
end

-- Lo que sube sobre la velocidad base: suave +30 % (como «utani hur»), rápida +70 % (como «utani gran hur»).
local SUAVE, RAPIDA = 0.3, 0.7
prisa({ nombre = "Prisa", palabras = "prisa", id = 288, mana = 40, f = SUAVE, voc = { "guardian" } })
prisa({ nombre = "Paso del Ciervo", palabras = "paso del ciervo", id = 289, mana = 60, f = RAPIDA, voc = { "druida" } })
prisa({ nombre = "Zancada del Pozo", palabras = "zancada del pozo", id = 290, mana = 60, f = RAPIDA, voc = { "brujo" } })
prisa({ nombre = "Prisa Arcana", palabras = "prisa arcana", id = 291, mana = 60, f = RAPIDA, voc = { "hechicero" } })
-- el Bardo (27-oct), entre las dos: ya tiene Marcha Ligera para el grupo
prisa({ nombre = "Paso de Danza", palabras = "paso de danza", id = 362, mana = 50, f = 0.5, voc = { "bardo" } })
