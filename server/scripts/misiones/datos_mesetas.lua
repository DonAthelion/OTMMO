-- Misiones de las Mesetas del Viento Roto (región 8, nivel 70-80, costa continental al norte, por el Portal 2). Plano:
-- vault OT-MMO/mapas/region-8/plano.md §8. 65 % de las 2 669 500 del tramo = 1 735 000: cadena «Las piezas del faro
-- caído» (12, 885 000), 16 secundarias (660 000, con «La carta que no llegó» como la memorable) y 5 encargos diarios del
-- atril de Rocavento (190 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade mesetas/plano.lua (generado por construir_mesetas.mts); la regla cuenta desde
-- mesetas/tormenta.lua (Misiones.recogerExterno: «anclarse», «pararrayos_distintos», «chispas_tormenta»,
-- «ancla_compartida», «al_raso», «cargado_mata») y la placa del Faro del Viento Roto desde faros/faros.lua
-- («cadencia_viento_roto»). Áreas: MesetasPlano.areas. Hasta que se publique el mapa, la cadena no se ofrece
-- (disponibleSi = mapaPublicado). Equipo a elegir: nivel 72 y 78 («El Mariscal»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más):
-- scripts/generar-items.py, AJUSTES_MESETAS → otmmo_equipo.
-- Rocavento es una ciudad HUMANA (Guarnición de las Mesetas). Pistas (§9): el faro 7 lo derribó la Batería por orden
-- sellada de la Regencia de Ardamar, porque «pedía más luz de la que podía dar»; el Cónclave busca las piezas para volver a
-- encenderlo con sacrificio; Edric dio órdenes a la Guarnición. El Pozo NO se nombra aquí. Se abre el rumbo a Ardamar
-- (región 9, storage 47343) sin cerrar nada.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = MesetasPlano and MesetasPlano.npc and MesetasPlano.npc.Berta
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = MesetasPlano and MesetasPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = MesetasPlano and MesetasPlano[nombre]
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
local ST_CARTA, ST_ARDAMAR = 47340, 47343
local CHISPA, PLUMA, CUERNO = 22722, 40585, 24389

-- Pistas que se guardan (objetos de lectura, Pistas.dar)
local PIEZAS = {
	anillo = { storage = 47330, item = 2821, nombre = "Pieza del faro: el anillo de la lente",
		descripcion = "Un anillo de hierro del tamaño de una rueda de carro, fundido por un lado. Lo arrancaste del marco de la lente del Faro del Viento Roto.", aviso = "Guardas el anillo de la lente." },
	orden = { storage = 47331, item = 2821, nombre = "La orden sellada",
		descripcion = "«A la Guarnición de las Mesetas: el faro del cabo pide más luz de la que puede dar. Si se enciende otra vez, se llevará a los demás. Abatidlo. Por la Regencia de Ardamar.» Un sello de cera con una corona partida.", aviso = "Guardas la orden sellada de la Regencia." },
	campana = { storage = 47332, item = 2821, nombre = "Pieza del faro: la campana de cadencia",
		descripcion = "Una campana pequeña de bronce, rajada. Si la golpeas cinco veces seguidas, suena igual que sonaba el faro.", aviso = "Guardas la campana de cadencia." },
	corazon = { storage = 47333, item = 2821, nombre = "Pieza del faro: el corazón de la lente",
		descripcion = "Un cristal del tamaño de un puño que todavía late con una luz muy débil. Lorre lo guardaba en el Puesto de Mando, bajo su propio escudo.", aviso = "Guardas el corazón de la lente." },
	carta = { storage = 47334, item = 2821, nombre = "Carta de un artillero",
		descripcion = "«Mañana nos mandan disparar contra el faro. Dicen que la luz se ha vuelto loca. Yo no apunto contra la luz. Si no vuelvo, que la niña sepa por qué.»", aviso = "Guardas la carta sin enviar." },
}
local function pista(p, clave)
	if Pistas then
		Pistas.LISTA["mesetas_" .. clave] = PIEZAS[clave]
		Pistas.dar(p, "mesetas_" .. clave)
	end
end
local function piezas(...)
	local l = { ... }
	return function(player) for _, c in ipairs(l) do pista(player, c) end end
end

local E72 = {
	tela = { cuerpo = { 11687, "túnica de la Guarnición" } },
	cuero = { cuerpo = { 16105, "chaqueta de cazador de grifos" } },
	placas = { cuerpo = { 11651, "cota de la Guarnición" }, cabeza = { 3392, "yelmo de Rocavento" } },
	arma = { [4] = { 3319, "hacha del cantero del viento" }, [3] = { 8023, "ballesta de la muralla" }, [2] = { 30400, "vara del Cañón" }, [1] = { 30399, "varita del rayo" } },
}
local E78 = {
	tela = { cuerpo = { 44623, "túnica del Puesto de Mando" } },
	cuero = { cuerpo = { 44622, "jubón del artillero" } },
	placas = { cuerpo = { 22526, "coraza del trueno" }, cabeza = { 16109, "yelmo de la Batería" }, piernas = { 32617, "grebas del Mariscal" } },
	arma = { [4] = { 3309, "martillo del trueno" }, [3] = { 8026, "arco del Viento Roto" }, [2] = { 34151, "vara de la Batería" }, [1] = { 34152, "varita del Mariscal" } },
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
local Z = "Mesetas del Viento Roto"
local CADENA = "Las piezas del faro caído"

local LISTA = {
	-- Cadena principal «Las piezas del faro caído» -----------------------------------------------------------------------
	{
		id = "mes1", nombre = "La luz del otro lado", zona = Z, cadena = CADENA,
		da = "Anselmo", recibe = "Iria", nivel = 70, nivelRec = 70, previa = "mic12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("torre"), texto = "Cruza el Portal 2 del malecón y sube a la Torre de la Castellana de Rocavento" } },
		recompensa = { exp = 54000, oro = 560 },
		intro = "El Portal 2 del malecón se encendió cuando trajiste la página de Edric. Al otro lado hay una costa que nadie de Vigilia pisa desde la Noche de las Cenizas. Dicen que allí había un faro. Cruza y busca a quien mande.",
		progreso = "El Portal 2 está en el malecón del puerto de Vigilia, junto a los otros portales. Al otro lado, el Patio de las Luces de Rocavento; la Torre de la Castellana, al norte de la ciudad.",
		final = "Alguien de Vigilia. Por el portal. Hacía tres generaciones que ese portal no traía a nadie. Soy Iria Montes, castellana de Rocavento. Siéntate: aquí hay que contar hasta seis antes de hablar.",
	},
	{
		id = "mes2", nombre = "Viento en contra", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Ferro", nivel = 70, nivelRec = 70, previa = "mes1",
		objetivos = {
			{ tipo = "matar", monstruo = "Grifo de las Mesetas", n = 14, texto = "Grifos de las mesetas" },
			{ tipo = "matar", monstruo = "Rinoceronte de Piedra", n = 10, texto = "Rinocerontes de piedra" },
		},
		recompensa = { exp = 58000, oro = 580 },
		intro = "Si vas a quedarte, aprende a moverte por los Llanos. Los grifos cazan desde arriba y los rinocerontes embisten. Limpia el camino y preséntate a Ferro, en el cuartel.",
		progreso = "Grifos y rinocerontes, en los Llanos del Viento, al oeste de Rocavento, y en el Cañón del Viento, al norte.",
		final = "Has aguantado el viento. ¿Y el trueno? ¿Lo has oído? Cada seis minutos. Siéntate, que te explico lo de la tormenta.",
	},
	{
		id = "mes3", nombre = "Bajo el pararrayos", zona = Z, cadena = CADENA,
		da = "Ferro", recibe = "Casimiro", nivel = 71, nivelRec = 71, previa = "mes2",
		objetivos = {
			{ tipo = "recoger", objeto = "anclarse", n = 1, texto = "Ánclate a un pararrayos (úsalo, 2 s)" },
			{ tipo = "recoger", objeto = "chispas_tormenta", n = 1, texto = "Termina una tormenta anclado junto al poste" },
			{ tipo = "traer", item = CHISPA, n = 5, texto = "Chispas de tormenta (se entregan)" },
		},
		recompensa = { exp = 62000, oro = 600 },
		intro = "La Batería del Cielo dispara sola. El rayo marca el suelo antes de caer: muévete y no te toca. Pero mejor aún, ánclate a un pararrayos y que se lo lleve el cobre. Tráele a Casimiro las Chispas que reparte.",
		progreso = "Hay pararrayos de cobre en los Llanos, en la Costa y en las tres mesetas. Úsalo cuando quieras y quédate a cuatro pasos hasta que pase la tormenta.",
		final = "Cinco Chispas. Así vive Rocavento: del cobre que la Guarnición plantó y del rayo que no deja de caer.",
	},
	{
		id = "mes4", nombre = "Los que buscan piezas", zona = Z, cadena = CADENA,
		da = "Casimiro", recibe = "Iria", nivel = 72, nivelRec = 72, previa = "mes3",
		objetivos = {
			{ tipo = "matar", monstruo = "Buscador del Conclave", n = 12, texto = "Buscadores del Cónclave" },
			{ tipo = "recoger", objeto = "nota_busqueda", n = 4, texto = "Notas de búsqueda (en su campamento y por los Llanos)" },
		},
		recompensa = { exp = 66000, oro = 620, elegir = porClase(E72, 1, "cuerpo", "arma") },
		intro = "Hay forasteros con una lámpara apagada pintada en la capa. No compran, no venden: buscan. Echa a unos cuantos y tráeme lo que apuntan.",
		progreso = "El campamento de los Buscadores está en los Llanos del Viento, al sudoeste. También rondan la Costa de los Pecios.",
		final = "«Anillo, campana, corazón.» Buscan las piezas del faro caído. El Cónclave del Faro Muerto quiere volver a encenderlo. Y no con aceite.",
	},
	{
		id = "mes5", nombre = "El cabo sin luz", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Lope", nivel = 73, nivelRec = 73, previa = "mes4",
		objetivos = {
			{ tipo = "llegar", area = area("cabo"), texto = "Llega al Cabo del Viento Roto, al sudeste" },
			{ tipo = "recoger", objeto = "anillo_lente", n = 1, texto = "Desprende el anillo de la lente del marco del faro (2 s)" },
		},
		recompensa = { exp = 70000, oro = 640 },
		alCompletar = piezas("anillo"),
		intro = "Si el Cónclave quiere las piezas, que no las encuentre. En el Cabo del Viento Roto queda el muñón del faro. Trae el anillo de la lente antes que ellos. Lope sabe leer piedras.",
		progreso = "El Camino del Cabo sale por la puerta sur de Rocavento y sigue la costa hacia el sudeste.",
		final = "Mira la piedra del norte de la torre: fundida, como vidrio. Los disparos vinieron del norte. De las mesetas. Al faro no se lo llevó una tormenta: se lo llevó la Batería.",
	},
	{
		id = "mes6", nombre = "Las mesetas altas", zona = Z, cadena = CADENA,
		da = "Lope", recibe = "Ferro", nivel = 74, nivelRec = 74, previa = "mes5",
		objetivos = {
			{ tipo = "llegar", area = area("yunque"), texto = "Sube a la Meseta del Yunque (rampas al sur y al oeste)" },
			{ tipo = "matar", monstruo = "Centinela Perdido", n = 10, texto = "Centinelas perdidos" },
			{ tipo = "recoger", objeto = "parte_guardia", n = 3, texto = "Partes de guardia del puesto en ruinas" },
		},
		recompensa = { exp = 72000, oro = 660 },
		intro = "Si la Batería disparó, alguien dio la orden. En el puesto de guardia del Yunque quedan los partes de aquella noche. Los centinelas siguen allí, de servicio, aunque nadie les dé el relevo.",
		progreso = "La Meseta del Yunque está al noroeste: el Camino del Yunque sale de los Llanos y llega a la rampa del sur.",
		final = "«Orden recibida. Objetivo: el faro del cabo. A la hora del trueno.» La Guarnición disparó con orden. Adelia tiene que ver estos partes.",
	},
	{
		id = "mes7", nombre = "La orden sellada", zona = Z, cadena = CADENA,
		da = "Adelia", recibe = "Iria", nivel = 75, nivelRec = 75, previa = "mes6",
		objetivos = {
			{ tipo = "recoger", objeto = "cofre_ordenes", n = 3, texto = "Cofres de órdenes de la Meseta de las Torres" },
			{ tipo = "matar", monstruo = "Elemental de Tormenta", n = 8, texto = "Elementales de tormenta" },
		},
		recompensa = { exp = 75000, oro = 680, elegir = porClase(E72, 1, "cabeza", "arma") },
		alCompletar = piezas("orden"),
		intro = "Los partes hablan de una orden. Las órdenes se guardaban en los cofres de las torres de vigía, en la meseta del este. Ábrelos. Y cuidado: allí arriba la tormenta se queda a vivir.",
		progreso = "La Meseta de las Torres está al nordeste de Rocavento; la rampa oeste sube por la Senda de las Torres.",
		final = "«El faro del cabo pide más luz de la que puede dar. Si se enciende otra vez, se llevará a los demás. Abatidlo. Por la Regencia de Ardamar.» La Regencia. La capital. No fue el viento: fue una firma.",
	},
	{
		id = "mes8", nombre = "El trueno enterrado", zona = Z, cadena = CADENA,
		da = "Bruno", recibe = "Lope", nivel = 76, nivelRec = 76, previa = "mes7",
		objetivos = {
			{ tipo = "recoger", objeto = "cristal_trueno", n = 3, texto = "Cristales de trueno de las Fallas (pisos 3 y 4)" },
			{ tipo = "matar", monstruo = "La Bestia de las Fallas", n = 1, texto = "La Bestia de las Fallas, en el Corazón de la Falla (piso 5)", donde = punto("bestia", 4) },
		},
		recompensa = { exp = 78000, oro = 700 },
		alCompletar = piezas("campana"),
		intro = "Algo grande se tragó una campana en las Fallas: se oye sonar bajo la roca, cinco veces seguidas. Tráeme cristales de trueno de paso y baja hasta el fondo.",
		progreso = "La boca de las Fallas del Trueno está en los Llanos, al oeste de Rocavento. El Corazón de la Falla es el quinto piso.",
		final = "La campana de cadencia. Cinco golpes. El faro sonaba así cuando había niebla. Ya tenemos dos piezas. La tercera... la tiene quien sigue disparando.",
	},
	{
		id = "mes9", nombre = "Lo que dispara la Batería", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Iria", nivel = 77, nivelRec = 77, previa = "mes8",
		objetivos = {
			{ tipo = "llegar", area = area("bateria"), texto = "Sube a la Meseta de la Batería, al norte" },
			{ tipo = "recoger", objeto = "proyectil", n = 4, texto = "Examina cuatro proyectiles de tormenta caídos (2 s)" },
		},
		recompensa = { exp = 80000, oro = 720 },
		intro = "Hay que saber qué dispara la Batería y quién la carga. Sube a su meseta, al norte, por el Camino de la Batería. Mira los proyectiles que caen alrededor de la fortaleza.",
		progreso = "La Meseta de la Batería está al norte; el Camino de la Batería sale por la puerta este y sube por el Cañón del Viento.",
		final = "Proyectiles recién cargados. Alguien llena la Batería cada seis minutos. Lorre. Después de tres generaciones, Lorre sigue ahí arriba.",
	},
	{
		id = "mes10", nombre = "Las puertas de la Batería", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Iria", nivel = 78, nivelRec = 78, previa = "mes9",
		objetivos = {
			{ tipo = "matar", monstruo = "La Veleta", n = 1, texto = "La Veleta, en la Batería del Cielo (grupo de 4)", donde = punto("portal_bateria") },
			{ tipo = "matar", monstruo = "El Condensador", n = 1, texto = "El Condensador, en la Batería del Cielo" },
		},
		recompensa = { exp = 84000, oro = 740 },
		intro = "La Puerta de la Batería está dentro del patio de la fortaleza. Entra con tu grupo. Pasa la Veleta y el Condensador, y dime qué hay ahí dentro.",
		progreso = "La Puerta de la Batería está en el patio de la fortaleza de la Meseta de la Batería. Entra con un grupo (buscador de grupo: Batería del Cielo).",
		final = "Una Batería que apunta al cielo, no al mar. La construyeron para derribar luces. Para eso, y para nada más.",
	},
	{
		id = "mes11", nombre = "El Mariscal", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Iria", nivel = 79, nivelRec = 79, previa = "mes10",
		objetivos = { { tipo = "matar", monstruo = "El Mariscal Lorre", n = 1, texto = "El Mariscal Lorre, en el Puesto de Mando de la Batería (grupo de 4)", donde = punto("portal_bateria") } },
		recompensa = { exp = 120000, oro = 900, calidad = 1, elegir = porClase(E78, 1, "cuerpo", "arma") },
		alCompletar = piezas("corazon"),
		intro = "Lorre está en el Puesto de Mando. Ve con tu grupo. Y si puedes, que hable antes de caer.",
		progreso = "El Puesto de Mando es el tercer piso de la Batería del Cielo.",
		final = "«Disparé contra mi propio faro. La orden traía el sello de la Regencia. Si se encendía, se llevaba a los demás.» Y desde entonces disparaba para que nadie lo volviera a encender. El corazón de la lente. El Cónclave no lo tendrá.",
	},
	{
		id = "mes12", nombre = "Lo que queda de una luz", zona = Z, cadena = CADENA,
		da = "Iria", recibe = "Anselmo", nivel = 80, nivelRec = 80, previa = "mes11",
		objetivos = {
			{ tipo = "hablar", npc = "Lope", texto = "Enséñale a Lope la orden sellada: dónde queda Ardamar" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Lleva las tres piezas y la orden a Anselmo, en el Último Faro de Vigilia" },
		},
		recompensa = { exp = 66000, oro = 760 },
		alCompletar = marca(ST_ARDAMAR, "Anselmo pone el corazón de la lente junto a la linterna. No se enciende. «La Corona de Ardamar tenía su faro. Allí empezó.» Lope apunta el rumbo: al oeste, por el Camino de Ardamar, cuando el derrumbe deje pasar."),
		intro = "Las tres piezas no son de Rocavento, ni del Cónclave. Llévalas a Vigilia, a vuestro farero. Pero antes, que Lope mire la orden: él sabe dónde queda Ardamar.",
		progreso = "Lope está en el mojón de los Cartógrafos de Rocavento. Anselmo, en el Último Faro de Vigilia (Portal 2).",
		final = "Un faro que pedía más luz de la que podía dar... No se apagó solo. Alguien tiró de todos a la vez desde la Corona. El sello es de la Regencia de Ardamar. Allí empezó. Y alguien allí todavía habla, si los ecos no mienten.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "mess1", nombre = "La carta que no llegó", zona = Z,
		da = "Berta", recibe = "Berta", nivel = 70, nivelRec = 70, previa = "mes2",
		objetivos = {
			{ tipo = "llegar", area = area("yunque"), texto = "Sube a la Meseta del Yunque" },
			{ tipo = "recoger", objeto = "carta_abuelo", n = 1, texto = "Busca la carta sin enviar junto al puesto de guardia en ruinas" },
		},
		recompensa = { exp = 52000, oro = 560, elegir = { [1] = { con(E72.tela.cuerpo, 1) }, [2] = { con(E72.tela.cuerpo, 1) }, [3] = { con(E72.cuero.cuerpo, 1) }, [4] = { con(E72.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_CARTA, "Berta lee la carta de su abuelo en voz alta, delante del escudo torcido.", piezas("carta")),
		intro = "Mi abuelo era artillero de la Guarnición. La noche del disparo le escribió a mi abuela una carta que nunca llegó. Dicen que está en el puesto de guardia del Yunque. Tráemela. Quiero leerla contigo.",
		progreso = "El puesto de guardia en ruinas está en lo alto de la Meseta del Yunque, al noroeste. Se sube por la rampa del sur.",
		final = "(Berta lee despacio.) «Yo no apunto contra la luz. Si no vuelvo, que la niña sepa por qué.» La niña era mi madre. Lo bajaron de la Batería por negarse. No era un cobarde. Nunca lo fue.",
	},
	{
		id = "mess2", nombre = "Chispas para el cobre", zona = Z, da = "Casimiro", recibe = "Casimiro", nivel = 71, nivelRec = 71, previa = "mes3",
		objetivos = { { tipo = "traer", item = CHISPA, n = 10, texto = "Chispas de tormenta (se entregan)" } },
		recompensa = { exp = 38000, oro = 560 },
		intro = "Los postes de la muralla se quedan sin cobre. Diez Chispas y los cargo otra vez.", progreso = "Las Chispas las reparten los pararrayos al acabar cada tormenta, a quien está anclado.",
		final = "Diez Chispas. Esta noche, la muralla aguanta el trueno.",
	},
	{
		id = "mess3", nombre = "Plumas de grifo", zona = Z, da = "Nerea", recibe = "Nerea", nivel = 71, nivelRec = 71, previa = "mes2",
		objetivos = { { tipo = "botin", monstruo = "Grifo de las Mesetas", n = 8, prob = 50, texto = "Plumas de grifo" } },
		recompensa = { exp = 36000, oro = 540 },
		intro = "Las flechas de la Guarnición llevan pluma de grifo desde siempre. Ocho.", progreso = "Los grifos crían en los Llanos del Viento y en el Yunque.",
		final = "Buenas plumas. Con estas, la flecha no tiembla aunque sople el viento roto.",
	},
	{
		id = "mess4", nombre = "Los pararrayos del camino", zona = Z, da = "Ferro", recibe = "Ferro", nivel = 72, nivelRec = 72, previa = "mes3",
		objetivos = { { tipo = "recoger", objeto = "pararrayos_distintos", n = 3, texto = "Ánclate en tres pararrayos distintos" } },
		recompensa = { exp = 40000, oro = 580 },
		intro = "Quiero saber que los postes del camino aguantan. Ánclate en tres distintos.", progreso = "Pararrayos: tres en los Llanos, dos en la Costa y cuatro en las mesetas.",
		final = "Tres postes que aguantan. Los apunto en el parte del cuartel.",
	},
	{
		id = "mess5", nombre = "Cuernos de piedra", zona = Z, da = "Nerea", recibe = "Nerea", nivel = 72, nivelRec = 72, previa = "mes2",
		objetivos = {
			{ tipo = "matar", monstruo = "Rinoceronte de Piedra", n = 10, texto = "Rinocerontes de piedra" },
			{ tipo = "botin", monstruo = "Rinoceronte de Piedra", n = 6, prob = 50, texto = "Cuernos de rinoceronte" },
		},
		recompensa = { exp = 38000, oro = 560 },
		intro = "El cuerno de rinoceronte de piedra no se astilla. Diez rinocerontes y seis cuernos.", progreso = "Los rinocerontes pastan en los Llanos y en el Cañón del Viento.",
		final = "Seis cuernos. Mangos para un año.",
	},
	{
		id = "mess6", nombre = "El camino de los vientos", zona = Z, da = "Lope", recibe = "Lope", nivel = 73, nivelRec = 73, previa = "mes1",
		objetivos = {
			{ tipo = "llegar", area = area("mojon_costa"), texto = "El mojón de la Costa de los Pecios" },
			{ tipo = "llegar", area = area("mojon_llanos"), texto = "El mojón de los Llanos (cerca de la boca de las Fallas)" },
			{ tipo = "llegar", area = area("mojon_yunque"), texto = "El mojón de la Meseta del Yunque" },
			{ tipo = "llegar", area = area("mojon_torres"), texto = "El mojón de la Meseta de las Torres" },
			{ tipo = "llegar", area = area("mojon_bateria"), texto = "El mojón de la Meseta de la Batería" },
		},
		recompensa = { exp = 44000, oro = 600 },
		intro = "Estoy trazando el continente, o lo que deja ver. Cinco mojones: la Costa, los Llanos y las tres mesetas.", progreso = "Los mojones: la costa del sudeste, los Llanos del oeste y lo alto de cada meseta.",
		final = "Cinco mojones. La primera carta del continente desde la Noche de las Cenizas.",
	},
	{
		id = "mess7", nombre = "Arpías de la costa", zona = Z, da = "Ferro", recibe = "Ferro", nivel = 73, nivelRec = 73, previa = "mes2",
		objetivos = { { tipo = "matar", monstruo = "Arpia del Viento", n = 12, texto = "Arpías del viento" } },
		recompensa = { exp = 40000, oro = 580 },
		intro = "Las arpías empujan a los nuestros contra las rocas. Doce menos.", progreso = "Las arpías vuelan sobre la Costa, el Cañón y las mesetas.",
		final = "Doce arpías. La escolta de la costa vuelve entera.",
	},
	{
		id = "mess8", nombre = "Al raso", zona = Z, da = "Casimiro", recibe = "Casimiro", nivel = 74, nivelRec = 74, previa = "mes3",
		objetivos = { { tipo = "recoger", objeto = "al_raso", n = 1, texto = "Aguanta una tormenta entera al raso, sin ancla y sin caer" } },
		recompensa = { exp = 38000, oro = 560 },
		intro = "Anclarse es de listos. Aguantar una tormenta entera al raso, sin ancla, es de gente de aquí. Demuéstramelo.", progreso = "Quédate al aire libre en la región durante toda una tormenta, sin anclarte y sin caer.",
		final = "Contaste hasta seis diez veces. Ya eres de Rocavento.",
	},
	{
		id = "mess9", nombre = "Hoja del Portulano", zona = Z, da = "Lope", recibe = "Lope", nivel = 74, nivelRec = 74, previa = "mes5",
		objetivos = { { tipo = "recoger", objeto = "cadencia_viento_roto", n = 1, texto = "Apunta la cadencia del Faro del Viento Roto (usa la placa, 2 s)" } },
		recompensa = { exp = 40000, oro = 580 },
		intro = "En el muñón del faro hay una placa con la cadencia: cinco golpes. Apúntala: es la séptima hoja del portulano.", progreso = "La placa de cadencia está dentro del muñón del Faro del Viento Roto, en el Cabo.",
		final = "Cinco golpes seguidos. La séptima hoja. Tarka va a querer una copia.",
	},
	{
		id = "mess10", nombre = "Cíclopes de las Fallas", zona = Z, da = "Ferro", recibe = "Ferro", nivel = 75, nivelRec = 75, previa = "mes5",
		objetivos = { { tipo = "matar", monstruo = "Ciclope de las Fallas", n = 10, texto = "Cíclopes de las Fallas" } },
		recompensa = { exp = 42000, oro = 600 },
		intro = "Los cíclopes de las Fallas suben a la costa a tirar piedras a los barcos que ya no vienen. Diez.", progreso = "Los cíclopes viven en los dos primeros pisos de las Fallas del Trueno.",
		final = "Diez cíclopes. La boca de las Fallas, más tranquila.",
	},
	{
		id = "mess11", nombre = "Sales de tormenta", zona = Z, da = "Bruno", recibe = "Bruno", nivel = 75, nivelRec = 75, previa = "mes5",
		objetivos = { { tipo = "recoger", objeto = "cristal_trueno", n = 6, texto = "Cristales de trueno de la Sala del Eco del Trueno (Fallas, piso 3)" } },
		recompensa = { exp = 40000, oro = 580 },
		intro = "Para las quemaduras de rayo necesito cristales de trueno. Seis.", progreso = "La Sala del Eco del Trueno es el tercer piso de las Fallas, con un campamento.",
		final = "Seis cristales. Molidos, cierran cualquier quemadura de rayo.",
	},
	{
		id = "mess12", nombre = "Ancla compartida", zona = Z, da = "Casimiro", recibe = "Casimiro", nivel = 76, nivelRec = 76, previa = "mes3",
		objetivos = { { tipo = "recoger", objeto = "ancla_compartida", n = 1, texto = "Termina una tormenta anclado con otro jugador en el mismo pararrayos" } },
		recompensa = { exp = 44000, oro = 600 },
		intro = "Un poste con dos anclados se carga el doble. Busca compañía y aguanta una tormenta en el mismo pararrayos.", progreso = "Ánclate al mismo pararrayos que otro jugador antes de la tormenta y quedaos los dos cerca.",
		final = "Así se hacía en la Guarnición: nadie bajo el rayo solo.",
	},
	{
		id = "mess13", nombre = "El Coloso del Trueno", zona = Z, da = "Iria", recibe = "Iria", nivel = 77, nivelRec = 77, previa = "mes7",
		objetivos = { { tipo = "matar", monstruo = "El Coloso del Trueno", n = 1, texto = "El Coloso del Trueno, en la Meseta de las Torres", donde = punto("coloso", 4) } },
		recompensa = { exp = 48000, oro = 640, elegir = porClase(E72, 1, "cuerpo", "arma") },
		intro = "Cada tres cuartos de hora, sobre la Meseta de las Torres, truena sin nubes: el Coloso. Tira las torres que quedan en pie. Que deje de hacerlo.", progreso = "El Coloso del Trueno aparece en lo alto de la Meseta de las Torres. Rompe sus pararrayos falsos.",
		final = "Las torres seguirán caídas. Pero ya no caerá ninguna más.",
	},
	{
		id = "mess14", nombre = "Pecios de la costa", zona = Z, da = "Adelia", recibe = "Adelia", nivel = 77, nivelRec = 77, previa = "mes5",
		objetivos = { { tipo = "recoger", objeto = "bitacora", n = 4, texto = "Bitácoras de los pecios de la Costa" } },
		recompensa = { exp = 40000, oro = 580 },
		intro = "Los barcos que se estrellaron la Noche de las Cenizas guiaban por el faro del cabo. Tráeme cuatro bitácoras: quiero saber qué vieron.", progreso = "Los pecios están en la Costa de los Pecios, al sur de Rocavento.",
		final = "«La luz del cabo creció, creció, y luego no hubo luz.» Las cuatro dicen lo mismo.",
	},
	{
		id = "mess15", nombre = "Caldo para la guardia", zona = Z, da = "Berta", recibe = "Berta", nivel = 78, nivelRec = 78, previa = "mess1",
		objetivos = { { tipo = "recoger", objeto = "hierba_meseta", n = 8, texto = "Hierba de meseta del Yunque y de las Torres" } },
		recompensa = { exp = 34000, oro = 520 },
		intro = "La guardia de la muralla come mi caldo. Ocho manojos de hierba de meseta.", progreso = "La hierba de meseta crece en lo alto del Yunque y de las Torres.",
		final = "Caldo para la guardia. Mi abuelo lo comía igual, antes de subir.",
	},
	{
		id = "mess16", nombre = "El otro faro", zona = Z, da = "Adelia", recibe = "Adelia", nivel = 80, nivelRec = 80, previa = "mes11",
		objetivos = { { tipo = "hablar", npc = "Tarka", texto = "Pregunta a Tarka, en Candela Baja, por la Corona de Ardamar" } },
		recompensa = { exp = 46000, oro = 620 },
		intro = "La orden habla de la Regencia de Ardamar. Lope dice que Tarka, en Candela Baja, copió hojas de un portulano de la capital. Pregúntale.", progreso = "Tarka está en el mojón de los Cartógrafos de Candela Baja (Bóvedas de Micelio).",
		final = "«Faro de la Corona: uno y cuatro.» Tarka lo tenía apuntado. Un faro en una capital. Y una corona partida en el sello.",
	},

	-- Encargos diarios del atril de Rocavento ------------------------------------------------------------------------
	{
		id = "mes_d1", nombre = "Chispas para el cobre", zona = Z,
		da = "tablon:rocavento", recibe = "tablon:rocavento", nivel = 71, nivelRec = 71, previa = "mes3", repetible = "diaria",
		objetivos = { { tipo = "traer", item = CHISPA, n = 4, texto = "Chispas de tormenta (se entregan)" } },
		recompensa = { exp = 38000, oro = 520 },
		intro = "SE PIDE. Cuatro Chispas para los postes de la muralla. Cobrar en este atril. (Un encargo por día.)", progreso = "Las Chispas las reparten los pararrayos.",
		final = "La paga, y una nota de Casimiro: «el cobre vuelve a los postes».",
	},
	{
		id = "mes_d2", nombre = "El ancla del día", zona = Z,
		da = "tablon:rocavento", recibe = "tablon:rocavento", nivel = 72, nivelRec = 72, previa = "mes3", repetible = "diaria",
		objetivos = {
			{ tipo = "recoger", objeto = "chispas_tormenta", n = 1, texto = "Termina una tormenta anclado" },
			{ tipo = "recoger", objeto = "cargado_mata", n = 6, texto = "Monstruos de las Mesetas, estando Cargado" },
		},
		recompensa = { exp = 38000, oro = 540 },
		intro = "SE PIDE. Una tormenta anclado y seis piezas de caza con la carga encima. Cobrar en este atril. (Un encargo por día.)", progreso = "Al acabar la tormenta quedas Cargado cinco minutos.",
		final = "La paga del cuartel.",
	},
	{
		id = "mes_d3", nombre = "Cielo despejado", zona = Z,
		da = "tablon:rocavento", recibe = "tablon:rocavento", nivel = 71, nivelRec = 71, previa = "mes2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Grifo de las Mesetas", n = 14, texto = "Grifos de las mesetas" } },
		recompensa = { exp = 38000, oro = 520 },
		intro = "SE PIDE. Catorce grifos menos sobre los Llanos. Cobrar en este atril. (Un encargo por día.)", progreso = "En los Llanos del Viento y el Yunque.",
		final = "La paga, y una nota de Nerea: «guárdame las plumas».",
	},
	{
		id = "mes_d4", nombre = "Tormenta en las torres", zona = Z,
		da = "tablon:rocavento", recibe = "tablon:rocavento", nivel = 75, nivelRec = 75, previa = "mes6", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Elemental de Tormenta", n = 12, texto = "Elementales de tormenta" } },
		recompensa = { exp = 38000, oro = 560 },
		intro = "SE PIDE. Doce elementales de tormenta menos. Cobrar en este atril. (Un encargo por día.)", progreso = "En la Meseta de las Torres, la de la Batería y las Fallas.",
		final = "La paga, y una nota de Ferro: «cuenta hasta seis».",
	},
	{
		id = "mes_d5", nombre = "Relevo de guardia", zona = Z,
		da = "tablon:rocavento", recibe = "tablon:rocavento", nivel = 76, nivelRec = 76, previa = "mes6", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Centinela Perdido", n = 10, texto = "Centinelas perdidos" } },
		recompensa = { exp = 38000, oro = 560 },
		intro = "SE PIDE. Diez centinelas perdidos: que descansen, que nadie les da el relevo. Cobrar en este atril. (Un encargo por día.)", progreso = "En las tres mesetas.",
		final = "La paga de la castellana: «que descansen».",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E72, "Misiones: Mesetas del Viento Roto (nivel 72)" }, { E78, "Misiones: Mesetas del Viento Roto (nivel 78)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
