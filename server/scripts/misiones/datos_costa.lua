-- Misiones de la Costa de las Campanas (región 4, nivel 30-40, al oeste de las Marismas). Plano aprobado: vault
-- OT-MMO/mapas/costa-campanas/plano.md §7. 65 % de las 549 500 del tramo = 357 000: cadena «Las nueve cadencias» (12,
-- 190 000), 15 secundarias (133 000, con «La última guardia de La Gaviota Parda» como la memorable) y 4 encargos diarios
-- del atril de Salmuera (34 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade costa/plano.lua (generado por construir_costa.mts); las campanas de boya cuentan desde
-- costa/niebla.lua (Misiones.recogerExterno). Áreas de «llegar»: CostaPlano.areas, leídas en tiempo de juego.
-- Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado). Equipo a elegir: nivel 34
-- y 38 («El Capitán Neral»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_COSTA → otmmo_equipo.
-- Pistas narrativas (§8): un faro verdadero tiene cadencia; las luces falsas imitan a Vigilia; la ceniza repite lo
-- último que se leyó; hubo nueve faros y sus demoras convergen en el cabo de Vigilia. Nunca: Pozo, memoria, Cónclave, Edric.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = CostaPlano and CostaPlano.npc and CostaPlano.npc.Celia
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = CostaPlano and CostaPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = CostaPlano and CostaPlano[nombre]
		if k == 4 then return r or 3 end
		return p and p[k] or 0
	end })
end
local function campana(i)
	return setmetatable({}, { __index = function(_, k)
		local c = CostaPlano and CostaPlano.campanas and CostaPlano.campanas[i]
		if k == 4 then return 2 end
		return c and c[k] or 0
	end })
end
local function marca(storage, texto)
	return function(player)
		player:setStorageValue(storage, 1)
		if texto then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto) end
	end
end
local ST_BARCO, ST_PUENTE, ST_BADAJO = 47240, 47241, 47242

local E34 = {
	tela = { cabeza = { 3574, "turbante del salinero" }, cuerpo = { 10439, "túnica de la Casa de las Cartas" } },
	cuero = { cabeza = { 11689, "casco de la Cornisa" }, cuerpo = { 8041, "chaquetón del raquero" }, piernas = { 9014, "calzas de las dunas" } },
	placas = { cabeza = { 3369, "yelmo de la Escollera" }, cuerpo = { 3386, "cota de escamas de serpiente" } },
	arma = { [4] = { 3295, "espada de la Lengua de Sal" }, [3] = { 3349, "ballesta de los raqueros" }, [2] = { 3067, "vara de la niebla" }, [1] = { 3071, "varita del farol" } },
}
local E38 = {
	tela = { cabeza = { 9103, "sombrero del Archivero" }, cuerpo = { 10438, "manto de las nueve cadencias" } },
	cuero = { cuerpo = { 10384, "coraza de la Rompiente" } },
	placas = { cabeza = { 3391, "yelmo del Bastión" }, cuerpo = { 8050, "peto del Campanario" } },
	arma = { [4] = { 7402, "mandoble de Neral" }, [3] = { 8027, "arco de la Liga" }, [2] = { 8084, "vara de la Rompiente" }, [1] = { 8092, "varita de la cadencia" } },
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
local Z = "Costa de las Campanas"
local CADENA = "Las nueve cadencias"

local LISTA = {
	-- Cadena principal «Las nueve cadencias» ---------------------------------------------------------------------------
	{
		id = "cos1", nombre = "La campana gemela", zona = Z, cadena = CADENA,
		da = "Anselmo", recibe = "Jacinta", nivel = 30, nivelRec = 30, previa = "cen11", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("salmuera"), texto = "Llega a Salmuera por la Senda del Salinero" } },
		recompensa = { exp = 6000, oro = 60 },
		intro = "El diario de la abadesa dice que «la campana gemela se fundió para la costa». Al oeste de Juncobruma, por la Senda del Salinero, está Salmuera. Dicen que allí una campana suena bajo el mar. Ve y pregunta por Jacinta, la campanera.",
		progreso = "La Senda del Salinero sale de la pasarela oeste de Juncobruma y sigue la costa hasta Salmuera. Jacinta toca la campana desde lo alto del campanario.",
		final = "¿Te manda el farero de Vigilia? Entonces sabe lo que yo sé: que esa campana no calla.",
	},
	{
		id = "cos2", nombre = "Sal para Vigilia", zona = Z, cadena = CADENA,
		da = "Jacinta", recibe = "Baltasar", nivel = 30, nivelRec = 30, previa = "cos1",
		objetivos = {
			{ tipo = "matar", monstruo = "Cangrejo Rojo", n = 10, texto = "Cangrejos rojos en las eras" },
			{ tipo = "matar", monstruo = "Tortuga Espinosa", n = 6, texto = "Tortugas espinosas" },
		},
		recompensa = { exp = 12000, oro = 120 },
		intro = "Antes de hablar de campanas, ayuda al pueblo: los cangrejos y las tortugas no dejan trabajar las eras, y sin sal la Liga no carga los barcos. Diez cangrejos y seis tortugas. Luego, a Baltasar, el salinero.",
		progreso = "Las eras de sal están al sur del pueblo, alrededor de la caseta del salinero.",
		final = "Somos salineros, no raqueros. Que lo sepan en Vigilia. Nuño, el de la Liga, ya te lleva en su barco cuando quieras.",
		alCompletar = marca(ST_BARCO, "Nuño, el barquero de la Liga del Puerto, ya te lleva a Vigilia y te trae de vuelta."),
	},
	{
		id = "cos3", nombre = "La campana que toca sola", zona = Z, cadena = CADENA,
		da = "Baltasar", recibe = "Celia", nivel = 31, nivelRec = 31, previa = "cos2",
		objetivos = { { tipo = "llegar", area = area("campanario"), texto = "Sube al mirador del campanario (rampa en la torre)" } },
		recompensa = { exp = 8000, oro = 80 },
		intro = "Jacinta quiere enseñarte algo desde el campanario. Sube al mirador y mira el cabo. Después baja a la posada: Celia tiene cama para ti, y quiere conocerte.",
		progreso = "El campanario está al norte de la lonja; la rampa sube al mirador. La posada La Campana Rota, al noroeste del pueblo.",
		final = "Así que Jacinta te habló de la cadencia. Tres y uno. Mi marido la contaba en voz alta cuando volvía de noche. Si te quedas, la posada puede ser tu hogar.",
	},
	{
		id = "cos4", nombre = "Luces en el acantilado", zona = Z, cadena = CADENA,
		da = "Celia", recibe = "Baltasar", nivel = 32, nivelRec = 32, previa = "cos3",
		objetivos = {
			{ tipo = "recoger", objeto = "farol", n = 3, texto = "Faroles falsos apagados en los Altos del Raque" },
			{ tipo = "matar", monstruo = "Farolero Raquero", n = 6, texto = "Faroleros raqueros" },
		},
		recompensa = { exp = 18000, oro = 150, elegir = porClase(E34, 1, "cabeza", "piernas") },
		intro = "De noche hay luces en los Altos del Raque que no son estrellas. Apaga tres faroles y espanta a los faroleros. Luego cuéntaselo a Baltasar.",
		progreso = "Los Altos del Raque son la meseta al sur del Camino de la Playa; se sube por la rampa de la Playa o por la de las Rocas.",
		final = "Faroles con la cadencia de Vigilia... Los barcos creen que llegan a puerto. Esos naufragios no eran mala suerte.",
	},
	{
		id = "cos5", nombre = "Los raqueros de la Playa", zona = Z, cadena = CADENA,
		da = "Baltasar", recibe = "Amaro", nivel = 33, nivelRec = 33, previa = "cos4",
		objetivos = {
			{ tipo = "matar", monstruo = "Raquero", n = 10, texto = "Raqueros" },
			{ tipo = "matar", monstruo = "Raquero de Garfio", n = 6, texto = "Raqueros de garfio" },
			{ tipo = "botin", monstruo = "Raquero", n = 4, prob = 50, texto = "Cuadernos de raque" },
		},
		recompensa = { exp = 16000, oro = 140 },
		intro = "Los raqueros acampan en la Playa de los Naufragios. Diez y seis de garfio, y tráeme sus cuadernos: apuntan lo que venden. Mejor llévaselos a Amaro, en la Casa de las Cartas: él lee lo que yo no.",
		progreso = "La Playa de los Naufragios está al oeste del pueblo, por el Camino de la Playa.",
		final = "Madera, sal... y «cartas viejas, pagadas en plata con nueve rayos». Esto lo compra el Hollín: los Contrabandistas del Hollín.",
	},
	{
		id = "cos6", nombre = "Una carta de nadie", zona = Z, cadena = CADENA,
		da = "Amaro", recibe = "Amaro", nivel = 34, nivelRec = 34, previa = "cos5",
		objetivos = {
			{ tipo = "llegar", area = area("campamento"), texto = "Llega al Campamento de la Gruta de los Náufragos (piso 2)" },
			{ tipo = "recoger", objeto = "tubo_cartas", n = 3, texto = "Tubos de cartas" },
		},
		recompensa = { exp = 18000, oro = 150 },
		intro = "Hace dos generaciones los supervivientes de un naufragio vivieron en la Gruta de los Náufragos. Llevaban cartas. Baja al Campamento y tráeme lo que quede en sus tubos.",
		progreso = "La boca de la Gruta es una grieta en la arena de la Playa, al pie de los Altos. El Campamento está en el segundo piso.",
		final = "Un portulano con tres luces en una costa que nadie reconoce. Una se llama Vigilia. Y junto a cada luz, una marca de ritmo.",
	},
	{
		id = "cos7", nombre = "El que leía en voz alta", zona = Z, cadena = CADENA,
		da = "Amaro", recibe = "Amaro", nivel = 35, nivelRec = 35, previa = "cos6",
		objetivos = {
			{ tipo = "llegar", area = area("bolsa"), texto = "Baja a la Bolsa de Aire, en el fondo de la Gruta" },
			{ tipo = "matar", monstruo = "Eco de Ceniza", n = 8, texto = "Ecos de ceniza" },
		},
		recompensa = { exp = 20000, oro = 160 },
		intro = "Los náufragos hablan de una poza gris en el fondo de la Gruta donde se oye leer a alguien. Baja, escucha, y acaba con los ecos.",
		progreso = "La Bolsa de Aire es el cuarto piso de la Gruta. No hay luz.",
		final = "«…tres y uno, Vigilia… dos largos… uno y tres…» Las luces tenían nombre y ritmo. Y la ceniza repite lo último que se leyó.",
	},
	{
		id = "cos8", nombre = "Plata con nueve rayos", zona = Z, cadena = CADENA,
		da = "Amaro", recibe = "Jacinta", nivel = 36, nivelRec = 36, previa = "cos7",
		objetivos = {
			{ tipo = "matar", monstruo = "Silvestre Tiznado", n = 1, texto = "Silvestre Tiznado, en el Almacén de la Cala Negra", donde = punto("silvestre") },
			{ tipo = "botin", monstruo = "Silvestre Tiznado", n = 1, prob = 100, texto = "Copia de una carta" },
		},
		recompensa = {
			exp = 20000, oro = 180,
			elegir = { [1] = { con(E34.arma[1], 1), con(E34.tela.cuerpo, 1) }, [2] = { con(E34.arma[2], 1), con(E34.tela.cuerpo, 1) },
				[3] = { con(E34.arma[3], 1), con(E34.cuero.cuerpo, 1) }, [4] = { con(E34.arma[4], 1), con(E34.placas.cuerpo, 1) } },
		},
		intro = "El Hollín tiene un agente en la Cala Negra: Silvestre Tiznado. Compra lo que los raqueros sacan del mar. Quítale lo que compró y llévaselo a Jacinta.",
		progreso = "El Almacén de la Cala Negra está al sur de la Playa, junto a la ensenada. Silvestre vuelve cada diez minutos.",
		final = "Una copia. El original sigue con el Capitán Neral, en el Bastión. Espera mejor precio de «alguien que paga desde el otro lado del mar».",
	},
	{
		id = "cos9", nombre = "Campanas en la niebla", zona = Z, cadena = CADENA,
		da = "Jacinta", recibe = "Jacinta", nivel = 37, nivelRec = 37, previa = "cos8",
		objetivos = {
			{ tipo = "llegar", area = area("rocas"), texto = "Llega a las Rocas de la Campana" },
			{ tipo = "matar", monstruo = "Serpiente Marina Joven", n = 6, texto = "Serpientes marinas jóvenes" },
			{ tipo = "recoger", objeto = "campana_boya", n = 3, texto = "Toca las tres campanas de boya", donde = campana(1) },
		},
		recompensa = { exp = 16000, oro = 140 },
		intro = "En las Rocas la niebla se queda, y lo que vive en ella se deshace donde suena una campana. Toca las tres boyas y aparta a las serpientes de la orilla.",
		progreso = "Las Rocas de la Campana están al sur, pasados los Altos. Las boyas están en la orilla de la ensenada y en la punta sur.",
		final = "¿Lo oíste? La campana del Bastión se fundió con el mismo bronce que una campana de la ciénaga. Gemelas.",
	},
	{
		id = "cos10", nombre = "Lo que la Liga no pagó", zona = Z, cadena = CADENA,
		da = "Jacinta", recibe = "Nuno", nivel = 38, nivelRec = 38, previa = "cos9",
		objetivos = {
			{ tipo = "hablar", npc = "Celia", texto = "Pregunta a Celia por el capitán de los raqueros" },
			{ tipo = "botin", monstruo = "Contramaestre Raquero", n = 1, prob = 40, texto = "La patente de capitán de Neral" },
		},
		recompensa = { exp = 14000, oro = 120 },
		intro = "Si vas a entrar en el Bastión, tienes que saber quién es Neral. Celia lo conoció. Y los contramaestres de la Playa llevan su patente: enséñasela a Nuño.",
		progreso = "Los contramaestres mandan los campamentos de la Playa de los Naufragios.",
		final = "...Esa es su patente. Era capitán de la Liga. Encalló en las Rocas hace doce años, y la Liga no pagó a las viudas. Yo lo sabía y callé. No toda culpa es suya.",
	},
	{
		id = "cos11", nombre = "El Capitán Neral", zona = Z, cadena = CADENA,
		da = "Nuno", recibe = "Amaro", nivel = 38, nivelRec = 38, previa = "cos10",
		objetivos = { { tipo = "matar", monstruo = "Capitan Neral", n = 1, texto = "El Capitán Neral, en el Bastión del Campanario Hundido (grupo de 4)", donde = punto("portal_bastion") } },
		recompensa = {
			exp = 24000, oro = 300,
			elegir = { [1] = { con(E38.arma[1], 1), con(E38.tela.cuerpo, 1) }, [2] = { con(E38.arma[2], 1), con(E38.tela.cuerpo, 1) },
				[3] = { con(E38.arma[3], 1), con(E38.cuero.cuerpo, 1) }, [4] = { con(E38.arma[4], 1), con(E38.placas.cuerpo, 1) } },
		},
		intro = "Al final de la Escollera, en lo que queda del Bastión, Neral guarda la carta. Reúne un grupo: él no pelea solo y su cámara tiene una brecha al mar. Una luz verdadera late; las suyas solo brillan.",
		progreso = "La Escollera sale de las Rocas de la Campana hacia el farallón del Bastión, en la ensenada. Grupo de 2 a 4.",
		final = "La Carta de las Nueve Cadencias... Llévasela a Anselmo. Si alguien sabe leer un faro, es él.",
	},
	{
		id = "cos12", nombre = "Nueve cadencias", zona = Z, cadena = CADENA,
		da = "Amaro", recibe = "Anselmo", nivel = 39, nivelRec = 39, previa = "cos11",
		objetivos = { { tipo = "hablar", npc = "Anselmo", texto = "Lleva la Carta de las Nueve Cadencias al Último Faro" } },
		recompensa = { exp = 18000, oro = 200 },
		intro = "Nueve fuegos, cada uno con su voz, y todas las demoras al mismo cabo. Llévale la carta a Anselmo.",
		progreso = "Anselmo vive en el Último Faro, en el cabo este de Vigilia. El barco de Nuño te deja en el puerto.",
		final = "Tres y uno: es mi faro. Y estas demoras... las nueve apuntan aquí, al cabo de Vigilia. Los ocho fuegos no eran un cuento. Y las lentes, dice al margen, se tallaban «en un páramo donde el suelo es vidrio».",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "coss1", nombre = "La última guardia de La Gaviota Parda", zona = Z,
		da = "Celia", recibe = "Celia", nivel = 31, nivelRec = 31, previa = "cos3",
		objetivos = {
			{ tipo = "llegar", area = area("gaviota_parda"), texto = "Llega al pecio de La Gaviota Parda" },
			{ tipo = "recoger", objeto = "cuaderno", n = 1, texto = "El cuaderno de bitácora" },
			{ tipo = "recoger", objeto = "badajo", n = 1, texto = "El badajo de su campana" },
		},
		recompensa = { exp = 14000, oro = 100, elegir = { [1] = { con(E34.tela.cuerpo, 1) }, [2] = { con(E34.tela.cuerpo, 1) }, [3] = { con(E34.cuero.cuerpo, 1) }, [4] = { con(E34.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_BADAJO),
		intro = "La Gaviota Parda era el barco de mi marido. Está en el Cementerio de Barcos de la Playa. La campana de la puerta es la suya; el badajo se quedó allí. Y su cuaderno. ¿Me los traes?",
		progreso = "El pecio de La Gaviota Parda tiene un cartel con su nombre, en la Playa de los Naufragios.",
		final = "«Tres y uno por estribor. Vigilia. Viramos.» ...Él vio la luz y viró hacia ella. No era el faro. (Celia cuelga el badajo bajo la campana rajada y enciende una vela.)",
	},
	{
		id = "coss2", nombre = "Percebes de la rompiente", zona = Z,
		da = "Celia", recibe = "Celia", nivel = 31, nivelRec = 31, previa = "cos2",
		objetivos = { { tipo = "recoger", objeto = "percebe", n = 8, texto = "Percebes de las rocas batidas" } },
		recompensa = { exp = 6000, oro = 60 },
		intro = "Percebes para el caldo de la casa. Están en las rocas que bate el mar, en la Playa y en las Rocas. Ocho.",
		progreso = "Busca las rocas con percebes junto al agua.",
		final = "Esta noche hay caldo de percebes. Siéntate cuando quieras.",
	},
	{
		id = "coss3", nombre = "Sal gruesa", zona = Z,
		da = "Baltasar", recibe = "Baltasar", nivel = 30, nivelRec = 30, previa = "cos1",
		objetivos = { { tipo = "recoger", objeto = "pan_sal", n = 8, texto = "Panes de sal de las eras" } },
		recompensa = { exp = 6000, oro = 60 },
		intro = "Ocho panes de sal de las eras. Rasca, no arranques.",
		progreso = "Las eras están al sur del pueblo.",
		final = "Buena sal. Gruesa, como la quiere la Liga.",
	},
	{
		id = "coss4", nombre = "Cangrejos en las eras", zona = Z,
		da = "Baltasar", recibe = "Baltasar", nivel = 31, nivelRec = 31, previa = "cos2",
		objetivos = { { tipo = "matar", monstruo = "Cangrejo Rojo", n = 12, texto = "Cangrejos rojos" } },
		recompensa = { exp = 7000, oro = 70 },
		intro = "Los cangrejos vuelven a las eras en cuanto me doy la vuelta. Doce menos.",
		progreso = "Los cangrejos rojos andan por las eras y la orilla de las salinas.",
		final = "Así da gusto trabajar.",
	},
	{
		id = "coss5", nombre = "Plumas para flechas", zona = Z,
		da = "Tadeo", recibe = "Tadeo", nivel = 32, nivelRec = 32, previa = "cos2",
		objetivos = { { tipo = "botin", monstruo = "Cuervo de los Riscos", n = 6, prob = 50, texto = "Plumas de cuervo de los riscos" } },
		recompensa = { exp = 7000, oro = 70 },
		intro = "Los cuervos de la Cornisa tienen plumas duras como clavos. Seis, para emplumar virotes.",
		progreso = "La Cornisa de las Gaviotas es la meseta del noroeste; se sube desde el Camino de la Playa.",
		final = "Con esto, virotes para toda la Liga.",
	},
	{
		id = "coss6", nombre = "Madera de pecio", zona = Z,
		da = "Tadeo", recibe = "Tadeo", nivel = 34, nivelRec = 34, previa = "cos4",
		objetivos = { { tipo = "recoger", objeto = "madera_pecio", n = 8, texto = "Tablones del Cementerio de Barcos" } },
		recompensa = { exp = 8000, oro = 80 },
		intro = "El derecho de raque, del lado legal: lo que el mar deja en la Playa es de quien lo recoge. Ocho tablones del Cementerio de Barcos.",
		progreso = "El Cementerio de Barcos está en la orilla de la Playa de los Naufragios.",
		final = "Seca y salada. La mejor madera para un casco.",
	},
	{
		id = "coss7", nombre = "Escamas para el calafate", zona = Z,
		da = "Tadeo", recibe = "Tadeo", nivel = 37, nivelRec = 37, previa = "cos8",
		objetivos = { { tipo = "botin", monstruo = "Serpiente Marina Joven", n = 5, prob = 45, texto = "Escamas de serpiente marina" } },
		recompensa = { exp = 10000, oro = 100 },
		intro = "Con escamas de serpiente se calafatea mejor que con brea. Cinco, de las de las Rocas.",
		progreso = "Las serpientes marinas jóvenes salen a la orilla de las Rocas de la Campana.",
		final = "Esto aguanta lo que no aguanta la brea.",
	},
	{
		id = "coss8", nombre = "La Atalaya Rota", zona = Z,
		da = "Amaro", recibe = "Amaro", nivel = 33, nivelRec = 33, previa = "cos5",
		objetivos = {
			{ tipo = "llegar", area = area("atalaya"), texto = "Sube a lo alto de la Atalaya Rota" },
			{ tipo = "matar", monstruo = "Gargola de la Atalaya", n = 6, texto = "Gárgolas de la atalaya" },
			{ tipo = "recoger", objeto = "rosa_bronce", n = 1, texto = "La rosa de bronce de la torre" },
		},
		recompensa = { exp = 10000, oro = 100 },
		intro = "En la Cornisa queda una atalaya del viejo reino, con una rosa de los vientos de bronce clavada arriba. Las gárgolas no dejan subir. Tráemela.",
		progreso = "La Atalaya Rota está en la Cornisa de las Gaviotas; dentro, una rampa sube a lo alto.",
		final = "Nueve puntas. Una dorada. Como el medallón de la cripta, como la lámina de la ciénaga.",
	},
	{
		id = "coss9", nombre = "Medir la costa", zona = Z,
		da = "Amaro", recibe = "Amaro", nivel = 32, nivelRec = 32, previa = "cos2",
		objetivos = {
			{ tipo = "llegar", area = area("marca_lengua"), texto = "La Lengua de Sal (Cruz de los Ahogados)" },
			{ tipo = "llegar", area = area("marca_atalaya"), texto = "La Atalaya Rota" },
			{ tipo = "llegar", area = area("marca_cementerio"), texto = "El Cementerio de Barcos" },
			{ tipo = "llegar", area = area("marca_gruta"), texto = "La boca de la Gruta de los Náufragos" },
			{ tipo = "llegar", area = area("marca_escollera"), texto = "La Escollera" },
		},
		recompensa = { exp = 8000, oro = 80 },
		intro = "Una carta nueva de esta costa empieza por cinco marcas. Ve a cada una y vuelve: yo pongo el rumbo y la demora.",
		progreso = "Las cinco marcas: la Cruz de los Ahogados (este), la Atalaya (Cornisa), el Cementerio de Barcos y la boca de la Gruta (Playa) y la Escollera (Rocas).",
		final = "Cinco marcas, cinco demoras. Ya es más carta que la que tenía la corona.",
	},
	{
		id = "coss10", nombre = "Veneno de guiverno", zona = Z,
		da = "Remedios", recibe = "Remedios", nivel = 33, nivelRec = 33, previa = "cos2",
		objetivos = {
			{ tipo = "matar", monstruo = "Guiverno de los Riscos", n = 8, texto = "Guivernos de los riscos" },
			{ tipo = "botin", monstruo = "Guiverno de los Riscos", n = 4, prob = 50, texto = "Glándulas de veneno" },
		},
		recompensa = { exp = 10000, oro = 100 },
		intro = "Para el antídoto mayor necesito glándulas de guiverno. Cuatro. Los guivernos anidan en la cresta de la Cornisa.",
		progreso = "Los guivernos de los riscos vuelan por el borde norte de la Cornisa y de los Altos.",
		final = "Con esto, antídoto para toda la temporada.",
	},
	{
		id = "coss11", nombre = "Algas de roca", zona = Z,
		da = "Remedios", recibe = "Remedios", nivel = 31, nivelRec = 31, previa = "cos2",
		objetivos = { { tipo = "recoger", objeto = "alga", n = 8, texto = "Algas de roca" } },
		recompensa = { exp = 6000, oro = 60 },
		intro = "Ocho manojos de algas de roca, de las que crecen junto al agua. Para el ungüento de sal.",
		progreso = "Las algas crecen junto al agua, en la Playa, las Rocas y las eras.",
		final = "Verdes y frescas. El ungüento saldrá bueno.",
	},
	{
		id = "coss12", nombre = "Los que el mar devuelve", zona = Z,
		da = "Jacinta", recibe = "Jacinta", nivel = 37, nivelRec = 37, previa = "cos9",
		objetivos = {
			{ tipo = "matar", monstruo = "Amortajado", n = 8, texto = "Amortajados" },
			{ tipo = "recoger", objeto = "campana_sur", n = 1, texto = "Toca la campana de boya del sur", donde = campana(3) },
		},
		recompensa = { exp = 10000, oro = 100 },
		intro = "El mar devuelve lo que nadie lloró. Los amortajados salen a la orilla de las Rocas y a la Gruta. Ocho menos, y toca la boya del sur por ellos.",
		progreso = "Los amortajados andan por las Rocas de la Campana y los pisos hondos de la Gruta. La boya del sur está en la punta.",
		final = "Que descansen. Alguien tenía que tocar por ellos.",
	},
	{
		id = "coss13", nombre = "La Vieja Pinza", zona = Z,
		da = "Tadeo", recibe = "Tadeo", nivel = 37, nivelRec = 37, previa = "cos6",
		objetivos = { { tipo = "matar", monstruo = "Vieja Pinza", n = 1, texto = "La Vieja Pinza, en el Cementerio de Barcos", donde = punto("vieja_pinza") } },
		recompensa = { exp = 12000, oro = 150, elegir = { [1] = { con(E34.arma[1], 1) }, [2] = { con(E34.arma[2], 1) }, [3] = { con(E34.arma[3], 1) }, [4] = { con(E34.arma[4], 1) } } },
		intro = "Hay un cangrejo en el Cementerio de Barcos del tamaño de un bote. Cuando se encoge para embestir, cortadle la carga una y otra vez hasta que se dé la vuelta.",
		progreso = "La Vieja Pinza sale entre los cascos del Cementerio de Barcos cada tres cuartos de hora.",
		final = "¿Muerta? Con su caparazón hago un escudo que no lo rompe ni Neral.",
	},
	{
		id = "coss14", nombre = "Los del Hollín", zona = Z,
		da = "Nuno", recibe = "Nuno", nivel = 35, nivelRec = 35, previa = "cos5",
		objetivos = { { tipo = "matar", monstruo = "Corredor del Hollin", n = 8, texto = "Corredores del Hollín" } },
		recompensa = { exp = 9000, oro = 90 },
		intro = "La Liga quiere fuera a los del Hollín. No por justicia: por competencia. Ocho corredores menos en la Cala Negra.",
		progreso = "Los corredores guardan el Almacén de la Cala Negra, al sur de la Playa.",
		final = "La Liga te lo agradece. A su manera: con monedas.",
	},
	{
		id = "coss15", nombre = "El Puente de los Raqueros", zona = Z,
		da = "Tadeo", recibe = "Tadeo", nivel = 36, nivelRec = 36, previa = "cos6",
		objetivos = {
			{ tipo = "recoger", objeto = "cabo", n = 6, texto = "Cabos de cáñamo de la Playa" },
			{ tipo = "recoger", objeto = "madera_pecio", n = 4, texto = "Tablones del Cementerio de Barcos" },
			{ tipo = "recoger", objeto = "puente_roto", n = 1, texto = "Repara el tramo roto del Puente de los Raqueros" },
		},
		recompensa = { exp = 10000, oro = 100 },
		alCompletar = marca(ST_PUENTE, "El tramo roto del Puente de los Raqueros ya aguanta tu peso: el camino costero al Brezal está abierto para ti."),
		intro = "El Puente de los Raqueros va por la costa, sobre el mar, hasta el Brezal. Tiene un tramo roto junto a la Playa. Seis cabos, cuatro tablones y manos: arréglalo.",
		progreso = "El tramo roto está al norte de la Playa de los Naufragios, donde el puente gira hacia la arena. Los tablones de reparar están en la arena, junto al giro.",
		final = "Largo, pero sin pisar las Marismas. Y ahora, solo pasa quien lo arregló.",
	},

	-- Encargos diarios del atril de Salmuera ----------------------------------------------------------------------------
	{
		id = "cos_d1", nombre = "Cangrejos en las salinas", zona = Z,
		da = "tablon:salmuera", recibe = "tablon:salmuera", nivel = 30, nivelRec = 30, previa = "cos2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Cangrejo Rojo", n = 10, texto = "Cangrejos rojos" } },
		recompensa = { exp = 7000, oro = 120 },
		intro = "SE PAGA. Diez cangrejos menos en las eras. Cobrar en este atril. (Un encargo por día.)",
		progreso = "El encargo sigue en el atril: diez cangrejos en las salinas.",
		final = "Baltasar dejó una bolsa con sal y monedas.",
	},
	{
		id = "cos_d2", nombre = "Sal para la Liga", zona = Z,
		da = "tablon:salmuera", recibe = "tablon:salmuera", nivel = 32, nivelRec = 32, previa = "cos2", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "pan_sal", n = 8, texto = "Panes de sal" } },
		recompensa = { exp = 7000, oro = 120 },
		intro = "SE PAGA. Ocho panes de sal para el barco de la Liga. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los panes de sal se rascan en las eras, al sur del pueblo.",
		final = "Nuño dejó la paga con el sello de la Liga.",
	},
	{
		id = "cos_d3", nombre = "Faroles apagados", zona = Z,
		da = "tablon:salmuera", recibe = "tablon:salmuera", nivel = 34, nivelRec = 34, previa = "cos4", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "farol", n = 4, texto = "Faroles falsos de los Altos" } },
		recompensa = { exp = 9000, oro = 150 },
		intro = "SE PAGA. Los raqueros vuelven a encender los faroles cada noche. Cuatro apagados. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los faroles están en los Altos del Raque.",
		final = "Celia dejó la paga y una nota: «Esta noche no encalla nadie».",
	},
	{
		id = "cos_d4", nombre = "Raqueros en la playa", zona = Z,
		da = "tablon:salmuera", recibe = "tablon:salmuera", nivel = 36, nivelRec = 36, previa = "cos5", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Raquero", n = 10, texto = "Raqueros" } },
		recompensa = { exp = 11000, oro = 180 },
		intro = "SE PAGA. Diez raqueros menos en la Playa de los Naufragios. Cobrar en este atril. (Un encargo por día.)",
		progreso = "El encargo sigue en el atril: diez raqueros en la Playa o en los Altos.",
		final = "La Liga del Puerto pagó sin regatear. Por una vez.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E34, "Misiones: Costa de las Campanas (nivel 34)" }, { E38, "Misiones: Costa de las Campanas (nivel 38)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
