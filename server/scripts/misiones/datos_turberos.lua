-- Marismas (d): «Los secaderos de Ivo», cadena secundaria del Campamento de los Turberos (nivel 22-26). El campamento
-- y su hoguera los pone tools/map-editor/scripts/cenagal_turberos.mts; la loma, cenagal_otero.mts. Tres pasos: panes de
-- turba para los secaderos, espantar a las garzas que anidan en ellos y subir al Otero de las Garzas a ver de dónde
-- vienen. Premio: una pieza rara de nivel 24 de tu clase, a elegir (las mismas de la cadena principal, en rara).
-- Formato: misiones/datos.lua. Cifras PROVISIONALES.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local E24 = { -- las de nivel 24 de las Marismas (misiones/datos_cenagal.lua)
	tela = { cabeza = { 830, "capucha del junco" }, cuerpo = { 8064, "abrigo de juncos" } },
	cuero = { cabeza = { 10385, "casco de la turbera" }, cuerpo = { 8044, "capa del anguilero" } },
	placas = { cabeza = { 3390, "yelmo del peaje" }, cuerpo = { 3370, "coraza del peaje" } },
}
local RARA = 2
local function dos(t)
	return { { t.cabeza[1], t.cabeza[2], RARA }, { t.cuerpo[1], t.cuerpo[2], RARA } }
end
local PREMIO = { [1] = dos(E24.tela), [2] = dos(E24.tela), [3] = dos(E24.cuero), [4] = dos(E24.placas) }

local function campamento() -- la hoguera solo existe con el mapa de la parte (d)
	local t = Tile(Position(1309, 2049, 7))
	return t ~= nil and t:getItemById(1998) ~= nil
end
local CIMA = { 1286, 2152, 1303, 2166, 5 } -- la cima del Otero de las Garzas (garcera y mirador)
local R = "Los secaderos de Ivo"

for _, m in ipairs({
	{
		id = "tu1", nombre = "Turba para los secaderos", zona = "Marismas de Cenagal", cadena = R,
		da = "Ivo", recibe = "Ivo", nivel = 22, nivelRec = 23, disponibleSi = campamento,
		objetivos = { { tipo = "recoger", objeto = "pan_turba", n = 5, texto = "Panes de turba de las Turberas" } },
		recompensa = { exp = 8000, oro = 70 },
		intro = "Los secaderos están vacíos y Vigilia quiere turba seca antes de las lluvias. Carga cinco panes en las Turberas, al oeste y al sur del campamento.",
		progreso = "Los panes de turba están apilados por las Turberas, al oeste y al sur de aquí.",
		final = "Cinco panes. A los bastidores con ellos: en tres días, turba que arde.",
	},
	{
		id = "tu2", nombre = "Garzas en los bastidores", zona = "Marismas de Cenagal", cadena = R,
		da = "Ivo", recibe = "Ivo", nivel = 23, nivelRec = 24, previa = "tu1",
		objetivos = { { tipo = "matar", monstruo = "Garza Zancuda", n = 8, texto = "Garzas zancudas" } },
		recompensa = { exp = 9500, oro = 80 },
		intro = "Las garzas se posan en los secaderos, tiran los panes y lo ensucian todo. Antes no bajaban tanto. Espanta a ocho: rondan los Juncales y el Otero.",
		progreso = "Las garzas zancudas rondan los Juncales del Norte y el Otero de las Garzas, al sur.",
		final = "Ocho menos. Pero siguen viniendo del sur, del Otero. Allí arriba anidan, y algo las ha echado.",
	},
	{
		id = "tu3", nombre = "La garcera del Otero", zona = "Marismas de Cenagal", cadena = R,
		da = "Ivo", recibe = "Ivo", nivel = 24, nivelRec = 26, previa = "tu2",
		objetivos = { { tipo = "llegar", area = CIMA, texto = "Sube a la garcera, en la cima del Otero de las Garzas" } },
		recompensa = { exp = 12000, oro = 120, elegir = PREMIO },
		intro = "El Otero es la única loma de la ciénaga, entre las Turberas y el Bosque Ahogado. Se sube por la rampa del sur o por la cuerda del este, y a la cima por la rampa del norte. Sube a la garcera y dime qué ves.",
		progreso = "La cima del Otero: rampa del sur o cuerda del este hasta la terraza, y la rampa del norte hasta arriba.",
		final = "¿El campanario se ve desde allí arriba? Entonces las garzas huyen de lo mismo que nosotros. Toma, para que no bajes desnudo a los cortes.",
	},
}) do
	Misiones.LISTA[#Misiones.LISTA + 1] = m
end
