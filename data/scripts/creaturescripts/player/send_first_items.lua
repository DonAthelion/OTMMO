-- OT-MMO: kit inicial propio por clase (Guardián = knight, Druida = druid, Hechicero = sorcerer, Cazador = paladin).
-- Cada clase viste su tipo de armadura (server/scripts/equipo/equipo.lua): tela los magos, cuero el Cazador y placas el
-- Guardián. Es el escalón más bajo: lo siguiente sale del crafteo y de los dungeons.
-- Las armas deben coincidir con CLASES en server/scripts/talkactions/clase.lua.
local TELA = { { 3566, 1 }, { 3573, 1 }, { 3560, 1 }, { 3551, 1 } } -- túnica roja, sombrero de mago, faldón, sandalias
local CUERO = { { 3361, 1 }, { 3355, 1 }, { 3559, 1 }, { 3552, 1 } } -- armadura, gorro, pantalones, botas de cuero
local PLACAS = { { 3358, 1 }, { 3352, 1 }, { 3558, 1 } } -- cota, yelmo y calzas de malla
local MOCHILA = {
	{ 3003, 1 }, -- cuerda
	{ 7876, 5 }, -- poción de vida pequeña
	{ 3600, 5 }, -- pan
}

local function kit(armas, ropa, extra)
	local items = {}
	for _, i in ipairs(armas) do
		items[#items + 1] = i
	end
	for _, i in ipairs(ropa) do
		items[#items + 1] = i
	end
	local container = {}
	for _, i in ipairs(MOCHILA) do
		container[#container + 1] = i
	end
	for _, i in ipairs(extra or {}) do
		container[#container + 1] = i
	end
	return { items = items, container = container }
end

local config = {
	[VOCATION.ID.NONE] = { container = MOCHILA }, -- sin clase: elige con !clase y recibe el arma ahí
	[VOCATION.ID.KNIGHT] = kit({ { 7773, 1 }, { 3425, 1 } }, PLACAS), -- Guardián: hacha y escudo
	[VOCATION.ID.DRUID] = kit({ { 3066, 1 } }, TELA, { { 268, 5 } }), -- Druida: vara y 5 pociones de maná
	[VOCATION.ID.SORCERER] = kit({ { 3074, 1 } }, TELA, { { 268, 5 } }), -- Hechicero: varita y 5 pociones de maná
	[11] = kit({ { 3074, 1 } }, TELA, { { 268, 3 }, { 7876, 3 } }), -- OT-MMO Brujo: varita; menos maná (tiene Tributo Gris) y 3 de vida
	-- Cazador: arco, carcaj en la mano derecha con 100 flechas (en 15.x la munición va en el carcaj) y 3 de maná
	[VOCATION.ID.PALADIN] = kit({ { 3350, 1 }, { 35562, 1, CONST_SLOT_RIGHT, { 3447, 100 } } }, CUERO, { { 268, 3 } }),
}

EquipoFuentes = EquipoFuentes or {} -- columna «fuente» del panel de equipo
for _, c in pairs(config) do
	for _, i in ipairs(c.items or {}) do
		table.insert(EquipoFuentes, { "Kit inicial", { i[1] } })
	end
end

local sendFirstItems = CreatureEvent("SendFirstItems")

function sendFirstItems.onLogin(player)
	local targetVocation = config[player:getVocation():getId()]
	if not targetVocation or player:getLastLoginSaved() ~= 0 then
		return true
	end

	if targetVocation.items then
		for i = 1, #targetVocation.items do
			local it = targetVocation.items[i]
			if it[3] then -- OT-MMO: ranura fija (el carcaj); it[4] = lo que va dentro (las flechas)
				local puesto = player:addItem(it[1], it[2], true, 1, it[3])
				if puesto and it[4] then
					puesto:addItem(it[4][1], it[4][2])
				end
			else
				player:addItem(it[1], it[2])
			end
		end
	end

	local backpack = player:addItem(2854)
	if not backpack then
		return true
	end

	if targetVocation.container then
		for i = 1, #targetVocation.container do
			backpack:addItem(targetVocation.container[i][1], targetVocation.container[i][2])
		end
	end
	return true
end

sendFirstItems:register()
