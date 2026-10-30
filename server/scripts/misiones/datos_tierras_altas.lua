-- Misiones de las Tierras Altas (área 10-20, al norte de Vigilia). Estilo WoW (decisiones del 22-oct): el 65 % de la
-- experiencia del tramo sale de misiones (~58 000 de las 89 500 que van del nivel 10 al 20). Tres puntos de misiones
-- (Fuerte Brasa, la Cabaña del trampero y el Campamento minero) con cadenas cortas, sueltas y 2 encargos diarios en el
-- tablón del fuerte. Se entra por la cadena del Paso del Norte: Edda (tras «El Tuerto») → Brunna en los Talleres →
-- pólvora y azufre → voladura del derrumbe (storage de PasoNorte, paso_norte.lua) → Fuerte Brasa → capitana Ilse.
-- Formato de cada misión: misiones/datos.lua. Se AÑADE a Misiones.LISTA y Misiones.NODOS (orden de carga libre).
-- Mapa: tools/map-editor/scripts/construir_tierras_altas.mts. Las posiciones de los nodos salen de su sección
-- «tierras_altas.nodos» en maps/vigilia/construccion.json (el script es determinista: si se cambia, copiar de ahí).
-- Equipo a elegir (Etapa B, cierre 23-oct): armaduras de nivel 13 (Torvald, Ilse) y 17 (Osk, Dunmar) en tela, cuero y
-- placas, con calidad 1 (poco común; hasta el 30-oct, 2 rara y 3 épica en Gorruk: la dungeon da más). Antes iban las de nivel 8 de la Fortaleza y armas de nivel
-- 15-20; solo «Gorruk Rompehielos» conserva un arma (la de nivel 19-20, para cerrar el tramo). Niveles y bonus:
-- scripts/generar-items.py (AJUSTES_ETAPA_B) → otmmo_equipo.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}
Misiones.NODOS = Misiones.NODOS or {}

local FUERTE = { 1479, 1213, 1511, 1239, 7 }
local FIN_DESFILADERO = { 1529, 1102, 1543, 1118, 7 }
local SALON_MINA = { 1631, 1119, 1649, 1137, 10 }

-- Equipo para elegir (ids de otmmo_equipo). Tela: Hechicero, Druida y Brujo; cuero: Cazador; placas: Guardián.
local E13 = { -- nivel 13
	tela = { cabeza = { 7458, "gorro de piel" }, cuerpo = { 8042, "manto de los pinos" }, piernas = { 19366, "calzas de escarcha" } },
	cuero = { cabeza = { 3376, "casco tachonado" }, cuerpo = { 3402, "coraza de trampero" }, piernas = { 3362, "pantalones tachonados" } },
	placas = { cabeza = { 3396, "yelmo enano" }, cuerpo = { 3377, "armadura de escamas" }, piernas = { 3398, "grebas enanas" } },
}
local E17 = { -- nivel 17 (las mismas que suelta Gorruk)
	tela = { cabeza = { 829, "máscara glaciar" }, cuerpo = { 8043, "manto del chamán" }, piernas = { 823, "faldón glaciar" } },
	cuero = { cabeza = { 22129, "capucha de lobo" }, cuerpo = { 7463, "capa de mamut" }, piernas = { 7464, "calzones de mamut" }, pies = { 7457, "botas de piel" } },
	placas = { cabeza = { 7462, "yelmo del norte" }, cuerpo = { 3357, "armadura de placas" }, piernas = { 3371, "grebas de caballero" }, escudo = { 7460, "escudo del norte" } },
}
local function con(pieza, calidad)
	return { pieza[1], pieza[2], calidad }
end

-- Hasta que se publique el mapa de las Tierras Altas, la cadena no se ofrece (si no, «Al otro lado» quedaría atascada).
local function mapaPublicado()
	local t = Tile(Position(1495, 1240, 7)) -- puerta sur de Fuerte Brasa
	return t ~= nil and t:getGround() ~= nil
end

local function abrirPaso(player)
	player:setStorageValue(PasoNorte and PasoNorte.ST or 47210, 1)
	Cine.escena({ player }, {
		{ en = 0, franjas = true },
		{ en = 300, titulo = { "EL PASO DEL NORTE", "El derrumbe vuela por los aires", 3800 } },
		{ en = 4300, franjas = false },
	})
	local derrumbe = Position(1492, 1326, 7)
	for i = 0, 3 do
		addEvent(function()
			Position(derrumbe.x + math.random(-2, 2), derrumbe.y + math.random(-1, 1), 7):sendMagicEffect(CONST_ME_FIREAREA)
		end, 400 * i)
	end
end

local LISTA = {
	-- Cadena «El Paso del Norte» (Vigilia → Tierras Altas, nivel 10) ----------------------------------------------
	{
		id = "paso1", nombre = "Más allá del bosque", zona = "Vigilia", cadena = "El Paso del Norte",
		da = "Edda", recibe = "Brunna", nivel = 9, nivelRec = 10, previa = "bosque5", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "hablar", npc = "Brunna", texto = "Habla con Brunna, la zapadora de los Talleres de Vigilia" } },
		recompensa = { exp = 600, oro = 30 },
		intro = "Con el Tuerto muerto, el bosque se te queda pequeño. Al norte de Vigilia, detrás del monte, están las Tierras Altas, pero el Paso del Norte se vino abajo hace años. Brunna, la zapadora de los Talleres, lleva tiempo queriendo volarlo. Dile que vas de mi parte.",
		progreso = "Brunna trabaja junto a los Talleres, en el norte de Vigilia, cerca de la calle que sube al paso.",
		final = "¿Te manda Edda? Entonces hablamos en serio. Para volar ese derrumbe necesito pólvora y azufre, y no los tengo.",
	},
	{
		id = "paso2", nombre = "Pólvora negra", zona = "Vigilia", cadena = "El Paso del Norte",
		da = "Brunna", recibe = "Brunna", nivel = 10, nivelRec = 10, previa = "paso1",
		objetivos = {
			{ tipo = "botin", monstruo = "Contrabandista", n = 4, prob = 50, texto = "Barriles de pólvora" },
			{ tipo = "botin", monstruo = "Saqueador", n = 3, prob = 50, texto = "Mechas" },
		},
		recompensa = { exp = 1400, oro = 50 },
		intro = "Los contrabandistas de la cueva del bosque guardan pólvora del puerto, y los saqueadores llevan las mechas encima. Quítaselas: cuatro barriles y tres mechas.",
		progreso = "La cueva de los contrabandistas está al noroeste del Bosque del Tuerto, bajo la colina.",
		final = "Pólvora seca, mechas largas. Ahora falta el azufre.",
	},
	{
		id = "paso3", nombre = "Fuego en el derrumbe", zona = "Vigilia", cadena = "El Paso del Norte",
		da = "Brunna", recibe = "Brunna", nivel = 10, nivelRec = 11, previa = "paso2",
		objetivos = { { tipo = "recoger", objeto = "azufre", n = 5, texto = "Piedras de azufre al pie de los montes" } },
		recompensa = { exp = 1200, oro = 50 },
		intro = "Al pie de los montes, al norte de la Aldea del Molino, hay piedras amarillas que huelen a huevo podrido: azufre. Rasca cinco y vuelve. En cuanto las tenga, volamos el paso.",
		progreso = "Las piedras de azufre están al pie de los montes, al norte de la Aldea del Molino.",
		final = "¡Atrás! ... ¡BUM! Ya está: el Paso del Norte está abierto para ti. Sube por la Cornisa y cruza la Lengua de Roca.",
		alCompletar = abrirPaso,
	},
	{
		id = "paso4", nombre = "Al otro lado", zona = "Tierras Altas", cadena = "El Paso del Norte",
		da = "Brunna", recibe = "Ilse", nivel = 10, nivelRec = 11, previa = "paso3",
		objetivos = {
			{ tipo = "llegar", area = FUERTE, texto = "Cruza el paso y llega a Fuerte Brasa" },
			{ tipo = "hablar", npc = "Ilse", texto = "Preséntate a la capitana Ilse" },
		},
		recompensa = { exp = 1000, oro = 40 },
		intro = "Al otro lado del estrecho hay un fuerte de empalizada, Fuerte Brasa. La capitana Ilse necesita brazos: dile que el paso vuelve a estar abierto.",
		progreso = "Sigue la calle de los Talleres hacia el norte, sube la Cornisa y cruza la Lengua de Roca. El fuerte está justo al otro lado.",
		final = "¿El paso, abierto? Por fin llegarán víveres. Y tú llegas en buen momento: los orcos del desfiladero no nos dejan respirar.",
	},

	-- Fuerte Brasa: capitana Ilse, Hilde, Greta y Torvald ---------------------------------------------------------------
	{
		id = "fb_lena", nombre = "Leña para la hoguera", zona = "Tierras Altas",
		da = "Hilde", recibe = "Hilde", nivel = 10, nivelRec = 11, previa = "paso4",
		objetivos = { { tipo = "recoger", objeto = "lena", n = 6, texto = "Pilas de leña del pinar" } },
		recompensa = { exp = 1500, oro = 40 },
		intro = "Si la hoguera del fuerte se apaga, nos congelamos todos. Los leñadores dejaron pilas cortadas en el borde del Pinar Blanco, al oeste. Trae seis.",
		progreso = "Las pilas de leña están en el borde del pinar, al oeste del fuerte.",
		final = "Leña seca: esta noche nadie tirita. Te guardo el mejor sitio junto al fuego.",
	},
	{
		id = "fb_pieles", nombre = "Pieles blancas", zona = "Tierras Altas",
		da = "Greta", recibe = "Greta", nivel = 11, nivelRec = 12, previa = "paso4",
		objetivos = { { tipo = "botin", monstruo = "Lobo Invernal", n = 8, prob = 60, texto = "Pieles de lobo invernal" } },
		recompensa = { exp = 1800, oro = 50 },
		intro = "Las mantas del fuerte están hechas jirones. Una piel de lobo invernal abriga más que tres de oveja. Ocho pieles y nadie pasa frío este invierno.",
		progreso = "Los lobos invernales cazan en manada por el Pinar Blanco.",
		final = "¡Qué pieles! Blancas como la nieve. Las mantas estarán listas antes de la ventisca.",
	},
	{
		id = "ilse1", nombre = "Los colmillos del norte", zona = "Tierras Altas", cadena = "Los Colmillos",
		da = "Ilse", recibe = "Ilse", nivel = 11, nivelRec = 12, previa = "paso4",
		objetivos = {
			{ tipo = "matar", monstruo = "Orco", n = 8, texto = "Orcos del desfiladero" },
			{ tipo = "matar", monstruo = "Orco Lancero", n = 4, texto = "Orcos lanceros" },
		},
		recompensa = { exp = 2200, oro = 60 },
		intro = "El clan de los Colmillos baja por el desfiladero, al norte del fuerte. Empieza por la boca: ocho orcos y cuatro lanceros. Que sepan que el fuerte muerde.",
		progreso = "La boca del desfiladero está al norte del fuerte, siguiendo la senda.",
		final = "Bien hecho. Pero esto era solo la avanzadilla: el desfiladero está lleno de campamentos.",
	},
	{
		id = "ilse2", nombre = "Estandartes del clan", zona = "Tierras Altas", cadena = "Los Colmillos",
		da = "Ilse", recibe = "Ilse", nivel = 12, nivelRec = 13, previa = "ilse1",
		objetivos = {
			{ tipo = "recoger", objeto = "estandarte", n = 4, texto = "Estandartes de los campamentos" },
			{ tipo = "matar", monstruo = "Orco Guerrero", n = 6, texto = "Orcos guerreros" },
		},
		recompensa = { exp = 2600, oro = 70 },
		intro = "Cada campamento del desfiladero tiene su estandarte. Si los derribamos, los orcos pierden el valor. Derriba cuatro y acaba con seis guerreros por el camino.",
		progreso = "Los estandartes están dentro de los campamentos, desfiladero arriba.",
		final = "Cuatro estandartes en la hoguera. Esta noche los Colmillos no cantarán.",
	},
	{
		id = "torvald1", nombre = "Hierro para la fragua", zona = "Tierras Altas",
		da = "Torvald", recibe = "Torvald", nivel = 12, nivelRec = 13, previa = "ilse1",
		objetivos = { { tipo = "botin", monstruo = "Orco Guerrero", n = 6, prob = 50, texto = "Hachas melladas" } },
		recompensa = {
			exp = 2400, oro = 60,
			elegir = {
				[1] = { con(E13.tela.cuerpo, 1), con(E13.tela.piernas, 1) }, [2] = { con(E13.tela.cuerpo, 1), con(E13.tela.piernas, 1) },
				[3] = { con(E13.cuero.cuerpo, 1), con(E13.cuero.piernas, 1) }, [4] = { con(E13.placas.cuerpo, 1), con(E13.placas.piernas, 1) },
			},
		},
		intro = "No me queda hierro y los guerreros orcos llevan hachas de sobra. Hierro malo, pero hierro. Tráeme seis y te forjo algo que valga la pena.",
		progreso = "Los orcos guerreros están desfiladero arriba, en los campamentos del medio.",
		final = "Las fundo esta misma noche. Elige: algo para el pecho o algo para las piernas.",
	},
	{
		id = "torvald2", nombre = "Carbón de la mina", zona = "Tierras Altas",
		da = "Torvald", recibe = "Torvald", nivel = 14, nivelRec = 16, previa = "dun1",
		objetivos = { { tipo = "botin", monstruo = "Orco Minero", n = 6, prob = 50, texto = "Sacos de carbón" } },
		recompensa = { exp = 2600, oro = 70 },
		intro = "La fragua come carbón y el único carbón está en la mina, en los sacos de los orcos mineros. Seis sacos y la fragua no se apaga en todo el invierno.",
		progreso = "Los orcos mineros trabajan en el primer piso de la Mina de Hondahierro.",
		final = "Carbón del bueno. Mira cómo brilla la fragua.",
	},
	{
		id = "greta_raices", nombre = "Raíces de escarcha", zona = "Tierras Altas",
		da = "Greta", recibe = "Greta", nivel = 12, nivelRec = 14, previa = "fb_pieles",
		objetivos = { { tipo = "recoger", objeto = "raiz", n = 6, texto = "Raíces de los árboles helados" } },
		recompensa = { exp = 2400, oro = 60, objetos = { { 268, 3, "poción de maná" } } },
		intro = "Los árboles muertos de la nieve, al norte, tienen raíces que no se congelan. Con ellas hago pociones que calientan por dentro. Tráeme seis.",
		progreso = "Los árboles helados están en la nieve, al nordeste, entre el desfiladero y la cordillera.",
		final = "Raíces de escarcha. Toma, pociones para tus noches en la nieve.",
	},
	{
		id = "ilse3", nombre = "La voz del chamán", zona = "Tierras Altas", cadena = "Los Colmillos",
		da = "Ilse", recibe = "Ilse", nivel = 13, nivelRec = 14, previa = "ilse2",
		objetivos = {
			{ tipo = "matar", monstruo = "Chaman Orco", n = 5, texto = "Chamanes orcos" },
			{ tipo = "botin", monstruo = "Chaman Orco", n = 3, prob = 50, texto = "Tótems de hueso" },
		},
		recompensa = { exp = 3000, oro = 80 },
		intro = "Los chamanes curan a los guerreros y les calientan la sangre. Mientras ellos canten, los Colmillos no caerán. Silencia a cinco y tráeme tres de sus tótems.",
		progreso = "Los chamanes están en los campamentos del norte del desfiladero.",
		final = "Sin chamanes, los guerreros sangran como cualquiera. Ya solo queda su jefe de guerra.",
	},
	{
		id = "ilse4", nombre = "El jefe de los Colmillos", zona = "Tierras Altas", cadena = "Los Colmillos",
		da = "Ilse", recibe = "Ilse", nivel = 14, nivelRec = 16, previa = "ilse3",
		objetivos = {
			{ tipo = "llegar", area = FIN_DESFILADERO, texto = "Llega al último campamento del desfiladero" },
			{ tipo = "matar", monstruo = "Orco Berserker", n = 6, texto = "Orcos berserkers" },
		},
		recompensa = {
			exp = 3500, oro = 100,
			elegir = {
				[1] = { con(E13.tela.cabeza, 1), con(E13.tela.piernas, 1) }, [2] = { con(E13.tela.cabeza, 1), con(E13.tela.piernas, 1) },
				[3] = { con(E13.cuero.cabeza, 1), con(E13.cuero.piernas, 1) }, [4] = { con(E13.placas.cabeza, 1), con(E13.placas.piernas, 1) },
			},
		},
		intro = "En el último campamento, al pie de la cordillera, los berserkers guardan el camino. Sube hasta allí y acaba con seis. Sin ellos, los Colmillos no se atreverán a bajar.",
		progreso = "El último campamento está al final del desfiladero, contra la montaña nevada.",
		final = "El desfiladero es nuestro. Pero los orcos que huyeron se refugian en la mina, con Gorruk. Habla con Dunmar.",
	},

	-- Cabaña del trampero (Osk): Pinar Blanco y Cumbres de Escarcha ---------------------------------------------------
	{
		id = "osk1", nombre = "Huellas en la nieve", zona = "Tierras Altas", cadena = "El trampero",
		da = "Ilse", recibe = "Osk", nivel = 10, nivelRec = 11, previa = "paso4",
		objetivos = { { tipo = "hablar", npc = "Osk", texto = "Busca a Osk en su cabaña del Pinar Blanco" } },
		recompensa = { exp = 800, oro = 20 },
		intro = "Osk, el trampero, conoce el Pinar Blanco mejor que nadie. Si quieres sobrevivir aquí arriba, ve a verlo: su cabaña está al oeste, siguiendo la senda.",
		progreso = "La cabaña de Osk está al oeste del fuerte, al final de la senda del pinar.",
		final = "¿Te manda la capitana? Bien. Aquí arriba se aprende rápido o no se aprende.",
	},
	{
		id = "osk2", nombre = "La manada", zona = "Tierras Altas", cadena = "El trampero",
		da = "Osk", recibe = "Osk", nivel = 10, nivelRec = 11, previa = "osk1",
		objetivos = { { tipo = "matar", monstruo = "Lobo Invernal", n = 10, texto = "Lobos invernales" } },
		recompensa = { exp = 1800, oro = 40 },
		intro = "Hay demasiados lobos en el pinar este invierno y ya rondan mis trampas. Diez menos y podré trabajar.",
		progreso = "Los lobos cazan por todo el Pinar Blanco, alrededor de la cabaña.",
		final = "Diez lobos. Ahora los demás se lo pensarán antes de acercarse.",
	},
	{
		id = "osk3", nombre = "El oso que no duerme", zona = "Tierras Altas", cadena = "El trampero",
		da = "Osk", recibe = "Osk", nivel = 11, nivelRec = 12, previa = "osk2",
		objetivos = {
			{ tipo = "matar", monstruo = "Oso Pardo", n = 6, texto = "Osos pardos" },
			{ tipo = "botin", monstruo = "Oso Pardo", n = 4, prob = 50, texto = "Garras de oso" },
		},
		recompensa = { exp = 2200, oro = 50 },
		intro = "Los osos deberían dormir en invierno, pero el frío de este año los tiene despiertos y hambrientos. Caza seis y tráeme cuatro garras: las pago bien en la Aldea.",
		progreso = "Los osos pardos andan por el pinar, sobre todo hacia la costa.",
		final = "Garras como cuchillos. Con esto me pagan un mes de pan.",
	},
	{
		id = "osk4", nombre = "Trampas heladas", zona = "Tierras Altas", cadena = "El trampero",
		da = "Osk", recibe = "Osk", nivel = 12, nivelRec = 13, previa = "osk3",
		objetivos = { { tipo = "recoger", objeto = "cepo_helado", n = 6, texto = "Trampas revisadas en los abetos" } },
		recompensa = { exp = 2000, oro = 50 },
		intro = "Puse trampas bajo los abetos pequeños del norte del pinar y la nieve las tapó. Revísalas por mí: seis bastan para saber si hay presas.",
		progreso = "Las trampas están bajo los abetos pequeños de la parte norte del pinar.",
		final = "Dos zorros y un conejo... y ninguna pata de lobo. Algo es algo.",
	},
	{
		id = "osk5", nombre = "Trolls en las cumbres", zona = "Tierras Altas", cadena = "El trampero",
		da = "Osk", recibe = "Osk", nivel = 13, nivelRec = 15, previa = "osk4",
		objetivos = { { tipo = "matar", monstruo = "Troll de Escarcha", n = 10, texto = "Trolls de escarcha" } },
		recompensa = { exp = 3000, oro = 70 },
		intro = "Los trolls de escarcha bajan de las cumbres y rompen mis trampas por diversión. Sube al noroeste, a la nieve, y que no bajen más: diez.",
		progreso = "Las Cumbres de Escarcha están al noroeste del pinar, donde todo es nieve.",
		final = "Diez trolls. Ahora solo queda el que de verdad me quita el sueño.",
	},
	{
		id = "osk6", nombre = "Garra Blanca", zona = "Tierras Altas", cadena = "El trampero",
		da = "Osk", recibe = "Osk", nivel = 15, nivelRec = 18, previa = "osk5",
		objetivos = { { tipo = "matar", monstruo = "Garra Blanca", n = 1, texto = "Garra Blanca, en su hondonada de las cumbres" } },
		recompensa = {
			exp = 4000, oro = 150,
			elegir = {
				[1] = { con(E17.tela.piernas, 1), con(E17.tela.cabeza, 1) }, [2] = { con(E17.tela.piernas, 1), con(E17.tela.cabeza, 1) },
				[3] = { con(E17.cuero.piernas, 1), con(E17.cuero.pies, 1) }, [4] = { con(E17.placas.piernas, 1), con(E17.placas.escudo, 1) },
			},
		},
		intro = "En una hondonada de las cumbres vive Garra Blanca, un oso blanco del tamaño de una casa. Sale cada tanto, cuando tiene hambre. No vayas solo: lleva amigos y paciencia.",
		progreso = "La hondonada está en las Cumbres de Escarcha, rodeada de rocas nevadas. Garra Blanca no siempre está; vuelve más tarde si no lo ves.",
		final = "¿Garra Blanca? ¿De verdad? Toma, te lo ganaste. Y no le cuentes a nadie dónde está mi cabaña.",
	},

	-- Campamento minero (Dunmar): la Mina de Hondahierro y Gorruk -----------------------------------------------------
	{
		id = "dun1", nombre = "El último minero", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Ilse", recibe = "Dunmar", nivel = 13, nivelRec = 14, previa = "ilse2",
		objetivos = { { tipo = "hablar", npc = "Dunmar", texto = "Busca a Dunmar delante de la Mina de Hondahierro" } },
		recompensa = { exp = 900, oro = 30 },
		intro = "Dunmar trabajó en Hondahierro hasta que llegaron los orcos. Acampa delante de la boca de la mina, al este. Si alguien sabe cómo recuperarla, es él.",
		progreso = "El campamento de Dunmar está al este del fuerte, siguiendo la senda de la mina.",
		final = "¿Vienes a ayudar? Mira: allí abajo se quedaron mis herramientas, mi veta y mi orgullo.",
	},
	{
		id = "dun2", nombre = "Herramientas olvidadas", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Dunmar", recibe = "Dunmar", nivel = 14, nivelRec = 15, previa = "dun1",
		objetivos = { { tipo = "recoger", objeto = "herramienta", n = 6, texto = "Cajas de herramientas del primer piso" } },
		recompensa = { exp = 2600, oro = 70 },
		intro = "Cuando huimos dejamos las cajas de herramientas en el primer piso de la mina. Baja y recupera seis. Los orcos no saben ni para qué sirven.",
		progreso = "Las cajas están por las galerías del primer piso de la mina.",
		final = "¡Mis picos! Con esto volvemos a trabajar en cuanto echemos a esos orcos.",
	},
	{
		id = "dun3", nombre = "Orcos en la mina", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Dunmar", recibe = "Dunmar", nivel = 14, nivelRec = 16, previa = "dun2",
		objetivos = {
			{ tipo = "matar", monstruo = "Orco Minero", n = 10, texto = "Orcos mineros" },
			{ tipo = "matar", monstruo = "Escarabajo de Roca", n = 6, texto = "Escarabajos de roca" },
		},
		recompensa = { exp = 3000, oro = 80 },
		intro = "Los orcos pican mi veta sin saber lo que hacen y el ruido despertó a los escarabajos de roca. Limpia el primer piso: diez orcos y seis escarabajos.",
		progreso = "El primer piso de la mina: orcos mineros y escarabajos por todas las galerías.",
		final = "Ya se puede bajar sin que te muerdan los tobillos. El segundo piso es otra historia.",
	},
	{
		id = "dun4", nombre = "La veta de hierro", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Dunmar", recibe = "Dunmar", nivel = 15, nivelRec = 17, previa = "dun3",
		objetivos = {
			{ tipo = "recoger", objeto = "veta", n = 6, texto = "Muestras de la veta del segundo piso" },
			{ tipo = "matar", monstruo = "Golem de Piedra", n = 4, texto = "Gólems de piedra" },
		},
		recompensa = { exp = 3400, oro = 90 },
		intro = "En el segundo piso está la mejor veta de la montaña, y la guardan gólems de piedra que despertaron con tanto golpe. Tráeme seis muestras y rompe cuatro gólems.",
		progreso = "El segundo piso de la mina: baja por cualquiera de las dos escaleras del primero.",
		final = "Hierro de Hondahierro. No hay otro igual en toda la isla.",
	},
	{
		id = "dun5", nombre = "El salón del Rompehielos", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Dunmar", recibe = "Dunmar", nivel = 16, nivelRec = 18, previa = "dun4",
		objetivos = {
			{ tipo = "llegar", area = SALON_MINA, texto = "Baja al salón del fondo de la mina" },
			{ tipo = "matar", monstruo = "Orco Berserker", n = 8, texto = "Orcos berserkers del tercer piso" },
		},
		recompensa = {
			exp = 3600, oro = 100,
			elegir = {
				[1] = { con(E17.tela.cabeza, 1), con(E17.tela.cuerpo, 1) }, [2] = { con(E17.tela.cabeza, 1), con(E17.tela.cuerpo, 1) },
				[3] = { con(E17.cuero.cabeza, 1), con(E17.cuero.cuerpo, 1) }, [4] = { con(E17.placas.cabeza, 1), con(E17.placas.cuerpo, 1) },
			},
		},
		intro = "En el fondo de la mina, en el tercer piso, hay un salón que los orcos llaman del Rompehielos. Gorruk tiene su trono detrás. Baja, mira bien y limpia el paso: ocho berserkers.",
		progreso = "El salón está en el tercer piso, el más hondo de la mina.",
		final = "Así que es verdad: un portal en el salón, y Gorruk detrás. Eso ya es cosa de un grupo.",
	},
	{
		id = "dun6", nombre = "Gorruk Rompehielos", zona = "Tierras Altas", cadena = "Hondahierro",
		da = "Dunmar", recibe = "Ilse", nivel = 17, nivelRec = 19, previa = "dun5",
		objetivos = { { tipo = "matar", monstruo = "Gorruk Rompehielos", n = 1, texto = "Gorruk Rompehielos, en su dungeon (grupo de 4)" } },
		recompensa = {
			exp = 4500, oro = 200,
			elegir = {
				[1] = { { 3072, "varita de la decadencia", 1 }, con(E17.tela.cuerpo, 1) }, [2] = { { 3069, "vara necrótica", 1 }, con(E17.tela.cuerpo, 1) },
				[3] = { { 3347, "lanza de caza", 1 }, con(E17.cuero.cuerpo, 1) }, [4] = { { 3323, "hacha enana", 1 }, con(E17.placas.cuerpo, 1) },
			},
		},
		intro = "Reúne un grupo, cruza el portal del salón y acaba con Gorruk Rompehielos. Luego ve a contárselo a la capitana: ella querrá oírlo de tu boca.",
		progreso = "El portal está en el salón del fondo de la mina. También puedes entrar con el buscador de grupo (O).",
		final = "¿Gorruk, muerto? Las Tierras Altas vuelven a ser nuestras. Toma lo mejor de nuestra armería: te lo ganaste.",
	},

	-- Encargos diarios del tablón de Fuerte Brasa ----------------------------------------------------------------------
	{
		id = "fb_d_orcos", nombre = "Orcos en el desfiladero", zona = "Tierras Altas",
		da = "tablon:fuerte", recibe = "tablon:fuerte", nivel = 14, nivelRec = 15, previa = "ilse2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Orco Guerrero", n = 10, texto = "Orcos guerreros" } },
		recompensa = { exp = 1500, oro = 80 },
		intro = "SE PAGA. Los guerreros orcos vuelven a bajar por el desfiladero. Diez menos y la guardia del fuerte descansa una noche. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: diez orcos guerreros, desfiladero arriba.",
		final = "La guardia del fuerte dejó una bolsa con una nota: «Gracias por la noche de sueño».",
	},
	{
		id = "fb_d_carne", nombre = "Carne para el fuerte", zona = "Tierras Altas",
		da = "tablon:fuerte", recibe = "tablon:fuerte", nivel = 12, nivelRec = 13, previa = "fb_pieles", repetible = "diaria",
		objetivos = { { tipo = "botin", monstruo = "Oso Pardo", n = 6, prob = 60, texto = "Carne de oso" } },
		recompensa = { exp = 1200, oro = 60 },
		intro = "SE PAGA. La despensa del fuerte está vacía. Seis buenos trozos de carne de oso del pinar. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: carne de los osos pardos del pinar.",
		final = "Hilde dejó una bolsa de monedas y un cuenco de estofado junto al encargo.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
-- Columna «fuente» del panel de equipo (equipo.lua)
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E13, "Misiones: Tierras Altas (nivel 13)" }, { E17, "Misiones: Tierras Altas (nivel 17)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end

-- Objetos para «recoger» (construccion.json → tierras_altas.nodos). Sin el mapa publicado no se crean.
local function nodos(clave, item, verbo, lista)
	for _, p in ipairs(lista) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = item, verbo = verbo, pos = Position(p[1], p[2], p[3] or 7) }
	end
end
nodos("azufre", 1856, "Rascando azufre", { { 1404, 1318 }, { 1393, 1319 }, { 1381, 1320 }, { 1377, 1324 }, { 1373, 1326 }, { 1342, 1328 } })
nodos("lena", 2742, "Cargando leña", { { 1446, 1247 }, { 1462, 1218 }, { 1451, 1213 }, { 1462, 1244 }, { 1454, 1238 }, { 1452, 1256 }, { 1447, 1201 }, { 1456, 1214 } })
nodos("cepo_helado", 3682, "Revisando la trampa", { { 1441, 1180 }, { 1380, 1178 }, { 1430, 1162 }, { 1383, 1206 }, { 1376, 1203 }, { 1394, 1214 }, { 1411, 1172 }, { 1378, 1212 } })
nodos("raiz", 3608, "Arrancando raíces", { { 1626, 1154 }, { 1551, 1115 }, { 1568, 1111 }, { 1572, 1134 }, { 1620, 1133 }, { 1608, 1126 }, { 1589, 1124 }, { 1568, 1133 } })
nodos("estandarte", 6793, "Derribando el estandarte", { { 1512, 1181 }, { 1522, 1158 }, { 1536, 1109 }, { 1529, 1135 }, { 1537, 1111 }, { 1524, 1156 } })
nodos("herramienta", 116, "Abriendo la caja", { { 1623, 1224, 8 }, { 1601, 1211, 8 }, { 1644, 1198, 8 }, { 1640, 1196, 8 }, { 1658, 1180, 8 }, { 1618, 1174, 8 }, { 1629, 1226, 8 }, { 1642, 1202, 8 } })
nodos("veta", 1847, "Picando la veta", { { 1626, 1188, 9 }, { 1596, 1151, 9 }, { 1594, 1166, 9 }, { 1651, 1202, 9 }, { 1623, 1144, 9 }, { 1590, 1168, 9 }, { 1644, 1196, 9 }, { 1625, 1152, 9 } })
