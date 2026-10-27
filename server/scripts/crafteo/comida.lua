-- Platos de la Cocina (fase 4): el crafteo les pone un actionid y aquí se comen. Las acciones por
-- actionid tienen prioridad sobre la comida normal de Tibia del mismo objeto.
-- Curan al momento o dan un bono corto; un plato nuevo del mismo tipo reemplaza al anterior.

Comida = {}

local ESPERA = 2 -- segundos entre plato y plato
local STORAGE_ESPERA = 47110

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local regeneracion = Condition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
regeneracion:setParameter(CONDITION_PARAM_SUBID, 46302)
regeneracion:setParameter(CONDITION_PARAM_TICKS, 60000)
regeneracion:setParameter(CONDITION_PARAM_HEALTHGAIN, 8)
regeneracion:setParameter(CONDITION_PARAM_HEALTHTICKS, 2000)
regeneracion:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local vigor = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
vigor:setParameter(CONDITION_PARAM_SUBID, 46303)
vigor:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
vigor:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 110)
vigor:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

-- Asado de brasa (tramo 90-100): el mismo bono que el Asado del cazador, más grande y más largo; mismo subid: lo sustituye.
local vigorBrasa = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
vigorBrasa:setParameter(CONDITION_PARAM_SUBID, 46303)
vigorBrasa:setParameter(CONDITION_PARAM_TICKS, 20 * 60 * 1000)
vigorBrasa:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 115)
vigorBrasa:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

-- Platos de los tramos 20-90 (crafteo.lua, TRAMOS; actionid 46310-46317, una región cada uno): regeneran vida cada 2 s
-- durante 2 min, más cuanto más alto el tramo. Mismo subid que el Caldo de huesos: un plato de regeneración sustituye al otro.
local REGEN_TRAMOS = { 10, 15, 20, 26, 32, 38, 45, 52 } -- Tierras Altas, Cenagal, Costa, Cicatriz, Raíz, Micelio, Mesetas, Ardamar
local regenTramo = {}
for i, n in ipairs(REGEN_TRAMOS) do
	local c = Condition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
	c:setParameter(CONDITION_PARAM_SUBID, 46302)
	c:setParameter(CONDITION_PARAM_TICKS, 120000)
	c:setParameter(CONDITION_PARAM_HEALTHGAIN, n)
	c:setParameter(CONDITION_PARAM_HEALTHTICKS, 2000)
	c:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
	regenTramo[i] = c
end

local PLATOS = {
	[46301] = { texto = "Cura 60 de vida al comerlo.", comer = function(p)
		p:addHealth(60)
	end },
	[46302] = { texto = "Regenera 8 de vida cada 2 s durante 1 minuto.", comer = function(p)
		p:addCondition(regeneracion)
	end },
	[46303] = { texto = "+10 % de vida máxima durante 10 minutos.", comer = function(p)
		p:addCondition(vigor)
	end },
	[46304] = { texto = "+15 % de vida máxima durante 20 minutos.", comer = function(p)
		p:addCondition(vigorBrasa)
	end },
}

function Comida.describir(aid)
	return PLATOS[aid] and PLATOS[aid].texto or ""
end

local comer = Action()
function comer.onUse(player, item)
	local plato = PLATOS[item:getActionId()]
	if not plato then
		return false
	end
	local ahora = os.time()
	if player:getStorageValue(STORAGE_ESPERA) > ahora then
		player:sendCancelMessage(cp("Aún estás comiendo."))
		return true
	end
	player:setStorageValue(STORAGE_ESPERA, ahora + ESPERA)
	plato.comer(player)
	item:remove(1)
	player:say("Mmm.", TALKTYPE_MONSTER_SAY)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	return true
end
for i, n in ipairs(REGEN_TRAMOS) do
	PLATOS[46309 + i] = { texto = ("Regenera %d de vida cada 2 s durante 2 minutos."):format(n), comer = function(p)
		p:addCondition(regenTramo[i])
	end }
end

comer:aid(46301, 46302, 46303, 46304, 46310, 46311, 46312, 46313, 46314, 46315, 46316, 46317)
comer:register()
