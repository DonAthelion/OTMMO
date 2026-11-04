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

-- Parte (d): «Sin bandera» (Odila, cima de El Lomo) con dos finales que se excluyen: AYUDAR (sb2a, sb3a) o ENTREGAR a la
-- Guardia (sb2b, sb3b, el sargento Ferro). Los dos dan una pieza épica a elegir y desbloquean raz4 «El arado robado».
local function campamento()   -- la hoguera de la cima solo existe con el mapa de la parte (d)
	local p = CalzadaBandera and CalzadaBandera.hoguera
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(1998) ~= nil
end
local function tocada(player, a, b) -- ¿empezó o terminó alguna de esas dos?
	return Misiones.enCurso(player, a) or Misiones.hecha(player, a) or Misiones.enCurso(player, b) or Misiones.hecha(player, b)
end
local EPICA = 3
local function tresEpicas(t)
	return { { t.cabeza[1], t.cabeza[2], EPICA }, { t.cuerpo[1], t.cuerpo[2], EPICA }, { t.piernas[1], t.piernas[2], EPICA } }
end
local FINAL = { [1] = tresEpicas(E17.tela), [2] = tresEpicas(E17.tela), [3] = tresEpicas(E17.cuero), [4] = tresEpicas(E17.placas) }
local CIMA = { 1346, 1713, 1369, 1766, 5 }
local A = "Sin bandera"

for _, m in ipairs({
	{
		id = "sb1", nombre = "Gente sin bandera", zona = "Calzada Vieja", cadena = A,
		da = "Brigida", recibe = "Odila", nivel = 14, nivelRec = 15, previa = "raz3", disponibleSi = campamento,
		objetivos = {
			{ tipo = "llegar", area = CIMA, texto = "Sube a la cima de El Lomo" },
			{ tipo = "hablar", npc = "Odila", texto = "Habla con quien manda en el campamento de la cima" },
		},
		recompensa = { exp = 3400, oro = 40 },
		intro = "Nuestro arado está allá arriba, en la cima de El Lomo, con los soldados. A nosotros no nos dejan subir. A ti quizá te escuchen. Se sube por la rampa del sur y luego por la de la terraza.",
		progreso = "La cima se ve desde aquí. Rampa del sur, terraza, y otra rampa al norte de la terraza.",
		final = "Así que te manda la de los colonos. Siéntate. Te voy a contar por qué estamos aquí, y luego decides tú qué haces con lo que sabes.",
	},
	{
		id = "sb2a", nombre = "Pan para desertores", zona = "Calzada Vieja", cadena = A,
		da = "Odila", recibe = "Odila", nivel = 14, nivelRec = 15, previa = "sb1",
		disponibleSi = function(p) return campamento() and not tocada(p, "sb2b", "sb3b") end,
		objetivos = { { tipo = "traer", item = 3577, n = 6, texto = "Trae 6 trozos de carne" } },
		recompensa = { exp = 3600, oro = 60 },
		intro = "Si te quedas de nuestro lado, lo primero es comer. No podemos bajar a cazar: la Guardia vigila la calzada. Seis trozos de carne. Los jabalíes del Rastrojo dan buena.",
		progreso = "Seis trozos de carne. Abajo, en el bosque del Rastrojo, sobran jabalíes.",
		final = "Esta noche cenamos caliente por primera vez en una semana. Gracias. Ahora, lo difícil.",
	},
	{
		id = "sb3a", nombre = "Fuegos en la calzada", zona = "Calzada Vieja", cadena = A,
		da = "Odila", recibe = "Odila", nivel = 15, nivelRec = 16, previa = "sb2a",
		objetivos = { { tipo = "recoger", objeto = "lena", n = 3, texto = "Enciende 3 fuegos de señal junto a la calzada, al sur de El Lomo" } },
		recompensa = { exp = 4200, oro = 80, elegir = FINAL, objetos = { { 3451, 1, "reja del arado" } } },
		intro = "Ferro sube mañana con su patrulla. Si ve fuegos al sur, junto a la calzada, pensará que bajamos hacia Juncobruma y nos buscará allí. Hay tres montones de leña preparados. Enciéndelos y vuelve.",
		progreso = "Los montones de leña están al sur de El Lomo, al borde de la calzada.",
		final = "Ya los veo arder desde aquí. Ferro morderá el anzuelo. Toma: era de mi capitán, y esto otro… es de los colonos. Devuélveselo tú, que a mí no me lo aceptarían.",
	},
	{
		id = "sb2b", nombre = "Papeles de la cima", zona = "Calzada Vieja", cadena = A,
		da = "Ferro", recibe = "Ferro", nivel = 14, nivelRec = 15, previa = "sb1",
		disponibleSi = function(p) return campamento() and not tocada(p, "sb2a", "sb3a") end,
		objetivos = { { tipo = "recoger", objeto = "pruebas", n = 3, texto = "Busca en las tiendas de la cima 3 papeles que prueben quiénes son" } },
		recompensa = { exp = 3600, oro = 60 },
		intro = "¿Has estado arriba? Entonces sabes dónde duermen. Sin pruebas el capitán no me deja subir con hombres. Tráeme sus papeles: listas, órdenes, lo que guarden en las tiendas.",
		progreso = "Las tiendas están dentro de la empalizada de la cima. Busca tres papeles.",
		final = "Sus nombres, sus puestos y la orden que se negaron a cumplir. Con esto basta. Escucha bien lo que viene ahora.",
	},
	{
		id = "sb3b", nombre = "La orden de la Brasa", zona = "Calzada Vieja", cadena = A,
		da = "Ferro", recibe = "Ferro", nivel = 15, nivelRec = 16, previa = "sb2b",
		objetivos = { { tipo = "hablar", npc = "Odila", texto = "Lleva a Odila la orden de rendición" } },
		recompensa = { exp = 4200, oro = 80, elegir = FINAL, objetos = { { 3451, 1, "reja del arado" } } },
		intro = "No quiero sangre en El Lomo. Llévale esta orden a Odila: si se entregan, serán juzgados en Vigilia y no colgados en el camino. Que decida ella.",
		progreso = "Odila está en la cima, junto a la hoguera de la empalizada.",
		final = "Bajarán mañana, sin armas. Has hecho bien, aunque no te lo parezca. Y esta reja la dejaron en el camino: dicen que es de los colonos.",
	},
	{
		id = "raz4", nombre = "El arado robado", zona = "Calzada Vieja", cadena = "Tierra nueva",
		da = "Brigida", recibe = "Brigida", nivel = 15, nivelRec = 16, previa = "raz3",
		disponibleSi = function(p) return Misiones.hecha(p, "sb3a") or Misiones.hecha(p, "sb3b") end,
		objetivos = { { tipo = "traer", item = 3451, n = 1, texto = "Devuelve la reja del arado a Brígida" } },
		recompensa = { exp = 3000, oro = 120 },
		intro = "¿Eso que traes es nuestra reja? Dámela, por lo que más quieras.",
		progreso = "La reja del arado: tráela al Rastrojo.",
		final = "Con esto araremos el campo de arriba antes de las lluvias. Cuando vuelvas, habrá pan nuestro. Gracias, de verdad.",
	},
}) do
	LISTA[#LISTA + 1] = m
end

-- Parte (e): «El mapa del Turbal» (Maela, boca este de la Galería del Turbal). Marcar 3 puntos → encontrar a Iker →
-- matar a la Madre del Turbal (élite, piso 9); las medidas son hojas del plano (2822: los de «usar con» no sirven de nodo). El cofre de la sala secreta va aparte (calzada/cofre.lua).
local function liga()   -- el mapa de la cartógrafa (su mesa) solo existe con la parte (e)
	local p = CalzadaCartografa and CalzadaCartografa.mesa
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(2822) ~= nil -- la mesa no se mueve: actionId 46511 (nodos_fijos.lua)
end
local B = "El mapa del Turbal"
for _, m in ipairs({
	{
		id = "ct1", nombre = "Medidas en la oscuridad", zona = "Calzada Vieja", cadena = B,
		da = "Maela", recibe = "Maela", nivel = 14, nivelRec = 15, disponibleSi = liga,
		objetivos = { { tipo = "recoger", objeto = "marca", n = 3, texto = "Anota 3 medidas en el plano: Gran Galería, Charcas y el paso bajo la calzada" } },
		recompensa = { exp = 3400, oro = 50 },
		intro = "Necesito tres medidas de la Galería: la sala grande, las charcas del norte y el paso que va por debajo de la calzada. Dejé una hoja del plano en cada sitio: mide y anótalo.",
		progreso = "Las tres hojas del plano: la Gran Galería, las Charcas al norte y el paso bajo la calzada, hacia el este.",
		final = "Con esto ya puedo cerrar el plano del primer piso. Solo me falta lo de abajo, y para eso necesito a Iker.",
	},
	{
		id = "ct2", nombre = "El ayudante perdido", zona = "Calzada Vieja", cadena = B,
		da = "Maela", recibe = "Maela", nivel = 15, nivelRec = 16, previa = "ct1",
		objetivos = { { tipo = "hablar", npc = "Iker", texto = "Encuentra a Iker en la Galería del Turbal" } },
		recompensa = { exp = 3600, oro = 60 },
		intro = "Iker bajó hace dos días a medir el piso de abajo y no ha vuelto. Siempre sigue el agua. Si está vivo, estará cerca de las charcas.",
		progreso = "Iker sigue el agua: busca en las Charcas, al norte de la Galería.",
		final = "¿Vivo? ¡Gracias a la Liga! ¿Y dice que la Madre teje justo donde baja el agua? Entonces hay que quitarla de en medio.",
	},
	{
		id = "ct3", nombre = "La Madre del Turbal", zona = "Calzada Vieja", cadena = B,
		da = "Maela", recibe = "Maela", nivel = 16, nivelRec = 17, previa = "ct2",
		objetivos = { { tipo = "matar", monstruo = "Madre del Turbal", n = 1, texto = "Mata a la Madre del Turbal en la hondonada del piso de abajo" } },
		recompensa = { exp = 5200, oro = 120, elegir = FINAL },
		intro = "Mientras la Madre esté en la hondonada, nadie de la Liga va a bajar. Se llega por la escalera de la Gran Galería. Lleva pociones: su veneno no perdona. Pagamos bien.",
		progreso = "La hondonada está bajando por la escalera de la Gran Galería. Lleva pociones.",
		final = "La Liga tendrá su camino bajo El Lomo, y tu nombre en el margen del mapa. Toma, te lo has ganado. Y si Iker tiene razón, detrás de la hondonada hay algo más: eso es tuyo.",
	},
}) do
	LISTA[#LISTA + 1] = m
end

-- Parte (f): «Sin cadenas» (Tarn, los Libres de Hondahierro, junto al Lago Gris). Comida → el lobo que los acecha → las
-- herramientas que perdieron en la Galería del Turbal → liberar a Urak, atrapado en las telarañas de la Sala del Turbal.
-- Los textos de Tarn son gestos: no habla nuestro idioma.
local function libres()
	local p = CalzadaLibres and CalzadaLibres.hoguera
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(1998) ~= nil
end
local L = "Sin cadenas"
for _, m in ipairs({
	{
		id = "lh1", nombre = "Gestos junto al fuego", zona = "Calzada Vieja", cadena = L,
		da = "Tarn", recibe = "Tarn", nivel = 14, nivelRec = 15, disponibleSi = libres,
		objetivos = { { tipo = "traer", item = 3600, n = 5, texto = "Trae 5 panes (Tadeo los vende en el Rastrojo)" } },
		recompensa = { exp = 3200, oro = 40 },
		intro = "*Tarn señala a los suyos, sentados alrededor del fuego, y luego tu mochila. Se lleva la mano a la boca cinco veces.*",
		progreso = "*Tarn vuelve a contar con los dedos: cinco. Se lleva la mano a la boca.*",
		final = "*Tarn reparte el pan sin quedarse nada. Luego te pone la mano en el hombro un momento.*",
	},
	{
		id = "lh2", nombre = "El lobo de la turbera", zona = "Calzada Vieja", cadena = L,
		da = "Tarn", recibe = "Tarn", nivel = 15, nivelRec = 16, previa = "lh1",
		objetivos = { { tipo = "matar", monstruo = "Lobo de Turbera", n = 1, texto = "Mata al lobo de turbera que ronda el campamento" } },
		recompensa = { exp = 3800, oro = 60 },
		intro = "*Tarn imita un aullido largo, señala la turbera al oeste y se pasa un dedo por el cuello. Luego te señala a ti.*",
		progreso = "*Tarn señala la turbera, al oeste del campamento, y enseña los dientes.*",
		final = "*Tarn huele la piel del lobo, ríe con un ruido de piedras y la cuelga en la empalizada.*",
	},
	{
		id = "lh3", nombre = "Lo que quedó atrás", zona = "Calzada Vieja", cadena = L,
		da = "Tarn", recibe = "Tarn", nivel = 15, nivelRec = 16, previa = "lh2",
		objetivos = { { tipo = "recoger", objeto = "herramientas", n = 3, texto = "Recupera 3 cajas de herramientas en la Sala del Turbal (Galería del Turbal, piso de abajo)" } },
		recompensa = { exp = 4000, oro = 70 },
		intro = "*Tarn hace como que golpea con un martillo y luego abre las manos vacías. Señala la boca este de la cueva y cuenta tres.*",
		progreso = "*Tarn señala la boca este de la cueva: tres cajas.*",
		final = "*Tarn abre las cajas una a una. Al ver los martillos se le humedecen los ojos. Luego se queda mirando la cueva, inquieto.*",
	},
	{
		id = "lh4", nombre = "Sin cadenas", zona = "Calzada Vieja", cadena = L,
		da = "Tarn", recibe = "Tarn", nivel = 16, nivelRec = 17, previa = "lh3",
		objetivos = { { tipo = "hablar", npc = "Urak", texto = "Libera a Urak de las telarañas de la Sala del Turbal" } },
		recompensa = { exp = 5000, oro = 110, elegir = FINAL },
		intro = "*Tarn levanta la mano a la altura de su hombro: alguien bajo, joven. Lo señala dentro de la cueva y se agarra las muñecas como si estuvieran atadas.*",
		progreso = "*Tarn señala la cueva y se agarra las muñecas: alguien sigue atrapado ahí dentro.*",
		final = "*Urak llega corriendo y Tarn lo levanta del suelo. Después te tiende algo envuelto en un trapo: lo único de valor que sacaron de la mina.*",
	},
}) do
	LISTA[#LISTA + 1] = m
end

for _, m in ipairs(LISTA) do
	Misiones.LISTA[#Misiones.LISTA + 1] = m
end
