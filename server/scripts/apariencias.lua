-- Atuendos por clase (22-oct). server/xml/outfits.xml deja abierto solo el Ciudadano; aquí se dan al entrar los dos
-- atuendos de cada clase. El resto (Noble, Oriental, Pirata, Asesino, Mendigo, Nórdico...) se desbloquea jugando:
-- Apariencias.desbloquear(player, looktype) desde la recompensa de un dungeon, raid u objeto.
-- La misma tabla está en server/cuentas/cuentas.py (creación) y en client_entergame/crearPersonaje.lua (vista).
-- Razas (25-oct): esto es para el Humano. Orco, Elfo y Enano visten solo los de su raza (server/scripts/razas/razas.lua).
Apariencias = Apariencias or {}

-- vocación -> { {hombre, mujer}, ... }
Apariencias.CLASE = {
	[4] = { { 131, 139 }, { 134, 142 } }, -- Guardián: Caballero, Guerrero
	[2] = { { 144, 148 }, { 1824, 1825 } }, -- Druida: Druida, Monje
	[1] = { { 130, 138 }, { 145, 149 } }, -- Hechicero: Mago, Hechicero Arcano
	[3] = { { 129, 137 }, { 143, 147 } }, -- Cazador: Cazador, Bárbaro
	[11] = { { 154, 158 }, { 133, 141 } }, -- Brujo: Chamán, Invocador
	[12] = { { 273, 270 }, { 2100, 2101 } }, -- Bardo: Bufón y Trovador (propio, arte/bardo/atuendos)
	[13] = { { 151, 155 }, { 2102, 2103 } }, -- Gunslinger: Pirata y Pistolero (propio, arte/gunslinger/atuendos)
}

function Apariencias.desbloquear(player, looktype)
	if not player:hasOutfit(looktype) then
		player:addOutfit(looktype)
		return true
	end
	return false
end

local entrar = CreatureEvent("AparienciasLogin")
function entrar.onLogin(player)
	if Razas and Razas.atuendos(player) then
		return true -- no humano: sus atuendos los da razas.lua
	end
	for _, par in ipairs(Apariencias.CLASE[player:getVocation():getId()] or {}) do
		player:addOutfit(par[1])
		player:addOutfit(par[2])
	end
	return true
end
entrar:register()
