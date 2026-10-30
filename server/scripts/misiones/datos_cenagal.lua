-- Misiones de las Marismas de Cenagal (región 3, nivel 20-30, al sur de Vigilia). Plano aprobado: vault
-- OT-MMO/mapas/marismas-cenagal/plano.md §7. 65 % de las 269 500 del tramo = 175 000: cadena «La turba gris» (11,
-- 97 000), 12 secundarias (66 500, con «La garza tersa» como la memorable) y 3 encargos diarios del tablón de
-- Juncobruma (11 500 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA (orden de carga libre).
-- Nodos de «recoger»: los añade cenagal/plano.lua (generado por construir_cenagal.mts). Áreas de «llegar»: también de
-- ahí, leídas en tiempo de juego (CenagalPlano.areas), así no hay números copiados a mano.
-- Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado). Equipo a elegir: nivel 24
-- y 28 («La Madre Sorda»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_CENAGAL → otmmo_equipo.
-- Pistas narrativas (§8): la ceniza no es hollín; aparece donde una luz se apagó; repite ecos; la lámpara de la abadía
-- temblaba con el faro. Nunca: Pozo, memoria, Cónclave, Edric.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = CenagalPlano and CenagalPlano.npc and CenagalPlano.npc.Ruy
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
-- Área de «llegar» resuelta al usarla (los archivos se cargan en cualquier orden)
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = CenagalPlano and CenagalPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
-- Punto de «donde» (jefes de instancia o de reloj), también resuelto al usarlo
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = CenagalPlano and CenagalPlano[nombre]
		if k == 4 then return r or 3 end
		return p and p[k] or 0
	end })
end
local function conBarca(player)
	player:setStorageValue(Cenagal and Cenagal.ST_BARCA or 47220, 1)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ulme, el barquero de Juncobruma, ya te lleva a Vigilia y te trae de vuelta.")
end
local function pista(clave, def)
	return function(player)
		if Pistas then
			Pistas.LISTA[clave] = def
			Pistas.dar(player, clave)
		end
	end
end
local LAMINA = {
	storage = 47303, item = 637, nombre = "lámina de bronce",
	descripcion = "Una lámina de bronce verde de óxido, sacada del fondo de El Ojo. Grabado: un sol de nueve rayos, uno solo dorado. "
		.. "Es el mismo dibujo que el medallón del Rey Hueco.",
	aviso = "Bajo la ceniza de El Ojo hay una lámina de bronce con un sol de nueve rayos.",
}

local E24 = {
	tela = { cabeza = { 830, "capucha del junco" }, cuerpo = { 8064, "abrigo de juncos" } },
	cuero = { cabeza = { 10385, "casco de la turbera" }, cuerpo = { 8044, "capa del anguilero" }, piernas = { 32097, "calzas de piel de caimán" } },
	placas = { cabeza = { 3390, "yelmo del peaje" }, cuerpo = { 3370, "coraza del peaje" }, piernas = { 3557, "grebas de la calzada" } },
	arma = { [4] = { 7449, "espada de vidrio de turba" }, [3] = { 9378, "arco de mangle" }, [2] = { 3065, "vara del lodazal" }, [1] = { 3073, "varita del eco" } },
}
local E28 = {
	tela = { cabeza = { 828, "toca de la abadía" }, cuerpo = { 3567, "hábito de completas" } },
	cuero = { cabeza = { 5917, "capucha del campanero" }, cuerpo = { 8063, "coraza del campanero" } },
	placas = { cabeza = { 3368, "yelmo de la Vigilia del Junco" }, cuerpo = { 21166, "peto del claustro" }, piernas = { 3364, "grebas del claustro" } },
	arma = { [4] = { 7387, "cetro de la abadesa" }, [3] = { 19362, "arco de la cera" }, [2] = { 3065, "vara del lodazal" }, [1] = { 3073, "varita del eco" } },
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

local LISTA = {
	-- Cadena principal «La turba gris» -------------------------------------------------------------------------------
	{
		id = "cen1", nombre = "Turba que no arde", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Brann", recibe = "Ruy", nivel = 20, nivelRec = 20, disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("torre"), texto = "Cruza la Calzada Vieja hasta la Torre del Peaje" } },
		recompensa = { exp = 3000, oro = 40 },
		intro = "La turba que me manda Juncobruma llega gris y no prende ni con aceite. La Liga del Puerto quiere saber por qué. Ruy, el peajero de la Calzada Vieja, te dirá más. La calzada sale de la orilla oeste del río, donde desemboca: cruza el puente del Molino y baja por la ribera.",
		progreso = "La Calzada Vieja empieza en la desembocadura del río, en la orilla oeste. La torre está a mitad de camino.",
		final = "¿Te manda Brann? La turba, sí. Esa turba no ha cambiado de sitio: ha cambiado ella.",
	},
	{
		id = "cen2", nombre = "La Calzada Vieja", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Ruy", recibe = "Sabela", nivel = 20, nivelRec = 21, previa = "cen1",
		objetivos = {
			{ tipo = "matar", monstruo = "Caiman de Ria", n = 8, texto = "Caimanes de ría en la orilla" },
			{ tipo = "matar", monstruo = "Sapo de Cieno", n = 6, texto = "Sapos de cieno" },
		},
		recompensa = { exp = 7000, oro = 60 },
		intro = "Los caimanes suben a la orilla de la ría y nadie quiere traer turba por la calzada. Ocho caimanes y seis sapos menos, y la gente vuelve a cruzar. Luego ve a la posada de Juncobruma: Sabela sabrá qué hacer contigo.",
		progreso = "Los caimanes toman el sol en la orilla norte de la isla, a los dos lados de la llegada de la calzada.",
		final = "¿Vienes de parte de Ruy? Entonces eres de fiar. Ulme, el barquero, ya te lleva a Vigilia cuando quieras.",
		alCompletar = conBarca,
	},
	{
		id = "cen3", nombre = "Palafitos", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Sabela", recibe = "Ivo", nivel = 21, nivelRec = 21, previa = "cen2",
		objetivos = {
			{ tipo = "hablar", npc = "Mirela", texto = "Recoge las hierbas de Mirela" },
			{ tipo = "llegar", area = area("campamento"), texto = "Lleva las provisiones al Campamento de los Turberos" },
		},
		recompensa = { exp = 4000, oro = 40 },
		intro = "Ivo y los turberos llevan días sin bajar al pueblo. Pasa por la herbolaria de Mirela, que tiene un paquete para ellos, y llévaselo al campamento, al oeste por la pasarela. Y si te quedas por aquí, la posada puede ser tu hogar: díselo a la Piedra.",
		progreso = "Mirela está en su palafito del norte de la plaza. El campamento de Ivo, al final de la pasarela del oeste.",
		final = "Hierbas y pan. Gracias. Los míos ya no quieren bajar a los cortes hondos, y tengo que saber por qué.",
	},
	{
		id = "cen4", nombre = "Los cortes hondos", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Ivo", recibe = "Ivo", nivel = 22, nivelRec = 22, previa = "cen3",
		objetivos = {
			{ tipo = "recoger", objeto = "turba_gris", n = 6, texto = "Muestras de turba gris de los cortes hondos" },
			{ tipo = "matar", monstruo = "Troll del Fango", n = 6, texto = "Trolls del fango" },
		},
		recompensa = { exp = 9000, oro = 80, elegir = porClase(E24, 1, "cabeza", "piernas") },
		intro = "En los cortes hondos de las Turberas, alrededor de los dos fosos, la turba sale gris. Corta seis muestras. Y ya que vas, espanta a los trolls del fango: seis.",
		progreso = "Los cortes hondos son los dos fosos de las Turberas, al sur del campamento.",
		final = "Mira: gris y fría, aunque la tengas en la mano un rato. La de arriba está tibia. Algo pasa abajo.",
	},
	{
		id = "cen5", nombre = "Los que duermen en la turba", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Ivo", recibe = "Ivo", nivel = 23, nivelRec = 23, previa = "cen4",
		objetivos = {
			{ tipo = "matar", monstruo = "Durmiente de la Turba", n = 6, texto = "Durmientes de la turba" },
			{ tipo = "botin", monstruo = "Durmiente de la Turba", n = 4, prob = 60, texto = "Puñados de ceniza fría" },
		},
		recompensa = { exp = 10000, oro = 90 },
		intro = "Abajo, en los fosos, hay cuerpos en la turba. Viejos, enteros. Y se levantan. Mata seis y tráeme lo que quede de ellos.",
		progreso = "Los Durmientes están en el fondo de los dos fosos de las Turberas (escalera de bajada en cada uno).",
		final = "Ceniza. Se deshacen en ceniza, fría y pesada. Y dicen que al cogerla, por un instante, se oye cantar. Llévasela a Mirela: ella sabe de estas cosas.",
	},
	{
		id = "cen6", nombre = "Ceniza no es hollín", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Ivo", recibe = "Aldonza", nivel = 24, nivelRec = 24, previa = "cen5",
		objetivos = {
			{ tipo = "hablar", npc = "Mirela", texto = "Que Mirela pruebe la ceniza en su fuego" },
			{ tipo = "hablar", npc = "Aldonza", texto = "Enseña la ceniza a la hermana Aldonza" },
		},
		recompensa = { exp = 6000, oro = 60 },
		intro = "Llévale la ceniza a Mirela. Que la pruebe en su fuego. Luego, si te atreves, a la hermana Aldonza, en el palafito del sur. Ella sabe lo que canta esa gente.",
		progreso = "Mirela, en la herbolaria del norte; Aldonza, en el palafito del sur del pueblo.",
		final = "No arde, no mancha, pesa. No es hollín. Y eso que oíste... era completas. El oficio de mi abadía. Hacía años que no lo oía.",
	},
	{
		id = "cen7", nombre = "Vísperas", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Aldonza", recibe = "Aldonza", nivel = 25, nivelRec = 25, previa = "cen6",
		objetivos = {
			{ tipo = "llegar", area = area("campanario"), texto = "Llega al campanario de la abadía, en el Bosque Ahogado" },
			{ tipo = "recoger", objeto = "cirio", n = 3, texto = "Cirios de la abadía" },
		},
		recompensa = { exp = 9000, oro = 80 },
		intro = "El campanario de la abadía todavía asoma del agua, en el Bosque Ahogado, al sur. Llega hasta él y tráeme tres cirios de los que la corriente dejó alrededor.",
		progreso = "Baja por el Lodazal hasta el Bosque Ahogado. El campanario está en el centro, rodeado de agua negra.",
		final = "Sin quemar. Los tres. Encendimos todos los cirios la última noche... y estos no prendieron.",
	},
	{
		id = "cen8", nombre = "Los ojos del fango", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Aldonza", recibe = "Fenna", nivel = 26, nivelRec = 26, previa = "cen7",
		objetivos = {
			{ tipo = "llegar", area = area("el_ojo"), texto = "Baja a El Ojo, en el fondo de los Ojos del Fango" },
			{ tipo = "matar", monstruo = "Eco de Ceniza", n = 8, texto = "Ecos de ceniza" },
			{ tipo = "botin", monstruo = "Eco de Ceniza", n = 1, prob = 35, texto = "Lámina de bronce" },
		},
		recompensa = {
			exp = 14000, oro = 110,
			elegir = { [1] = { con(E24.arma[1], 1), con(E24.tela.cuerpo, 1) }, [2] = { con(E24.arma[2], 1), con(E24.tela.cuerpo, 1) },
				[3] = { con(E24.arma[3], 1), con(E24.cuero.cuerpo, 1) }, [4] = { con(E24.arma[4], 1), con(E24.placas.cuerpo, 1) } },
		},
		alCompletar = pista("lamina", LAMINA),
		intro = "La ceniza sube de algún sitio. Los turberos hablan de los Ojos del Fango, en el Lodazal: galerías que bajan tres pisos. Baja hasta el fondo, a la charca que llaman El Ojo, y acaba con los ecos que cantan allí. Luego busca a Fenna, la cartógrafa: quiere saber dónde están esas galerías.",
		progreso = "La boca de los Ojos del Fango son dos agujeros de barro en el centro del Lodazal. El Ojo es el piso más hondo. Lleva luz.",
		final = "¿Una lámina con un sol de nueve rayos? ... Y los ojos del fango en línea con la abadía. Lo sabía. Esto no lo hizo el agua.",
	},
	{
		id = "cen9", nombre = "Penitentes", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Fenna", recibe = "Aldonza", nivel = 27, nivelRec = 27, previa = "cen8",
		objetivos = {
			{ tipo = "matar", monstruo = "Penitente Silente", n = 8, texto = "Penitentes silentes" },
			{ tipo = "matar", monstruo = "Hermana Salmodiante", n = 4, texto = "Hermanas salmodiantes" },
			{ tipo = "botin", monstruo = "Hermana Salmodiante", n = 1, prob = 50, texto = "Llave del campanario" },
		},
		recompensa = { exp = 11000, oro = 100 },
		intro = "En el Bosque Ahogado hay gente del pueblo que baja a escuchar a «sus muertos». No dejan pasar a nadie al campanario. Aparta a ocho penitentes y a cuatro hermanas, y quítales la llave. Luego, a Aldonza.",
		progreso = "Los penitentes rezan alrededor del campanario, en el Bosque Ahogado. Las hermanas salmodian: córtales el canto.",
		final = "Les llaman sus muertos. No son nuestros muertos. ... No me preguntes qué son. No lo sé.",
	},
	{
		id = "cen10", nombre = "La Madre Sorda", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Aldonza", recibe = "Aldonza", nivel = 28, nivelRec = 28, previa = "cen9",
		objetivos = { { tipo = "matar", monstruo = "Madre Sorda", n = 1, texto = "La Madre Sorda, en la Abadía Sumergida (grupo de 4)", donde = punto("portal_abadia") } },
		recompensa = {
			exp = 16000, oro = 200,
			elegir = { [1] = { con(E28.arma[1], 1), con(E28.tela.cuerpo, 1) }, [2] = { con(E28.arma[2], 1), con(E28.tela.cuerpo, 1) },
				[3] = { con(E28.arma[3], 1), con(E28.cuero.cuerpo, 1) }, [4] = { con(E28.arma[4], 1), con(E28.placas.cuerpo, 1) } },
		},
		intro = "La abadesa sigue abajo. Se tapó los oídos con cera y mandó abrir las compuertas. Reúne un grupo, baja por el portal del campanario y termina lo que ella empezó.",
		progreso = "El portal está dentro del campanario. También puedes entrar con el buscador de grupo (O).",
		final = "Ya no los oye. Ya nadie los oye allí abajo. Ese diario que traes... llévaselo al farero de Vigilia. Él entenderá lo de la lámpara.",
	},
	{
		id = "cen11", nombre = "Una luz que respondía", zona = "Marismas de Cenagal", cadena = "La turba gris",
		da = "Aldonza", recibe = "Anselmo", nivel = 29, nivelRec = 29, previa = "cen10",
		objetivos = { { tipo = "hablar", npc = "Anselmo", texto = "Lleva el diario de la abadesa al Último Faro" } },
		recompensa = { exp = 8000, oro = 150 },
		intro = "El diario habla de una lámpara que temblaba cuando temblaba el faro de Vigilia. Llévaselo a Anselmo, el farero.",
		progreso = "Anselmo vive en el Último Faro, en el cabo este de Vigilia.",
		final = "La lámpara de la abadía temblaba cuando temblaba mi luz... Y cuando se apagó la suya, subió la ceniza. ¿Y si se apaga la mía? No. No mientras yo suba esas escaleras.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "cens1", nombre = "La garza tersa", zona = "Marismas de Cenagal",
		da = "Sabela", recibe = "Sabela", nivel = 21, nivelRec = 22, previa = "cen2",
		objetivos = {
			{ tipo = "llegar", area = area("plumas1"), texto = "Primer rastro de plumas, en los Juncales del este" },
			{ tipo = "llegar", area = area("plumas2"), texto = "Segundo rastro, camino de los Canales" },
			{ tipo = "llegar", area = area("plumas3"), texto = "Tercer rastro, junto al campamento anguilero" },
			{ tipo = "recoger", objeto = "jaula_garza", n = 1, texto = "Abre la jaula de los anguileros" },
		},
		recompensa = { exp = 8000, oro = 60, elegir = porClase(E24, 1, "cabeza", "cuerpo") },
		alCompletar = function(player)
			player:setStorageValue(Cenagal and Cenagal.ST_GARZA or 47221, 1)
			player:getPosition():sendMagicEffect(CONST_ME_BIRDS or CONST_ME_MAGIC_BLUE)
		end,
		intro = "Mi garza blanca no ha vuelto. Da nombre a la casa desde que mi madre la encontró con un ala rota. Alguien vio plumas blancas camino de los Canales. Síguelas... y si la tienen los anguileros, tráemela.",
		progreso = "Las plumas van de los Juncales del este hacia los Canales de los Anguileros.",
		final = "¡Tersa! ... Mírala, temblando. La iban a vender en Vigilia. Siéntate: mientras ella viva, aquí no pagas la sopa. Y dile a la gente que la garza ha vuelto a La Garza Tersa.",
	},
	{
		id = "cens2", nombre = "Anguilas para la posada", zona = "Marismas de Cenagal",
		da = "Sabela", recibe = "Sabela", nivel = 21, nivelRec = 21, previa = "cen2",
		objetivos = { { tipo = "recoger", objeto = "nasa", n = 6, texto = "Nasas de anguila de los Juncales" } },
		recompensa = { exp = 4000, oro = 50 },
		intro = "Las nasas de los Juncales llevan dos días sin revisar. Seis llenas y hay sopa para toda la semana.",
		progreso = "Las nasas están junto al agua de los Juncales, a los dos lados del pueblo.",
		final = "Gordas como un brazo. Esta noche, anguila ahumada.",
	},
	{
		id = "cens3", nombre = "Gente de los canales", zona = "Marismas de Cenagal",
		da = "Ulme", recibe = "Ulme", nivel = 24, nivelRec = 24, previa = "cen2",
		objetivos = { { tipo = "matar", monstruo = "Anguilero", n = 10, texto = "Anguileros" } },
		recompensa = { exp = 5000, oro = 70 },
		intro = "Los anguileros cortan mis cuerdas y me roban la barca dos veces al mes. Diez menos y duermo tranquilo.",
		progreso = "Los anguileros viven en los Canales, al este, entre palafitos y puentes de tablas.",
		final = "Diez. Ya se notará en el muelle.",
	},
	{
		id = "cens4", nombre = "Redes robadas", zona = "Marismas de Cenagal",
		da = "Ulme", recibe = "Ulme", nivel = 24, nivelRec = 25, previa = "cens3",
		objetivos = {
			{ tipo = "botin", monstruo = "Anguilero", n = 3, prob = 50, texto = "Redes robadas (anguileros)" },
			{ tipo = "botin", monstruo = "Arponero Anguilero", n = 2, prob = 50, texto = "Redes robadas (arponeros)" },
		},
		recompensa = { exp = 5000, oro = 70 },
		intro = "Esas redes son del pueblo. Las llevan encima, enrolladas a la cintura. Cinco y estamos en paz.",
		progreso = "Anguileros y arponeros, en los Canales.",
		final = "Mis redes. Con mis nudos. Desgraciados.",
	},
	{
		id = "cens5", nombre = "La curandera", zona = "Marismas de Cenagal",
		da = "Ulme", recibe = "Ulme", nivel = 25, nivelRec = 25, previa = "cens3",
		objetivos = {
			{ tipo = "matar", monstruo = "Curandera de los Canales", n = 4, texto = "Curanderas de los canales" },
			{ tipo = "matar", monstruo = "Arponero Anguilero", n = 3, texto = "Arponeros" },
		},
		recompensa = { exp = 6000, oro = 80 },
		intro = "Mientras sus curanderas los remienden, los anguileros no se acaban nunca. Cuatro curanderas y tres arponeros.",
		progreso = "Las curanderas se quedan detrás de los suyos, en los Canales y en el campamento.",
		final = "Ahora sí sangran como todo el mundo.",
	},
	{
		id = "cens6", nombre = "Cosme Tres Dedos", zona = "Marismas de Cenagal",
		da = "Ulme", recibe = "Ruy", nivel = 26, nivelRec = 26, previa = "cens5",
		objetivos = { { tipo = "matar", monstruo = "Cosme Tres Dedos", n = 1, texto = "Cosme Tres Dedos, en su palafito de los Canales" } },
		recompensa = { exp = 10000, oro = 120, elegir = porClase(E24, 1, "cuerpo", "piernas") },
		intro = "Cosme Tres Dedos manda en los Canales. Vive en el palafito del este, el de entramado oscuro. Acaba con él y llévale sus cartas a Ruy: la Liga querrá saber a quién le vendía.",
		progreso = "El palafito de Cosme está al este de los Canales, al final de las tablas. Echa la red: aléjate de él cuando la lance.",
		final = "Turba y anguila de estraperlo a un comprador del malecón de Vigilia. Ladrones corrientes, nada de ceniza. Pero ese comprador... esa letra ya la he visto en las cajas del puerto.",
	},
	{
		id = "cens7", nombre = "Junco para cestas", zona = "Marismas de Cenagal",
		da = "Mirela", recibe = "Mirela", nivel = 22, nivelRec = 22, previa = "cen3",
		objetivos = { { tipo = "recoger", objeto = "junco", n = 8, texto = "Juncos de la orilla" } },
		recompensa = { exp = 3500, oro = 40 },
		intro = "Con junco se hace todo aquí: cestas, tejados, flechas. Córtame ocho, de los gruesos, junto al agua.",
		progreso = "El junco crece en la orilla de las charcas de los Juncales.",
		final = "Buen junco. Esto aguanta un invierno entero.",
	},
	{
		id = "cens8", nombre = "Sanguijuelas", zona = "Marismas de Cenagal",
		da = "Mirela", recibe = "Mirela", nivel = 23, nivelRec = 23, previa = "cen3",
		objetivos = { { tipo = "botin", monstruo = "Sanguijuela Gigante", n = 6, prob = 60, texto = "Sanguijuelas" } },
		recompensa = { exp = 4000, oro = 50 },
		intro = "Para las pociones de vida necesito sanguijuelas gordas, de las gigantes. Seis.",
		progreso = "Las sanguijuelas gigantes viven en los Juncales y en el primer piso de los Ojos del Fango.",
		final = "Asquerosas y perfectas.",
	},
	{
		id = "cens9", nombre = "Mapa del cieno", zona = "Marismas de Cenagal",
		da = "Fenna", recibe = "Fenna", nivel = 23, nivelRec = 23, previa = "cen2",
		objetivos = {
			{ tipo = "llegar", area = area("marca_torre"), texto = "Marca la Torre del Peaje" },
			{ tipo = "llegar", area = area("marca_turberas"), texto = "Marca las Turberas" },
			{ tipo = "llegar", area = area("marca_ojos"), texto = "Marca los Ojos del Fango" },
			{ tipo = "llegar", area = area("marca_canales"), texto = "Marca los Canales" },
		},
		recompensa = { exp = 4500, oro = 50 },
		intro = "Soy de la Última Ruta, los cartógrafos: dibujamos lo que la corona dejó de dibujar. Esta ciénaga no estaba en ningún mapa. Pasa por cuatro sitios y dime cómo son: la torre, las turberas, los ojos y los canales.",
		progreso = "Torre del Peaje en la calzada, las Turberas al oeste, los Ojos en el Lodazal, los Canales al este.",
		final = "Cuatro puntos y ya tengo la forma. La ciénaga no estaba en los mapas de la corona. La abadía, sí. Curioso, ¿no?",
	},
	{
		id = "cens10", nombre = "Lo que hay debajo", zona = "Marismas de Cenagal",
		da = "Fenna", recibe = "Fenna", nivel = 25, nivelRec = 25, previa = "cens9",
		objetivos = { { tipo = "recoger", objeto = "medicion", n = 4, texto = "Mediciones en el segundo piso de los Ojos del Fango" } },
		recompensa = { exp = 5500, oro = 60 },
		intro = "Dejé estacas de medir en el segundo piso de los Ojos del Fango y no me atreví a volver. Léeme cuatro.",
		progreso = "Las estacas de Fenna están en el segundo piso de la cueva (Las Raíces).",
		final = "Esta ciénaga no estaba en ningún mapa de la corona. La abadía, sí. Y sus galerías bajan en línea recta hacia ella.",
	},
	{
		id = "cens11", nombre = "Tragajuncos", zona = "Marismas de Cenagal",
		da = "Fenna", recibe = "Fenna", nivel = 28, nivelRec = 28, previa = "cens10",
		objetivos = { { tipo = "matar", monstruo = "Tragajuncos", n = 1, texto = "Tragajuncos, en su islote del Bosque Ahogado", donde = punto("tragajuncos", 5) } },
		recompensa = { exp = 7000, oro = 150, elegir = { [1] = { con(E28.tela.cabeza, 1) }, [2] = { con(E28.tela.cabeza, 1) }, [3] = { con(E28.cuero.cabeza, 1) }, [4] = { con(E28.placas.cabeza, 1) } } },
		intro = "En el islote del este del Bosque Ahogado vive algo que se traga a los turberos enteros. Sale cada tanto. Si se traga a alguien de tu grupo, pegadle hasta que lo suelte.",
		progreso = "El islote está al sureste del Bosque Ahogado, al final de la pasarela del islote. Tragajuncos aparece cada tres cuartos de hora.",
		final = "¿Muerto? Lo apunto en el mapa con una cruz bien grande.",
	},
	{
		id = "cens12", nombre = "Pieles de caimán", zona = "Marismas de Cenagal",
		da = "Bastian", recibe = "Bastian", nivel = 22, nivelRec = 22, previa = "cen2",
		objetivos = { { tipo = "botin", monstruo = "Caiman de Ria", n = 6, prob = 60, texto = "Pieles de caimán" } },
		recompensa = { exp = 4000, oro = 50 },
		intro = "Piel de caimán: la mejor para botas de ciénaga. Tráeme seis enteras.",
		progreso = "Los caimanes, en la orilla de la ría.",
		final = "Enteras y sin agujeros. Tienes buen ojo.",
	},

	-- Encargos diarios del tablón de Juncobruma -------------------------------------------------------------------------
	{
		id = "cen_d1", nombre = "Caimanes en la calzada", zona = "Marismas de Cenagal",
		da = "tablon:juncobruma", recibe = "tablon:juncobruma", nivel = 20, nivelRec = 21, previa = "cen2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Caiman de Ria", n = 8, texto = "Caimanes de ría" } },
		recompensa = { exp = 3500, oro = 80 },
		intro = "SE PAGA. Ocho caimanes menos en la orilla de la calzada. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: ocho caimanes en la orilla de la ría.",
		final = "Ruy dejó una bolsa clavada con un cuchillo: «Por la calzada».",
	},
	{
		id = "cen_d2", nombre = "Turba para Vigilia", zona = "Marismas de Cenagal",
		da = "tablon:juncobruma", recibe = "tablon:juncobruma", nivel = 22, nivelRec = 22, previa = "cen3", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "pan_turba", n = 6, texto = "Panes de turba de las Turberas" } },
		recompensa = { exp = 3500, oro = 80 },
		intro = "SE PAGA. Seis panes de turba de las Turberas para la barca de Vigilia. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "Los panes de turba están apilados por las Turberas, lejos de los fosos.",
		final = "Ivo dejó monedas y una nota: «Esta sí arde».",
	},
	{
		id = "cen_d3", nombre = "Penitentes en el bosque", zona = "Marismas de Cenagal",
		da = "tablon:juncobruma", recibe = "tablon:juncobruma", nivel = 27, nivelRec = 27, previa = "cen9", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Penitente Silente", n = 6, texto = "Penitentes silentes" } },
		recompensa = { exp = 4500, oro = 120 },
		intro = "SE PAGA. Los penitentes vuelven al campanario cada noche. Seis menos. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: seis penitentes en el Bosque Ahogado.",
		final = "La hermana Aldonza dejó la paga y una vela encendida.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E24, "Misiones: Marismas de Cenagal (nivel 24)" }, { E28, "Misiones: Marismas de Cenagal (nivel 28)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
