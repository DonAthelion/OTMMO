-- Misiones del Umbral de Brasa (región 10, nivel 90-100, la última de la campaña «El Último Faro»). Plano: vault
-- OT-MMO/mapas/region-10/plano.md §8. 65 % de las 4 329 500 del tramo = 2 814 000: cadena «El Noveno Sello» (12,
-- 1 440 000), 16 secundarias (1 084 000, con «La lámpara de La Vigía» como la memorable) y 5 encargos diarios del atril de
-- la Guardia (290 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade umbral/plano.lua (generado por construir_umbral.mts); la regla cuenta desde umbral/brasa.lua
-- (Misiones.recogerExterno: «descarga», «descarga_compartida», «linternas_distintas», «templado_mata»), la placa del Faro
-- del Umbral desde faros/faros.lua («cadencia_umbral») y el reencendido desde umbral/reencendido.lua («reencendido»).
-- Áreas: UmbralPlano.areas. Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado).
-- Equipo a elegir: nivel 92 y 98 («El Portaascuas»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_UMBRAL.
-- CIERRE DE LA CAMPAÑA (§9): el Noveno Sello es el del Umbral, el contrapeso de Vigilia; al principio la luz se sostenía
-- POR TURNOS entre muchos y fue la Corona la que lo cambió por «uno solo»; el Cónclave (Severo, el Portaascuas, el último
-- farero del Umbral) quería atar la luz a una persona elegida de las listas del diezmo: el jugador. La respuesta es la
-- contención compartida: el faro se reenciende con portadores voluntarios y acuerdos entre comunidades (la Guardia,
-- Ardamar, Vigilia). Pregunta final de la Biblia: «¿Quién tiene derecho a exigirle a otros el precio de salvar el mundo?»
-- Respuesta de Anselmo: «Nadie. Se ofrece, y se reparte.» Sin raids: la historia se cierra sin ellas.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = UmbralPlano and UmbralPlano.npc and UmbralPlano.npc.Brigida
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = UmbralPlano and UmbralPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = UmbralPlano and UmbralPlano[nombre]
		if k == 4 then return r or 3 end
		return p and p[k] or 0
	end })
end
local function marca(storage, texto, despues)
	return function(player)
		player:setStorageValue(storage, 1)
		if texto then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto)) end   -- cp1252 (el cliente no lee UTF-8)
		if despues then despues(player) end
	end
end
local ST_LAMPARA, ST_PORTAASCUAS, ST_FIN = 47401, 47403, 47410
local ASCUA, BABA, MAGMA = 22724, 9637, 16130

-- Pistas que se guardan (objetos de lectura, Pistas.dar)
local PISTAS = {
	lente = { storage = 47402, item = 2821, nombre = "Pieza de lente del Cónclave",
		descripcion = "Un trozo de lente de faro con una muesca de lima. Etiqueta de los Buscadores: «Faro del Cabo Roto. Uno, uno y tres. Para la Lente Única.»", aviso = "Guardas una pieza de lente del Cónclave." },
	lista = { storage = 47404, item = 2821, nombre = "La última lista del Cónclave",
		descripcion = "Una lista del diezmo de la luz llegada de Ardamar. Muchos nombres tachados. Uno subrayado tres veces: el de quien ha visitado los ocho faros apagados. El tuyo. Al margen: «Que sea quien conoce la red.»", aviso = "Guardas la última lista del Cónclave." },
	libro = { storage = 47405, item = 2821, nombre = "El libro de turnos de la Guardia",
		descripcion = "«Nueve fareros por faro. Turnos de una noche. Que nadie sostenga la luz dos noches seguidas.» La última página, con otro sello: «Por orden de la Corona, la luz la sostendrá uno. Firmado: la Regencia de Ardamar.»", aviso = "Guardas el libro de turnos de la Guardia." },
	damian = { storage = 47406, item = 2821, nombre = "El cuaderno de Damián",
		descripcion = "«Me voy con los Buscadores porque dicen que hay una luz que no pide a nadie. Si me equivoco, que Brígida encienda la lámpara de la ventana y no me espere.»", aviso = "Guardas el cuaderno de Damián." },
	carbon = { storage = 47407, item = 2821, nombre = "Carbón vivo",
		descripcion = "Un trozo de carbón que no se apaga. Al acercarlo al oído se oyen voces muy bajas que repiten nombres. El carbón vivo es memoria que arde.", aviso = "Guardas un trozo de carbón vivo." },
	estela = { storage = 47408, item = 2821, nombre = "Calco de la estela de los turnos",
		descripcion = "Calco de una estela de la Meseta: nueve columnas de nombres, una por noche. Los últimos están en blanco desde la Noche de las Cenizas.", aviso = "Guardas el calco de la estela de los turnos." },
	brasero = { storage = 47409, item = 2821, nombre = "El brasero del Portaascuas",
		descripcion = "Ocho ascuas, una por cada faro apagado, que Severo llevaba en un brasero de hierro. Ya no queman: tiemblan. Esperan a que alguien las reparta.", aviso = "Guardas el brasero del Portaascuas." },
}
local function pista(p, clave)
	if Pistas then
		Pistas.LISTA["umbral_" .. clave] = PISTAS[clave]
		Pistas.dar(p, "umbral_" .. clave)
	end
end
local function pistas(...)
	local l = { ... }
	return function(player) for _, c in ipairs(l) do pista(player, c) end end
end

local E92 = {
	tela = { cuerpo = { 22534, "túnica de la Vigía" } },
	cuero = { cuerpo = { 22530, "tabardo de la Guardia de la Grieta" } },
	placas = { cuerpo = { 22518, "coraza de la Grieta" }, cabeza = { 3387, "yelmo de basalto" } },
	arma = { [4] = { 8096, "hacha de la Guardia" }, [3] = { 49520, "arco de los Llanos" }, [2] = { 49529, "vara de la Contención" }, [1] = { 49528, "varita de la Escoria" } },
}
local E98 = {
	tela = { cuerpo = { 39164, "manto del Noveno Sello" }, piernas = { 39166, "calzas de la Lectora" } },
	cuero = { cuerpo = { 8058, "coraza de colada" }, cabeza = { 49532, "visera del Carcelero" } },
	placas = { cuerpo = { 8053, "armadura del Umbral" }, cabeza = { 3400, "yelmo de los Ocho Fuegos" }, piernas = { 37607, "grebas del Portaascuas" } },
	arma = { [4] = { 49530, "espada del Portaascuas" }, [3] = { 49522, "ballesta del Faro" }, [2] = { 49885, "vara de las Cadencias" }, [1] = { 49882, "varita de las Ascuas" } },
}
local function con(p, q)
	return { p[1], p[2], q }
end
local function porClase(E, q, a, b)   -- a, b: piezas («cabeza», «cuerpo», «piernas», «arma»)
	local function de(tipo, k, clase) return k == "arma" and E.arma[clase] or E[tipo][k] or E[tipo].cuerpo end
	return {
		[1] = { con(de("tela", a, 1), q), con(de("tela", b, 1), q) }, [2] = { con(de("tela", a, 2), q), con(de("tela", b, 2), q) },
		[3] = { con(de("cuero", a, 3), q), con(de("cuero", b, 3), q) }, [4] = { con(de("placas", a, 4), q), con(de("placas", b, 4), q) },
	}
end
local Z = "Umbral de Brasa"
local CADENA = "El Noveno Sello"

local LISTA = {
	-- Cadena principal «El Noveno Sello» -------------------------------------------------------------------------------
	{
		id = "umb1", nombre = "Las sendas del este", zona = Z, cadena = CADENA,
		da = "Anselmo", recibe = "Odila", nivel = 90, nivelRec = 90, previa = "ard12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("puerta_oeste"), texto = "Cruza el Portillo de Basalto y llega a la puerta oeste de la Guardia de la Grieta" } },
		recompensa = { exp = 100000, oro = 900 },
		intro = "Los zapadores de Ferro han abierto el Portillo de Basalto, al final de las Sendas del este de las Mesetas. Detrás está el Umbral. Si el Cónclave va a encender allí un faro pagando con alguien, quiero que llegues antes. Pregunta por la Guardia de la Grieta.",
		progreso = "Las Sendas del este salen de Rocavento por la puerta este y cruzan los Llanos hasta las Escarpas. El Portillo está al final.",
		final = "¿Vienes por el Portillo? Hace una vida que nadie entra por ahí sin una lámpara apagada en la capa. Soy Odila, capitana de la Guardia de la Grieta. Aquí vigilamos una torre apagada. Y aquí la brasa pesa.",
	},
	{
		id = "umb2", nombre = "La ceniza que anda", zona = Z, cadena = CADENA,
		da = "Odila", recibe = "Odila", nivel = 90, nivelRec = 90, previa = "umb1",
		objetivos = {
			{ tipo = "matar", monstruo = "Sabueso de Ceniza", n = 14, texto = "Sabuesos de ceniza" },
			{ tipo = "matar", monstruo = "Bestia de Brasa", n = 10, texto = "Bestias de brasa" },
		},
		recompensa = { exp = 104000, oro = 920 },
		intro = "Los sabuesos de ceniza eran los perros de la Guardia. Ahora son lo que deja la Grieta. Despeja los Llanos y vuelve, y te enseñaré lo que pasa cuando andas solo por aquí.",
		progreso = "Los sabuesos y las bestias de brasa rondan los Llanos de Ceniza, al oeste de la Guardia, la Playa Negra y el Bosque Calcinado.",
		final = "Has vuelto con la brasa encima, ¿la notas? Te pesa. A todos nos pesa. Por eso aquí no se va solo ni a por agua.",
	},
	{
		id = "umb3", nombre = "Lo que pesa la brasa", zona = Z, cadena = CADENA,
		da = "Odila", recibe = "Albina", nivel = 91, nivelRec = 91, previa = "umb2",
		objetivos = {
			{ tipo = "recoger", objeto = "descarga", n = 1, texto = "Descarga tu brasa en una linterna de contención (con 3 puntos o más)" },
			{ tipo = "traer", item = ASCUA, n = 5, texto = "Ascuas contenidas (se entregan)" },
		},
		recompensa = { exp = 108000, oro = 940 },
		intro = "Al raso, la Grieta te carga de brasa. A diez, te desbordas y quemas a quien tengas al lado. Descárgala en una linterna de contención y llévale cinco ascuas a la hermana Albina, en la Sala de la Contención. Y si vas con alguien, pesa menos.",
		progreso = "Las linternas de contención están por los Llanos, el Bosque, las Sendas, la Playa, la Escoria y la Meseta. Úsalas con 3 puntos de brasa o más.",
		final = "Cinco ascuas. ¿Ves? La brasa no se apaga: se reparte. Es lo único que la Guardia ha sabido hacer en tres generaciones. Lo que no sabemos es encender un faro sin que alguien pague solo.",
	},
	{
		id = "umb4", nombre = "Los Electores", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Casilda", nivel = 92, nivelRec = 92, previa = "umb3",
		objetivos = {
			{ tipo = "matar", monstruo = "Elector del Conclave", n = 12, texto = "Electores del Cónclave" },
			{ tipo = "recoger", objeto = "pieza_lente", n = 4, texto = "Piezas de lente que llevan los Electores (en las Sendas y los Llanos)" },
		},
		recompensa = { exp = 112000, oro = 960, elegir = porClase(E92, 1, "cuerpo", "arma") },
		alCompletar = pistas("lente"),
		intro = "Los Electores del Cónclave cruzan los Llanos con trozos de cristal. Échalos y tráeme lo que lleven. Bueno, no a mí: a Casilda. Vive en la casa del norte. Fue una de ellos.",
		progreso = "Los Electores rondan las Sendas del Cónclave, al norte de la Guardia, y los Llanos. Las piezas de lente están por el suelo, cerca de su campamento.",
		final = "...Una pieza del Cabo Roto. Otra del Faro Caído. Están juntando las lentes de los ocho faros apagados. Quieren hacer una sola. La Lente Única. Para que una sola persona la sostenga.",
	},
	{
		id = "umb5", nombre = "La última lista", zona = Z, cadena = CADENA,
		da = "Casilda", recibe = "Casilda", nivel = 93, nivelRec = 93, previa = "umb4",
		objetivos = {
			{ tipo = "llegar", area = area("campamento"), texto = "Llega al campamento del Cónclave, en las Sendas" },
			{ tipo = "recoger", objeto = "lista_final", n = 3, texto = "Lee las listas de los arcones del campamento" },
		},
		recompensa = { exp = 116000, oro = 980 },
		alCompletar = pistas("lista"),
		intro = "Las listas del diezmo que cobraban en Ardamar llegan aquí. Severo, el Portaascuas, elige de ellas a quien va a atar a la luz. Ve al campamento y lee las últimas. Quiero saber a quién ha elegido.",
		progreso = "El campamento del Cónclave está al norte, por la Senda del Cónclave que sale de la puerta norte.",
		final = "(Casilda lee despacio.) «Que sea quien conoce la red.» Quien ha visto los ocho faros apagados. Subrayado tres veces. ...Es tu nombre. Te ha elegido a ti.",
	},
	{
		id = "umb6", nombre = "El carbón vivo", zona = Z, cadena = CADENA,
		da = "Casilda", recibe = "Albina", nivel = 94, nivelRec = 94, previa = "umb5",
		objetivos = {
			{ tipo = "llegar", area = area("tuneles"), texto = "Baja a las Galerías de Escoria (Túneles del Carbón Vivo, piso 2)" },
			{ tipo = "matar", monstruo = "Gusano de Lava", n = 10, texto = "Gusanos de lava" },
			{ tipo = "recoger", objeto = "carbon_vivo", n = 3, texto = "Vetas de carbón vivo (Túneles, pisos 2 y 3)" },
		},
		recompensa = { exp = 120000, oro = 1000 },
		alCompletar = pistas("carbon"),
		intro = "El Portaascuas no puede atar a nadie sin carbón vivo: es lo que arde debajo de la Grieta. Baja a los Túneles por el pozo de los Campos de Escoria y tráele un poco a Albina. Que ella te explique lo que es.",
		progreso = "El pozo de los Túneles del Carbón Vivo está en los Campos de Escoria, al otro lado del Puente de la Guardia.",
		final = "Escúchalo. ¿Oyes los nombres? El carbón vivo es memoria que arde. Lo que el Pozo se lleva, aquí se quema despacio. Por eso la luz del Umbral sujetaba la Grieta: no la apagaba, la sostenía.",
	},
	{
		id = "umb7", nombre = "La Madre del Carbón", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Odila", nivel = 95, nivelRec = 95, previa = "umb6",
		objetivos = {
			{ tipo = "matar", monstruo = "La Madre del Carbon", n = 1, texto = "La Madre del Carbón, en el Nido (Túneles, piso 5)", donde = punto("madre", 4) },
			{ tipo = "recoger", objeto = "sello_guardia", n = 1, texto = "Despega el sello de la Guardia del altar del Nido (2 s)" },
		},
		recompensa = { exp = 124000, oro = 1020, elegir = porClase(E92, 1, "cabeza", "arma") },
		alCompletar = pistas("libro"),
		intro = "Los viejos de la Guardia decían que el primer libro de turnos se escondió en el Nido, junto a la Madre del Carbón, para que el Cónclave no lo quemara. Si existe, Odila tiene que verlo.",
		progreso = "El Nido de la Madre es el quinto piso de los Túneles. La Madre del Carbón vuelve cada media hora.",
		final = "«Nueve fareros por faro. Turnos de una noche.» ...Nadie lo sostenía solo. Nunca. Hasta que la Corona mandó que lo hiciera uno. La Guardia lleva tres generaciones creyendo que siempre fue así.",
	},
	{
		id = "umb8", nombre = "La Meseta del Umbral", zona = Z, cadena = CADENA,
		da = "Odila", recibe = "Albina", nivel = 96, nivelRec = 96, previa = "umb7",
		objetivos = {
			{ tipo = "llegar", area = area("meseta"), texto = "Sube a la Meseta del Umbral" },
			{ tipo = "matar", monstruo = "Custodio de Basalto", n = 10, texto = "Custodios de basalto" },
			{ tipo = "recoger", objeto = "estela_turnos", n = 4, texto = "Lee cuatro estelas de los turnos en la Meseta (2 s)" },
		},
		recompensa = { exp = 128000, oro = 1040 },
		alCompletar = pistas("estela"),
		intro = "Si el libro dice la verdad, en la Meseta están las estelas de los turnos, con los nombres de los que sostenían la luz cada noche. Sube por la rampa de los Campos de Escoria. Los custodios de piedra siguen haciendo guardia.",
		progreso = "La Meseta del Umbral se sube por las rampas del sur, desde los Campos de Escoria.",
		final = "Nueve columnas de nombres, una por noche. Los últimos, en blanco desde la Noche de las Cenizas. Hay sitio. Hay sitio para muchos nombres.",
	},
	{
		id = "umb9", nombre = "El Faro del Umbral", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Albina", nivel = 97, nivelRec = 97, previa = "umb8",
		objetivos = {
			{ tipo = "llegar", area = area("faro"), texto = "Llega al Faro del Umbral, en el borde oeste de la Meseta" },
			{ tipo = "recoger", objeto = "lente_umbral", n = 1, texto = "Examina la lente del Umbral (2 s)" },
			{ tipo = "matar", monstruo = "Igneo del Umbral", n = 8, texto = "Ígneos del Umbral" },
		},
		recompensa = { exp = 132000, oro = 1060 },
		intro = "La torre sigue en pie sobre la Grieta. Mira la lente. Si está entera, el faro se puede encender. Si no, el Portaascuas tiene razón y hará falta su Lente Única.",
		progreso = "El Faro del Umbral está en el borde oeste de la Meseta, mirando a la Grieta.",
		final = "Rajada, pero entera. No reventó como la de la Corona: se enfrió. Esta luz no se rompió; la dejaron sola. Se puede encender. Pero no con una persona atada debajo.",
	},
	{
		id = "umb10", nombre = "La Cámara del Noveno Sello", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Albina", nivel = 98, nivelRec = 98, previa = "umb9",
		objetivos = {
			{ tipo = "matar", monstruo = "El Carcelero de Ascuas", n = 1, texto = "El Carcelero de Ascuas, en la Cámara del Noveno Sello (grupo de 4)", donde = punto("portal_camara") },
			{ tipo = "matar", monstruo = "La Lectora de Cadencias", n = 1, texto = "La Lectora de Cadencias, en la Cámara del Noveno Sello" },
		},
		recompensa = { exp = 136000, oro = 1080 },
		intro = "La Puerta del Sello está dentro de la torre. Debajo, la Cámara del Noveno Sello. El Portaascuas espera allí a su elegido: a ti. No vayas solo. Precisamente tú, no vayas solo.",
		progreso = "La Puerta del Sello está dentro del Faro del Umbral. Entra con un grupo (buscador de grupo: Cámara del Noveno Sello).",
		final = "El Carcelero y la Lectora. Ellos atan y cuentan, y el Portaascuas paga con otros. Solo queda él.",
	},
	{
		id = "umb11", nombre = "El Portaascuas", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Albina", nivel = 99, nivelRec = 99, previa = "umb10",
		objetivos = { { tipo = "matar", monstruo = "El Portaascuas", n = 1, texto = "El Portaascuas, sobre el Noveno Sello (grupo de 4)", donde = punto("portal_camara") } },
		recompensa = { exp = 180000, oro = 1300, calidad = 1, elegir = porClase(E98, 1, "cuerpo", "arma") },
		alCompletar = marca(ST_PORTAASCUAS, nil, pistas("brasero")),
		intro = "Severo. El último farero del Umbral. Vio a Edric atarse a Vigilia y decidió que la luz siempre la paga uno. Ve con tu grupo y quítale el brasero de las ocho ascuas. Sobre el sello, juntos.",
		progreso = "El Portaascuas espera en la sala del Noveno Sello, el tercer piso de la Cámara.",
		final = "Las ocho ascuas, sin dueño. Severo no era malo: estaba solo, como Edric. Ahora hay que hacer lo que él no supo: encender el faro entre muchos. Habla con Odila, y con Ardamar, y luego sube a la torre.",
	},
	{
		id = "umb12", nombre = "El Último Faro", zona = Z, cadena = CADENA,
		da = "Albina", recibe = "Anselmo", nivel = 99, nivelRec = 99, previa = "umb11",
		objetivos = {
			{ tipo = "hablar", npc = "Odila", texto = "Pide a Odila que la Guardia de la Grieta tome un turno de la luz" },
			{ tipo = "hablar", npc = "Clemente", texto = "Pide a Clemente, en Ardamar, que Puerta Vieja tome otro" },
			{ tipo = "recoger", objeto = "reencendido", n = 1, texto = "Reparte las ocho ascuas en el brasero del Faro del Umbral y sostén la luz (mejor con otros)" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Cuéntaselo a Anselmo, en el Último Faro de Vigilia" },
		},
		recompensa = { exp = 80000, oro = 2000 },
		alCompletar = marca(ST_FIN, "Anselmo apaga la lámpara de mano y mira el faro de Vigilia: por primera vez desde que es farero, la luz no tiembla. «¿Quién tiene derecho a exigirle a otros el precio de salvar el mundo? Nadie. Se ofrece, y se reparte.» (Fin de la campaña «El Último Faro».)"),
		intro = "Un faro no se enciende con un brasero: se enciende con gente que acepta un turno. Pide a la Guardia y a Ardamar que lo acepten. Luego sube a la torre, reparte las ocho ascuas en el brasero y sostén la luz. Si hay alguien a tu lado, que la sostenga contigo. Después ve a Vigilia: Anselmo tiene que saberlo.",
		progreso = "Odila está en el cuartel de la Guardia; Clemente, en la Cancillería de Puerta Vieja; el brasero, dentro del Faro del Umbral; Anselmo, en el Último Faro de Vigilia.",
		final = "Tres y dos. Lo he visto desde aquí: una luz al este, más allá de las Mesetas. Y la de Vigilia ha dejado de temblar. Edric lo sostuvo solo porque nadie le dejó repartirlo. Tú lo has repartido. Nadie tenía derecho a exigirle el precio a uno solo. Se ofrece, y se reparte.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "umbs1", nombre = "La lámpara de La Vigía", zona = Z,
		da = "Brigida", recibe = "Brigida", nivel = 90, nivelRec = 90, previa = "umb2",
		objetivos = {
			{ tipo = "recoger", objeto = "cuaderno_buscador", n = 1, texto = "Busca el cuaderno de Damián, el padre de Brígida, en el Bosque Calcinado" },
			{ tipo = "matar", monstruo = "Elector del Conclave", n = 6, texto = "Electores del Cónclave (los que iban con él)" },
		},
		recompensa = { exp = 80000, oro = 900, elegir = { [1] = { con(E92.tela.cuerpo, 1) }, [2] = { con(E92.tela.cuerpo, 1) }, [3] = { con(E92.cuero.cuerpo, 1) }, [4] = { con(E92.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_LAMPARA, "Brígida pone en la ventana del norte una lámpara de hierro vieja y la enciende. «Para que no me espere más.»", pistas("damian")),
		intro = "Mi padre, Damián, se fue con los Electores del Cónclave cuando yo tenía diez años. Dijo que iba a buscar una luz que no pidiera a nadie. Dicen que dejó un cuaderno en un arcón del Bosque Calcinado. Tráemelo. Quiero saber qué pensaba.",
		progreso = "El Bosque Calcinado está al noroeste de la Guardia, por la Senda del Bosque.",
		final = "(Brígida lee.) «Si me equivoco, que Brígida encienda la lámpara de la ventana y no me espere.» Se equivocó. Voy a encenderla.",
	},
	{
		id = "umbs2", nombre = "Ascuas para la Sala", zona = Z, da = "Albina", recibe = "Albina", nivel = 91, nivelRec = 91, previa = "umb3",
		objetivos = { { tipo = "traer", item = ASCUA, n = 10, texto = "Ascuas contenidas (se entregan)" } },
		recompensa = { exp = 64000, oro = 900 },
		intro = "La Sala enseña a los jóvenes con ascuas de verdad. Diez, y aprenden a pasárselas sin quemarse.", progreso = "Las ascuas contenidas se ganan descargando la brasa en las linternas de contención.",
		final = "Diez ascuas. Diez lecciones. La primera: nunca la sostengas tú solo.",
	},
	{
		id = "umbs3", nombre = "Baba de sabueso", zona = Z, da = "Fermin", recibe = "Fermin", nivel = 91, nivelRec = 91, previa = "umb2",
		objetivos = { { tipo = "botin", monstruo = "Sabueso de Ceniza", n = 8, prob = 50, texto = "Babas de sabueso" } },
		recompensa = { exp = 62000, oro = 880 },
		intro = "Templo el acero con baba de sabueso. Ocho.", progreso = "Los sabuesos de ceniza rondan los Llanos, la Playa y el Bosque.",
		final = "Buena baba. Este acero no se raja con el calor.",
	},
	{
		id = "umbs4", nombre = "Linternas del camino", zona = Z, da = "Odila", recibe = "Odila", nivel = 92, nivelRec = 92, previa = "umb3",
		objetivos = { { tipo = "recoger", objeto = "linternas_distintas", n = 3, texto = "Descarga la brasa en tres linternas de contención distintas" } },
		recompensa = { exp = 68000, oro = 920 },
		intro = "Quiero saber qué linternas siguen sirviendo. Descarga en tres distintas.", progreso = "Linternas: dos en los Llanos, dos en el Bosque, una en las Sendas, una en la Playa, dos en la Escoria y una en la Meseta.",
		final = "Tres linternas vivas. Las apunto en el libro de turnos.",
	},
	{
		id = "umbs5", nombre = "Escoria para la forja", zona = Z, da = "Fermin", recibe = "Fermin", nivel = 92, nivelRec = 92, previa = "umb3",
		objetivos = {
			{ tipo = "matar", monstruo = "Golem de Escoria", n = 10, texto = "Gólems de escoria" },
			{ tipo = "botin", monstruo = "Golem de Escoria", n = 6, prob = 50, texto = "Grumos de magma" },
		},
		recompensa = { exp = 64000, oro = 900 },
		intro = "El grumo de magma de los gólems hace los mejores crisoles. Diez gólems y seis grumos.", progreso = "Los gólems de escoria están en los Campos de Escoria, al este de la Grieta, y en los Túneles.",
		final = "Seis grumos. Crisoles para un año.",
	},
	{
		id = "umbs6", nombre = "El camino de basalto", zona = Z, da = "Fausto", recibe = "Fausto", nivel = 93, nivelRec = 93, previa = "umb1",
		objetivos = {
			{ tipo = "llegar", area = area("mojon_llanos"), texto = "El mojón de los Llanos de Ceniza" },
			{ tipo = "llegar", area = area("mojon_bosque"), texto = "El mojón del Bosque Calcinado" },
			{ tipo = "llegar", area = area("mojon_conclave"), texto = "El mojón de las Sendas del Cónclave" },
			{ tipo = "llegar", area = area("mojon_escoria"), texto = "El mojón de los Campos de Escoria" },
			{ tipo = "llegar", area = area("mojon_meseta"), texto = "El mojón de la Meseta del Umbral" },
		},
		recompensa = { exp = 70000, oro = 940 },
		intro = "Estoy trazando el Umbral. Cinco mojones: los Llanos, el Bosque, las Sendas, la Escoria y la Meseta.", progreso = "Los Llanos al oeste, el Bosque al noroeste, las Sendas al norte, la Escoria al este de la Grieta y la Meseta, arriba.",
		final = "Cinco mojones. La última carta de la Última Ruta. Lope y Vera van a querer copia.",
	},
	{
		id = "umbs7", nombre = "Los que buscan", zona = Z, da = "Odila", recibe = "Odila", nivel = 93, nivelRec = 93, previa = "umb2",
		objetivos = { { tipo = "matar", monstruo = "Elector del Conclave", n = 12, texto = "Electores del Cónclave" } },
		recompensa = { exp = 66000, oro = 920 },
		intro = "Los Buscadores preguntan el nombre a todo el que encuentran. Que pregunten menos. Doce.", progreso = "En las Sendas del Cónclave y los Llanos.",
		final = "Doce menos. Y doce nombres que no van a apuntar.",
	},
	{
		id = "umbs8", nombre = "Cargar a medias", zona = Z, da = "Albina", recibe = "Albina", nivel = 94, nivelRec = 94, previa = "umb3",
		objetivos = { { tipo = "recoger", objeto = "descarga_compartida", n = 1, texto = "Descarga la brasa en la misma linterna que otro jugador (en 15 s)" } },
		recompensa = { exp = 66000, oro = 920 },
		intro = "La lección de verdad: busca a alguien y descargad en la misma linterna, uno detrás de otro. Verás qué poco pesa.", progreso = "Dos jugadores, la misma linterna, con menos de 15 segundos entre uno y otro.",
		final = "¿Lo notas? Pesó menos para los dos. Así se encendía el faro, antes de la Corona.",
	},
	{
		id = "umbs9", nombre = "Hoja del Portulano", zona = Z, da = "Fausto", recibe = "Fausto", nivel = 94, nivelRec = 94, previa = "umb8",
		objetivos = { { tipo = "recoger", objeto = "cadencia_umbral", n = 1, texto = "Apunta la cadencia del Faro del Umbral (usa la placa, 2 s)" } },
		recompensa = { exp = 68000, oro = 940 },
		intro = "En el Faro del Umbral hay una placa con la cadencia: tres y dos. Apúntala: es la novena hoja.", progreso = "La placa de cadencia está dentro de la torre, junto a la lente.",
		final = "Tres y dos. La novena hoja. El portulano está completo, por primera vez desde la Noche de las Cenizas.",
	},
	{
		id = "umbs10", nombre = "Hongos de ceniza", zona = Z, da = "Rosalia", recibe = "Rosalia", nivel = 95, nivelRec = 95, previa = "umb3",
		objetivos = { { tipo = "recoger", objeto = "hongo_ceniza", n = 6, texto = "Hongos de ceniza del Bosque Calcinado" } },
		recompensa = { exp = 66000, oro = 920 },
		intro = "Para las quemaduras que no cierran necesito hongos de ceniza. Seis, del Bosque Calcinado.", progreso = "Crecen entre los troncos negros del Bosque Calcinado, al noroeste.",
		final = "Seis. Molidos, cierran lo que la brasa abre.",
	},
	{
		id = "umbs11", nombre = "Gusanos del carbón", zona = Z, da = "Odila", recibe = "Odila", nivel = 95, nivelRec = 95, previa = "umb6",
		objetivos = { { tipo = "matar", monstruo = "Gusano de Lava", n = 10, texto = "Gusanos de lava" } },
		recompensa = { exp = 64000, oro = 900 },
		intro = "Los gusanos de lava suben por el pozo cuando nadie los baja. Diez.", progreso = "En los Túneles del Carbón Vivo, por el pozo de los Campos de Escoria.",
		final = "Diez. El pozo respira mejor.",
	},
	{
		id = "umbs12", nombre = "Sin desbordes", zona = Z, da = "Albina", recibe = "Albina", nivel = 96, nivelRec = 96, previa = "umb3",
		objetivos = { { tipo = "recoger", objeto = "templado_mata", n = 10, texto = "Monstruos del Umbral, estando Templado" } },
		recompensa = { exp = 68000, oro = 940 },
		intro = "Quien descarga a tiempo pelea mejor. Descarga, y mientras estés Templado, caza diez.", progreso = "Al descargar en una linterna quedas Templado unos minutos.",
		final = "Diez, y ni un desborde. Así se hace.",
	},
	{
		id = "umbs13", nombre = "El Fundidor", zona = Z, da = "Odila", recibe = "Odila", nivel = 97, nivelRec = 97, previa = "umb8",
		objetivos = { { tipo = "matar", monstruo = "El Fundidor del Conclave", n = 1, texto = "El Fundidor del Cónclave, en la Plaza del Fundidor (Meseta)", donde = punto("fundidor", 4) } },
		recompensa = { exp = 76000, oro = 1000, elegir = porClase(E92, 1, "cuerpo", "arma") },
		intro = "Cada tres cuartos de hora, el Fundidor vuelve a su yunque en la Meseta. No ataca a nadie hasta que alguien le ataca. Que alguien le ataque.", progreso = "La Plaza del Fundidor está en el centro de la Meseta. Matad primero los Moldes de Escoria.",
		final = "Sin Fundidor, no hay Lente Única. Bien.",
	},
	{
		id = "umbs14", nombre = "Las barcas quemadas", zona = Z, da = "Fausto", recibe = "Fausto", nivel = 97, nivelRec = 97, previa = "umb5",
		objetivos = { { tipo = "recoger", objeto = "cuaderno_barca", n = 4, texto = "Cuadernos de las barcas quemadas de la Playa Negra" } },
		recompensa = { exp = 64000, oro = 900 },
		intro = "Las barcas de la Playa Negra salían de noche a mirar el faro. Tráeme cuatro cuadernos.", progreso = "Las barcas están varadas en la Playa Negra, al sur.",
		final = "«Tres y dos. Luego nada.» Los cuatro dicen lo mismo de aquella noche.",
	},
	{
		id = "umbs15", nombre = "Ceniza gris", zona = Z, da = "Rosalia", recibe = "Rosalia", nivel = 98, nivelRec = 98, previa = "umb6",
		objetivos = { { tipo = "recoger", objeto = "ceniza_gris", n = 8, texto = "Montones de ceniza gris en los labios de la Grieta" } },
		recompensa = { exp = 64000, oro = 900 },
		intro = "No es hollín. La ceniza gris olvida. Quiero ocho montones de los labios de la Grieta para enseñar a los jóvenes a no tocarla.", progreso = "En los dos bordes de la Grieta, a uno y otro lado.",
		final = "Ocho. No te toques la cara hasta lavarte. En serio.",
	},
	{
		id = "umbs16", nombre = "El portulano completo", zona = Z, da = "Fausto", recibe = "Fausto", nivel = 99, nivelRec = 99, previa = "umb11",
		objetivos = {
			{ tipo = "hablar", npc = "Vera", texto = "Lleva la novena hoja a Vera, en Ardamar" },
			{ tipo = "hablar", npc = "Lope", texto = "Y a Lope, en Rocavento" },
		},
		recompensa = { exp = 74000, oro = 1000 },
		intro = "Nueve hojas. La Última Ruta no ha tenido nunca el portulano entero. Que lo vean Vera y Lope.", progreso = "Vera está en el mojón de Puerta Vieja; Lope, en el de Rocavento.",
		final = "Vera y Lope dicen lo mismo: que ahora se puede navegar de faro en faro, aunque estén apagados. La Última Ruta ya no es la última.",
	},

	-- Encargos diarios del atril de la Guardia --------------------------------------------------------------------------
	{
		id = "umb_d1", nombre = "Ascuas del día", zona = Z,
		da = "tablon:umbral", recibe = "tablon:umbral", nivel = 91, nivelRec = 91, previa = "umb3", repetible = "diaria",
		objetivos = { { tipo = "traer", item = ASCUA, n = 4, texto = "Ascuas contenidas (se entregan)" } },
		recompensa = { exp = 58000, oro = 800 },
		intro = "SE PIDE. Cuatro ascuas contenidas para la Llama de la Guardia. Cobrar en este atril. (Un encargo por día.)", progreso = "Las ascuas se ganan descargando la brasa en las linternas.",
		final = "La paga, y una nota de Ezequiel: «apuntado».",
	},
	{
		id = "umb_d2", nombre = "Templado", zona = Z,
		da = "tablon:umbral", recibe = "tablon:umbral", nivel = 92, nivelRec = 92, previa = "umb3", repetible = "diaria",
		objetivos = {
			{ tipo = "recoger", objeto = "descarga", n = 1, texto = "Descarga la brasa en una linterna" },
			{ tipo = "recoger", objeto = "templado_mata", n = 6, texto = "Monstruos del Umbral, estando Templado" },
		},
		recompensa = { exp = 58000, oro = 820 },
		intro = "SE PIDE. Una descarga y seis piezas de caza Templado. Cobrar en este atril. (Un encargo por día.)", progreso = "Al descargar en una linterna quedas Templado unos minutos.",
		final = "La paga de la Guardia de la Grieta.",
	},
	{
		id = "umb_d3", nombre = "Sabuesos", zona = Z,
		da = "tablon:umbral", recibe = "tablon:umbral", nivel = 91, nivelRec = 91, previa = "umb2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Sabueso de Ceniza", n = 14, texto = "Sabuesos de ceniza" } },
		recompensa = { exp = 58000, oro = 800 },
		intro = "SE PIDE. Catorce sabuesos de ceniza menos. Cobrar en este atril. (Un encargo por día.)", progreso = "En los Llanos, la Playa y el Bosque.",
		final = "La paga, y una nota de Fermín: «guárdame la baba».",
	},
	{
		id = "umb_d4", nombre = "Piedra que vigila", zona = Z,
		da = "tablon:umbral", recibe = "tablon:umbral", nivel = 96, nivelRec = 96, previa = "umb8", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Custodio de Basalto", n = 12, texto = "Custodios de basalto" } },
		recompensa = { exp = 58000, oro = 840 },
		intro = "SE PIDE. Doce custodios de basalto de la Meseta: que descansen. Cobrar en este atril. (Un encargo por día.)", progreso = "En la Meseta del Umbral y en los Túneles.",
		final = "La paga, y una nota de Odila: «ya no hace falta esa guardia».",
	},
	{
		id = "umb_d5", nombre = "Fuegos sueltos", zona = Z,
		da = "tablon:umbral", recibe = "tablon:umbral", nivel = 97, nivelRec = 97, previa = "umb9", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Igneo del Umbral", n = 10, texto = "Ígneos del Umbral" } },
		recompensa = { exp = 58000, oro = 840 },
		intro = "SE PIDE. Diez ígneos que se escapan de la Grieta. Cobrar en este atril. (Un encargo por día.)", progreso = "En los labios de la Grieta y en la Meseta.",
		final = "La paga de la capitana.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E92, "Misiones: Umbral de Brasa (nivel 92)" }, { E98, "Misiones: Umbral de Brasa (nivel 98)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
