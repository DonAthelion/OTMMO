-- Misiones de las Ruinas de Ardamar (región 9, nivel 80-90, costa continental al oeste de las Mesetas, por el Paso del
-- Derrumbe). Plano: vault OT-MMO/mapas/region-9/plano.md §8. 65 % de las 3 449 500 del tramo = 2 242 000: cadena «La Voz
-- de la Corona» (12, 1 147 000), 16 secundarias (850 000, con «El nombre tachado» como la memorable) y 5 encargos diarios
-- del atril de Ardamar (245 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade ardamar/plano.lua (generado por construir_ardamar.mts); la regla cuenta desde
-- ardamar/decretos.lua (Misiones.recogerExterno: «decreto_cumplido», «quietud», «luto», «sequito_compartido»,
-- «pendones_distintos», «alguacil», «amparado_mata») y la placa del Faro de la Corona desde faros/faros.lua
-- («cadencia_corona»). Áreas: ArdamarPlano.areas. Hasta que se publique el mapa, la cadena no se ofrece
-- (disponibleSi = mapaPublicado). Equipo a elegir: nivel 82 y 88 («El Regente de los Ecos»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más):
-- scripts/generar-items.py, AJUSTES_ARDAMAR → otmmo_equipo.
-- Ardamar es la capital HUMANA de la Regencia. Pistas (§9): la sobrecarga EMPEZÓ en el Faro de la Corona; el Jurado votó
-- siete contra cinco la Gran Concentración; Edric dijo que no y el Regente firmó; el Regente ató su voz a la Corona; sus
-- custodios fundaron el Cónclave; el Cónclave «ya enciende en el Umbral». El Pozo se nombra una sola vez (el Regente, al
-- caer, palacio/palacio.lua). Se abre el rumbo al Umbral (región 10, storage 47364) sin cerrar nada.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = ArdamarPlano and ArdamarPlano.npc and ArdamarPlano.npc.Leonor
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = ArdamarPlano and ArdamarPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = ArdamarPlano and ArdamarPlano[nombre]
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
local ST_NOMBRE, ST_UMBRAL = 47351, 47364
local SELLO, COLLAR, COLMILLO = 22723, 3012, 3044

-- Pistas que se guardan (objetos de lectura, Pistas.dar)
local PISTAS = {
	diezmo = { storage = 47352, item = 2821, nombre = "Lista del diezmo de la luz",
		descripcion = "Una lista de nombres, no de monedas. Al pie, con otra letra: «La luz se paga, y la paga quien no manda.» Una lámpara apagada por sello.", aviso = "Guardas la lista del diezmo." },
	lente = { storage = 47353, item = 2821, nombre = "Esquirla de la lente de la Corona",
		descripcion = "Una esquirla de la lente del Faro de la Corona. Las grietas salen del centro hacia fuera: la lente reventó por dentro, de tanta luz que le pidieron.", aviso = "Guardas una esquirla de la lente rajada." },
	actas = { storage = 47354, item = 2821, nombre = "Acta del Jurado de la Regencia",
		descripcion = "«Se somete a votación la Gran Concentración: que los nueve faros respondan a la Corona. Votos a favor: siete. En contra: cinco. Se aprueba.» Doce firmas, cinco tachadas.", aviso = "Guardas el acta de la votación." },
	voto = { storage = 47355, item = 2821, nombre = "El voto en contra",
		descripcion = "Un voto sellado que nadie contó: «No. Que no se toque la red.» Lo firma el enviado del rey Edric. El Primer Jurado lo guardó en su propio sarcófago.", aviso = "Guardas el voto en contra." },
	decreto = { storage = 47356, item = 2821, nombre = "El último decreto de la Voz",
		descripcion = "«La luz se paga. Que la pague quien no manda. Que el Cónclave encienda el Umbral.» Sin fecha. Con el sello de la corona partida.", aviso = "Guardas el último decreto de la Voz." },
	padron = { storage = 47357, item = 2821, nombre = "Acta del padrón tachado",
		descripcion = "«Por decreto de la Voz, se borra del padrón de Ardamar a Aurora, posadera, por votar que no.» El nombre se lee todavía bajo la tachadura.", aviso = "Guardas el acta del padrón." },
}
local function pista(p, clave)
	if Pistas then
		Pistas.LISTA["ardamar_" .. clave] = PISTAS[clave]
		Pistas.dar(p, "ardamar_" .. clave)
	end
end
local function pistas(...)
	local l = { ... }
	return function(player) for _, c in ipairs(l) do pista(player, c) end end
end

local E82 = {
	tela = { cuerpo = { 8062, "túnica de la Cancillería" } },
	cuero = { cuerpo = { 22532, "jubón del Coto Real" } },
	placas = { cuerpo = { 11686, "cota de la Guardia de la Puerta" }, cabeza = { 22062, "yelmo de Puerta Vieja" } },
	arma = { [4] = { 3296, "espada del Camino Real" }, [3] = { 20086, "ballesta de la Puerta" }, [2] = { 35521, "vara de los Viñedos" }, [1] = { 35522, "varita del Ocaso" } },
}
local E88 = {
	tela = { cuerpo = { 29423, "manto del Regente" } },
	cuero = { cuerpo = { 13994, "loriga de los Ecos" } },
	placas = { cuerpo = { 13993, "coraza de la Corona" }, cabeza = { 31577, "yelmo del Palacio" }, piernas = { 35516, "grebas del Jurado" } },
	arma = { [4] = { 7450, "martillo de la Proclama" }, [3] = { 20083, "arco del Heraldo" }, [2] = { 27458, "vara de la Corona" }, [1] = { 27457, "varita del Regente" } },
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
local Z = "Ruinas de Ardamar"
local CADENA = "La Voz de la Corona"

local LISTA = {
	-- Cadena principal «La Voz de la Corona» ---------------------------------------------------------------------------
	{
		id = "ard1", nombre = "El derrumbe abierto", zona = Z, cadena = CADENA,
		da = "Lope", recibe = "Ramiro", nivel = 80, nivelRec = 80, previa = "mes12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("puerta_este"), texto = "Cruza el Paso del Derrumbe y llega a la puerta este de Ardamar" } },
		recompensa = { exp = 70000, oro = 760 },
		intro = "Los zapadores de Ferro han abierto un paso en el derrumbe del oeste. Al otro lado está Ardamar, la capital. La orden de la Batería llevaba su sello. Ve y pregunta quién firmó. Preséntate a la Guardia de la Puerta.",
		progreso = "El Camino de Ardamar sale por la puerta oeste de Rocavento y cruza los Llanos hasta las Escarpas. El Paso del Derrumbe se abre allí, al final del camino.",
		final = "¿Vienes del derrumbe? Hace tres generaciones que nadie entra por ese lado. Soy Ramiro, capitán de la Guardia de la Puerta. Bienvenido a Ardamar. Dentro de la muralla, la ciudad. Fuera, la ley.",
	},
	{
		id = "ard2", nombre = "Los caminos del Ocaso", zona = Z, cadena = CADENA,
		da = "Ramiro", recibe = "Ramiro", nivel = 80, nivelRec = 80, previa = "ard1",
		objetivos = {
			{ tipo = "matar", monstruo = "Lobo del Coto", n = 14, texto = "Lobos del Coto" },
			{ tipo = "matar", monstruo = "Jabali de los Vinedos", n = 10, texto = "Jabalíes de los viñedos" },
		},
		recompensa = { exp = 76000, oro = 780 },
		intro = "La ciudad baja vive del puerto, pero los caminos se los comen los lobos del Coto y los jabalíes de los viñedos. Límpialos y vuelve. Así sabré qué clase de viajero eres.",
		progreso = "Los jabalíes, en los Viñedos Muertos, al este de la ciudad. Los lobos, en los Viñedos, la Campiña y el Coto Real, al oeste.",
		final = "Has vuelto entero. Ahora tienes que aprender lo otro: cuando la Voz habla fuera de la muralla, se obedece.",
	},
	{
		id = "ard3", nombre = "Lo que dicta la Voz", zona = Z, cadena = CADENA,
		da = "Ramiro", recibe = "Fabian", nivel = 81, nivelRec = 81, previa = "ard2",
		objetivos = {
			{ tipo = "recoger", objeto = "decreto_cumplido", n = 1, texto = "Cumple un decreto de la Voz entero, al raso" },
			{ tipo = "traer", item = SELLO, n = 5, texto = "Sellos de cera (se entregan)" },
		},
		recompensa = { exp = 80000, oro = 800 },
		intro = "Cada cinco minutos la Voz dicta un decreto: Quietud, Séquito o Luto. Fuera de la muralla, quien lo rompe tiene un Alguacil detrás. Quien lo cumple, un sello de cera. Cumple uno y llévale cinco sellos a Fabian, en la plaza.",
		progreso = "Quédate al aire libre, fuera de la muralla, cuando la Voz hable. Quietud: no te muevas. Séquito: no vayas solo (un pendón vale). Luto: no golpees.",
		final = "Cinco sellos. Aquí se cambia el miedo por cera, y la cera por pan. Así vive Puerta Vieja.",
	},
	{
		id = "ard4", nombre = "El diezmo de la luz", zona = Z, cadena = CADENA,
		da = "Fabian", recibe = "Matilde", nivel = 82, nivelRec = 82, previa = "ard3",
		objetivos = {
			{ tipo = "matar", monstruo = "Penitente del Conclave", n = 12, texto = "Penitentes del Cónclave" },
			{ tipo = "recoger", objeto = "lista_diezmo", n = 4, texto = "Listas del diezmo (en su campamento y por los Arrabales)" },
		},
		recompensa = { exp = 86000, oro = 820, elegir = porClase(E82, 1, "cuerpo", "arma") },
		alCompletar = pistas("diezmo"),
		intro = "En los Arrabales hay forasteros con una lámpara apagada pintada en la capa. Cobran un diezmo, dicen. Pero no cogen monedas. Echa a unos cuantos y tráele a Matilde lo que apuntan.",
		progreso = "El campamento de los Penitentes está al sudoeste, fuera de la muralla, entre las casas caídas de los Arrabales.",
		final = "Nombres. Listas de nombres. «La luz se paga, y la paga quien no manda.» Esa frase la he visto antes. En los decretos más viejos del archivo.",
	},
	{
		id = "ard5", nombre = "La lente rajada", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Vera", nivel = 83, nivelRec = 83, previa = "ard4",
		objetivos = {
			{ tipo = "llegar", area = area("espigon"), texto = "Ve al final del espigón de Puerta Vieja" },
			{ tipo = "recoger", objeto = "lente_rajada", n = 1, texto = "Examina la lente rajada del Faro de la Corona (2 s)" },
		},
		recompensa = { exp = 90000, oro = 840 },
		alCompletar = pistas("lente"),
		intro = "La Corona tenía su faro, en la punta del espigón. Nadie lo ha encendido desde la Noche de las Cenizas. Mira la lente y cuéntaselo a Vera, la cartógrafa. Ella sabe leer faros.",
		progreso = "El espigón sale del puerto, por la Puerta Vieja, al sur de la ciudad. El faro está en la punta.",
		final = "Las grietas salen del centro hacia fuera. A esta lente no la rompió nadie desde fuera: reventó por dentro, de tanta luz que le pidieron. Aquí empezó, no aquí terminó.",
	},
	{
		id = "ard6", nombre = "Las actas del Jurado", zona = Z, cadena = CADENA,
		da = "Vera", recibe = "Matilde", nivel = 84, nivelRec = 84, previa = "ard5",
		objetivos = {
			{ tipo = "llegar", area = area("catacumbas"), texto = "Baja a las Galerías de las Actas (Catacumbas, piso 2)" },
			{ tipo = "matar", monstruo = "Anima de Jurado", n = 10, texto = "Ánimas de jurado" },
			{ tipo = "recoger", objeto = "acta_jurado", n = 3, texto = "Actas del Jurado (arcones de las Catacumbas)" },
		},
		recompensa = { exp = 94000, oro = 860 },
		alCompletar = pistas("actas"),
		intro = "Si alguien pidió tanta luz, alguien lo decidió. La Regencia tenía un Jurado de doce. Sus actas están bajo el mausoleo de la Campiña, en las Catacumbas. Tráele a Matilde lo que diga la votación.",
		progreso = "El mausoleo está en la Campiña del Ocaso, al oeste de la ciudad. Las actas, en los arcones del segundo y tercer piso.",
		final = "«Votos a favor: siete. En contra: cinco. Se aprueba.» La Gran Concentración. Que los nueve faros respondieran a la Corona. Lo votaron. Como quien vota una calle nueva.",
	},
	{
		id = "ard7", nombre = "El voto en contra", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Clemente", nivel = 85, nivelRec = 85, previa = "ard6",
		objetivos = {
			{ tipo = "matar", monstruo = "El Primer Jurado", n = 1, texto = "El Primer Jurado, en la Cripta (Catacumbas, piso 5)", donde = punto("jurado", 4) },
			{ tipo = "recoger", objeto = "voto_contra", n = 1, texto = "Abre el sarcófago del Primer Jurado (2 s)" },
		},
		recompensa = { exp = 98000, oro = 880, elegir = porClase(E82, 1, "cabeza", "arma") },
		alCompletar = pistas("voto"),
		intro = "Cinco votaron que no y sus firmas están tachadas. El Primer Jurado contó los votos. Lo enterraron en la Cripta, en el fondo. Si guardó algo, lo guardó con él. Luego enséñaselo al canciller: que lo vea él.",
		progreso = "La Cripta del Primer Jurado es el quinto piso de las Catacumbas. El Primer Jurado vuelve cada media hora.",
		final = "«No. Que no se toque la red.» Firmado... por el enviado del rey Edric. El rey dijo que no. Y el Regente firmó igual. Esto no está en ningún archivo de la Cancillería. Esto no debería existir.",
	},
	{
		id = "ard8", nombre = "La Avenida de las Estatuas", zona = Z, cadena = CADENA,
		da = "Clemente", recibe = "Matilde", nivel = 86, nivelRec = 86, previa = "ard7",
		objetivos = {
			{ tipo = "llegar", area = area("colina"), texto = "Sube a la Colina de la Corona (la Ciudad Alta)" },
			{ tipo = "matar", monstruo = "Estatua de la Avenida", n = 10, texto = "Estatuas de la Avenida" },
			{ tipo = "recoger", objeto = "peana", n = 4, texto = "Lee cuatro peanas de la Avenida de las Estatuas (2 s)" },
		},
		recompensa = { exp = 100000, oro = 900 },
		intro = "...Si eso es verdad, la Ciudad Alta lo dirá. En la Avenida están las estatuas de los doce jurados. Sube y lee las peanas. Yo no subo. Nunca he subido.",
		progreso = "La Puerta de la Corona, al norte de la ciudad, lleva a la rampa de la Colina. La Avenida sube recta hasta el Palacio.",
		final = "Los nombres de los que votaron que sí están picados: se borraron ellos mismos. Los de los que votaron que no también: los borró otro. Doce estatuas sin nombre. Así se olvida una votación.",
	},
	{
		id = "ard9", nombre = "Los atriles que hablan", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Matilde", nivel = 87, nivelRec = 87, previa = "ard8",
		objetivos = {
			{ tipo = "llegar", area = area("plaza_proclamas"), texto = "Llega a la Plaza de las Proclamas, en la Ciudad Alta" },
			{ tipo = "recoger", objeto = "atril_proclama", n = 4, texto = "Escucha los cuatro atriles de la plaza (2 s)" },
			{ tipo = "matar", monstruo = "Caballero de la Regencia", n = 8, texto = "Caballeros de la Regencia" },
		},
		recompensa = { exp = 104000, oro = 920 },
		intro = "Clemente dice que la Voz sale de los atriles de la Plaza de las Proclamas y que él solo copia. Ve a escucharlos. Y cuidado: los caballeros de la Regencia siguen de guardia.",
		progreso = "La Plaza de las Proclamas está a media Avenida, en la Ciudad Alta.",
		final = "Los atriles no hablan: repiten. La Voz viene de más arriba, del Palacio. Nadie la copia de un papel. Alguien la dicta. Ahora mismo.",
	},
	{
		id = "ard10", nombre = "Las puertas del Palacio", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Matilde", nivel = 88, nivelRec = 88, previa = "ard9",
		objetivos = {
			{ tipo = "matar", monstruo = "El Heraldo de la Regencia", n = 1, texto = "El Heraldo, en el Palacio de las Voces (grupo de 4)", donde = punto("portal_palacio") },
			{ tipo = "matar", monstruo = "La Jurada Mayor", n = 1, texto = "La Jurada Mayor, en el Palacio de las Voces" },
		},
		recompensa = { exp = 108000, oro = 940 },
		intro = "La Puerta del Palacio está dentro del salón, en lo alto de la Avenida. Entra con tu grupo. Pasa al Heraldo y a la Jurada, y dime quién sigue votando ahí dentro.",
		progreso = "La Puerta del Palacio está en el salón del Palacio de las Voces, en la Ciudad Alta. Entra con un grupo (buscador de grupo: Palacio de las Voces).",
		final = "El Palacio sigue votando. Solo, cada noche, siete contra cinco. Un eco de una votación que nadie ha deshecho.",
	},
	{
		id = "ard11", nombre = "El Regente de los Ecos", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Matilde", nivel = 89, nivelRec = 89, previa = "ard10",
		objetivos = { { tipo = "matar", monstruo = "El Regente de los Ecos", n = 1, texto = "El Regente de los Ecos, en el Salón del Trono del Palacio (grupo de 4)", donde = punto("portal_palacio") } },
		recompensa = { exp = 150000, oro = 1100, calidad = 1, elegir = porClase(E88, 1, "cuerpo", "arma") },
		alCompletar = pistas("decreto"),
		intro = "En el Salón del Trono habla el que dicta. Ve con tu grupo. Y si puedes, que diga su nombre antes de callar.",
		progreso = "El Salón del Trono es el tercer piso del Palacio de las Voces.",
		final = "«Aurelio. Regente de Ardamar. Siete contra cinco: firmé yo.» Ató su voz a la Corona para no dejar de mandar. Y sus custodios aprendieron de él que la luz se paga. El Cónclave. «Ya enciende en el Umbral.»",
	},
	{
		id = "ard12", nombre = "Lo que la Voz no dijo", zona = Z, cadena = CADENA,
		da = "Matilde", recibe = "Anselmo", nivel = 90, nivelRec = 90, previa = "ard11",
		objetivos = {
			{ tipo = "hablar", npc = "Clemente", texto = "Cuéntale a Clemente quién dictaba los decretos" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Lleva el voto en contra y el último decreto a Anselmo, en el Último Faro de Vigilia" },
		},
		recompensa = { exp = 91000, oro = 960 },
		alCompletar = marca(ST_UMBRAL, "Anselmo lee el voto en contra dos veces. «Edric dijo que no.» Luego el último decreto: «que el Cónclave encienda el Umbral». Mira al este, hacia el mar. «Allí van a pagar la luz con alguien.»"),
		intro = "Clemente tiene que oírlo de ti, no de mí. Después lleva el voto y el último decreto a Vigilia, a vuestro farero. El Regente habló del Umbral. Si el Cónclave va a encender un faro allí, Vigilia debe saberlo.",
		progreso = "Clemente está en la Cancillería, en Puerta Vieja. Anselmo, en el Último Faro de Vigilia (por Rocavento y el Portal 2, o en barco por Salmuera).",
		final = "Un rey que dijo que no y una corte que firmó igual. Y ahora el Cónclave quiere hacer lo mismo con su propia mano: pagar la luz con alguien. En el Umbral. Al este, más allá de las Mesetas. Allí hay que llegar antes que ellos.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "ards1", nombre = "El nombre tachado", zona = Z,
		da = "Leonor", recibe = "Leonor", nivel = 80, nivelRec = 80, previa = "ard2",
		objetivos = {
			{ tipo = "llegar", area = area("catacumbas"), texto = "Baja a las Galerías de las Actas (Catacumbas, piso 2)" },
			{ tipo = "recoger", objeto = "acta_padron", n = 1, texto = "Busca el acta del padrón que borró a la abuela de Leonor" },
		},
		recompensa = { exp = 66000, oro = 760, elegir = { [1] = { con(E82.tela.cuerpo, 1) }, [2] = { con(E82.tela.cuerpo, 1) }, [3] = { con(E82.cuero.cuerpo, 1) }, [4] = { con(E82.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_NOMBRE, "Leonor escribe un nombre en el padrón de la posada, con su letra, debajo de la corona caída: Aurora.", pistas("padron")),
		intro = "A mi abuela la borraron del padrón por un decreto. Aquí la llaman «la de la posada». No sé ni cómo se llamaba. Dicen que las actas del padrón se bajaron a las Catacumbas. Búscamela. Quiero saber su nombre.",
		progreso = "El mausoleo de las Catacumbas está en la Campiña, al oeste. El acta del padrón está en las Galerías de las Actas, el segundo piso.",
		final = "(Leonor lee despacio.) «Se borra del padrón a Aurora, posadera, por votar que no.» Aurora. Votó que no. Mi abuela fue una de las cinco. Se llamaba Aurora.",
	},
	{
		id = "ards2", nombre = "Cera para la Cancillería", zona = Z, da = "Fabian", recibe = "Fabian", nivel = 81, nivelRec = 81, previa = "ard3",
		objetivos = { { tipo = "traer", item = SELLO, n = 10, texto = "Sellos de cera (se entregan)" } },
		recompensa = { exp = 48000, oro = 760 },
		intro = "La Cancillería sella cada decreto con cera de los sellos que se ganan fuera. Diez y no falta cera en un mes.", progreso = "Los sellos de cera se ganan cumpliendo un decreto entero al raso, fuera de la muralla.",
		final = "Diez sellos. Un mes de decretos sellados. No me preguntes si eso es bueno.",
	},
	{
		id = "ards3", nombre = "Colmillos del Coto", zona = Z, da = "Bernardo", recibe = "Bernardo", nivel = 81, nivelRec = 81, previa = "ard2",
		objetivos = { { tipo = "botin", monstruo = "Lobo del Coto", n = 8, prob = 50, texto = "Collares de colmillos de lobo" } },
		recompensa = { exp = 46000, oro = 740 },
		intro = "Con los colmillos de los lobos del Coto se hacen las puntas que mejor entran. Ocho collares.", progreso = "Los lobos rondan el Coto Real, la Campiña y los Viñedos.",
		final = "Buenos colmillos. La corte cazaba con estos lobos. Ahora los cazamos nosotros.",
	},
	{
		id = "ards4", nombre = "Los pendones del camino", zona = Z, da = "Ramiro", recibe = "Ramiro", nivel = 82, nivelRec = 82, previa = "ard3",
		objetivos = { { tipo = "recoger", objeto = "pendones_distintos", n = 3, texto = "Cumple un decreto de Séquito junto a tres pendones distintos" } },
		recompensa = { exp = 52000, oro = 780 },
		intro = "Quiero saber que los pendones del camino siguen sirviendo. Cumple Séquito junto a tres distintos.", progreso = "Pendones: dos en los Viñedos, dos en la Campiña, dos en los Arrabales, uno en el Coto y dos en la Colina.",
		final = "Tres pendones que siguen en pie. Los apunto en el parte de la Guardia.",
	},
	{
		id = "ards5", nombre = "Colmillos de jabalí", zona = Z, da = "Bernardo", recibe = "Bernardo", nivel = 82, nivelRec = 82, previa = "ard2",
		objetivos = {
			{ tipo = "matar", monstruo = "Jabali de los Vinedos", n = 10, texto = "Jabalíes de los viñedos" },
			{ tipo = "botin", monstruo = "Jabali de los Vinedos", n = 6, prob = 50, texto = "Colmillos de jabalí" },
		},
		recompensa = { exp = 48000, oro = 760 },
		intro = "El colmillo de jabalí hace los mejores mangos de cuchillo. Diez jabalíes y seis colmillos.", progreso = "Los jabalíes hozan en los Viñedos Muertos y en la Costa.",
		final = "Seis colmillos. Mangos para un año, y los viñedos un poco más tranquilos.",
	},
	{
		id = "ards6", nombre = "El camino de las hojas", zona = Z, da = "Vera", recibe = "Vera", nivel = 83, nivelRec = 83, previa = "ard1",
		objetivos = {
			{ tipo = "llegar", area = area("mojon_vinedos"), texto = "El mojón de los Viñedos Muertos" },
			{ tipo = "llegar", area = area("mojon_campina"), texto = "El mojón de la Campiña del Ocaso" },
			{ tipo = "llegar", area = area("mojon_coto"), texto = "El mojón del Coto Real" },
			{ tipo = "llegar", area = area("mojon_arrabales"), texto = "El mojón de los Arrabales" },
			{ tipo = "llegar", area = area("mojon_colina"), texto = "El mojón de la Ciudad Alta" },
		},
		recompensa = { exp = 56000, oro = 800 },
		intro = "Estoy trazando Ardamar, lo que queda. Cinco mojones: los Viñedos, la Campiña, el Coto, los Arrabales y la Ciudad Alta.", progreso = "Los mojones: los Viñedos al este, la Campiña al sudoeste, el Coto al noroeste, los Arrabales junto a la muralla y la Colina.",
		final = "Cinco mojones. La primera carta de la capital desde la Noche de las Cenizas. Lope va a querer una copia.",
	},
	{
		id = "ards7", nombre = "Salteadores del Camino Real", zona = Z, da = "Ramiro", recibe = "Ramiro", nivel = 83, nivelRec = 83, previa = "ard2",
		objetivos = { { tipo = "matar", monstruo = "Salteador del Camino Real", n = 12, texto = "Salteadores del Camino Real" } },
		recompensa = { exp = 50000, oro = 780 },
		intro = "Los salteadores dicen que la Voz no manda en el camino. Tienen razón en una cosa: ahí mando yo. Doce menos.", progreso = "Los salteadores rondan los Viñedos, la Costa y los Arrabales.",
		final = "Doce menos. El Camino Real vuelve a ser real, un rato.",
	},
	{
		id = "ards8", nombre = "Ni un paso", zona = Z, da = "Fabian", recibe = "Fabian", nivel = 84, nivelRec = 84, previa = "ard3",
		objetivos = {
			{ tipo = "recoger", objeto = "quietud", n = 1, texto = "Cumple entero un decreto de Quietud" },
			{ tipo = "recoger", objeto = "luto", n = 1, texto = "Cumple entero un decreto de Luto" },
		},
		recompensa = { exp = 50000, oro = 760 },
		intro = "Séquito lo cumple cualquiera con un amigo. Quietud y Luto, en cambio, son de gente de aquí. Demuéstramelo.", progreso = "Quédate al raso fuera de la muralla cuando la Voz dicte Quietud (no te muevas) o Luto (no golpees).",
		final = "Ni un paso y ni un golpe. Ya obedeces como uno de Puerta Vieja. No sé si felicitarte.",
	},
	{
		id = "ards9", nombre = "Hoja del Portulano", zona = Z, da = "Vera", recibe = "Vera", nivel = 84, nivelRec = 84, previa = "ard5",
		objetivos = { { tipo = "recoger", objeto = "cadencia_corona", n = 1, texto = "Apunta la cadencia del Faro de la Corona (usa la placa, 2 s)" } },
		recompensa = { exp = 52000, oro = 780 },
		intro = "En el Faro de la Corona hay una placa con la cadencia: uno y cuatro. Apúntala: es la octava hoja del portulano.", progreso = "La placa de cadencia está dentro del faro, en la punta del espigón.",
		final = "Uno y cuatro. La octava hoja. Ya solo falta una: la del Umbral.",
	},
	{
		id = "ards10", nombre = "Ecos de la corte", zona = Z, da = "Ramiro", recibe = "Ramiro", nivel = 85, nivelRec = 85, previa = "ard5",
		objetivos = { { tipo = "matar", monstruo = "Eco de Cortesano", n = 10, texto = "Ecos de cortesano" } },
		recompensa = { exp = 54000, oro = 800 },
		intro = "En los Arrabales y en la Colina se pasean los ecos de los cortesanos, repitiendo lo último que dijeron. Diez que callen.", progreso = "Los ecos rondan los Arrabales, el Coto, la Colina y el primer piso de las Catacumbas.",
		final = "Diez ecos menos. «Sí, señor Regente.» Es lo único que sabían decir.",
	},
	{
		id = "ards11", nombre = "Polvo de hueso", zona = Z, da = "Ines", recibe = "Ines", nivel = 85, nivelRec = 85, previa = "ard5",
		objetivos = { { tipo = "recoger", objeto = "urna_hueso", n = 6, texto = "Polvo de hueso de los sarcófagos de la Sala del Escrutinio (Catacumbas, piso 3)" } },
		recompensa = { exp = 52000, oro = 780 },
		intro = "Para las heridas que no cierran necesito polvo de hueso de los sarcófagos del Jurado. Seis.", progreso = "La Sala del Escrutinio es el tercer piso de las Catacumbas, con un campamento.",
		final = "Seis. Molido, cierra cualquier herida. Es lo único bueno que dejó aquel Jurado.",
	},
	{
		id = "ards12", nombre = "Séquito compartido", zona = Z, da = "Fabian", recibe = "Fabian", nivel = 86, nivelRec = 86, previa = "ard3",
		objetivos = { { tipo = "recoger", objeto = "sequito_compartido", n = 1, texto = "Cumple un decreto de Séquito con otro jugador a tu lado" } },
		recompensa = { exp = 54000, oro = 800 },
		intro = "Un pendón no es compañía. Busca a alguien y cumple Séquito a su lado.", progreso = "Cuando la Voz dicte Séquito, quédate a tres pasos de otro jugador todo el decreto.",
		final = "Así se hacía antes de la Voz: nadie iba solo porque no quería, no porque se lo mandaran.",
	},
	{
		id = "ards13", nombre = "El Gran Chambelán", zona = Z, da = "Clemente", recibe = "Clemente", nivel = 87, nivelRec = 87, previa = "ard8",
		objetivos = { { tipo = "matar", monstruo = "El Gran Chambelan", n = 1, texto = "El Gran Chambelán, en la Plaza de las Proclamas", donde = punto("chambelan", 4) } },
		recompensa = { exp = 62000, oro = 860, elegir = porClase(E82, 1, "cuerpo", "arma") },
		intro = "Cada tres cuartos de hora, los atriles de la plaza callan y el Gran Chambelán abre audiencia. Dicen que no deja subir a nadie al Palacio. Que deje de hacerlo.", progreso = "El Gran Chambelán aparece en la Plaza de las Proclamas. Matad primero a sus Ujieres.",
		final = "Ni el protocolo se libra de caer. Lo apunto. En un papel que no voy a copiar.",
	},
	{
		id = "ards14", nombre = "Barcas varadas", zona = Z, da = "Matilde", recibe = "Matilde", nivel = 87, nivelRec = 87, previa = "ard5",
		objetivos = { { tipo = "recoger", objeto = "cuaderno_barca", n = 4, texto = "Cuadernos de las barcas varadas de la Costa" } },
		recompensa = { exp = 50000, oro = 780 },
		intro = "Las barcas varadas en la costa salían cada noche a ver el Faro de la Corona. Tráeme cuatro cuadernos: quiero saber qué vieron.", progreso = "Las barcas están en la Costa de la Corona, al este y al oeste del puerto.",
		final = "«La Corona brilló más que nunca. Luego se apagaron los nueve.» Los cuatro dicen lo mismo.",
	},
	{
		id = "ards15", nombre = "Vino de otoño", zona = Z, da = "Leonor", recibe = "Leonor", nivel = 88, nivelRec = 88, previa = "ards1",
		objetivos = { { tipo = "recoger", objeto = "racimo_seco", n = 8, texto = "Racimos secos de los Viñedos Muertos" } },
		recompensa = { exp = 44000, oro = 720 },
		intro = "Los racimos de los viñedos se secaron en la cepa la Noche de las Cenizas y ahí siguen. Ocho, y te hago vino de otoño.", progreso = "Las cepas con racimos secos están en los Viñedos Muertos, al este.",
		final = "Vino de otoño. Mi abuela lo hacía igual. Ahora puedo decirlo: Aurora lo hacía igual.",
	},
	{
		id = "ards16", nombre = "El Umbral", zona = Z, da = "Vera", recibe = "Vera", nivel = 90, nivelRec = 90, previa = "ard11",
		objetivos = { { tipo = "hablar", npc = "Lope", texto = "Pregunta a Lope, en Rocavento, por el Umbral y las sendas del este" } },
		recompensa = { exp = 66000, oro = 860 },
		intro = "El Regente habló del Umbral. Lope vigila las sendas del este de las Mesetas. Pregúntale qué hay más allá.", progreso = "Lope está en el mojón de los Cartógrafos de Rocavento (Mesetas del Viento Roto).",
		final = "«Basalto, una grieta que humea y una torre sobre ella. Los Buscadores del Cónclave van hacia allí.» Lope lo tenía apuntado desde hace meses. El Umbral.",
	},

	-- Encargos diarios del atril de Ardamar ---------------------------------------------------------------------------
	{
		id = "ard_d1", nombre = "Cera del día", zona = Z,
		da = "tablon:ardamar", recibe = "tablon:ardamar", nivel = 81, nivelRec = 81, previa = "ard3", repetible = "diaria",
		objetivos = { { tipo = "traer", item = SELLO, n = 4, texto = "Sellos de cera (se entregan)" } },
		recompensa = { exp = 49000, oro = 700 },
		intro = "SE PIDE. Cuatro sellos de cera para los decretos de mañana. Cobrar en este atril. (Un encargo por día.)", progreso = "Los sellos se ganan cumpliendo decretos al raso.",
		final = "La paga, y una nota de Fabián: «con recibo».",
	},
	{
		id = "ard_d2", nombre = "Bajo amparo", zona = Z,
		da = "tablon:ardamar", recibe = "tablon:ardamar", nivel = 82, nivelRec = 82, previa = "ard3", repetible = "diaria",
		objetivos = {
			{ tipo = "recoger", objeto = "decreto_cumplido", n = 1, texto = "Cumple un decreto de la Voz" },
			{ tipo = "recoger", objeto = "amparado_mata", n = 6, texto = "Monstruos de Ardamar, estando Amparado" },
		},
		recompensa = { exp = 49000, oro = 720 },
		intro = "SE PIDE. Un decreto cumplido y seis piezas de caza con el amparo encima. Cobrar en este atril. (Un encargo por día.)", progreso = "Al cumplir un decreto quedas Amparado cinco minutos.",
		final = "La paga de la Guardia de la Puerta.",
	},
	{
		id = "ard_d3", nombre = "La jauría", zona = Z,
		da = "tablon:ardamar", recibe = "tablon:ardamar", nivel = 81, nivelRec = 81, previa = "ard2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Lobo del Coto", n = 14, texto = "Lobos del Coto" } },
		recompensa = { exp = 49000, oro = 700 },
		intro = "SE PIDE. Catorce lobos del Coto menos. Cobrar en este atril. (Un encargo por día.)", progreso = "En el Coto Real, la Campiña y los Viñedos.",
		final = "La paga, y una nota de Bernardo: «guárdame los colmillos».",
	},
	{
		id = "ard_d4", nombre = "Piedra que anda", zona = Z,
		da = "tablon:ardamar", recibe = "tablon:ardamar", nivel = 86, nivelRec = 86, previa = "ard8", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Estatua de la Avenida", n = 12, texto = "Estatuas de la Avenida" } },
		recompensa = { exp = 49000, oro = 740 },
		intro = "SE PIDE. Doce estatuas de la Avenida, que no bajen a la ciudad. Cobrar en este atril. (Un encargo por día.)", progreso = "En la Colina de la Corona y en el tercer piso de las Catacumbas.",
		final = "La paga, y una nota de Matilde: «sin nombre no se van a quejar».",
	},
	{
		id = "ard_d5", nombre = "Relevo en la Colina", zona = Z,
		da = "tablon:ardamar", recibe = "tablon:ardamar", nivel = 87, nivelRec = 87, previa = "ard8", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Caballero de la Regencia", n = 10, texto = "Caballeros de la Regencia" } },
		recompensa = { exp = 49000, oro = 740 },
		intro = "SE PIDE. Diez caballeros de la Regencia: que descansen, que la guardia ya no hace falta. Cobrar en este atril. (Un encargo por día.)", progreso = "En la Ciudad Alta, sobre la Colina.",
		final = "La paga del capitán: «que descansen».",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E82, "Misiones: Ruinas de Ardamar (nivel 82)" }, { E88, "Misiones: Ruinas de Ardamar (nivel 88)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
