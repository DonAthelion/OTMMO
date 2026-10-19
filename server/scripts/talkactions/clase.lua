-- !clase guardian | druida | hechicero
-- Para personajes sin clase (vocación 0), p. ej. los creados antes de que existieran las clases.
-- Los valores base deben coincidir con CLASES en server/cuentas/cuentas.py.
local CLASES = {
	guardian = { vocacion = 4, nombre = "Guardian", vida = 300, mana = 40 },
	druida = { vocacion = 2, nombre = "Druida", vida = 200, mana = 160 },
	hechicero = { vocacion = 1, nombre = "Hechicero", vida = 180, mana = 180 },
}

local elegirClase = TalkAction("!clase")

function elegirClase.onSay(player, words, param)
	if player:getVocation():getId() ~= 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ya tienes clase: " .. player:getVocation():getName() .. ".")
		return true
	end

	local clase = CLASES[param:lower():gsub("%s+", "")]
	if not clase then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Elige tu clase: !clase guardian, !clase druida o !clase hechicero.")
		return true
	end

	player:setVocation(clase.vocacion)
	player:setMaxHealth(clase.vida)
	player:addHealth(clase.vida)
	player:setMaxMana(clase.mana)
	player:addMana(clase.mana)
	player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ahora eres " .. clase.nombre .. ". Tus habilidades aparecen en la lista de hechizos.")
	return true
end

elegirClase:separator(" ")
elegirClase:groupType("normal")
elegirClase:register()
