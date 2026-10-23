-- Misiones secundarias memorables y encargos de Vigilia (Etapa B, cierre de las regiones 1-2, 23-oct; vault
-- OT-MMO/lore/etapa-b-cierre.md). Condición de la Biblia (§13): «al menos una misión secundaria memorable» por región.
--   Región 1 · «Bruma» (Aldea del Molino, niveles 4-7): la perra de Nela se la llevaron los furtivos para hacerla
--     rastreadora. Se rescata VIVA: al soltarla de la estaca te sigue y hay que llevarla hasta la Aldea; si la hieren
--     de muerte, huye de vuelta al campamento y hay que volver a soltarla.
--   Región 2 · «La galería de tiza» (Mina de Hondahierro, niveles 14-16): alguien deja marcas de tiza en la mina. No
--     es un fantasma: es Ugra, una orca que los Colmillos tenían encadenada y que aprendió a marcar caminos de Bertel,
--     el compañero de Dunmar. Semilla de los Libres de Hondahierro (Biblia §7). Ugra vive en un escondite de la mina
--     que añade el mapa de la Etapa B (cerrar_etapa_b.mts): sin ese mapa publicado la cadena no se ofrece.
--   Tablón de Vigilia (misiones.lua, «tablon:vigilia»): dos encargos diarios.
-- Regla de la Biblia §5 para el tramo 1-20: problemas materiales y cercanos; NUNCA se dice qué es el Pozo.
-- Formato de cada misión: misiones/datos.lua. Se AÑADE a Misiones.LISTA y Misiones.NODOS (Canary carga sin orden fijo).
-- Posiciones (nodos, NPC): las elige y comprueba cerrar_etapa_b.mts (construccion.json → etapa_b_cierre).
-- Experiencia: región 1 +900 (7 470 → 8 370) y región 2 +4 900 (62 000 → 66 900); los encargos diarios no cuentan.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}
Misiones.NODOS = Misiones.NODOS or {}

local ALDEA = { 1372, 1372, 1410, 1398, 7 }
local UGRA = Position(1586, 1218, 8) -- escondite de Ugra (mapa de la Etapa B)
local function escondite()
	local t = Tile(UGRA)
	return t ~= nil and t:getGround() ~= nil
end

-- Bruma: la perra rescatada sigue al jugador (invocación sin experiencia). Una por jugador.
Bruma = Bruma or {}
local PERRA = "Bruma"
local escolta = {} -- [guid] = { id = criatura, pid = jugador }

local function perraDe(player)
	local e = escolta[player:getGuid()]
	local c = e and Creature(e.id)
	if c and c:getMaster() and c:getMaster():getId() == player:getId() then
		return c
	end
	escolta[player:getGuid()] = nil
	return nil
end

function Bruma.conmigo(player)
	return perraDe(player) ~= nil
end

function Bruma.soltar(player)
	if perraDe(player) then
		return
	end
	local perra = Game.createMonster(PERRA, player:getPosition(), true, true, player)
	if not perra then
		Misiones.reiniciarObjetivo(player, "pia_jaula", 1)
		return player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("No hay sitio para Bruma aquí: prueba otra vez desde otra casilla."))
	end
	perra:registerEvent("BrumaMuerte")
	escolta[player:getGuid()] = { id = perra:getId(), pid = player:getId() }
	perra:getPosition():sendMagicEffect(CONST_ME_HEARTS)
	Cine.dialogo({ player }, "Bruma", 32, "*La perra tiembla, te huele la mano y menea la cola. No se separa de ti.*", 4000)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("Bruma te sigue. Llévala sana y salva a la Aldea del Molino: si la hieren de muerte, huirá de vuelta al campamento."))
end

function Bruma.despedir(player)
	local perra = perraDe(player)
	if perra then
		perra:getPosition():sendMagicEffect(CONST_ME_HEARTS)
		perra:remove()
	end
	escolta[player:getGuid()] = nil
end

local muerte = CreatureEvent("BrumaMuerte")
function muerte.onDeath(creature)
	for guid, e in pairs(escolta) do
		if e.id == creature:getId() then
			escolta[guid] = nil
			local p = Player(e.pid)
			-- ya en la Aldea (objetivo 2 cumplido) no se escapa: solo falta hablar con Nela
			if p and Misiones.progreso(p, "pia_jaula", 2) == 0 and Misiones.reiniciarObjetivo(p, "pia_jaula", 1) then
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("Bruma aúlla y huye entre los árboles, de vuelta a la estaca del campamento. Vuelve a soltarla."))
			end
		end
	end
	return true
end
muerte:register()

-- La invocación no cambia de piso ni se queda atrás: si se aleja más de 7 casillas, vuelve junto a la jugadora.
local seguir = GlobalEvent("BrumaSeguir")
function seguir.onThink(interval)
	for guid, e in pairs(escolta) do
		local p, c = Player(e.pid), Creature(e.id)
		if not p or not c then
			escolta[guid] = nil
			if c then
				c:remove()
			end
		elseif c:getPosition().z ~= p:getPosition().z or c:getPosition():getDistance(p:getPosition()) > 7 then
			c:teleportTo(p:getPosition(), true)
		end
	end
	return true
end
seguir:interval(2000)
seguir:register()

-- Al volver a entrar, la perra ya no está (las invocaciones no se guardan): hay que volver a soltarla.
local entrar = CreatureEvent("BrumaLogin")
function entrar.onLogin(player)
	addEvent(function(pid)
		local p = Player(pid)
		if p and Misiones.enCurso and Misiones.enCurso(p, "pia_jaula") and Misiones.progreso(p, "pia_jaula", 2) == 0
			and Misiones.reiniciarObjetivo(p, "pia_jaula", 1) then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("Bruma volvió al campamento furtivo mientras no estabas. Vuelve a soltarla."))
		end
	end, 2500, player:getId())
	return true
end
entrar:register()

local salir = CreatureEvent("BrumaLogout")
function salir.onLogout(player)
	Bruma.despedir(player)
	return true
end
salir:register()

local LISTA = {
	-- Región 1 · «Bruma» (Aldea del Molino → Campamento furtivo) --------------------------------------------------------
	{
		id = "pia_bruma", nombre = "¿Dónde está Bruma?", zona = "Aldea del Molino", cadena = "Bruma",
		da = "Nela", recibe = "Edda", nivel = 4, nivelRec = 5, previa = "faro4",
		objetivos = { { tipo = "hablar", npc = "Edda", texto = "Pregunta a Edda, en la Torre del Linde, si vio a Bruma" } },
		recompensa = { exp = 150, oro = 10 },
		intro = "¿Has visto a Bruma? Es mi perra: negra, con una mancha blanca en el ojo izquierdo. Hace tres noches la saqué con las ovejas al arroyo y por la mañana solo quedaba la cuerda... cortada. Con cuchillo. Mi padre dice que se la llevaron los lobos, pero los lobos no cortan cuerdas. Edda lo ve todo desde su torre. ¿Le preguntas por mí?",
		progreso = "La Torre del Linde está al oeste de la Aldea, siguiendo el camino. Edda sabrá algo.",
		final = "¿Una perra negra con una mancha en el ojo? No la vi, pero sé quién se lleva perros. Los furtivos del sur roban los de las granjas, los atan a una estaca y los matan de hambre hasta que rastrean lo que les pidan. A los que no aprenden... mejor no te lo cuento. Si Bruma sigue viva, está en su campamento.",
	},
	{
		id = "pia_rastro", nombre = "Huellas en el barro", zona = "Bosque del Tuerto", cadena = "Bruma",
		da = "Edda", recibe = "Edda", nivel = 5, nivelRec = 6, previa = "pia_bruma",
		objetivos = {
			{ tipo = "recoger", objeto = "huellas", n = 4, texto = "Huellas de perra en la Senda del Campamento" },
			{ tipo = "matar", monstruo = "Cazador Furtivo", n = 4, texto = "Cazadores furtivos (a los perros, ni tocarlos)" },
		},
		recompensa = { exp = 300, oro = 20 },
		intro = "Antes de meterte en ese campamento, asegúrate de que está ahí. La senda sale al sur del Camino del Tuerto: busca huellas de perro en el barro, pequeñas, de una pata que arrastra. Y quítame de en medio a unos cuantos furtivos. A los perros no los toques: ellos no eligieron.",
		progreso = "La Senda del Campamento sale hacia el sur desde el Camino del Tuerto, pasado el cruce de la cueva. El campamento furtivo está al final.",
		final = "Cuatro huellas, y una pata que arrastra... Esa es tu perra, y está viva. La tendrán atada a la estaca, en el centro del campamento, donde atan a las que aún muerden. Suéltala y llévala a casa. Y no corras: va a estar asustada.",
	},
	{
		id = "pia_jaula", nombre = "La estaca del campamento", zona = "Bosque del Tuerto", cadena = "Bruma",
		da = "Edda", recibe = "Nela", nivel = 5, nivelRec = 7, previa = "pia_rastro",
		objetivos = {
			{ tipo = "recoger", objeto = "jaula", n = 1, texto = "Suelta a Bruma de la estaca del campamento furtivo", alCumplir = function(player) Bruma.soltar(player) end },
			{ tipo = "llegar", area = ALDEA, texto = "Lleva a Bruma, sana y salva, a la Aldea del Molino", si = function(player) return Bruma.conmigo(player) end },
		},
		recompensa = { exp = 450, oro = 40, objetos = { { 7876, 3, "poción de vida pequeña" } } },
		intro = "La estaca está en el centro del campamento furtivo. Corta la cadena y Bruma te seguirá; si los furtivos la hieren de muerte, huirá otra vez al campamento y tendrás que volver a por ella. Llévala hasta la Aldea, con Nela.",
		progreso = "La estaca está en el centro del campamento furtivo, al sur del Camino del Tuerto. Con Bruma a tu lado, vuelve a la Aldea del Molino.",
		final = "¡¡Bruma!! ...Está flaca, y tiene marcas de la cuerda en el cuello. Pero me ha reconocido. Me ha reconocido. Gracias. Mi padre dice que no tenemos con qué pagarte; yo te doy lo que Aldo me da para cuando me pierdo en el bosque. Y una cosa más: Edda dice que los otros perros del campamento también eran de alguien. Algún día los traeremos a todos.",
		alCompletar = function(player)
			Bruma.despedir(player)
			Cine.escena({ player }, {
				{ en = 0, franjas = true },
				{ en = 300, titulo = { "BRUMA", "vuelve a casa", 3500 } },
				{ en = 4000, franjas = false },
			})
		end,
	},

	-- Región 2 · «La galería de tiza» (Mina de Hondahierro) --------------------------------------------------------------
	{
		id = "ugra1", nombre = "Marcas de tiza", zona = "Tierras Altas", cadena = "La galería de tiza",
		da = "Dunmar", recibe = "Ugra", nivel = 14, nivelRec = 15, previa = "dun2", disponibleSi = escondite,
		objetivos = {
			{ tipo = "recoger", objeto = "tiza", n = 5, texto = "Piedras marcadas con tiza en el primer piso de la mina" },
			{ tipo = "hablar", npc = "Ugra", texto = "Sigue las marcas hasta donde terminan" },
		},
		recompensa = { exp = 1500, oro = 50 },
		intro = "Te voy a contar algo y no te rías. Cuando bajaste a por mis herramientas, ¿viste piedras con rayas de tiza? Flechas, cruces... Así marcaba Bertel, mi compañero, las galerías seguras. Bertel se quedó abajo cuando llegaron los orcos, hace dos inviernos. Y las marcas son nuevas. Síguelas y dime quién las pinta. O qué.",
		progreso = "Las piedras marcadas están en el primer piso de la mina, entre la boca y el almacén. La última flecha apunta al oeste del almacén.",
		final = "No grites. No grites, ¿sí? Soy yo la que pinta. Ugra. Los Colmillos me trajeron con cadenas, como trajeron a los tuyos, para picar donde ellos no quieren. Un viejo humano, Bertel, me enseñó a marcar: flecha es camino, cruz es orco. Él ya no salió de las celdas.",
	},
	{
		id = "ugra2", nombre = "Los grilletes", zona = "Tierras Altas", cadena = "La galería de tiza",
		da = "Ugra", recibe = "Ugra", nivel = 15, nivelRec = 16, previa = "ugra1", disponibleSi = escondite,
		objetivos = {
			{ tipo = "recoger", objeto = "grilletes", n = 3, texto = "Rompe los grilletes de las celdas del tercer piso" },
			{ tipo = "matar", monstruo = "Orco Berserker", n = 5, texto = "Carceleros berserkers del tercer piso" },
		},
		recompensa = { exp = 2200, oro = 70 },
		intro = "Abajo, en las celdas del tercer piso, quedan tres. Dos orcos de otro clan y un chico de la costa que no habla. Yo no puedo romper hierro; tú sí. Los berserkers hacen de carceleros: si caen, nadie los perseguirá por mis marcas.",
		progreso = "Las celdas están en el tercer piso, al oeste del salón del Rompehielos. Rompe los tres grilletes.",
		final = "Ya están arriba, siguiendo mis flechas. Libres. Toma esto: Bertel me lo dio antes de morir, para que se lo llevara a «el viejo de la boca de la mina». Una medalla de minero, con su nombre. Yo no puedo salir a dársela: me matarían antes de abrir la boca.",
	},
	{
		id = "ugra3", nombre = "Lo que dejó Bertel", zona = "Tierras Altas", cadena = "La galería de tiza",
		da = "Ugra", recibe = "Dunmar", nivel = 15, nivelRec = 16, previa = "ugra2", disponibleSi = escondite,
		objetivos = { { tipo = "hablar", npc = "Dunmar", texto = "Lleva a Dunmar la medalla de Bertel" } },
		recompensa = { exp = 1200, oro = 60, objetos = { { 7876, 3, "poción de vida pequeña" }, { 268, 2, "poción de maná" } } },
		intro = "Llévasela a Dunmar. Y dile... dile que las marcas las seguiré pintando. Para quien quiera salir.",
		progreso = "Dunmar acampa delante de la boca de la mina.",
		final = "La medalla de Bertel. ...Treinta años picando juntos y lo que me vuelve es esto, de manos de una orca. Dos inviernos maldiciendo a todos los orcos, y una de ellos le daba la mano en la oscuridad. Dile a Ugra que no pinte más para esconderse: si quieren picar conmigo, aquí hay sitio. Nadie los volverá a llamar esclavos. Serán libres de Hondahierro, como lo fui yo.",
		alCompletar = function(player)
			Cine.escena({ player }, {
				{ en = 0, franjas = true },
				{ en = 300, titulo = { "LIBRES DE HONDAHIERRO", "la tiza de Bertel sigue marcando el camino", 4000 } },
				{ en = 4500, franjas = false },
			})
		end,
	},

	-- Tablón de Vigilia: encargos diarios -------------------------------------------------------------------------------
	{
		id = "vig_ratas", nombre = "Ratas en la cloaca", zona = "Vigilia",
		da = "tablon:vigilia", recibe = "tablon:vigilia", nivel = 1, nivelRec = 2, previa = "faro1", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Rata", n = 8, texto = "Ratas de la cloaca de Vigilia" } },
		recompensa = { exp = 60, oro = 20 },
		intro = "SE PAGA. Las ratas de la cloaca suben por las rejillas hasta las despensas del puerto. Ocho ratas menos y la Liga del Puerto paga la ronda. Las rejillas están junto a la plaza del templo y en el malecón. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue clavado en el tablón: ocho ratas, abajo, en la cloaca de Vigilia.",
		final = "Alguien ha dejado unas monedas clavadas junto al encargo, envueltas en un papel con el sello de la Liga del Puerto.",
	},
	{
		id = "vig_fardos", nombre = "Fardos sin dueño", zona = "Vigilia",
		da = "tablon:vigilia", recibe = "tablon:vigilia", nivel = 7, nivelRec = 9, previa = "bosque3", repetible = "diaria",
		objetivos = { { tipo = "botin", monstruo = "Contrabandista", n = 4, prob = 50, texto = "Fardos robados del malecón" } },
		recompensa = { exp = 350, oro = 45 },
		intro = "SE PAGA. Del malecón siguen desapareciendo fardos: sal, aceite, cuerda. Los encontraréis en la Cueva de los Contrabandistas, al noroeste del bosque; los del segundo piso guardan lo mejor. Cuatro fardos y la Liga paga. Cobrar en este tablón. (Un encargo por día.)",
		progreso = "El encargo sigue en el tablón: cuatro fardos de los contrabandistas de la cueva del bosque.",
		final = "Una bolsa de monedas espera junto al encargo, con una nota de la Liga del Puerto: «Para quien devuelve lo que no es suyo».",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end

-- Nodos de «recoger» (cerrar_etapa_b.mts → construccion.json, etapa_b_cierre.nodos). Nombres en español al mirarlos.
local function nodos(clave, item, verbo, nombre, descripcion, lista)
	for _, p in ipairs(lista) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = item, verbo = verbo, nombre = nombre, descripcion = descripcion, pos = Position(p[1], p[2], p[3]) }
	end
end
-- (piedras y no la mancha de barro 1066: un objeto «bottom» no se puede usar desde el cliente)
nodos("huellas", 1858, "Siguiendo el rastro", "piedras con huellas de perro", "Barro entre las piedras con huellas pequeñas. Una de las patas arrastra.",
	{ { 1231, 1405, 7 }, { 1230, 1410, 7 }, { 1229, 1416, 7 }, { 1226, 1422, 7 } })
nodos("jaula", 5471, "Cortando la cadena", "estaca con cadena", "Una cadena corta clavada al suelo. Aquí atan a los perros que aún muerden.",
	{ { 1217, 1438, 7 } })
Misiones.NODOS[#Misiones.NODOS].espera = 0 -- si Bruma se escapa, se la puede volver a soltar enseguida
nodos("tiza", 1855, "Leyendo la marca", "piedra marcada con tiza", "Una flecha de tiza, reciente, que apunta hacia el fondo de la galería.",
	{ { 1606, 1194, 8 }, { 1605, 1199, 8 }, { 1603, 1205, 8 }, { 1603, 1210, 8 }, { 1599, 1214, 8 } })
nodos("grilletes", 5480, "Rompiendo los grilletes", "grilletes", "Hierro orco, viejo y oxidado, con la marca de los Colmillos.",
	{ { 1601, 1124, 10 }, { 1606, 1123, 10 }, { 1603, 1129, 10 } })
