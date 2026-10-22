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
}
