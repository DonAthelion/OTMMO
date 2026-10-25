-- Pistas del faro (Etapa B, 22-oct; vault OT-MMO/lore/etapa-b-avance.md). Cadena «Nueve rayos»: puentes cortos que
-- NO reescriben las misiones existentes. Resuelve el anzuelo de «edda_cartas» («el sello es del puerto de Vigilia…
-- Esto no acaba aquí»), lleva al farero del Último Faro (Anselmo, npcs/vigilia.lua) y conecta Hondahierro con las
-- marcas de nueve rayos. Regla de la Biblia §5 para el tramo 1-20: problema material y cercano (piezas del faro
-- robadas, hierro comprado en secreto, marcas raras); NUNCA se dice qué es el Pozo.
-- Formato de cada misión: misiones/datos.lua. Se AÑADE a Misiones.LISTA (Canary carga los scripts sin orden fijo).
-- Experiencia: región 1 +900 (de 6 570 a 7 470), región 2 +4 000 (de 58 000 a 62 000), puente de la Cripta 3 500.
-- Los objetos de lectura (medallón y registro de envíos) los da pistas_faro.lua al derrotar al jefe.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

-- El Último Faro: torre de 7 × 7 en el cabo (rehacer_vigilia.mts, FARO_C 1606,1467, puerta 1606,1464)
local FARO = { 1603, 1464, 1609, 1470, 7 }

local LISTA = {
	-- Región 1 (niveles 8-10): del sello de las cartas al farero ------------------------------------------------------
	{
		id = "faro_sello", nombre = "El sello del puerto", zona = "Vigilia", cadena = "Nueve rayos",
		da = "Edda", recibe = "Maren", nivel = 8, nivelRec = 9, previa = "edda_cartas",
		objetivos = { { tipo = "hablar", npc = "Brann", texto = "Pregunta a Brann por el sello, en la taberna del puerto" } },
		recompensa = { exp = 200, oro = 20 },
		intro = "Esas cartas llevan el sello del puerto de Vigilia, y no me gusta nada. Yo no puedo dejar la torre. Baja al puerto con una de ellas: Brann oye todo lo que se dice en su taberna, y Maren conoce cada sello que entra por el malecón.",
		progreso = "Brann, en la taberna del puerto; Maren, en la tienda de al lado. Enséñales la carta.",
		final = "Déjame ver... Sí: es el sello del almacén del malecón, el que se usaba para las cargas del faro. Ese almacén lleva cerrado desde la primavera. Y mira junto al lacre: nueve rayos alrededor de una llama. He visto esa marca en cajas que bajan de noche por el muelle.",
	},
	{
		id = "faro_cajas", nombre = "Cajas con nueve rayos", zona = "Bosque del Tuerto", cadena = "Nueve rayos",
		da = "Maren", recibe = "Maren", nivel = 8, nivelRec = 9, previa = "faro_sello",
		objetivos = {
			{ tipo = "botin", monstruo = "Contrabandista", n = 3, prob = 50, texto = "Cajas con la marca de nueve rayos" },
			{ tipo = "botin", monstruo = "Saqueador", n = 3, prob = 50, texto = "Piezas envueltas en arpillera" },
		},
		recompensa = { exp = 450, oro = 40, objetos = { { 7876, 3, "poción de vida pequeña" } } },
		intro = "Si esas cajas salen del malecón, terminan en algún sitio, y los contrabandistas de la cueva del bosque reciben de todo. Tráeme tres cajas con esa marca, y lo que los saqueadores carguen envuelto aparte.",
		progreso = "La cueva de los contrabandistas está al noroeste del bosque, bajo la colina. Busca la marca: nueve rayos alrededor de una llama.",
		final = "Cristal pulido, cercos de hierro, eslabones de una cadena de contrapeso... Esto no es mercancía: son piezas de la linterna del faro. Alguien lo está desmontando a escondidas y se lo vende al Tuerto, o a quien pague más. Esto tiene que verlo Anselmo, el farero.",
	},
	{
		id = "faro_farero", nombre = "El guardián de la linterna", zona = "Vigilia", cadena = "Nueve rayos",
		da = "Maren", recibe = "Anselmo", nivel = 9, nivelRec = 10, previa = "faro_cajas",
		objetivos = { { tipo = "llegar", area = FARO, texto = "Sigue el espigón hasta el Último Faro, en el cabo" } },
		recompensa = { exp = 250, oro = 30 },
		intro = "Anselmo vive en el faro, al final del espigón de piedra, en el cabo. Casi nunca baja. Llévale estas piezas y cuéntale de dónde salieron.",
		progreso = "Desde el malecón, sigue el espigón de piedra hacia el sureste hasta la torre del cabo. Anselmo está dentro.",
		final = "¿Mis cercos? ¿Mi cristal? Llevo meses pidiendo piezas al almacén y me contestan que no hay. Claro que no hay: las venden por la puerta de atrás. Fíjate en la placa de la puerta: la misma marca, nueve rayos. Nadie recuerda por qué la lleva la torre. Sin piezas, la luz tiembla. Y lo que más falta es el hierro de los cercos: solo sirve el de Hondahierro, en las minas del norte. Si un día cruzas el Paso, pregunta quién se lo lleva.",
	},

	-- Región 2 (niveles 15-19): el comprador sin rostro del hierro de Hondahierro --------------------------------------
	{
		id = "dun_hierro", nombre = "Hierro para nadie", zona = "Tierras Altas", cadena = "Nueve rayos",
		da = "Dunmar", recibe = "Torvald", nivel = 15, nivelRec = 17, previa = "dun4",
		objetivos = { { tipo = "botin", monstruo = "Orco Minero", n = 4, prob = 50, texto = "Lingotes con la marca de nueve rayos" } },
		recompensa = { exp = 1800, oro = 60 },
		intro = "Hay algo que no te conté. Los orcos no pican mi veta por gusto: funden el hierro ahí abajo y alguien se lo compra. He visto lingotes con una marca rara. Quítales unos cuantos a los mineros del primer piso y llévaselos a Torvald: él sabe leer el hierro.",
		progreso = "Los orcos mineros trabajan en el primer piso de la mina. Torvald está en la herrería del fuerte.",
		final = "Hierro de Hondahierro, fundido con prisa por manos orcas. Y la marca, mira: nueve rayos alrededor de una llama. Un orco no marca nada; esto lo pide quien paga. Alguien compra toda la veta sin dar la cara y les paga en armas. Hace un año me ofrecieron plata del puerto por todo mi hierro, y preferí no preguntar.",
	},
	{
		id = "dun_registro", nombre = "El registro de envíos", zona = "Tierras Altas", cadena = "Nueve rayos",
		da = "Torvald", recibe = "Anselmo", nivel = 17, nivelRec = 19, previa = "dun_hierro",
		objetivos = {
			{ tipo = "botin", monstruo = "Gorruk Rompehielos", n = 1, prob = 100, texto = "Registro de envíos del salón de Gorruk (grupo de 4)", donde = { 1640, 1121, 10, 3 } }, -- portal del salón
		},
		recompensa = { exp = 2200, oro = 80 },
		intro = "Si alguien paga a los Colmillos, Gorruk lo sabe: un caudillo así no entrega hierro sin contarlo. Cuando bajes a por él con tu grupo, busca sus papeles. Y lo que encuentres no me lo traigas a mí: llévaselo a Anselmo, el farero de Vigilia. Dicen que su faro vive de este hierro.",
		progreso = "El portal del salón está en el fondo de la mina. Con el registro en la mano, ve a ver a Anselmo al Último Faro de Vigilia.",
		final = "Cargas y cargas de hierro, todas con los nueve rayos y todas al almacén del malecón: el mismo sello de las cartas del bosque. No es un ladrón suelto. Alguien está juntando todo lo que hace falta para mantener una linterna como la mía. ¿Para levantar otra? ¿O para que esta se quede sin nada? Guarda ese registro. Esto no lo sabe nadie más.",
	},

	-- Puente de la Cripta del Rey Hueco (nivel 22-26 desde el 24-oct; antes 18-22) ---------------------------------------------
	{
		id = "faro_medallon", nombre = "El medallón apagado", zona = "Vigilia", cadena = "Nueve rayos",
		da = "Anselmo", recibe = "Anselmo", nivel = 22, nivelRec = 24, previa = "faro_farero",
		objetivos = {
			{ tipo = "matar", monstruo = "Rey Hueco", n = 1, texto = "Rey Hueco, en la Cripta (portal del malecón, grupo de 4)", donde = { 1556, 1432, 7, 3 } },
		},
		recompensa = { exp = 3500, oro = 150 },
		intro = "Antes de que hubiera puerto ya había cripta. Dicen que abajo hay un rey que no deja pasar a nadie y repite siempre las mismas palabras. Mi maestro me contó que llevaba al cuello la misma marca que mi puerta. Yo ya no tengo piernas para bajar. Tú, con buena compañía, quizá sí.",
		progreso = "El portal de la cripta está en el malecón, junto a los otros dos. No bajes solo: reúne un grupo de cuatro.",
		final = "Déjame verlo... Nueve rayos, y solo uno conserva el oro. Uno. Como si los otros ocho se hubieran apagado. No sé qué es esto, pero es más viejo que Vigilia. Guárdalo bien: vamos a necesitar a alguien que sepa leerlo.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
