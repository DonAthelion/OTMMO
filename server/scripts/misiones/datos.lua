-- Misiones (decisiones del usuario, 22-oct): cadenas de historia por zona (5-8 misiones que guían por el
-- contenido) + encargos repetibles en el tablón de cada poblado. Las da un NPC con «!» encima y se entregan a un
-- NPC con «?» (o al tablón). Motor: misiones.lua. Ventana, diario y seguimiento: client/.../game_misiones.
--
-- Campos de una misión:
--   id, nombre, zona, cadena (opcional), da / recibe (nombre del NPC o "tablon:<id>"), nivel (mínimo), previa (id)
--   repetible = "diaria" (opcional)
--   objetivos = { { tipo = "matar", monstruo = "Lobo", n = 8, texto = "Lobos del linde" },
--                 { tipo = "traer", item = 3577, n = 3, texto = "Trozos de carne" },   -- se quitan al entregar
--                 { tipo = "hablar", npc = "Oren", texto = "Habla con Oren en el banco" },
--                 { tipo = "llegar", area = { x0, y0, x1, y1, z }, texto = "Llega a la Aldea" } }
--   recompensa = { exp = n, oro = n, objetos = { { id, n, "nombre en español" } }, porClase = { [voc] = { id, "nombre" } }, calidad = 1 }
--   textos: intro (al ofrecer), progreso (si hablas antes de terminar), final (al entregar)
-- Experiencia: la cadena de Vigilia da ~1,5 niveles a un personaje de nivel 1-5 (curva de Tibia: nivel 3 = 200,
-- nivel 4 = 400, nivel 5 = 700).

Misiones = Misiones or {}

-- Aldea del Molino y Torre del Linde: rehacer_vigilia.mts (POSADA 1384-1395 × 1377-1386; TORRE_LINDE 1313-1317 × 1386-1390)
local ALDEA = { 1372, 1372, 1410, 1398, 7 }

-- Los tablones (objetos del mundo que dan y reciben encargos, «tablon:<id>») se definen en misiones.lua.

Misiones.LISTA = {
	-- Cadena «El Último Faro» (Vigilia, niveles 1-5) ---------------------------------------------------------------
	{
		id = "faro1", nombre = "La llama del Faro", zona = "Vigilia", cadena = "El Último Faro",
		da = "Hermana Lys", recibe = "Brann", nivel = 1,
		objetivos = {
			{ tipo = "hablar", npc = "Oren", texto = "Preséntate a Oren, en el banco" },
			{ tipo = "hablar", npc = "Brann", texto = "Preséntate a Brann, en la taberna del puerto" },
		},
		recompensa = { exp = 30, oro = 15 },
		intro = "Llegas con el polvo del camino y la luz del Faro en los ojos. Vigilia no pregunta de dónde vienes, pero sí quién eres. Preséntate a Oren, que guarda el oro de todos junto a la plaza, y a Brann, que da pan y cama en la taberna del puerto. Ellos sabrán qué hacer contigo.",
		progreso = "¿Ya hablaste con Oren y con Brann? El banco está junto a la plaza; la taberna, bajando al puerto.",
		final = "¡Así que te manda Lys! Pasa, pasa. Si un día te pierdes, vuelve aquí: dime «hogar» y la Piedra de Hogar te traerá a esta taberna.",
	},
	{
		id = "faro2", nombre = "Un paquete para el Molino", zona = "Vigilia", cadena = "El Último Faro",
		da = "Brann", recibe = "Maren", nivel = 1, previa = "faro1",
		objetivos = {
			{ tipo = "hablar", npc = "Maren", texto = "Recoge el paquete de Maren, en el muelle" },
		},
		recompensa = { exp = 50, oro = 20 },
		intro = "Aldo, el posadero de la Aldea del Molino, me pidió especias del sur y Maren las tiene guardadas en su tienda del muelle. Yo no puedo dejar la barra. ¿Las recoges tú? Maren te dirá lo demás.",
		progreso = "Maren tiene la tienda junto al muelle, al lado de la taberna. No tiene pérdida.",
		final = "Las especias de Brann, sí. Aquí las tienes, bien atadas. Antes de irte, llévate pociones: el camino al Molino es corto, pero el bosque que hay detrás no perdona.",
	},
	{
		id = "faro3", nombre = "El camino del Molino", zona = "Vigilia", cadena = "El Último Faro",
		da = "Maren", recibe = "Aldo", nivel = 1, previa = "faro2",
		objetivos = {
			{ tipo = "llegar", area = ALDEA, texto = "Sigue el Camino del Molino hasta la Aldea" },
			{ tipo = "hablar", npc = "Aldo", texto = "Entrega las especias a Aldo, en la posada" },
		},
		recompensa = { exp = 90, oro = 25, objetos = { { 7876, 3, "poción de vida pequeña" } } },
		intro = "Sal por la puerta oeste y sigue el Camino del Molino: cruzas el arroyo y llegas a la Aldea. Aldo está en la posada, detrás de la barra. Y no te quedes mirando el bosque más de la cuenta.",
		progreso = "La Aldea del Molino está al oeste, pasando el puente del arroyo. Aldo, en la posada.",
		final = "¡Por fin, las especias! Esta noche habrá sopa de verdad. Toma, para el camino: pociones de las buenas. Y si quieres ganarte el pan aquí, tengo trabajo para ti.",
	},
	{
		id = "faro4", nombre = "Ratas en el linde", zona = "Aldea del Molino", cadena = "El Último Faro",
		da = "Aldo", recibe = "Aldo", nivel = 2, previa = "faro3",
		objetivos = {
			{ tipo = "matar", monstruo = "Rata", n = 8, texto = "Ratas del linde" },
			{ tipo = "matar", monstruo = "Serpiente", n = 4, texto = "Serpientes del linde" },
		},
		recompensa = {
			exp = 200, oro = 40, calidad = 1,
			porClase = {
				[1] = { 10386, "zapatos de Zaoan" }, [2] = { 10386, "zapatos de Zaoan" },
				[3] = { 3550, "botas remendadas" }, [4] = { 3354, "yelmo de latón" },
			},
		},
		intro = "Las ratas y las serpientes del linde ya se meten en los graneros. Pasa la Torre del Linde, al oeste, y límpiame la entrada del bosque: ocho ratas y cuatro serpientes. Más adentro hay lobos y bandidos; eso es otra historia.",
		progreso = "¿Todavía hay ratas en el linde? Sigue el camino hasta la Torre del Linde: allí empieza el bosque.",
		final = "Buen trabajo. Toma, algo mejor para ti que esos trapos. Si vas a seguir hacia el bosque, ten cuidado: los lobos cazan en pareja y, al fondo, la Fortaleza del Tuerto no es sitio para ir solo. En el tablón de la Aldea siempre hay encargos.",
	},

	-- Cadena «La sombra del Tuerto» (Bosque del Tuerto, niveles 4-10; la da Edda en la Torre del Linde) ----------
	{
		id = "bosque1", nombre = "La vigía del linde", zona = "Bosque del Tuerto", cadena = "La sombra del Tuerto",
		da = "Aldo", recibe = "Edda", nivel = 4, previa = "faro4",
		objetivos = {
			{ tipo = "hablar", npc = "Edda", texto = "Preséntate a Edda, en la Torre del Linde" },
		},
		recompensa = { exp = 150, oro = 20 },
		intro = "Si vas a meterte en el bosque, preséntate antes a Edda, la vigía de la Torre del Linde. Lleva años mirando entre esos árboles y sabe por dónde se mueve cada lobo y cada bandido. Dile que vas de mi parte.",
		progreso = "La Torre del Linde está al final del camino, al oeste. Edda casi nunca baja de su puesto.",
		final = "¿Te manda Aldo? Bien. Me sobran ojos y me faltan brazos. El bosque se volvió peligroso desde que el Tuerto se hizo fuerte en la vieja fortaleza.",
	},
	{
		id = "bosque2", nombre = "Colmillos en el linde", zona = "Bosque del Tuerto", cadena = "La sombra del Tuerto",
		da = "Edda", recibe = "Edda", nivel = 4, previa = "bosque1",
		objetivos = {
			{ tipo = "matar", monstruo = "Lobo", n = 10, texto = "Lobos del linde" },
		},
		recompensa = { exp = 350, oro = 35 },
		intro = "Los lobos ya no huyen de las antorchas: alguien los alimenta para que guarden el camino. Mata diez antes de que se acostumbren a la carne de viajero.",
		progreso = "Los lobos cazan en pareja entre los primeros árboles. Pelea con la espalda contra un tronco.",
		final = "Diez menos. Fíjate en esto: algunos llevaban collar. Alguien los está criando.",
	},
	{
		id = "bosque3", nombre = "Los furtivos", zona = "Bosque del Tuerto", cadena = "La sombra del Tuerto",
		da = "Edda", recibe = "Edda", nivel = 5, previa = "bosque2",
		objetivos = {
			{ tipo = "matar", monstruo = "Cazador Furtivo", n = 5, texto = "Cazadores furtivos" },
			{ tipo = "matar", monstruo = "Perro Rastreador", n = 3, texto = "Perros rastreadores" },
		},
		recompensa = { exp = 450, oro = 45, objetos = { { 7876, 3, "poción de vida pequeña" } } },
		intro = "Los collares son de los cazadores furtivos del campamento del sur. Crían perros para el Tuerto y le venden pieles. Desármalos: cinco furtivos y tres de sus perros rastreadores.",
		progreso = "El campamento de los furtivos está al sur del camino, entre los árboles. Los perros te olerán antes de que los veas.",
		final = "Entre sus cosas había un mapa con una cueva marcada al noroeste. Contrabando. El Tuerto no solo roba: comercia.",
	},
	{
		id = "bosque4", nombre = "La cueva de los contrabandistas", zona = "Bosque del Tuerto", cadena = "La sombra del Tuerto",
		da = "Edda", recibe = "Edda", nivel = 7, previa = "bosque3",
		objetivos = {
			{ tipo = "llegar", area = { 1236, 1354, 1252, 1370, 8 }, texto = "Baja a la cueva, al noroeste bajo la colina" }, -- construccion.json bosque.rampa 1244,1362,8
			{ tipo = "matar", monstruo = "Contrabandista", n = 6, texto = "Contrabandistas" },
			{ tipo = "matar", monstruo = "Saqueador", n = 4, texto = "Saqueadores" },
		},
		recompensa = { exp = 600, oro = 60 },
		intro = "La cueva del mapa está al noroeste, bajo la colina. Baja, mira lo que guardan y haz que lo piensen dos veces: seis contrabandistas y cuatro saqueadores.",
		progreso = "La boca de la cueva está al noroeste, en la falda de la colina. Lleva pociones: ahí abajo no hay a quién pedir ayuda.",
		final = "Armas, víveres y sellos de la fortaleza. Todo va para el Tuerto. Ya no es un bandido con suerte: está armando un ejército.",
	},
	{
		id = "bosque5", nombre = "El Tuerto", zona = "Bosque del Tuerto", cadena = "La sombra del Tuerto",
		da = "Edda", recibe = "Edda", nivel = 8, previa = "bosque4",
		objetivos = {
			{ tipo = "matar", monstruo = "Varg el Tuerto", n = 1, texto = "Varg el Tuerto, en su fortaleza" },
		},
		recompensa = { exp = 800, oro = 150, objetos = { { 7876, 5, "poción de vida pequeña" } } },
		intro = "La fortaleza está al final del camino del oeste. No vayas solo: reúne un grupo, cruza el portal y acaba con Varg el Tuerto. Mientras él viva, el bosque será suyo.",
		progreso = "El portal de la fortaleza está al final del camino del oeste. Busca grupo: el Tuerto no pelea limpio.",
		final = "¿Varg el Tuerto, muerto? Esta noche nadie en la Aldea dormirá con la puerta atrancada. Toma, te lo ganaste. Y escucha: más allá del bosque, al norte, se abre el Paso. Allí el Tuerto era el menor de los problemas.",
	},

	-- Encargos repetibles (tablón de la Aldea) -------------------------------------------------------------------
	{
		id = "aldea_lobos", nombre = "Lobos en los trigales", zona = "Aldea del Molino",
		da = "tablon:aldea", recibe = "tablon:aldea", nivel = 3, previa = "faro4", repetible = "diaria",
		objetivos = {
			{ tipo = "matar", monstruo = "Lobo", n = 8, texto = "Lobos del bosque" },
		},
		recompensa = { exp = 120, oro = 30 },
		intro = "SE PAGA. Los lobos bajan del bosque a los trigales y ya se llevaron dos ovejas. Ocho pieles de lobo menos y la Aldea duerme tranquila. Cobrar en este mismo tablón. (Un encargo por día.)",
		progreso = "El encargo sigue clavado en el tablón: ocho lobos del bosque, al oeste de la Torre del Linde.",
		final = "Alguien de la Aldea ha dejado una bolsa de monedas clavada junto al encargo. Vuelve mañana: siempre hay más.",
	},
	{
		id = "aldea_bandidos", nombre = "Bandidos en el camino", zona = "Aldea del Molino",
		da = "tablon:aldea", recibe = "tablon:aldea", nivel = 7, previa = "bosque3", repetible = "diaria",
		objetivos = {
			{ tipo = "matar", monstruo = "Bandido", n = 6, texto = "Bandidos del bosque" },
		},
		recompensa = { exp = 300, oro = 50 },
		intro = "SE PAGA. Los bandidos del Tuerto asaltan a los carreteros del Molino. Seis bandidos menos y el camino vuelve a ser nuestro. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: seis bandidos, más adentro del bosque.",
		final = "Una bolsa de monedas te espera clavada junto al encargo, con una nota: «De los carreteros del Molino».",
	},
}
