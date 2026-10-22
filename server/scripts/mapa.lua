-- Lugares del mapa del juego (tecla M, client/otclient/modules/game_mapa): el cliente los pide con «P» por el opcode
-- 113 y se le mandan como «L|[{x,y,z,icono,nombre,detalle,npc}]». «npc» enlaza el lugar con las marcas de misión (misiones.lua): el
-- mapa pinta «!» o «?» sobre ese lugar. Íconos: los PNG de game_mapa/images (templo, banco, posada, tienda, taller,
-- portal, tablon, cueva, mazmorra, faro, vigia).
-- ponytail: lista a mano con las posiciones de los scripts (npcs/, mercado, portales); si crece, sacarla de construccion.json.

local OPCODE = 113

local LUGARES = {
	-- Vigilia
	{ 1512, 1397, 7, "templo", "Templo del Último Faro", "Hermana Lys cura y guía; Corvo, maestro de clase, reinicia talentos", "Hermana Lys" },
	{ 1534, 1406, 7, "banco", "Banco de Oren", "Guarda tu oro", "Oren" },
	{ 1570, 1416, 7, "posada", "Taberna del Faro", "Brann: comida, cama y hogar para la Piedra de Hogar", "Brann" },
	{ 1578, 1416, 7, "tienda", "Tienda de Maren", "Pociones y provisiones", "Maren" },
	{ 1504, 1417, 7, "tablon", "Tablón del mercado", "Compra y vende con otros jugadores" },
	{ 1475, 1353, 7, "taller", "Talleres", "Las cinco estaciones de crafteo" },
	{ 1552, 1432, 7, "portal", "Portal de expediciones", "Tablón de expediciones a las Tierras Grises" },
	{ 1556, 1432, 7, "portal", "Portal de la Cripta", "Dungeon de 1 a 4 jugadores, una vez al día" },
	{ 1560, 1432, 7, "portal", "Sala de prueba", "Prueba tu daño contra el Centinela" },
	{ 1606, 1467, 7, "faro", "El Último Faro", "La luz que da nombre a la ciudad" },
	{ 1490, 1386, 7, "cueva", "Cloaca de Vigilia", "Ratas para los primeros niveles: usa la rejilla para bajar" },
	-- Aldea del Molino
	{ 1386, 1379, 7, "posada", "Posada del Molino", "Aldo: comida, cama y hogar para la Piedra de Hogar", "Aldo" },
	{ 1403, 1387, 7, "tienda", "Puesto de Mirta", "Flechas, cuerda y pociones", "Mirta" },
	{ 1395, 1389, 7, "tablon", "Tablón de la Aldea", "Encargos diarios", "tablon:aldea" },
	-- Bosque del Tuerto
	{ 1319, 1389, 7, "vigia", "Torre del Linde", "Edda vigila la entrada del bosque", "Edda" },
	{ 1244, 1362, 7, "cueva", "Cueva de los Contrabandistas", "Niveles 7 a 10" },
	{ 1222, 1437, 7, "cueva", "Campamento de los furtivos", "Cazadores furtivos y perros rastreadores" },
	{ 1178, 1400, 7, "mazmorra", "Fortaleza del Tuerto", "Dungeon de grupo: Varg el Tuerto" },
}

local function esc(s)
	return (s:gsub('[%c"\\]', ""))
end

-- JSON una vez al cargar, en cp1252 como todo lo que va al cliente.
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["Ú"] = "\218" }
local partes = {}
for _, l in ipairs(LUGARES) do
	partes[#partes + 1] = ('{"x":%d,"y":%d,"z":%d,"icono":"%s","nombre":"%s","detalle":"%s","npc":"%s"}')
		:format(l[1], l[2], l[3], l[4], esc(l[5]), esc(l[6]), esc(l[7] or ""))
end
local MENSAJE = ("L|[" .. table.concat(partes, ",") .. "]"):gsub("[\194-\195][\128-\191]", function(c) return CP[c] or "?" end)

-- El cliente pide la lista con «P» al empezar la partida (y al recargar el módulo).
local pedir = CreatureEvent("MapaOpcode")
function pedir.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "P" then
		player:sendExtendedOpcode(OPCODE, MENSAJE)
	end
end
pedir:register()

local entrar = CreatureEvent("MapaLogin")
function entrar.onLogin(player)
	player:registerEvent("MapaOpcode")
	return true
end
entrar:register()
