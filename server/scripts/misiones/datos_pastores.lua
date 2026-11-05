-- Tierras Altas (e): «El rebaño de Aldra», la cadena de los Pastores del Collado (nivel 12-16). Campamento al pie sur del
-- Macizo del Rompehielo, junto al nacimiento del Río del Deshielo (tools/map-editor/scripts/altas_pastores.mts; puntos en
-- tierras_altas/pastores_plano.lua). Tres pasos: rastros de las cabras en las terrazas del macizo, los lobos invernales
-- y subir al mirador a encender la señal. Premio: una pieza rara de nivel 17 de tu clase, cabeza o cuerpo (el arma de
-- la región sigue siendo solo la de Gorruk). Formato: misiones/datos.lua. Cifras PROVISIONALES.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local E17 = { -- las mismas de nivel 17 de las Tierras Altas (misiones/datos_tierras_altas.lua)
	tela = { cabeza = { 829, "máscara glaciar" }, cuerpo = { 8043, "manto del chamán" } },
	cuero = { cabeza = { 22129, "capucha de lobo" }, cuerpo = { 7463, "capa de mamut" } },
	placas = { cabeza = { 7462, "yelmo del norte" }, cuerpo = { 3357, "armadura de placas" } },
}
local RARA = 2
local function dos(t)
	return { { t.cabeza[1], t.cabeza[2], RARA }, { t.cuerpo[1], t.cuerpo[2], RARA } }
end
local PREMIO = { [1] = dos(E17.tela), [2] = dos(E17.tela), [3] = dos(E17.cuero), [4] = dos(E17.placas) }

local function campamento() -- la hoguera solo existe con el mapa de la parte (e)
	local p = AltasPastores and AltasPastores.hoguera
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(1998) ~= nil
end
local function senalEncendida() -- el brasero del mirador arde (tierras_altas/senal.lua: 2114 apagado, 2110 encendido)
	local t = Tile(Position(1426, 1115, 4))
	return t ~= nil and t:getItemById(2110) ~= nil
end
local MIRADOR = AltasPastores and AltasPastores.mirador or { 1422, 1111, 1430, 1119, 4 }
local R = "El rebaño de Aldra"

for _, m in ipairs({
	{
		id = "pa1", nombre = "Cabras en la ventisca", zona = "Tierras Altas", cadena = R,
		da = "Aldra", recibe = "Aldra", nivel = 12, nivelRec = 13, disponibleSi = campamento,
		objetivos = { { tipo = "recoger", objeto = "cabra", n = 4, texto = "Sigue el rastro de las 4 cabras por las terrazas del macizo" } },
		recompensa = { exp = 2600, oro = 50 },
		intro = "La ventisca de anoche me espantó el rebaño entero. Se suben al macizo cuando tienen miedo, las muy tontas. Busca los mechones de pelo en las terrazas: donde hay pelo, hay cabra. Son cuatro.",
		progreso = "Las terrazas del macizo: se sube por la rampa del sur o por la cuerda del este. Mira bien entre las piedras.",
		final = "¡Las cuatro! Bajaron detrás de ti como si nada. Ya les cerré la portilla.",
	},
	{
		id = "pa2", nombre = "Lobos del collado", zona = "Tierras Altas", cadena = R,
		da = "Aldra", recibe = "Aldra", nivel = 13, nivelRec = 14, previa = "pa1",
		objetivos = { { tipo = "matar", monstruo = "Lobo Invernal", n = 8, texto = "Lobos invernales" } },
		recompensa = { exp = 3200, oro = 60 },
		intro = "Las cabras no subieron solas al macizo: algo las asustó, y no fue solo el viento. Los lobos invernales bajan de las cumbres cuando hace frío. Ocho menos y el corral duerme tranquilo.",
		progreso = "Los lobos rondan las cumbres y las terrazas del macizo.",
		final = "Esta noche no aúlla nadie. Gracias. Mi abuelo decía que los lobos solo bajan cuando la señal está apagada...",
	},
	{
		id = "pa3", nombre = "La señal del Rompehielo", zona = "Tierras Altas", cadena = R,
		da = "Aldra", recibe = "Aldra", nivel = 14, nivelRec = 16, previa = "pa2",
		objetivos = { { tipo = "llegar", area = MIRADOR, texto = "Sube al mirador del Rompehielo y enciende la señal", si = senalEncendida } },
		recompensa = { exp = 4500, oro = 100, elegir = PREMIO },
		intro = "En la cima del macizo hay un brasero viejo: la señal. Antes se encendía cada invierno, para que los pastores de abajo supieran que alguien vigilaba. Nadie sube ya. Sube tú y enciéndela. Si llega la ventisca, es lo único que la para.",
		progreso = "Por la rampa del sur, terraza a terraza, hasta la cima. El brasero está en el mirador.",
		final = "¡La vi arder desde aquí abajo! Toma: era de mi hermano, que subía a encenderla cada invierno. A ti te servirá más que a mí.",
	},
}) do
	Misiones.LISTA[#Misiones.LISTA + 1] = m
end
