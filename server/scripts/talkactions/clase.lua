-- !clase guardian | druida | hechicero | cazador | brujo | bardo | gunslinger
-- Para personajes sin clase (vocación 0), p. ej. los creados antes de que existieran las clases.
-- Los valores base deben coincidir con CLASES en server/cuentas/cuentas.py.
-- arma/escudo: los del kit inicial de Tibia para esa vocación (send_first_items.lua), equipados en mano.
local CLASES = {
	guardian = { vocacion = 4, nombre = "Guardi\225n", vida = 300, mana = 40, arma = 7773, escudo = 3425 }, -- steel axe, dwarven shield
	druida = { vocacion = 2, nombre = "Druida", vida = 200, mana = 160, arma = 3066 }, -- snakebite rod
	hechicero = { vocacion = 1, nombre = "Hechicero", vida = 180, mana = 180, arma = 3074 }, -- wand of vortex
	cazador = { vocacion = 3, nombre = "Cazador", vida = 220, mana = 110, arma = 3350, municion = 3447 }, -- bow + 100 flechas
	brujo = { vocacion = 11, nombre = "Brujo", vida = 180, mana = 180, arma = 3074 }, -- wand of vortex (como el Hechicero)
	bardo = { vocacion = 12, nombre = "Bardo", vida = 200, mana = 140, arma = 60113 }, -- flauta de caña (instrumento de nivel 1)
	gunslinger = { vocacion = 13, nombre = "Gunslinger", vida = 210, mana = 110, arma = 60140 }, -- pistolas de chispa (nivel 1)
}

local elegirClase = TalkAction("!clase")

function elegirClase.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if player:getVocation():getId() ~= 0 then
		-- Ya tiene clase: solo le devolvemos el arma si no lleva ninguna (personajes de antes del kit).
		for _, c in pairs(CLASES) do
			if c.vocacion == player:getVocation():getId() and not player:getSlotItem(CONST_SLOT_LEFT) then
				player:addItem(c.arma, 1, true, 1, CONST_SLOT_LEFT)
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Recibes el arma de tu clase.")
				return true
			end
		end
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ya tienes clase: " .. player:getVocation():getName() .. ".")
		return true
	end

	local clase = CLASES[param:lower():gsub("%s+", "")]
	if not clase then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Elige tu clase: !clase guardian, !clase druida, !clase hechicero, !clase cazador, !clase brujo, !clase bardo o !clase gunslinger.")
		return true
	end

	player:setVocation(clase.vocacion)
	player:setMaxHealth(clase.vida)
	player:addHealth(clase.vida)
	player:setMaxMana(clase.mana)
	player:addMana(clase.mana)
	-- Sin arma no hay daño (la armadura bloquea el puño) y sin daño no hay amenaza.
	if not player:getSlotItem(CONST_SLOT_LEFT) then
		player:addItem(clase.arma, 1, true, 1, CONST_SLOT_LEFT)
	end
	if clase.escudo and not player:getSlotItem(CONST_SLOT_RIGHT) then
		player:addItem(clase.escudo, 1, true, 1, CONST_SLOT_RIGHT)
	end
	if clase.municion and not player:getSlotItem(CONST_SLOT_RIGHT) then -- carcaj con 100 flechas (la munición va en el carcaj)
		local carcaj = player:addItem(35562, 1, true, 1, CONST_SLOT_RIGHT)
		if carcaj then
			carcaj:addItem(clase.municion, 100)
		end
	end
	player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ahora eres " .. clase.nombre .. ". Tus habilidades aparecen en la lista de hechizos.")
	return true
end

elegirClase:separator(" ")
elegirClase:groupType("normal")
elegirClase:register()
