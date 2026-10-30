-- Misiones de la Isla de la Raíz Antigua (región 6, nivel 50-60, al oeste-suroeste, solo en barco). Plano: vault
-- OT-MMO/mapas/region-6/plano.md §8. 65 % de las 1 409 500 del tramo = 916 000: cadena «El hilo que se puede soltar» (12,
-- 470 000), 16 secundarias (350 000, con «El tronco verde» como la memorable) y 5 encargos diarios del atril de
-- Raízpuerto (96 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade raiz/plano.lua (generado por construir_raiz.mts); el Lazo cuenta desde raiz/lazo.lua
-- (Misiones.recogerExterno: «juramento», «ligado_mantis», «lazo_lobo», «lazo_bosque») y la Cámara del Cincel del
-- Santuario da el tercer «sello_lampara» (santuario/santuario.lua). Áreas de «llegar»: RaizPlano.areas.
-- Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado). Equipo a elegir: nivel 54
-- y 58 («Guardián de Corteza»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_RAIZ → otmmo_equipo.
-- Raízpuerto es una ciudad ELFA (temática de raza). Reacción por raza en los NPC (npcs/raiz.lua), sin experiencia extra.
-- Pistas narrativas (§9): la Raíz contiene con un pacto voluntario y compartido; todo juramento se puede soltar
-- («hasta que se pida soltar»); alguien talló «y no volverá» y cobró desde el otro lado del mar con el sello de una
-- balanza dentro de una lámpara apagada (la tasación). Decisión 15.8: nunca Pozo, Cónclave ni Edric; el Tallador, sin
-- nombre (15.4).

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = RaizPlano and RaizPlano.npc and RaizPlano.npc.Aralia
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = RaizPlano and RaizPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = RaizPlano and RaizPlano[nombre]
		if k == 4 then return r or 3 end
		return p and p[k] or 0
	end })
end
local function marca(storage, texto)
	return function(player)
		player:setStorageValue(storage, 1)
		if texto then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto)) end   -- cp1252 (el cliente no lee UTF-8)
	end
end
local ST_SEMILLA, ST_NOGAL = 47260, 47261

local E54 = {
	tela = { cuerpo = { 825, "túnica de hoja de plata" } },
	cuero = { cuerpo = { 22085, "jubón de corteza" } },
	placas = { cuerpo = { 3399, "malla de la Raíz" }, cabeza = { 9382, "yelmo de la hiedra" } },
	arma = { [4] = { 7391, "espada del guardabosques" }, [3] = { 25735, "estrella de hoja" }, [2] = { 16117, "vara de musgo" }, [1] = { 16096, "varita del juramento" } },
}
local E58 = {
	tela = { cuerpo = { 824, "manto de la Raíz" } },
	cuero = { cuerpo = { 3394, "coraza de los Guardabosques" } },
	placas = { cuerpo = { 3360, "peto del Esqueje" }, cabeza = { 26187, "corona de hojas" }, piernas = { 3363, "grebas de corteza" } },
	arma = { [4] = { 11657, "hoja del Podador" }, [3] = { 8028, "arco de los juramentos" }, [2] = { 16118, "vara del Esqueje" }, [1] = { 16115, "varita de savia" } },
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
local Z = "Isla de la Raíz Antigua"
local CADENA = "El hilo que se puede soltar"

local LISTA = {
	-- Cadena principal «El hilo que se puede soltar» -------------------------------------------------------------------
	{
		id = "raiz1", nombre = "La copa sobre la niebla", zona = Z, cadena = CADENA,
		da = "Hesper", recibe = "Madre Hiedra", nivel = 50, nivelRec = 50, previa = "cic12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("raizpuerto"), texto = "Cruza en La Perseverante y llega a Raízpuerto" } },
		recompensa = { exp = 24000, oro = 250 },
		intro = "Con tu lente en el farol, la niebla se abrió y al oeste vi una copa verde enorme sobre las nubes. Hay una isla, y en ella gente que no recibe a nadie. A mí me dejaron amarrar. Sube a La Perseverante desde el muelle y pregunta por Madre Hiedra.",
		progreso = "La Perseverante zarpa del muelle sur de Hollín Alto: usa su poste (60 monedas). Al otro lado, el Embarcadero de la Raíz y Raízpuerto.",
		final = "Te trae la que cruza con la cadencia. Aquí el mar no se cruza: se pide. Siéntate, forastero, y aprende antes de tomar nada.",
	},
	{
		id = "raiz2", nombre = "Lo que se jura aquí", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Enebro", nivel = 50, nivelRec = 50, previa = "raiz1",
		objetivos = {
			{ tipo = "matar", monstruo = "Retono Arraigado", n = 14, texto = "Retoños arraigados" },
			{ tipo = "matar", monstruo = "Zarcillo Errante", n = 10, texto = "Zarcillos errantes" },
		},
		recompensa = { exp = 30000, oro = 270 },
		intro = "Los retoños y los zarcillos se han vuelto locos desde que la ceniza avanza. Ayuda a los guardabosques en la Ribera y en los Mil Troncos. Enebro te explicará el pacto mejor que yo: él lo defiende cada día.",
		progreso = "Los retoños arraigados viven en la Ribera de las Lianas y en el Bosque de los Mil Troncos; los zarcillos, en el bosque.",
		final = "Cada elfo, al hacerse adulto, jura un recuerdo a la Raíz, y la Raíz lo guarda. No se pierde: se presta. Por eso aquí nadie carga solo.",
	},
	{
		id = "raiz3", nombre = "Piedra de juramento", zona = Z, cadena = CADENA,
		da = "Enebro", recibe = "Enebro", nivel = 51, nivelRec = 51, previa = "raiz2",
		objetivos = {
			{ tipo = "recoger", objeto = "juramento", n = 3, texto = "Jura en tres Piedras de Juramento distintas (úsalas, 2 s)" },
			{ tipo = "recoger", objeto = "ligado_mantis", n = 10, texto = "Mantis de hoja, estando Ligado a una piedra" },
		},
		recompensa = { exp = 32000, oro = 280 },
		intro = "Jura en una piedra y quedarás Ligado a ella. Si otro jura en la misma y estáis cerca, el golpe que recibe uno se reparte entre los dos. Prueba en tres piedras y caza mantis así, Ligado. Y recuerda: si un Ligado cae, el hilo se rompe y deja ceniza.",
		progreso = "Hay Piedras de Juramento en la Ribera, en el círculo de los Claros, en el bosque, en la Cañada y en las Calvas. Las mantis, en la Ribera y la Cañada.",
		final = "Lo has sentido: no pega más, no cura más, solo aguanta más. Y has visto qué deja un juramento roto. Esa es la lección de la isla.",
	},
	{
		id = "raiz4", nombre = "Savia que no se pierde", zona = Z, cadena = CADENA,
		da = "Enebro", recibe = "Sauco", nivel = 52, nivelRec = 52, previa = "raiz3",
		objetivos = {
			{ tipo = "recoger", objeto = "savia", n = 6, texto = "Frascos de savia ámbar de la Ribera y los Mil Troncos" },
			{ tipo = "matar", monstruo = "Oso de Musgo", n = 10, texto = "Osos de musgo" },
		},
		recompensa = { exp = 34000, oro = 290, elegir = porClase(E54, 1, "cuerpo", "arma") },
		intro = "Saúco, el herbolario, necesita savia. Brota en los troncos de la Ribera y del bosque, pero los osos de musgo no dejan acercarse. Seis frascos.",
		progreso = "La savia ámbar asoma en la Ribera de las Lianas y en los Mil Troncos (y en las Galerías de Savia de la Senda). Los osos, en el bosque y los Claros.",
		final = "La savia es lo que la Raíz devuelve del recuerdo jurado. No desaparece: se vuelve savia. Aquí lo dado no se pierde, se guarda.",
	},
	{
		id = "raiz5", nombre = "Los que salieron al bosque", zona = Z, cadena = CADENA,
		da = "Sauco", recibe = "Enebro", nivel = 53, nivelRec = 53, previa = "raiz4",
		objetivos = { { tipo = "matar", monstruo = "Olvidado", n = 12, texto = "Olvidados de los Claros y las Calvas" } },
		recompensa = { exp = 36000, oro = 300 },
		intro = "Los Olvidados atacan a quien entra en los Claros. Enebro te dirá quiénes eran. Doce. No los odies.",
		progreso = "Los Olvidados vagan por los Claros de los Juramentos y por las Calvas, al oeste.",
		final = "Eran guardabosques. A todos se les cortó el juramento y no recuerdan su nombre. No son monstruos: son vecinos.",
	},
	{
		id = "raiz6", nombre = "La Senda de la Raíz Hueca", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Tilo", nivel = 54, nivelRec = 54, previa = "raiz5",
		objetivos = {
			{ tipo = "llegar", area = area("senda_z11"), texto = "Baja a la Cisterna Verde, el cuarto piso de la Senda" },
			{ tipo = "recoger", objeto = "talla", n = 3, texto = "Copia tres tallas de juramento de la Cisterna" },
		},
		recompensa = { exp = 38000, oro = 310 },
		intro = "Bajo los Claros las raíces del árbol grande forman galerías: la Senda de la Raíz Hueca. Los guardabosques guardaban allí los juramentos viejos, tallados en la madera. Baja hasta la Cisterna y copia tres. Llévaselas a Tilo, que lee la letra vieja.",
		progreso = "La boca de la Senda es una raíz caída en los Mil Troncos, al noroeste del camino. La Cisterna Verde es el cuarto piso.",
		final = "Mira este final: «y no volverá». Los juramentos de la isla no terminan así. Algo no cuadra.",
	},
	{
		id = "raiz7", nombre = "Una línea de más", zona = Z, cadena = CADENA,
		da = "Tilo", recibe = "Tilo", nivel = 55, nivelRec = 55, previa = "raiz6",
		objetivos = {
			{ tipo = "recoger", objeto = "talla_copia", n = 5, texto = "Copia cinco tallas del Cementerio de Juramentos (el tercer piso)" },
			{ tipo = "matar", monstruo = "Eco de Juramento", n = 10, texto = "Ecos de juramento" },
		},
		recompensa = { exp = 38000, oro = 320 },
		intro = "En el tercer piso de la Senda, el Cementerio de Juramentos, hay cientos de tallas. Copia cinco más. Los Ecos se levantan de los juramentos rotos: ten cuidado.",
		progreso = "El Cementerio de Juramentos es el tercer piso de la Senda; los Ecos rondan allí, en el Nudo y en las Calvas.",
		final = "El original termina «hasta que se pida soltar». Las copias, «y no volverá». Alguien añadió una línea. A cientos de juramentos.",
	},
	{
		id = "raiz8", nombre = "Fresno el Olvidado", zona = Z, cadena = CADENA,
		da = "Enebro", recibe = "Madre Hiedra", nivel = 56, nivelRec = 56, previa = "raiz7",
		objetivos = {
			{ tipo = "matar", monstruo = "Fresno el Olvidado", n = 1, texto = "Fresno el Olvidado, en su campamento de las Calvas", donde = punto("fresno") },
			{ tipo = "botin", monstruo = "Fresno el Olvidado", n = 1, prob = 100, texto = "La tablilla del Tallador" },
		},
		recompensa = { exp = 42000, oro = 340, elegir = porClase(E54, 1, "cabeza", "arma") },
		intro = "Fresno era el mejor de mis guardabosques. Ahora manda a los Olvidados desde un campamento en las Calvas, y lleva algo escrito en el brazo. Tráeme lo que lleve encima. Hiedra sabrá leerlo.",
		progreso = "El campamento de Fresno está en las Calvas, al oeste. Vuelve cada diez minutos.",
		final = "Una tablilla con un sello: una balanza dentro de una lámpara apagada. El Tallador cobró por cada línea, «desde el otro lado del mar». Y Fresno llevaba el juramento falso en la piel.",
	},
	{
		id = "raiz9", nombre = "Mudar la corteza", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Sauco", nivel = 57, nivelRec = 57, previa = "raiz8",
		objetivos = {
			{ tipo = "recoger", objeto = "retono", n = 5, texto = "Replanta retoños sanos en las manchas de ceniza de las Calvas" },
			{ tipo = "matar", monstruo = "Driada Marchita", n = 10, texto = "Dríadas marchitas" },
		},
		recompensa = { exp = 40000, oro = 350 },
		intro = "Si un juramento se suelta de buena gana, la ceniza vuelve a ser hierba. Lleva retoños sanos a las manchas de ceniza de las Calvas y plántalos. Las dríadas marchitas no querrán: cantan para que nada crezca.",
		progreso = "Las manchas de ceniza son el gris de las Calvas. Las dríadas, en la Cañada y las Calvas.",
		final = "Ha brotado. La ceniza sí era de alguien: si se devuelve, vuelve a ser hierba. Eso tenía que saberlo alguien en el Hollín.",
	},
	{
		id = "raiz10", nombre = "El nombre del Guardián", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Madre Hiedra", nivel = 58, nivelRec = 58, previa = "raiz9",
		objetivos = {
			{ tipo = "recoger", objeto = "fragmento_nombre", n = 2, texto = "Fragmentos del nombre en la Cañada y en las Calvas" },
			{ tipo = "botin", monstruo = "Nudo Viejo", n = 1, prob = 100, texto = "El último fragmento, del Nudo Viejo (quinto piso de la Senda)" },
			{ tipo = "matar", monstruo = "Ent de Raiz", n = 10, texto = "Ents de raíz" },
		},
		recompensa = { exp = 42000, oro = 360 },
		intro = "El Guardián de Corteza juró no soltar nunca la Raíz. Tenía un nombre y una cláusula de suelta, y la línea falsa se la quitó. Su nombre está partido en tres: uno en la Cañada, uno en las Calvas y el último lo guarda el Nudo Viejo, abajo del todo.",
		progreso = "Los fragmentos asoman junto a los ríos de la Cañada y en el gris de las Calvas. El Nudo Viejo vive en El Nudo, el quinto piso de la Senda.",
		final = "Ya tengo su nombre entero. Con él se le puede pedir que suelte. Pero tendrás que entrar en el Santuario: no lo cargues solo.",
	},
	{
		id = "raiz11", nombre = "Guardián de Corteza", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Madre Hiedra", nivel = 59, nivelRec = 59, previa = "raiz10",
		objetivos = { { tipo = "matar", monstruo = "Guardian de Corteza", n = 1, texto = "El Guardián de Corteza, en el Santuario de los Juramentos (grupo de 4)", donde = punto("portal_santuario") } },
		recompensa = {
			exp = 56000, oro = 520,
			elegir = { [1] = { con(E58.arma[1], 1), con(E58.tela.cuerpo, 1) }, [2] = { con(E58.arma[2], 1), con(E58.tela.cuerpo, 1) },
				[3] = { con(E58.arma[3], 1), con(E58.cuero.cuerpo, 1) }, [4] = { con(E58.arma[4], 1), con(E58.placas.cuerpo, 1) } },
		},
		intro = "La puerta tallada al pie de la Raíz Antigua, en las Calvas, lleva al Santuario. Allí Cardo poda, Mirra teje y el Guardián no suelta. Ninguno es malo: están presos de una frase falsa. Ve con tres más.",
		progreso = "La Raíz Antigua está en el oeste de las Calvas, bajo la Corona. Grupo de 2 a 4.",
		final = "«Nadie debería cargar solo.» El Guardián se soltó. Y te dio un esqueje de la Raíz. Con esto puedo dar a Vigilia lo que nunca tuvo.",
	},
	{
		id = "raiz12", nombre = "El hilo que se puede soltar", zona = Z, cadena = CADENA,
		da = "Madre Hiedra", recibe = "Anselmo", nivel = 60, nivelRec = 60, previa = "raiz11",
		objetivos = {
			{ tipo = "hablar", npc = "Hesper", texto = "Lleva la semilla de juramento a la capitana Hesper, en Hollín Alto" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Cuéntaselo a Anselmo, en el Último Faro" },
		},
		recompensa = { exp = 58000, oro = 540 },
		alCompletar = marca(ST_SEMILLA, "La semilla de juramento viaja a Vigilia. Hesper habla de otro rumbo para La Perseverante, al este, desde el Muelle del Faro, donde alguien pone precio a lo que se jura."),
		intro = "Del esqueje he sacado una semilla de juramento. Es el método de la isla: contener entre todos y poder soltar. Vigilia sostiene sola lo que sostiene. Lleva la semilla a Hesper y luego al faro.",
		progreso = "Hesper está en el despacho de la Liga de Hollín Alto. Anselmo, en el Último Faro de Vigilia.",
		final = "Una semilla que se jura entre muchos y se suelta cuando hace falta... No sabía que había otra manera. Ahora sí.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "raizs1", nombre = "El tronco verde", zona = Z,
		da = "Aralia", recibe = "Aralia", nivel = 51, nivelRec = 51, previa = "raiz2",
		objetivos = { { tipo = "hablar", npc = "Nogal", texto = "Lleva la cuerda de Aralia a Nogal, su hermano olvidado, en las Calvas", donde = setmetatable({}, { __index = function(_, k) local p = RaizPlano and RaizPlano.npc.Nogal; if k == 4 then return 3 end return p and p[k] or 0 end }) } },
		recompensa = { exp = 30000, oro = 260, elegir = { [1] = { con(E54.tela.cuerpo, 1) }, [2] = { con(E54.tela.cuerpo, 1) }, [3] = { con(E54.cuero.cuerpo, 1) }, [4] = { con(E54.placas.cuerpo, 1) } } },
		alCompletar = marca(ST_NOGAL, "Nogal recuerda su nombre. Vuelve a El Tronco Verde, y el brote del tronco florece."),
		intro = "Mi hermano Nogal era guardabosques. Le cortaron el juramento y ahora vaga por las Calvas sin saber quién es. Lleva en la muñeca la cuerda que le trencé de niños. Llévale esta otra, la pareja. Quizá recuerde.",
		progreso = "Nogal está en las Calvas, al oeste, cerca del borde de la ceniza. Háblale de la cuerda.",
		final = "(Aralia llora sin ruido.) Ha vuelto. Duerme arriba. Y mira la puerta: el brote del tronco ha florecido. Esta vez sí.",
	},
	{
		id = "raizs2", nombre = "Hojas de plata", zona = Z, da = "Sauco", recibe = "Sauco", nivel = 50, nivelRec = 50, previa = "raiz1",
		objetivos = { { tipo = "recoger", objeto = "hoja_plata", n = 8, texto = "Hojas de plata del bosque y la Cañada" } },
		recompensa = { exp = 16000, oro = 180 },
		intro = "Las hojas de plata curan lo que la savia no alcanza. Crecen en los Mil Troncos y en la Cañada. Ocho.",
		progreso = "Las hojas de plata asoman en el Bosque de los Mil Troncos y en la Cañada de las Cascadas.",
		final = "Buenas. Con estas haré los filtros que los Guardabosques llevan a las Calvas.",
	},
	{
		id = "raizs3", nombre = "Madera viva", zona = Z, da = "Brezo", recibe = "Brezo", nivel = 51, nivelRec = 51, previa = "raiz1",
		objetivos = { { tipo = "recoger", objeto = "madera_viva", n = 8, texto = "Madera viva de los Claros (pídesela a la Raíz)" } },
		recompensa = { exp = 16000, oro = 180 },
		intro = "Aquí no se tala: se pide. En los Claros la Raíz suelta madera viva. Pídele ocho trozos y tráemelos.",
		progreso = "La madera viva asoma en los Claros de los Juramentos.",
		final = "Madera que todavía respira. De aquí saldrán arcos que no se rompen.",
	},
	{
		id = "raizs4", nombre = "Osos en el camino", zona = Z, da = "Brezo", recibe = "Brezo", nivel = 52, nivelRec = 52, previa = "raiz2",
		objetivos = { { tipo = "matar", monstruo = "Oso de Musgo", n = 12, texto = "Osos de musgo" } },
		recompensa = { exp = 18000, oro = 200 },
		intro = "Los osos de musgo cortan el camino de los Mil Troncos. Doce menos y mis cesteros volverán a salir.",
		progreso = "Los osos de musgo andan por el bosque y los Claros.",
		final = "El camino vuelve a ser nuestro. Gracias.",
	},
	{
		id = "raizs5", nombre = "Pétalos para el herbolario", zona = Z, da = "Sauco", recibe = "Sauco", nivel = 52, nivelRec = 52, previa = "raiz3",
		objetivos = { { tipo = "botin", monstruo = "Driada Marchita", n = 6, prob = 50, texto = "Pétalos de orquídea de las dríadas" } },
		recompensa = { exp = 18000, oro = 200 },
		intro = "Las dríadas marchitas llevan pétalos de orquídea en el pelo. Con ellos hago el bálsamo de calma, que cura el silencio de su canto. Seis.",
		progreso = "Las dríadas marchitas viven en la Cañada y en las Calvas.",
		final = "Bálsamo de calma para quien vaya a la Cañada. Lo vas a necesitar.",
	},
	{
		id = "raizs6", nombre = "Ceniza no es polvo (otra vez)", zona = Z, da = "Sauco", recibe = "Sauco", nivel = 53, nivelRec = 53, previa = "raiz3",
		objetivos = { { tipo = "recoger", objeto = "ceniza_gris", n = 6, texto = "Muestras de ceniza gris de las Calvas (el polvo seco no cuenta)" } },
		recompensa = { exp = 22000, oro = 220 },
		intro = "En las Calvas hay ceniza gris y polvo seco, y se parecen. Tráeme seis muestras de ceniza de verdad. Si remueves polvo seco, algo se levanta.",
		progreso = "La ceniza gris está en las manchas grises de las Calvas. El polvo seco no guarda nada.",
		final = "Ceniza. Como la de las Marismas y la del Hollín. En todas partes la misma.",
	},
	{
		id = "raizs7", nombre = "Mantis en la ribera", zona = Z, da = "Enebro", recibe = "Enebro", nivel = 53, nivelRec = 53, previa = "raiz2",
		objetivos = { { tipo = "matar", monstruo = "Mantis de Hoja", n = 12, texto = "Mantis de hoja" } },
		recompensa = { exp = 18000, oro = 200 },
		intro = "Las mantis de hoja sangran a los pescadores de la Ribera. Doce.",
		progreso = "Las mantis de hoja viven en la Ribera de las Lianas y en la Cañada.",
		final = "La Ribera respira. Buen trabajo.",
	},
	{
		id = "raizs8", nombre = "Mojones de la Raíz", zona = Z, da = "Tilo", recibe = "Tilo", nivel = 50, nivelRec = 50, previa = "raiz1",
		objetivos = {
			{ tipo = "llegar", area = area("marca_embarcadero"), texto = "El Embarcadero de la Raíz" },
			{ tipo = "llegar", area = area("marca_primera_piedra"), texto = "El Claro de la Primera Piedra" },
			{ tipo = "llegar", area = area("marca_cascadas"), texto = "Las Cascadas" },
			{ tipo = "llegar", area = area("marca_calvas"), texto = "El borde de las Calvas" },
			{ tipo = "llegar", area = area("marca_plaza"), texto = "La plaza del Hilo" },
		},
		recompensa = { exp = 20000, oro = 200 },
		intro = "La Última Ruta quiere la isla en la carta. Recorre conmigo cinco marcas y te enseño a leerla: el Embarcadero, el Claro de la Primera Piedra, las Cascadas, el borde de las Calvas y la plaza.",
		progreso = "El Claro de la Primera Piedra está en el centro; las Cascadas, al suroeste; las Calvas, al oeste.",
		final = "Cinco demoras. Con fecha y con rumbo. Ahora la isla existe en la carta.",
	},
	{
		id = "raizs9", nombre = "Hojas de cadencia", zona = Z, da = "Tilo", recibe = "Tilo", nivel = 55, nivelRec = 55, previa = "raiz5",
		objetivos = { { tipo = "recoger", objeto = "hoja_cadencia", n = 5, texto = "Hojas de cadencia de los Claros y la Cañada" } },
		recompensa = { exp = 20000, oro = 210 },
		intro = "El portulano de la Última Ruta tiene nueve hojas, una por cadencia. Dos de ellas se perdieron aquí, entre hojas de verdad. Busca cinco hojas de cadencia.",
		progreso = "Las hojas de cadencia están en los Claros y en la Cañada de las Cascadas.",
		final = "Las hojas tercera y cuarta del portulano. Faltan cinco, en tierras que aún no conocemos.",
	},
	{
		id = "raizs10", nombre = "Los nombres de las Calvas", zona = Z, da = "Madre Hiedra", recibe = "Madre Hiedra", nivel = 56, nivelRec = 56, previa = "raiz6",
		objetivos = { { tipo = "recoger", objeto = "placa_nombre", n = 5, texto = "Placas de nombre de Olvidados (Calvas y el Cementerio de Juramentos)" } },
		recompensa = { exp = 22000, oro = 220 },
		intro = "Cada guardabosques llevaba una placa con su nombre. Los Olvidados las perdieron. Tráeme cinco: les pondré nombre otra vez, aunque no lo oigan.",
		progreso = "Las placas están en las Calvas y en el tercer piso de la Senda, el Cementerio de Juramentos.",
		final = "Abedul. Musgo. Saúco el Viejo. Liquen. Endrina. (Madre Hiedra lee cada nombre en voz alta.) Todo juramento tiene su puerta de salida: el que no la tiene no es juramento, es cadena.",
	},
	{
		id = "raizs11", nombre = "La carga de la Liga", zona = Z, da = "Hesper", recibe = "Hesper", nivel = 55, nivelRec = 55, previa = "raiz1",
		objetivos = {
			{ tipo = "recoger", objeto = "caja_liga", n = 6, texto = "Cajas de la Liga perdidas en la Ribera" },
			{ tipo = "matar", monstruo = "Mantis de Hoja", n = 10, texto = "Mantis de hoja" },
		},
		recompensa = { exp = 24000, oro = 260 },
		intro = "La primera vez que crucé, la marea se llevó media carga a la Ribera de la isla. La Liga quiere sus cajas. Seis. Y las mantis no dejan acercarse.",
		progreso = "Las cajas de la Liga están en la Ribera de las Lianas, cerca del agua.",
		final = "Seis cajas. Ni una abierta. Los elfos no tocan lo que no se les ha dado.",
	},
	{
		id = "raizs12", nombre = "Piedras al amanecer", zona = Z, da = "Enebro", recibe = "Enebro", nivel = 56, nivelRec = 56, previa = "raiz3",
		objetivos = { { tipo = "recoger", objeto = "lazo_lobo", n = 12, texto = "Lobos de corteza con otro Ligado a tu misma piedra a tu lado" } },
		recompensa = { exp = 26000, oro = 260 },
		intro = "Los lobos de corteza cazan en manada: tú también. Jurad dos en la misma piedra de los Claros y cazad doce juntos. Así aprenden los guardabosques nuevos.",
		progreso = "Jurad en la misma piedra (el círculo de los Claros) y quedaos a ≤ 15 casillas. Los lobos, en los Claros.",
		final = "Juntos. Así se sostiene la isla.",
	},
	{
		id = "raizs13", nombre = "El Tronco Gimiente", zona = Z, da = "Brezo", recibe = "Brezo", nivel = 57, nivelRec = 57, previa = "raiz4",
		objetivos = { { tipo = "matar", monstruo = "Tronco Gimiente", n = 1, texto = "El Tronco Gimiente, en los Claros", donde = punto("tronco", 4) } },
		recompensa = { exp = 28000, oro = 300, elegir = porClase(E54, 1, "cuerpo", "arma") },
		intro = "Cada tres cuartos de hora un tronco viejísimo se despierta en los Claros y gime. Muda la corteza y levanta retoños: mátalos para romperla. Su madera viva es la mejor de la isla.",
		progreso = "El Tronco Gimiente despierta en los Claros, al sur del círculo de piedras, cada 45 minutos. Su Gemido no muerde a los Ligados.",
		final = "Madera viva del Tronco. Un arco de esto no se rompe en cien años.",
	},
	{
		id = "raizs14", nombre = "Las cascadas cantan", zona = Z, da = "Sauco", recibe = "Sauco", nivel = 56, nivelRec = 56, previa = "raiz5",
		objetivos = { { tipo = "recoger", objeto = "rocio", n = 5, texto = "Gotas de rocío de los cuencos de la Cañada (úsalos, 2 s)" } },
		recompensa = { exp = 22000, oro = 220 },
		intro = "Junto a los ríos de la Cañada hay cuencos de piedra donde se junta el rocío de las cascadas. Cinco gotas: para los frascos más finos.",
		progreso = "Los cuencos de rocío están junto a los tres ríos de la Cañada de las Cascadas.",
		final = "Agua que canta. Con esto los frascos de nivel alto no se enturbian.",
	},
	{
		id = "raizs15", nombre = "El rastro de la cierva", zona = Z, da = "Enebro", recibe = "Enebro", nivel = 58, nivelRec = 58, previa = "raiz5",
		objetivos = {
			{ tipo = "llegar", area = area("rastro1"), texto = "Primer punto del rastro de la Cierva Blanca" },
			{ tipo = "llegar", area = area("rastro2"), texto = "Segundo punto del rastro" },
			{ tipo = "llegar", area = area("rastro3"), texto = "Tercer punto del rastro" },
			{ tipo = "llegar", area = area("rastro4"), texto = "Cuarto punto del rastro" },
			{ tipo = "recoger", objeto = "asta_muda", n = 4, texto = "Astas de muda de la Cierva Blanca" },
		},
		recompensa = { exp = 24000, oro = 240 },
		intro = "La Cierva Blanca vaga por los Claros y no huye de nadie. Sigue su rastro y recoge las astas que muda. Sin matarla: es lo único que pedimos.",
		progreso = "El rastro cruza los Claros de los Juramentos y llega a la Ribera. Las astas están junto a cada punto.",
		final = "Cuatro astas. Y nadie tocó a la cierva. Bien.",
	},
	{
		id = "raizs16", nombre = "Una lámpara apagada (otra vez)", zona = Z, da = "Madre Hiedra", recibe = "Madre Hiedra", nivel = 59, nivelRec = 59, previa = "raiz8",
		objetivos = { { tipo = "recoger", objeto = "sello_lampara", n = 3, texto = "Sellos de lámpara apagada (Calvas, el Nudo y la Cámara del Cincel del Santuario)" } },
		recompensa = { exp = 26000, oro = 260 },
		intro = "El sello de la tablilla de Fresno: una balanza dentro de una lámpara apagada. Hay más. Uno en las Calvas, otro abajo del todo, en el Nudo, y el último en el Santuario, donde trabajó el Tallador.",
		progreso = "Un sello en las Calvas, otro en El Nudo (quinto piso de la Senda) y el tercero en la Cámara del Cincel del Santuario.",
		final = "Tres sellos. Alguien pone precio a lo que se jura. Hesper dice que de esa tasación se habla al sureste, al otro lado del mar.",
	},

	-- Encargos diarios del atril de Raízpuerto ---------------------------------------------------------------------------
	{
		id = "raiz_d1", nombre = "Retoños en la ribera", zona = Z,
		da = "tablon:raiz", recibe = "tablon:raiz", nivel = 50, nivelRec = 50, previa = "raiz2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Retono Arraigado", n = 12, texto = "Retoños arraigados" } },
		recompensa = { exp = 16000, oro = 250 },
		intro = "SE PIDE. Doce retoños arraigados menos en la Ribera. Cobrar en este atril. (Un encargo por día.)",
		progreso = "El encargo sigue en el atril: doce retoños arraigados.",
		final = "Enebro dejó la paga envuelta en una hoja.",
	},
	{
		id = "raiz_d2", nombre = "Savia para el herbolario", zona = Z,
		da = "tablon:raiz", recibe = "tablon:raiz", nivel = 52, nivelRec = 52, previa = "raiz4", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "savia", n = 8, texto = "Frascos de savia ámbar" } },
		recompensa = { exp = 18000, oro = 270 },
		intro = "SE PIDE. Ocho frascos de savia ámbar para Saúco. Cobrar en este atril. (Un encargo por día.)",
		progreso = "La savia asoma en la Ribera, en los Mil Troncos y en las Galerías de Savia.",
		final = "Saúco dejó la paga y un frasco vacío, para la próxima.",
	},
	{
		id = "raiz_d3", nombre = "Dos piedras, un lazo", zona = Z,
		da = "tablon:raiz", recibe = "tablon:raiz", nivel = 54, nivelRec = 54, previa = "raiz3", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "lazo_bosque", n = 10, texto = "Monstruos del bosque con otro Ligado a tu misma piedra" } },
		recompensa = { exp = 19000, oro = 290 },
		intro = "SE PIDE. Diez monstruos del bosque, cazados en Lazo con otro guardabosques. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Jurad en la misma piedra del bosque y cazad retoños, zarcillos u osos a ≤ 15 casillas el uno del otro.",
		final = "Los Guardabosques apuntan vuestros nombres juntos.",
	},
	{
		id = "raiz_d4", nombre = "Olvidados del camino", zona = Z,
		da = "tablon:raiz", recibe = "tablon:raiz", nivel = 56, nivelRec = 56, previa = "raiz5", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Olvidado", n = 10, texto = "Olvidados" } },
		recompensa = { exp = 21000, oro = 310 },
		intro = "SE PIDE. Diez Olvidados apartados del camino de los Claros. Sin odio. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los Olvidados vagan por los Claros y las Calvas.",
		final = "La paga, y una nota de Enebro: «no los odies».",
	},
	{
		id = "raiz_d5", nombre = "Dríadas en la cañada", zona = Z,
		da = "tablon:raiz", recibe = "tablon:raiz", nivel = 58, nivelRec = 58, previa = "raiz9", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Driada Marchita", n = 10, texto = "Dríadas marchitas" } },
		recompensa = { exp = 22000, oro = 330 },
		intro = "SE PIDE. Diez dríadas marchitas menos en la Cañada. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Las dríadas marchitas cantan junto a las cascadas y en las Calvas.",
		final = "Saúco dejó la paga y un bálsamo de calma.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E54, "Misiones: Isla de la Raíz Antigua (nivel 54)" }, { E58, "Misiones: Isla de la Raíz Antigua (nivel 58)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
