-- Misiones de las Bóvedas de Micelio (región 7, nivel 60-70, isla exterior al este, solo en barco). Plano: vault
-- OT-MMO/mapas/region-7/plano.md §8. 65 % de las 1 989 500 del tramo = 1 293 000: cadena «El precio de un nombre» (12,
-- 660 000), 16 secundarias (490 000, con «El nombre de mi madre» como la memorable) y 5 encargos diarios del atril de
-- Candela Baja (143 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade micelio/plano.lua (generado por construir_micelio.mts); el Recargo cuenta desde
-- micelio/recargo.lua (Misiones.recogerExterno: «tasarse», «sobrevivir_tasado», «cobrador_tasado», «absolver»,
-- «fungo_tasado») y la placa del Faro de Levante desde faros/faros.lua («cadencia_levante»). Áreas: MicelioPlano.areas.
-- Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado). Equipo a elegir: nivel 62
-- y 68 («El Tasador»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_MICELIO → otmmo_equipo.
-- Candela Baja es una ciudad ORCA de NPC (no hay razas jugables): sin reacción por raza (§8.4).
-- Pistas narrativas (§9): el Tallador es Ilario Mensor, el Tasador, antiguo farero y tasador del Faro de Levante; la
-- memoria se puede vender (las páginas del Archivo); los cautivos de Hondahierro y del Hollín cavaron aquí; la línea «y no
-- volverá» es una cláusula añadida. Decisión del 25-oct: el Cónclave del Faro Muerto se nombra (T11) y el Pozo UNA sola
-- vez (en la página de Edric, T11); Edric aparece en su página sin cerrar el debate del sacrificio.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = MicelioPlano and MicelioPlano.npc and MicelioPlano.npc.Zula
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = MicelioPlano and MicelioPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = MicelioPlano and MicelioPlano[nombre]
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
local ST_PAGINA, ST_ZULA = 47270, 47271
local PAGARE = 22721

-- El cuaderno del farero de Levante (§9.2): tres hojas
local CUADERNO = {
	storage = 47320, item = 2821, nombre = "cuaderno del farero de Levante",
	descripcion = "Tres hojas con letra apretada. «Hoy el faro pidió más de lo que se le dio. Anoté la diferencia.» "
		.. "«Se hace una cuenta para que la deuda no sea de nadie.» «Si la lámpara se apaga, la cuenta sigue.» "
		.. "En la tapa, el sello del faro: una balanza dentro de una lámpara apagada.",
	aviso = "Guardas el cuaderno del farero de Levante.",
}
local function pista(p, clave, def)
	if Pistas then
		Pistas.LISTA[clave] = def
		Pistas.dar(p, clave)
	end
end

local E62 = {
	tela = { cuerpo = { 8040, "manto de esporas" } },
	cuero = { cuerpo = { 3404, "capa de cazador libre" } },
	placas = { cuerpo = { 8862, "coraza de chitina" }, cabeza = { 3408, "yelmo de hueso de Candela" } },
	arma = { [4] = { 16162, "maza micológica" }, [3] = { 7367, "lanza de hueso" }, [2] = { 47372, "vara de micelio" }, [1] = { 25760, "varita de candela" } },
}
local E68 = {
	tela = { cuerpo = { 8039, "túnica del Archivo" } },
	cuero = { cuerpo = { 8060, "jubón del Tasador" } },
	placas = { cuerpo = { 8061, "peto de hueso pálido" }, cabeza = { 3229, "yelmo del Fiel" }, piernas = { 3389, "grebas de chitina" } },
	arma = { [4] = { 7428, "quebrantahuesos" }, [3] = { 16164, "arco micológico" }, [2] = { 28717, "vara de la Archivera" }, [1] = { 12603, "varita del Recibo" } },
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
local Z = "Bóvedas de Micelio"
local CADENA = "El precio de un nombre"

local LISTA = {
	-- Cadena principal «El precio de un nombre» ------------------------------------------------------------------------
	{
		id = "mic1", nombre = "Rumbo al este", zona = Z, cadena = CADENA,
		da = "Hesper", recibe = "Narga", nivel = 60, nivelRec = 60, previa = "raiz12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("candela"), texto = "Cruza en La Perseverante desde el Muelle del Faro y llega a Candela Baja" } },
		recompensa = { exp = 40000, oro = 380 },
		intro = "La semilla llegó a Vigilia y el mar del este tiene luz por fin. Al otro lado hay una isla con setas que alumbran y un pueblo de gente que se soltó de unas cadenas. Sube a La Perseverante en el Muelle del Faro, junto al Último Faro, y pregunta por Narga.",
		progreso = "El poste de La Perseverante está en el Muelle del Faro, al este del islote del Último Faro (80 monedas). Al otro lado, el Fondeadero de Esporas y Candela Baja.",
		final = "Otra que cruza. Aquí no te vamos a vender nada, forastero: ya nos vendieron a nosotros. Siéntate y escucha.",
	},
	{
		id = "mic2", nombre = "Luz de candela", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Mogra", nivel = 60, nivelRec = 60, previa = "mic1",
		objetivos = {
			{ tipo = "recoger", objeto = "hongo_farol", n = 6, texto = "Hongos faroles del Bosque y la Llanura (córtalos, 2 s)" },
			{ tipo = "matar", monstruo = "Seta Ambulante", n = 14, texto = "Setas ambulantes" },
			{ tipo = "matar", monstruo = "Escarabajo Micobionte", n = 10, texto = "Escarabajos micobiontes" },
		},
		recompensa = { exp = 44000, oro = 400 },
		intro = "Sin candelas no vemos ni la cuchara. Mogra necesita hongos faroles, y las setas ambulantes y los escarabajos no dejan cortarlos. Seis hongos, y limpia el Fondeadero.",
		progreso = "Los hongos faroles alumbran en el Bosque de Setas Altas y en la Llanura del Moho. Setas y escarabajos, en el Fondeadero de Esporas.",
		final = "Buenos hongos. Mira cómo laten. El micelio recuerda, ¿sabes? Por eso hay que cortarlo con cuidado.",
	},
	{
		id = "mic3", nombre = "Los que cavan", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Hurk", nivel = 61, nivelRec = 61, previa = "mic2",
		objetivos = {
			{ tipo = "matar", monstruo = "Cobrador Menor", n = 12, texto = "Cobradores menores" },
			{ tipo = "recoger", objeto = "grillete", n = 5, texto = "Grilletes abiertos en el Fondeadero y la Llanura" },
		},
		recompensa = { exp = 48000, oro = 410 },
		intro = "Los cobradores menores siguen anotando nombres en la isla como si nada. Échalos y abre los grilletes que quedan tirados. Hurk los funde: el hierro de una cadena sirve para otra cosa.",
		progreso = "Los cobradores menores rondan el Fondeadero, la Llanura y la Cantera. Los grilletes, en el Fondeadero y la Llanura.",
		final = "Hierro de Hondahierro. Lo reconozco por el golpe. A los de Hondahierro y a los del Hollín nos trajeron aquí a cavar las Bóvedas.",
	},
	{
		id = "mic4", nombre = "El primer recibo", zona = Z, cadena = CADENA,
		da = "Hurk", recibe = "Narga", nivel = 62, nivelRec = 62, previa = "mic3",
		objetivos = {
			{ tipo = "recoger", objeto = "tasarse", n = 1, texto = "Tásate en una Seta Tasadora (úsala, 2 s)" },
			{ tipo = "recoger", objeto = "cobrador_tasado", n = 10, texto = "Cobradores, estando Tasado" },
		},
		recompensa = { exp = 50000, oro = 430, elegir = porClase(E62, 1, "cuerpo", "arma") },
		intro = "Quieres saber cómo funciona esta isla. Tásate en una seta: sacarás más de cada bicho y te dolerá más cada golpe. Y vendrán los Cobradores. Mata diez y trae lo que sueltan.",
		progreso = "Hay Setas Tasadoras en el Fondeadero (una de enseñanza junto al cartel), en la Llanura y en la Cantera. Los Cobradores vienen solos a quien está Tasado.",
		final = "Un Pagaré. Mira el sello: una balanza. Es la tasación, la misma que cobraban desde el otro lado del mar. Aquí se paga y se cobra todo.",
	},
	{
		id = "mic5", nombre = "Hongos que recuerdan", zona = Z, cadena = CADENA,
		da = "Mogra", recibe = "Mogra", nivel = 63, nivelRec = 63, previa = "mic4",
		objetivos = {
			{ tipo = "recoger", objeto = "muestra_micelio", n = 6, texto = "Muestras de micelio vivo de la Llanura y del primer piso de la Sima" },
			{ tipo = "matar", monstruo = "Fantasma de Moho", n = 12, texto = "Fantasmas de moho" },
		},
		recompensa = { exp = 52000, oro = 440 },
		intro = "Quiero saber qué guarda el micelio. Tráeme muestras de la Llanura y de la Boca Tibia, el primer piso de la Sima del Eco. Los fantasmas de moho te repetirán los golpes: no te quedes quieto.",
		progreso = "El micelio vivo asoma en la Llanura del Moho y en la Boca Tibia (Sima del Eco, piso 1). La boca de la Sima es una escalera de caracol en la Llanura.",
		final = "Escucha esta muestra. ¿Lo oyes? Una voz. El micelio guarda lo que muere cerca. Las Bóvedas son un archivo vivo.",
	},
	{
		id = "mic6", nombre = "Las manos que tallan", zona = Z, cadena = CADENA,
		da = "Olgar", recibe = "Narga", nivel = 64, nivelRec = 64, previa = "mic5",
		objetivos = {
			{ tipo = "llegar", area = area("cantera"), texto = "Llega a la Cantera de las Tallas" },
			{ tipo = "recoger", objeto = "molde_talla", n = 4, texto = "Copia cuatro moldes de talla (úsalos, 2 s)" },
			{ tipo = "matar", monstruo = "Escultor Sordo", n = 10, texto = "Escultores sordos" },
		},
		recompensa = { exp = 54000, oro = 450 },
		intro = "En la Cantera nos hacían tallar. Piedras con letras que no sabíamos leer. Ve, copia cuatro moldes y saca a los escultores sordos de ahí. Narga sabe leer.",
		progreso = "La Cantera de las Tallas está al este de Candela Baja, por el camino de la puerta este.",
		final = "«...y no volverá.» Aquí se tallaban esas líneas. Las mismas que llevan los juramentos falsos de la isla de la Raíz.",
	},
	{
		id = "mic7", nombre = "Cobro desde el otro lado del mar", zona = Z, cadena = CADENA,
		da = "Zula", recibe = "Narga", nivel = 65, nivelRec = 65, previa = "mic6",
		objetivos = {
			{ tipo = "recoger", objeto = "libro_cuentas", n = 3, texto = "Lee tres libros de cuentas de la Cantera" },
			{ tipo = "matar", monstruo = "Cobrador", n = 6, texto = "Cobradores (vienen a los Tasados)" },
		},
		recompensa = { exp = 56000, oro = 470, elegir = porClase(E62, 1, "cabeza", "arma") },
		intro = "Mi madre decía que los pagos de la mina iban al oeste. En la Cantera hay arcones con libros de cuentas. Lee tres. Y si los Cobradores te salen al paso, que no te encuentren con las manos vacías.",
		progreso = "Los arcones de cuentas están en la Cantera de las Tallas. Los Cobradores solo vienen a quien está Tasado.",
		final = "Pagos al oeste. Al Hollín, por lentes. A la Raíz, a un tal Fresno, por tablillas selladas. Y el sello, siempre el mismo: una lámpara apagada con una balanza dentro.",
	},
	{
		id = "mic8", nombre = "El cuaderno de Levante", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Tarka", nivel = 66, nivelRec = 66, previa = "mic7",
		objetivos = {
			{ tipo = "llegar", area = area("faro_levante"), texto = "Llega al Faro de Levante, en el cabo noroeste" },
			{ tipo = "recoger", objeto = "cuaderno_levante", n = 1, texto = "El cuaderno del farero (en la sala de la linterna)" },
			{ tipo = "recoger", objeto = "lampara_levante", n = 1, texto = "Mira la base de la lámpara apagada" },
		},
		recompensa = { exp = 58000, oro = 490 },
		alCompletar = function(player) pista(player, "cuaderno_levante", CUADERNO) end,
		intro = "Ese sello es un faro. Tarka dice que en el cabo noroeste hay uno apagado: el Faro de Levante. Sube por la senda del Bosque, busca el cuaderno del farero y mira la lámpara. Luego habla con Tarka.",
		progreso = "La Senda del Faro sale del Bosque de Setas Altas hacia el cabo noroeste.",
		final = "La balanza en la base de la lámpara. Es el sello. El farero de Levante tasaba el combustible del faro... El Tallador era el farero de Levante.",
	},
	{
		id = "mic9", nombre = "Una página que no es nuestra", zona = Z, cadena = CADENA,
		da = "Mogra", recibe = "Mogra", nivel = 67, nivelRec = 67, previa = "mic8",
		objetivos = {
			{ tipo = "recoger", objeto = "pagina_nombres", n = 3, texto = "Páginas de nombres de la Sima (pisos 3 a 5)" },
			{ tipo = "matar", monstruo = "Cuerpo Fructifero", n = 1, texto = "El Cuerpo Fructífero, en el Pozo de Nombres (piso 5)", donde = punto("cuerpo", 4) },
		},
		recompensa = { exp = 60000, oro = 500 },
		intro = "Las vetas de la Sima bajan todas a un pozo de nombres. Allí crece un hongo enorme que se los come. Baja, recoge las páginas que encuentres y acaba con el Cuerpo Fructífero.",
		progreso = "La Sala de los Susurros es el tercer piso de la Sima; el Lago Negro, el cuarto; el Pozo de Nombres, el quinto.",
		final = "Cada página es un recuerdo tasado y guardado. Esta... es de Grum, el de la forja. Y esta de una niña del Hollín. Narga tiene que ver esto.",
	},
	{
		id = "mic10", nombre = "La balanza vacía", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Narga", nivel = 68, nivelRec = 68, previa = "mic9",
		objetivos = {
			{ tipo = "matar", monstruo = "Hifa la Archivera", n = 1, texto = "Hifa la Archivera, en el Archivo de los Nombres (grupo de 4)", donde = punto("portal_archivo") },
			{ tipo = "matar", monstruo = "El Fiel de la Balanza", n = 1, texto = "El Fiel de la Balanza, en el Archivo de los Nombres" },
		},
		recompensa = { exp = 62000, oro = 520 },
		intro = "En el fondo del Cráter está la Puerta del Archivo. Nunca la abrimos. Entra con tu grupo, pasa a la Archivera y al Fiel, y dime qué guardan.",
		progreso = "La Puerta del Archivo está en el fondo del Cráter del Archivo, al nordeste. Entra con un grupo (buscador de grupo: Archivo de los Nombres).",
		final = "Una cuenta. Todo el Archivo es una cuenta: lo vendido se anota y se guarda. Y alguien la lleva.",
	},
	{
		id = "mic11", nombre = "El Tasador", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Narga", nivel = 69, nivelRec = 69, previa = "mic10",
		objetivos = { { tipo = "matar", monstruo = "El Tasador", n = 1, texto = "El Tasador, en la Cámara de la Tasación del Archivo (grupo de 4)", donde = punto("portal_archivo") } },
		recompensa = { exp = 90000, oro = 700, calidad = 1, elegir = porClase(E68, 1, "cuerpo", "arma") },
		intro = "El que lleva la cuenta está ahí abajo, en la Cámara de la Tasación. Ilario Mensor, el farero que tasaba. Ve con tu grupo. Y trae lo que lleve encima.",
		progreso = "La Cámara de la Tasación es el tercer piso del Archivo de los Nombres.",
		final = "«Yo solo tasé.» Eso dijo. Un funcionario. Trabajaba para el Cónclave del Faro Muerto, y el Cónclave sigue ahí. Y esta página... es la de Edric de Valdren. «El rey se ofreció; yo solo puse el precio. Lo que se paga va al Pozo.» Llévala a Vigilia.",
	},
	{
		id = "mic12", nombre = "Lo que se devuelve", zona = Z, cadena = CADENA,
		da = "Narga", recibe = "Anselmo", nivel = 70, nivelRec = 70, previa = "mic11",
		objetivos = {
			{ tipo = "hablar", npc = "Hesper", texto = "Lleva la página de Edric y el cuaderno a la capitana Hesper, en Hollín Alto" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Cuéntaselo a Anselmo, en el Último Faro" },
		},
		recompensa = { exp = 46000, oro = 520 },
		alCompletar = marca(ST_PAGINA, "Anselmo guarda la página de Edric junto a la linterna. En el puerto de Vigilia, el Portal 2 se enciende para ti: el continente espera."),
		intro = "La página de Edric no es nuestra. Llévala a Vigilia: a Hesper, que sabe quién cobra desde el otro lado del mar, y a vuestro farero.",
		progreso = "Hesper está en el despacho de la Liga de Hollín Alto. Anselmo, en el Último Faro de Vigilia.",
		final = "La ofrenda de Edric se puso en una cuenta... Se ofreció, y alguien le puso precio. Por eso nadie puede soltarlo de otra manera. Gracias por traerla.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "mics1", nombre = "El nombre de mi madre", zona = Z,
		da = "Zula", recibe = "Zula", nivel = 60, nivelRec = 60, previa = "mic2",
		objetivos = { { tipo = "recoger", objeto = "pagina_madre", n = 1, texto = "Recupera una página de nombres de la Boca Tibia (Sima del Eco, piso 1) y léela con Zula" } },
		recompensa = { exp = 40000, oro = 380, elegir = { [1] = { con(E62.tela.cuerpo, 1) }, [2] = { con(E62.tela.cuerpo, 1) }, [3] = { con(E62.cuero.cuerpo, 1) }, [4] = { con(E62.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_ZULA, "Zula recupera el nombre de su madre: Ruga. Lo clava en el Tablón de los Nombres."),
		intro = "Mi madre vendió su nombre para comer, cuando cavaba. Mogra dice que las páginas de la Boca Tibia son de los primeros cautivos. Tráeme una. Quiero leerla contigo.",
		progreso = "La Boca Tibia es el primer piso de la Sima del Eco. La boca está en la Llanura del Moho.",
		final = "(Zula pasa el dedo por la página.) «Ruga. Cavaba cantando.» Ruga. Se llamaba Ruga. Lo voy a clavar en el tablón ahora mismo.",
	},
	{
		id = "mics2", nombre = "Pagarés limpios", zona = Z, da = "Gresh", recibe = "Gresh", nivel = 61, nivelRec = 61, previa = "mic4",
		objetivos = {
			{ tipo = "traer", item = PAGARE, n = 10, texto = "Pagarés (se entregan)" },
			{ tipo = "recoger", objeto = "absolver", n = 1, texto = "Absuelve a un compañero Tasado (usa un Pagaré a su lado)" },
		},
		recompensa = { exp = 30000, oro = 400 },
		intro = "Diez Pagarés, y absuelve a alguien: usa un Pagaré junto a un compañero Tasado y la seta le perdona la mitad. Aquí nadie paga solo.",
		progreso = "Los Pagarés los sueltan los Cobradores a quien está Tasado. Para absolver, ponte al lado de un Tasado y usa un Pagaré.",
		final = "Diez deudas menos en la isla. Y una mano tendida. Eso vale más que el papel.",
	},
	{
		id = "mics3", nombre = "Tinte de candela", zona = Z, da = "Mogra", recibe = "Mogra", nivel = 61, nivelRec = 61, previa = "mic2",
		objetivos = { { tipo = "recoger", objeto = "seta_tinte", n = 8, texto = "Setas de tinte de la Llanura del Moho" } },
		recompensa = { exp = 28000, oro = 330 },
		intro = "Las setas de tinte de la Llanura dan un azul que no se va. Ocho.", progreso = "Las setas de tinte crecen en la Llanura del Moho, lejos del pueblo.",
		final = "Azul de candela. Con esto se tiñen las cuerdas de los Libres: para que nadie confunda una cuerda nuestra con una cadena.",
	},
	{
		id = "mics4", nombre = "Las que se soltaron", zona = Z, da = "Narga", recibe = "Narga", nivel = 62, nivelRec = 62, previa = "mic3",
		objetivos = { { tipo = "recoger", objeto = "cautivo", n = 3, texto = "Suelta a tres grupos de cautivos en la Cantera (grilletes, 2 s)" } },
		recompensa = { exp = 30000, oro = 360 },
		intro = "En el campamento de la Cantera quedan cautivos con los grilletes cerrados. Suéltalos. Tres grupos.", progreso = "El campamento de los cautivos está en la Cantera de las Tallas, al este.",
		final = "Tres grupos más de Libres. Ahora eres conocido de los Libres de Hondahierro. Aquí eso pesa más que el oro.",
	},
	{
		id = "mics5", nombre = "Fuego de hueso", zona = Z, da = "Hurk", recibe = "Hurk", nivel = 62, nivelRec = 62, previa = "mic3",
		objetivos = {
			{ tipo = "matar", monstruo = "Escarabajo Micobionte", n = 10, texto = "Escarabajos micobiontes" },
			{ tipo = "botin", monstruo = "Escarabajo Micobionte", n = 8, prob = 50, texto = "Chitinas de escarabajo" },
		},
		recompensa = { exp = 28000, oro = 340 },
		intro = "Sin hierro, la chitina es lo más duro que hay. Diez escarabajos y ocho chitinas.", progreso = "Los escarabajos micobiontes viven en el Fondeadero y en la Boca Tibia.",
		final = "Buena chitina. Con esto la forja suena distinta. Más suave. Más nuestra.",
	},
	{
		id = "mics6", nombre = "El camino de las candelas", zona = Z, da = "Tarka", recibe = "Tarka", nivel = 63, nivelRec = 63, previa = "mic1",
		objetivos = {
			{ tipo = "llegar", area = area("mojon_fondeadero"), texto = "El mojón del Fondeadero" },
			{ tipo = "llegar", area = area("mojon_llanura"), texto = "El mojón de la Llanura (junto a la boca de la Sima)" },
			{ tipo = "llegar", area = area("mojon_bosque"), texto = "El mojón del Bosque de Setas Altas" },
			{ tipo = "llegar", area = area("mojon_cantera"), texto = "El mojón de la Cantera" },
			{ tipo = "llegar", area = area("mojon_crater"), texto = "El mojón del Cráter" },
		},
		recompensa = { exp = 32000, oro = 360 },
		intro = "Estoy trazando la isla. Cinco mojones: el Fondeadero, la Llanura, el Bosque, la Cantera y el Cráter. Pásate por los cinco.", progreso = "Los cinco mojones: costa oeste, Llanura del sur, Bosque del norte, Cantera del este y la boca suroeste del Cráter.",
		final = "Cinco mojones. Ya tengo la isla entera en el papel. La primera carta de las Bóvedas.",
	},
	{
		id = "mics7", nombre = "Ojos que repiten", zona = Z, da = "Olgar", recibe = "Olgar", nivel = 64, nivelRec = 64, previa = "mic4",
		objetivos = { { tipo = "matar", monstruo = "Ojo de Eco", n = 12, texto = "Ojos de eco" } },
		recompensa = { exp = 30000, oro = 360 },
		intro = "Los ojos de eco te devuelven tus propios hechizos. Doce menos en el Bosque y en el Cráter.", progreso = "Los ojos de eco no se mueven: en el Bosque de Setas Altas, el Cráter y la Sima.",
		final = "Doce ojos menos. El Bosque se oye menos raro.",
	},
	{
		id = "mics8", nombre = "La seta de enseñanza", zona = Z, da = "Gresh", recibe = "Gresh", nivel = 64, nivelRec = 64, previa = "mic4",
		objetivos = {
			{ tipo = "recoger", objeto = "tasarse", n = 1, texto = "Tásate en una Seta Tasadora" },
			{ tipo = "recoger", objeto = "sobrevivir_tasado", n = 1, texto = "Aguanta cinco minutos Tasado sin caer" },
		},
		recompensa = { exp = 28000, oro = 340 },
		intro = "Tasarse es fácil. Aguantar la cuenta, no. Cinco minutos Tasado sin caer.", progreso = "La seta de enseñanza está en el Fondeadero, junto al cartel.",
		final = "Cinco minutos. Ahora sabes lo que cuesta. Y lo que da.",
	},
	{
		id = "mics9", nombre = "Hoja del Portulano", zona = Z, da = "Tarka", recibe = "Tarka", nivel = 65, nivelRec = 65, previa = "mic8",
		objetivos = { { tipo = "recoger", objeto = "cadencia_levante", n = 1, texto = "Apunta la cadencia del Faro de Levante (usa la placa, 2 s)" } },
		recompensa = { exp = 30000, oro = 360 },
		intro = "En la sala de la linterna del Faro de Levante hay una placa con la cadencia. Apúntala: dos, uno y uno. Es una hoja del portulano.", progreso = "La placa de cadencia está dentro de la ruina del Faro de Levante.",
		final = "Dos, uno y uno. La sexta hoja del portulano. Tilo se va a poner celoso.",
	},
	{
		id = "mics10", nombre = "Lo que no se talló", zona = Z, da = "Mogra", recibe = "Mogra", nivel = 65, nivelRec = 65, previa = "mic8",
		objetivos = { { tipo = "recoger", objeto = "molde_talla", n = 5, texto = "Copia cinco tallas de la Cantera para compararlas con el cuaderno" } },
		recompensa = { exp = 32000, oro = 370 },
		intro = "El cuaderno del farero habla de cuentas. Las tallas de la Cantera, de juramentos. Copia cinco: quiero ver si las escribió la misma mano.", progreso = "Los moldes de talla están por toda la Cantera de las Tallas.",
		final = "La misma mano. Las mismas letras torcidas. El farero tallaba las líneas que luego cobraba.",
	},
	{
		id = "mics11", nombre = "Hongos de la Sima", zona = Z, da = "Hurk", recibe = "Hurk", nivel = 66, nivelRec = 66, previa = "mic5",
		objetivos = { { tipo = "recoger", objeto = "hongo_sima", n = 6, texto = "Hongos de la Sala de los Susurros (Sima del Eco, piso 3)" } },
		recompensa = { exp = 30000, oro = 360 },
		intro = "Los hongos de la Sala de los Susurros dan un fuego que no humea. Seis.", progreso = "La Sala de los Susurros es el tercer piso de la Sima del Eco, con un campamento.",
		final = "Fuego sin humo. Así se forja sin que te vean desde fuera. Lo aprendimos en la mina.",
	},
	{
		id = "mics12", nombre = "Dos al plato", zona = Z, da = "Olgar", recibe = "Olgar", nivel = 66, nivelRec = 66, previa = "mic4",
		objetivos = { { tipo = "recoger", objeto = "fungo_tasado", n = 8, texto = "Fungosaurios, con un compañero Tasado a tu lado (≤ 15)" } },
		recompensa = { exp = 34000, oro = 380 },
		intro = "Uno se tasa y el otro le cubre. Ocho fungosaurios así, en el Bosque o en el Lago Negro.", progreso = "Los fungosaurios pisan fuerte en el Bosque de Setas Altas y en el Lago Negro (Sima, piso 4).",
		final = "Así se caza aquí: uno debe y el otro paga la mitad. Nadie solo.",
	},
	{
		id = "mics13", nombre = "Cobrador Mayor", zona = Z, da = "Narga", recibe = "Narga", nivel = 67, nivelRec = 67, previa = "mic7",
		objetivos = { { tipo = "matar", monstruo = "Cobrador Mayor", n = 1, texto = "El Cobrador Mayor, en el Cráter del Archivo", donde = punto("cobrador_mayor", 4) } },
		recompensa = { exp = 36000, oro = 450, elegir = porClase(E62, 1, "cuerpo", "arma") },
		intro = "Cada tres cuartos de hora, el Cobrador Mayor abre su libro en el Cráter y cobra a todos los Tasados de alrededor. Ciérraselo.", progreso = "El Cobrador Mayor aparece en el fondo del Cráter del Archivo. A quien no está Tasado no le cobra.",
		final = "Ese libro tenía mil nombres. Lo he quemado. Que vengan a cobrar ahora.",
	},
	{
		id = "mics14", nombre = "Lo que quedó de Fresno", zona = Z, da = "Narga", recibe = "Narga", nivel = 68, nivelRec = 68, previa = "mic7",
		objetivos = {
			{ tipo = "llegar", area = area("campo_cautivos"), texto = "Habla con los cautivos de la Cantera" },
			{ tipo = "recoger", objeto = "tablilla_raiz", n = 1, texto = "Lee la tablilla de Fresno en el campamento de los cautivos" },
		},
		recompensa = { exp = 30000, oro = 360 },
		intro = "Los libros de cuentas nombraban a un tal Fresno, de la isla de la Raíz. En el campamento de los cautivos hay una tablilla que vino de allí. Léela.", progreso = "El campamento de los cautivos está en la Cantera de las Tallas.",
		final = "«Para Fresno: la línea va al final, siempre al final.» El mismo sello. Fresno tallaba lo que le mandaban desde aquí.",
	},
	{
		id = "mics15", nombre = "Luz para la posada", zona = Z, da = "Zula", recibe = "Zula", nivel = 69, nivelRec = 69, previa = "mics1",
		objetivos = { { tipo = "recoger", objeto = "hongo_farol", n = 5, texto = "Cinco hongos faroles para las candelas de La Última Seta" } },
		recompensa = { exp = 26000, oro = 340 },
		intro = "La Última Seta se apaga. Cinco hongos faroles y le doy candelas nuevas.", progreso = "Los hongos faroles, en el Bosque de Setas Altas y la Llanura del Moho.",
		final = "Mira la puerta. La Última Seta vuelve a alumbrar. Mi madre se habría reído.",
	},
	{
		id = "mics16", nombre = "El otro lado del mar", zona = Z, da = "Narga", recibe = "Narga", nivel = 70, nivelRec = 70, previa = "mic11",
		objetivos = { { tipo = "hablar", npc = "Hesper", texto = "Escucha a Hesper: la carta del Hollín al Tasador" } },
		recompensa = { exp = 26000, oro = 340 },
		intro = "Hesper encontró una carta del Hollín para el Tasador. Ve a escucharla.", progreso = "Hesper está en el despacho de la Liga de Hollín Alto.",
		final = "«Lentes por nombres.» Eso decía la carta. Ya no queda nadie que la firme. Pero alguien la leerá.",
	},

	-- Encargos diarios del atril de Candela Baja --------------------------------------------------------------------
	{
		id = "mic_d1", nombre = "Pagarés para Gresh", zona = Z,
		da = "tablon:candela", recibe = "tablon:candela", nivel = 61, nivelRec = 61, previa = "mic4", repetible = "diaria",
		objetivos = { { tipo = "traer", item = PAGARE, n = 4, texto = "Pagarés (se entregan)" } },
		recompensa = { exp = 28600, oro = 380 },
		intro = "SE PIDE. Cuatro Pagarés para quemar. Cobrar en este atril. (Un encargo por día.)", progreso = "Los Pagarés los sueltan los Cobradores.",
		final = "La paga, y una nota de Gresh: «aquí no guardamos deudas».",
	},
	{
		id = "mic_d2", nombre = "La cuenta del día", zona = Z,
		da = "tablon:candela", recibe = "tablon:candela", nivel = 63, nivelRec = 63, previa = "mic4", repetible = "diaria",
		objetivos = {
			{ tipo = "recoger", objeto = "tasarse", n = 1, texto = "Tásate en una Seta Tasadora" },
			{ tipo = "recoger", objeto = "cobrador_tasado", n = 6, texto = "Cobradores, estando Tasado" },
		},
		recompensa = { exp = 28600, oro = 400 },
		intro = "SE PIDE. Tasarse y cerrar seis cuentas. Cobrar en este atril. (Un encargo por día.)", progreso = "Los Cobradores vienen a quien está Tasado, cerca de las Setas.",
		final = "La paga de la Guardia Libre.",
	},
	{
		id = "mic_d3", nombre = "Setas de la Llanura", zona = Z,
		da = "tablon:candela", recibe = "tablon:candela", nivel = 61, nivelRec = 61, previa = "mic2", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "seta_tinte", n = 8, texto = "Setas de tinte" } },
		recompensa = { exp = 28600, oro = 370 },
		intro = "SE PIDE. Ocho setas de tinte de la Llanura. Cobrar en este atril. (Un encargo por día.)", progreso = "Las setas de tinte crecen en la Llanura del Moho.",
		final = "Mogra dejó la paga y un frasco de azul.",
	},
	{
		id = "mic_d4", nombre = "Ojos cerrados", zona = Z,
		da = "tablon:candela", recibe = "tablon:candela", nivel = 66, nivelRec = 66, previa = "mic5", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Ojo de Eco", n = 14, texto = "Ojos de eco" } },
		recompensa = { exp = 28600, oro = 400 },
		intro = "SE PIDE. Catorce ojos de eco menos. Cobrar en este atril. (Un encargo por día.)", progreso = "En el Bosque de Setas Altas, el Cráter y la Sima.",
		final = "La paga, y una nota de Olgar: «que no te repitan».",
	},
	{
		id = "mic_d5", nombre = "La Cantera en silencio", zona = Z,
		da = "tablon:candela", recibe = "tablon:candela", nivel = 67, nivelRec = 67, previa = "mic6", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Escultor Sordo", n = 10, texto = "Escultores sordos" } },
		recompensa = { exp = 28600, oro = 410 },
		intro = "SE PIDE. Diez escultores sordos fuera de la Cantera. Cobrar en este atril. (Un encargo por día.)", progreso = "Los escultores sordos, en la Cantera y el Cráter.",
		final = "La paga de Narga: «que nadie más talle aquí».",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E62, "Misiones: Bóvedas de Micelio (nivel 62)" }, { E68, "Misiones: Bóvedas de Micelio (nivel 68)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
