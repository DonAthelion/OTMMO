-- Cinematicas con ilustraciones a pantalla completa (estilo cutscene de SNES). Diseno: vault
-- OT-MMO/cinematicas/creacion-personaje.md. Las imagenes y los textos viven en el CLIENTE
-- (modules/game_cine/cinematicas.lua): el servidor solo dice CUAL reproducir, por el opcode de Cine (107):
--   servidor -> "I|id"   abre la cinematica `id` (p. ej. "I|creacion")
-- Reutilizable para dungeons y raids: Cinematica.reproducir(jugadores, "cripta") con la tabla en el cliente.
-- La de creacion de personaje sale UNA vez por personaje, en su primer login (kv del personaje "otmmo-cine",
-- clave = id). Se marca al enviarla: si el jugador se desconecta a mitad, no se repite (la puede volver a ver
-- desde Opciones > Ayuda > Ver introduccion, que es solo del cliente). Personajes que ya existian no la reciben.
-- Este archivo es ASCII a proposito: no hay textos para el jugador.

Cinematica = Cinematica or {}
local C = Cinematica

C.OPCODE = 107 -- el de combate/cine.lua; la letra "I" no la usa nadie mas
C.ESPERA_MS = 2500 -- tras el login, para que el cliente ya tenga montada la interfaz de juego

local function kvPj(player)
	return player:kv():scoped("otmmo-cine")
end

function C.vista(player, id)
	return tonumber(kvPj(player):get(id)) == 1
end

-- jugadores: lista de Player o ids (como Cine). Sin espera: para dungeons y raids.
function C.reproducir(jugadores, id, espera)
	local lista = {}
	for _, p in ipairs(jugadores) do
		local pl = Player(p)
		if pl then lista[#lista + 1] = pl:getId() end
	end
	local function enviar()
		for _, cid in ipairs(lista) do
			local pl = Player(cid)
			if pl then pl:sendExtendedOpcode(C.OPCODE, "I|" .. id) end
		end
	end
	if espera and espera > 0 then
		addEvent(enviar, espera)
	else
		enviar()
	end
end

-- Una vez por personaje: true si la mando.
function C.unaVez(player, id, espera)
	if C.vista(player, id) then return false end
	kvPj(player):set(id, 1)
	C.reproducir({ player }, id, espera)
	return true
end

local entrar = CreatureEvent("CinematicaCreacionLogin")
function entrar.onLogin(player)
	-- getLastLoginSaved() == 0: primera vez que entra este personaje (los bots llegan con la hora puesta)
	if player:getLastLoginSaved() == 0 then
		C.unaVez(player, "creacion", C.ESPERA_MS)
	end
	return true
end
entrar:register()
