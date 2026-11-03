-- Misiones de la Calzada Vieja (nivel 12-18, entre Vigilia y Juncobruma). Plano: vault OT-MMO/mapas/diversidad-zonas.md
-- (paso 3). Cadena «Tierra nueva» de los Colonos del Rastrojo (Brígida): 3 misiones + 1 encargo diario. El premio
-- (1 de 3 piezas de tu clase, rara) va en la tercera; la cuarta («El arado robado») llega con los desertores de la
-- cima de El Lomo (parte d). Nodos de «recoger»: calzada/plano.lua (generado por calzada_rastrojo.mts).
-- Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA (orden de carga libre). Cifras PROVISIONALES.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()   -- la hoguera del campamento solo existe con el mapa de la parte (c)
	local p = CalzadaPlano and CalzadaPlano.hoguera
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(1998) ~= nil
end

-- ponytail: las piezas de nivel 17 de las Tierras Altas (las de Gorruk), en calidad rara; propias cuando haya arte
local E17 = {
	tela = { cabeza = { 829, "máscara glaciar" }, cuerpo = { 8043, "manto del chamán" }, piernas = { 823, "faldón glaciar" } },
	cuero = { cabeza = { 22129, "capucha de lobo" }, cuerpo = { 7463, "capa de mamut" }, piernas = { 7464, "calzones de mamut" } },
	placas = { cabeza = { 7462, "yelmo del norte" }, cuerpo = { 3357, "armadura de placas" }, piernas = { 3371, "grebas de caballero" } },
}
local RARA = 2
local function tres(t)
	return { { t.cabeza[1], t.cabeza[2], RARA }, { t.cuerpo[1], t.cuerpo[2], RARA }, { t.piernas[1], t.piernas[2], RARA } }
end

local LISTA = {
	{
		id = "raz1", nombre = "Surcos", zona = "Calzada Vieja", cadena = "Tierra nueva",
		da = "Brigida", recibe = "Brigida", nivel = 12, nivelRec = 13, disponibleSi = mapaPublicado,
		objetivos = { { tipo = "recoger", objeto = "semilla", n = 6, texto = "Siembra las seis parcelas del Rastrojo" } },
		recompensa = { exp = 2400, oro = 40 },
		intro = "Llegamos tarde para la siembra y somos pocos. Toma este saco de simiente: una parcela, un puñado. Son seis, al este de la hoguera. Si las sembramos hoy, comemos en primavera.",
		progreso = "Las parcelas están al este de la hoguera, dentro de la cerca. Un puñado en cada una.",
		final = "Seis surcos. Hace un año aquí había zarzas. Ahora falta que algo no se lo coma antes que nosotros.",
	},
	{
		id = "raz2", nombre = "La plaga", zona = "Calzada Vieja", cadena = "Tierra nueva",
		da = "Brigida", recibe = "Brigida", nivel = 12, nivelRec = 13, previa = "raz1",
		objetivos = { { tipo = "matar", monstruo = "Jabali del Rastrojo", n = 8, texto = "Jabalíes del Rastrojo" } },
		recompensa = { exp = 2800, oro = 50 },
		intro = "Anoche bajaron los jabalíes y removieron dos parcelas con el hocico. Salen del bosque, alrededor de la cerca. Ocho menos y dormimos tranquilos.",
		progreso = "Los jabalíes rondan el bosque, fuera de la cerca: al norte, al este y al sur.",
		final = "Tadeo dice que ya no se oyen. Buena carne, además: esta noche comemos todos.",
	},
	{
		id = "raz3", nombre = "Agua del Lomo", zona = "Calzada Vieja", cadena = "Tierra nueva",
		da = "Brigida", recibe = "Brigida", nivel = 13, nivelRec = 14, previa = "raz2",
		objetivos = {
			{ tipo = "recoger", objeto = "agua", n = 3, texto = "Llena el cubo en el Arroyo del Lomo (al sur, pasado el puente)" },
			{ tipo = "recoger", objeto = "riego", n = 6, texto = "Riega las seis parcelas" },
		},
		recompensa = { exp = 3200, oro = 60, elegir = { [1] = tres(E17.tela), [2] = tres(E17.tela), [3] = tres(E17.cuero), [4] = tres(E17.placas) } },
		intro = "Cavamos el pozo y salió arena. La simiente no aguanta otra semana seca. El agua buena está en el arroyo que baja de la turbera, al sur, donde la calzada cruza el puente. Tres viajes de cubo y riegas las seis.",
		progreso = "El arroyo está al sur, junto al puente de la calzada. Llena el cubo allí y riega las parcelas.",
		final = "Ya asoman los brotes. Toma, era de mi marido; él ya no lo va a usar y tú sí. Elige lo que te sirva. Y si un día subes a El Lomo, pregunta por nuestro arado.",
	},
	{
		id = "raz_d1", nombre = "Guardia de los surcos", zona = "Calzada Vieja",
		da = "Brigida", recibe = "Brigida", nivel = 12, nivelRec = 14, previa = "raz2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Jabali del Rastrojo", n = 6, texto = "Jabalíes del Rastrojo" } },
		recompensa = { exp = 1200, oro = 30 },
		intro = "Vuelven cada noche, como si alguien los llamara. Seis menos y el trigo aguanta un día más.",
		progreso = "Rondan el bosque alrededor de la cerca.",
		final = "Otro día de trigo. Gracias.",
	},
}

for _, m in ipairs(LISTA) do
	Misiones.LISTA[#Misiones.LISTA + 1] = m
end
