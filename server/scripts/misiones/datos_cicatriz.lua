-- Misiones de la Cicatriz de Vidrio (región 5, nivel 40-50, al sur de la Costa). Plano: vault
-- OT-MMO/mapas/cicatriz/plano.md §8. 65 % de las 929 500 del tramo = 604 000: cadena «El sol que se rompió» (12,
-- 321 000), 16 secundarias (231 000, con «El martillo tibio» como la memorable) y 5 encargos diarios del atril de
-- Hollín Alto (52 000 una pasada). Formato: misiones/datos.lua. Se AÑADE a Misiones.LISTA.
-- Nodos de «recoger»: los añade cicatriz/plano.lua (generado por construir_cicatriz.mts); los Ojos de Sol cuentan desde
-- cicatriz/ojos.lua (Misiones.recogerExterno: «esquirla», «ojo_sol», «foco»). Áreas de «llegar»: CicatrizPlano.areas.
-- Hasta que se publique el mapa, la cadena no se ofrece (disponibleSi = mapaPublicado). Equipo a elegir: nivel 44
-- y 48 («Maese Urd»), calidad poco común desde el 30-oct (botín por tramos: la dungeon da más): scripts/generar-items.py, AJUSTES_CICATRIZ → otmmo_equipo.
-- Hollín Alto es una ciudad enana (cambio del 25-oct): fundidores y vidrieros enanos; Maese Urd, enano vivo.
-- Pistas narrativas (§9): las lentes se hacían en el Sol Roto con vidrio y ceniza gris; el vidrio fija la cadencia; el Sol
-- Roto se rompió la noche de los ocho fuegos (la Cicatriz); el Hollín paga por mantenerlo encendido y a él le pagan
-- «desde el otro lado del mar», con una lámpara apagada (decisión 3: nada más). Nunca: Pozo, memoria, Cónclave, Edric.

Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}

local function mapaPublicado()
	local p = CicatrizPlano and CicatrizPlano.npc and CicatrizPlano.npc.Orsa
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getGround() ~= nil
end
local function area(nombre)
	return setmetatable({}, { __index = function(_, k)
		local a = CicatrizPlano and CicatrizPlano.areas[nombre]
		return a and a[k] or 0
	end })
end
local function punto(nombre, r)
	return setmetatable({}, { __index = function(_, k)
		local p = CicatrizPlano and CicatrizPlano[nombre]
		if k == 4 then return r or 3 end
		return p and p[k] or 0
	end })
end
local function cuenco(i)
	return setmetatable({}, { __index = function(_, k)
		local c = CicatrizPlano and CicatrizPlano.cuencos and CicatrizPlano.cuencos[i]
		if k == 4 then return 6 end
		return c and c[k] or 0
	end })
end
local function marca(storage, texto)
	return function(player)
		player:setStorageValue(storage, 1)
		if texto then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto)) end   -- cp1252 (el cliente no lee UTF-8)
	end
end
local ST_BARCO, ST_LENTE = 47250, 47252

local E44 = {
	tela = { cabeza = { 10451, "sombrero del vidriero" }, cuerpo = { 826, "abrigo del fundidor" } },
	cuero = { cuerpo = { 7993, "casaca de la Ceniza Gris" }, piernas = { 812, "calzas de ceniza" } },
	placas = { cuerpo = { 8051, "peto de Hollín Alto" }, piernas = { 21168, "grebas de lingote negro" } },
	arma = { [4] = { 3320, "hacha de brasa" }, [3] = { 16163, "ballesta de vidrio" }, [2] = { 8082, "vara de la ceniza" }, [1] = { 12741, "varita del destello" } },
}
local E48 = {
	tela = { cuerpo = { 811, "manto del Sol Roto" } },
	cuero = { cuerpo = { 8052, "coraza de vidrio verde" } },
	placas = { cuerpo = { 8049, "peto de la Lente Madre" }, piernas = { 821, "grebas del fundidor" } },
	arma = { [4] = { 661, "espada del Sol Roto" }, [3] = { 47371, "arco de ámbar" }, [2] = { 12732, "vara de cadencia" }, [1] = { 8094, "varita de Urd" } },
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
local Z = "Cicatriz de Vidrio"
local CADENA = "El sol que se rompió"

local LISTA = {
	-- Cadena principal «El sol que se rompió» -------------------------------------------------------------------------
	{
		id = "cic1", nombre = "El páramo donde el suelo es vidrio", zona = Z, cadena = CADENA,
		da = "Anselmo", recibe = "Orsa", nivel = 40, nivelRec = 40, previa = "cos12", disponibleSi = mapaPublicado,
		objetivos = { { tipo = "llegar", area = area("hollin"), texto = "Llega a Hollín Alto por el Camino del Faro Caído" } },
		recompensa = { exp = 14000, oro = 120 },
		intro = "Al margen de la carta: las lentes se tallaban «en un páramo donde el suelo es vidrio». Al sur de las Rocas de la Campana baja el Camino del Faro Caído. Al final hay una ciudad de enanos fundidores, Hollín Alto. Pregunta por Orsa, la posadera.",
		progreso = "El Camino del Faro Caído sale del borde sur de las Rocas de la Campana. Posta, Cruce de las Fraguas, Tres Mojones y la Puerta de la Cicatriz.",
		final = "¿Del faro de Vigilia? Siéntate. Aquí el suelo suena al pisarlo, y los enanos de Hollín Alto llevamos tres generaciones escuchándolo.",
	},
	{
		id = "cic2", nombre = "Hierro sin dueño", zona = Z, cadena = CADENA,
		da = "Orsa", recibe = "Brandal", nivel = 40, nivelRec = 40, previa = "cic1",
		objetivos = {
			{ tipo = "matar", monstruo = "Escarabajo de Cristal", n = 12, texto = "Escarabajos de cristal" },
			{ tipo = "matar", monstruo = "Ciclope de Carga", n = 8, texto = "Cíclopes de carga que asaltan las caravanas" },
		},
		recompensa = { exp = 22000, oro = 180 },
		intro = "Las caravanas de hierro no llegan enteras: los cíclopes de carga se las llevan y los escarabajos se comen lo que cae. Limpia los Escoriales y ve a ver a Brandal, el herrero.",
		progreso = "Los Escoriales están al sur y al suroeste de la ciudad, pasada la puerta sur.",
		final = "El hierro de Hondahierro llega aquí y de aquí sale con marca. Lo que alguien compraba allá arriba, en las Tierras Altas, se fundía en mi forja. No me gusta.",
	},
	{
		id = "cic3", nombre = "Escoria con marca", zona = Z, cadena = CADENA,
		da = "Brandal", recibe = "Quiteria", nivel = 41, nivelRec = 41, previa = "cic2",
		objetivos = {
			{ tipo = "recoger", objeto = "lingote", n = 6, texto = "Lingotes con nueve rayos de los Escoriales" },
			{ tipo = "matar", monstruo = "Corredor del Hollin", n = 8, texto = "Corredores del Hollín" },
		},
		recompensa = { exp = 24000, oro = 190 },
		intro = "En los Escoriales hay cajas con lingotes que yo no fundí: llevan nueve rayos. Tráeme seis y espanta a los corredores que las guardan. Luego, a Quiteria, la vidriera: ella sabe leer el metal mejor que yo.",
		progreso = "Las cajas de lingotes marcados están entre las escombreras de los Escoriales.",
		final = "Esto no es un lingote: es el marco de una lente. El cristal iba dentro. Alguien sigue fundiendo marcos para lentes que ya no se saben hacer.",
	},
	{
		id = "cic4", nombre = "Un pedazo de sol", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Quiteria", nivel = 42, nivelRec = 42, previa = "cic3",
		objetivos = {
			{ tipo = "recoger", objeto = "esquirla", n = 4, texto = "Esquirlas de lente: orienta Ojos de Sol hacia su cuenco", donde = cuenco(1) },
			{ tipo = "matar", monstruo = "Elemental de Destello", n = 8, texto = "Elementales de destello" },
		},
		recompensa = { exp = 26000, oro = 200, elegir = porClase(E44, 1, "cabeza", "piernas") },
		intro = "Los Ojos de Sol son lentes rotas que aún concentran la luz. Si enderezas uno hacia su cuenco, suelta una esquirla. Cuatro. Y cuidado: escupen destellos, y los elementales de destello viven de ellos.",
		progreso = "Los Ojos de Sol están en la Cicatriz, alrededor del Lago de Vidrio, y en la Cantera. Úsalos para orientarlos.",
		final = "Mira la esquirla al trasluz... tiene grabado un ritmo: tres y uno. La luz de Vigilia, metida en vidrio. Donde cae el sol, el vidrio se ablanda: con tres Ojos en un cuenco se enciende un Foco.",
	},
	{
		id = "cic5", nombre = "La capitana que no zarpa", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Hesper", nivel = 43, nivelRec = 43, previa = "cic4",
		objetivos = {
			{ tipo = "matar", monstruo = "Arana de Cristal", n = 10, texto = "Arañas de cristal de las Venas" },
			{ tipo = "botin", monstruo = "Arana de Cristal", n = 6, prob = 50, texto = "Vidrio crudo" },
		},
		recompensa = { exp = 26000, oro = 200 },
		alCompletar = marca(ST_BARCO, "La capitana Hesper ya te lleva en su barco de cabotaje: del muelle del sur de Hollín Alto al muelle de Salmuera."),
		intro = "Para soplar una lente necesito vidrio crudo, del que tejen las arañas de cristal en las Venas. Seis trozos. Y hay alguien en el despacho de la Liga que querrá oír hablar de lentes: la capitana Hesper.",
		progreso = "La boca de las Venas de Vidrio es una grieta en la placa de la Cicatriz, al sur del lago. Las arañas viven en los dos primeros pisos.",
		final = "¿Una lente que corte la niebla? Tres barcos de la Liga se perdieron en el mar abierto por no tenerla. Si me traes una, La Perseverante zarpa. Mientras, mi barco de cabotaje te lleva a Salmuera.",
	},
	{
		id = "cic6", nombre = "Venas de Vidrio", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Dagra", nivel = 44, nivelRec = 44, previa = "cic5",
		objetivos = {
			{ tipo = "llegar", area = area("venas_z11"), texto = "Baja al Lago Frío, el cuarto piso de las Venas" },
			{ tipo = "recoger", objeto = "arena_viva", n = 3, texto = "Bloques de arena viva" },
		},
		recompensa = { exp = 28000, oro = 210 },
		intro = "Los vidrieros del viejo reino bajaban a por arena viva, cuarzo fundido a medias, junto al Lago Frío. Tres bloques. Allá abajo encontrarás un barracón: pregúntale a Dagra, la de los Libres, quién durmió en él.",
		progreso = "El Lago Frío es el cuarto piso de las Venas de Vidrio. La arena viva brilla en las paredes del cavernón.",
		final = "Mi gente cavó ahí abajo. El Hollín los puso a cavar. Dos inviernos. El barracón es suyo.",
	},
	{
		id = "cic7", nombre = "Los que no cobran", zona = Z, cadena = CADENA,
		da = "Dagra", recibe = "Dagra", nivel = 45, nivelRec = 45, previa = "cic6",
		objetivos = {
			{ tipo = "recoger", objeto = "grilletes", n = 3, texto = "Suelta a los cautivos de los Hornos Muertos" },
			{ tipo = "matar", monstruo = "Guardia Colmillo", n = 8, texto = "Guardias colmillo" },
		},
		recompensa = { exp = 28000, oro = 210 },
		intro = "En los Hornos Muertos quedan cautivos encadenados. Suéltalos y aparta a los guardias colmillo. Yo los llevo con los Libres.",
		progreso = "Los Hornos Muertos son el cementerio de hornos del noreste, al pie de la meseta de las cúpulas.",
		final = "No solo son de Hondahierro: hay gente de la costa, del bosque... El Hollín compra a quien sea.",
	},
	{
		id = "cic8", nombre = "Cuentas del Hollín", zona = Z, cadena = CADENA,
		da = "Dagra", recibe = "Orsa", nivel = 46, nivelRec = 46, previa = "cic7",
		objetivos = {
			{ tipo = "matar", monstruo = "Zafra Sin Dedos", n = 1, texto = "Zafra Sin Dedos, en el campamento de los Hornos", donde = punto("zafra") },
			{ tipo = "botin", monstruo = "Zafra Sin Dedos", n = 1, prob = 100, texto = "El libro de cuentas" },
		},
		recompensa = {
			exp = 30000, oro = 230,
			elegir = { [1] = { con(E44.arma[1], 1), con(E44.tela.cuerpo, 1) }, [2] = { con(E44.arma[2], 1), con(E44.tela.cuerpo, 1) },
				[3] = { con(E44.arma[3], 1), con(E44.cuero.cuerpo, 1) }, [4] = { con(E44.arma[4], 1), con(E44.placas.cuerpo, 1) } },
		},
		intro = "Zafra Sin Dedos lleva las cuentas del Hollín desde un campamento en los Hornos. Quítale el libro. Orsa sabrá leer los nombres: todos beben en su posada.",
		progreso = "El campamento del Hollín está en los Hornos Muertos, al sur de la meseta. Zafra vuelve cada diez minutos.",
		final = "Pagos para «mantener el Sol Roto encendido». Marcados con una lámpara apagada, «desde el otro lado del mar». Y el hermano de Zafra bebe en mi taberna cada noche...",
	},
	{
		id = "cic9", nombre = "Dónde se sopla el cristal", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Quiteria", nivel = 47, nivelRec = 47, previa = "cic8",
		objetivos = {
			{ tipo = "llegar", area = area("mirador"), texto = "Mira el Sol Roto desde el mirador de los riscos" },
			{ tipo = "recoger", objeto = "molde", n = 5, texto = "Moldes quemados de la Cantera" },
		},
		recompensa = { exp = 30000, oro = 230 },
		intro = "Si el Hollín paga para que el Sol Roto siga encendido, hay que verlo. Sube a los riscos de la Cantera y mira abajo. Y recoge los moldes que tiran: quiero saber qué funden.",
		progreso = "La Cantera del Sol Roto está al sureste. A los riscos se sube por la rampa del oeste; el mirador está encima del anillo de espejos.",
		final = "Sigue encendido. Mi maestra fue discípula de Maese Urd, el fundidor mayor. Enano, vivo, con el brazo de vidrio. Él lo sabe todo.",
	},
	{
		id = "cic10", nombre = "La receta que Urd no dio", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Gael", nivel = 48, nivelRec = 48, previa = "cic9",
		objetivos = {
			{ tipo = "recoger", objeto = "hoja_manual", n = 3, texto = "Hojas del manual de los vidrieros, en las Venas" },
			{ tipo = "matar", monstruo = "Eco de Ceniza Antiguo", n = 8, texto = "Ecos de ceniza antiguos" },
		},
		recompensa = { exp = 28000, oro = 220 },
		intro = "Los vidrieros dejaron su manual en las Venas, en las galerías de la vena del tercer piso. Tres hojas. Los Ecos rondan donde no hay luz. Llévaselas a Gael: los Cartógrafos leen la letra vieja.",
		progreso = "Las hojas están en Las Venas, el tercer piso. Los Ecos, lejos de toda luz: en los pisos hondos y en la Llanura.",
		final = "«Arena de la costa y ceniza del cabo. Se funde con la luz, no con el fuego. Dicha la cadencia en voz alta mientras corre, el vidrio la guarda.» Vidrio de cadencia. Falta la última hoja: la tiene Urd.",
	},
	{
		id = "cic11", nombre = "Maese Urd", zona = Z, cadena = CADENA,
		da = "Orsa", recibe = "Quiteria", nivel = 48, nivelRec = 48, previa = "cic10",
		objetivos = { { tipo = "matar", monstruo = "Maese Urd", n = 1, texto = "Maese Urd, en la Fundición del Sol Roto (grupo de 4)", donde = punto("portal_fundicion") } },
		recompensa = {
			exp = 36000, oro = 320,
			elegir = { [1] = { con(E48.arma[1], 1), con(E48.tela.cuerpo, 1) }, [2] = { con(E48.arma[2], 1), con(E48.tela.cuerpo, 1) },
				[3] = { con(E48.arma[3], 1), con(E48.cuero.cuerpo, 1) }, [4] = { con(E48.arma[4], 1), con(E48.placas.cuerpo, 1) } },
		},
		intro = "La Fundición está al pie de los riscos de la Cantera, dentro del anillo de espejos. Maese Urd no deja de fundir y tiene a su capataz y a su vidriera. Reúne un grupo. Y si ves a mi hermano Tobías allá abajo... tráelo.",
		progreso = "La entrada de la Fundición está en el centro del anillo de espejos rotos, en la Cantera. Grupo de 2 a 4.",
		final = "El fragmento de la Lente Madre... y la hoja que faltaba: «Si se pierde la voz, la lente calla». Con esto puedo tallar la primera lente de cadencia en tres generaciones.",
	},
	{
		id = "cic12", nombre = "Una luz que cruza el mar", zona = Z, cadena = CADENA,
		da = "Quiteria", recibe = "Anselmo", nivel = 49, nivelRec = 49, previa = "cic11",
		objetivos = {
			{ tipo = "hablar", npc = "Hesper", texto = "Lleva la lente de cadencia a la capitana Hesper" },
			{ tipo = "hablar", npc = "Anselmo", texto = "Cuéntaselo a Anselmo, en el Último Faro" },
		},
		recompensa = { exp = 29000, oro = 260 },
		alCompletar = marca(ST_LENTE, "La lente de cadencia luce en el farol de La Perseverante. La niebla del mar abierto se abre a su paso."),
		intro = "Ya está tallada: arena, ceniza gris y la cadencia dicha en voz alta mientras corría. Llévasela a Hesper para el farol de La Perseverante. Y luego al faro de Vigilia: Anselmo tiene que saberlo.",
		progreso = "Hesper está en el despacho de la Liga, junto a la plaza del Crisol. Anselmo, en el Último Faro de Vigilia.",
		final = "Tres y uno, metido en vidrio... Los nueve fuegos eran un solo idioma. Y ahora una lente lo habla otra vez: el mar está abierto.",
	},

	-- Secundarias ------------------------------------------------------------------------------------------------------
	{
		id = "cics1", nombre = "El martillo tibio", zona = Z,
		da = "Orsa", recibe = "Orsa", nivel = 41, nivelRec = 41, previa = "cic2",
		objetivos = {
			{ tipo = "recoger", objeto = "cuaderno_tobias", n = 1, texto = "El cuaderno de Tobías, en los Hornos Muertos" },
			{ tipo = "recoger", objeto = "martillo_tobias", n = 1, texto = "El martillo de Tobías" },
		},
		recompensa = { exp = 22000, oro = 160, elegir = { [1] = { con(E44.tela.cuerpo, 1) }, [2] = { con(E44.tela.cuerpo, 1) }, [3] = { con(E44.cuero.cuerpo, 1) }, [4] = { con(E44.placas.cuerpo, 1) } } },
		intro = "El martillo del hogar está tibio porque lo caliento cada noche, para que mi hermano Tobías lo encuentre así al volver. Bajó a los Hornos a pagar una deuda con el Hollín. Su cuaderno y su martillo de verdad deben de seguir allí.",
		progreso = "El cuaderno y el martillo de Tobías están en los Hornos Muertos, al sureste del campamento del Hollín.",
		final = "«Esto ya no se apaga solo.» Su letra. (Orsa cuelga el martillo de Tobías junto al otro, sobre el hogar.) Si alguna vez lo ves en la Fundición... sácalo de ahí.",
	},
	{
		id = "cics2", nombre = "Cuarzo ahumado", zona = Z,
		da = "Brandal", recibe = "Brandal", nivel = 40, nivelRec = 40, previa = "cic1",
		objetivos = { { tipo = "recoger", objeto = "cuarzo", n = 8, texto = "Cuarzo ahumado de la Cicatriz o de las Venas" } },
		recompensa = { exp = 10000, oro = 90 },
		intro = "Ocho piedras de cuarzo ahumado. Para las monturas de las lentes y para la forja.",
		progreso = "El cuarzo ahumado asoma en la placa de la Cicatriz y en el primer piso de las Venas.",
		final = "Bien oscuro. Así me gusta.",
	},
	{
		id = "cics3", nombre = "Escoria buena", zona = Z,
		da = "Brandal", recibe = "Brandal", nivel = 41, nivelRec = 41, previa = "cic2",
		objetivos = { { tipo = "recoger", objeto = "pan_escoria", n = 8, texto = "Panes de escoria buena" } },
		recompensa = { exp = 10000, oro = 90 },
		intro = "La buena escoria se rompe limpia, como un pan. Ocho, de los Escoriales.",
		progreso = "La escoria buena está entre las escombreras de los Escoriales.",
		final = "Con esto, acero oscuro para toda la guardia.",
	},
	{
		id = "cics4", nombre = "Cíclopes en el camino", zona = Z,
		da = "Brandal", recibe = "Brandal", nivel = 41, nivelRec = 41, previa = "cic2",
		objetivos = { { tipo = "matar", monstruo = "Ciclope de Carga", n = 12, texto = "Cíclopes de carga" } },
		recompensa = { exp = 12000, oro = 100 },
		intro = "Doce cíclopes de carga menos y la próxima caravana llega entera.",
		progreso = "Los cíclopes de carga arrastran sus carretillas por los Escoriales.",
		final = "La caravana ha llegado. Toda.",
	},
	{
		id = "cics5", nombre = "Élitros para el vidriero", zona = Z,
		da = "Quiteria", recibe = "Quiteria", nivel = 42, nivelRec = 42, previa = "cic3",
		objetivos = { { tipo = "botin", monstruo = "Escarabajo de Cristal", n = 6, prob = 50, texto = "Élitros de escarabajo de cristal" } },
		recompensa = { exp = 12000, oro = 100 },
		intro = "Los élitros de los escarabajos de cristal hacen buen filtro para los hornos. Seis.",
		progreso = "Los escarabajos de cristal andan por la Llanura, los Escoriales y el primer piso de las Venas.",
		final = "Finos como papel. Perfectos.",
	},
	{
		id = "cics6", nombre = "Ceniza no es hollín (otra vez)", zona = Z,
		da = "Pelayo", recibe = "Pelayo", nivel = 42, nivelRec = 42, previa = "cic2",
		objetivos = { { tipo = "recoger", objeto = "ceniza_gris", n = 6, texto = "Muestras de ceniza gris (el hollín no cuenta)" } },
		recompensa = { exp = 12000, oro = 100 },
		intro = "Seis muestras de ceniza gris de la Llanura. La ceniza pesa y está fría; el hollín mancha y no pesa. Y si tocas hollín, algo se levanta. Aprende a distinguirlos.",
		progreso = "La Llanura de la Ceniza Gris está al noroeste de la ciudad, a los dos lados del camino.",
		final = "Ceniza de verdad. Fría y pesada, como debe ser.",
	},
	{
		id = "cics7", nombre = "Quemaduras", zona = Z,
		da = "Pelayo", recibe = "Pelayo", nivel = 43, nivelRec = 43, previa = "cic4",
		objetivos = { { tipo = "botin", monstruo = "Elemental de Brasa", n = 6, prob = 50, texto = "Brasa viva" } },
		recompensa = { exp = 14000, oro = 110 },
		intro = "Para el ungüento de quemaduras necesito brasa viva. Seis, de los elementales de brasa.",
		progreso = "Los elementales de brasa arden en la Cicatriz y en la Cantera.",
		final = "Todavía queman. El ungüento saldrá fuerte.",
	},
	{
		id = "cics8", nombre = "Mojones del Faro Caído", zona = Z,
		da = "Gael", recibe = "Gael", nivel = 41, nivelRec = 41, previa = "cic1",
		objetivos = {
			{ tipo = "llegar", area = area("marca_posta"), texto = "La Posta del Faro Caído" },
			{ tipo = "llegar", area = area("marca_cruce"), texto = "El Cruce de las Fraguas" },
			{ tipo = "llegar", area = area("marca_mojones"), texto = "Los Tres Mojones" },
			{ tipo = "llegar", area = area("marca_puerta"), texto = "La Puerta de la Cicatriz" },
			{ tipo = "llegar", area = area("marca_plaza"), texto = "La plaza del Crisol" },
		},
		recompensa = { exp = 14000, oro = 110 },
		intro = "Cinco marcas para la carta del Camino del Faro Caído: la Posta, el Cruce, los Tres Mojones, la Puerta y la plaza. Ve a cada una.",
		progreso = "Las cinco marcas están en el Camino del Faro Caído, de norte a sur, y la última en la plaza de Hollín Alto.",
		final = "Cinco marcas, cinco demoras. Amaro estará contento.",
	},
	{
		id = "cics9", nombre = "Lentes enterradas", zona = Z,
		da = "Gael", recibe = "Gael", nivel = 44, nivelRec = 44, previa = "cic4",
		objetivos = { { tipo = "recoger", objeto = "fragmento_lente", n = 5, texto = "Fragmentos de lente de los Hornos Muertos" } },
		recompensa = { exp = 14000, oro = 110 },
		intro = "En los Hornos Muertos hay lentes enterradas. Cinco fragmentos para el portulano de la Última Ruta.",
		progreso = "Los fragmentos brillan entre los hornos rotos del noreste.",
		final = "Cada uno con una muesca distinta. Cadencias. Ya van dos hojas del portulano.",
	},
	{
		id = "cics10", nombre = "Los nombres de la lista", zona = Z,
		da = "Dagra", recibe = "Dagra", nivel = 45, nivelRec = 45, previa = "cic6",
		objetivos = { { tipo = "recoger", objeto = "placa_cautivo", n = 5, texto = "Placas numeradas de los cautivos, en las Venas" } },
		recompensa = { exp = 16000, oro = 120 },
		intro = "A los cautivos les quitaban el nombre y les colgaban una placa con un número. Tráeme cinco, de las Geodas, el segundo piso de las Venas.",
		progreso = "Las placas están junto a los restos de los cautivos, en el segundo piso de las Venas.",
		final = "Treinta y uno: Borga. Doce: Hesk. ... (Dagra va diciendo un nombre por cada placa.)",
	},
	{
		id = "cics11", nombre = "La carga de la Liga", zona = Z,
		da = "Hesper", recibe = "Hesper", nivel = 44, nivelRec = 44, previa = "cic5",
		objetivos = {
			{ tipo = "recoger", objeto = "caja_liga", n = 6, texto = "Cajas robadas a la Liga" },
			{ tipo = "matar", monstruo = "Contrabandista Fundidor", n = 10, texto = "Contrabandistas fundidores" },
		},
		recompensa = { exp = 16000, oro = 120 },
		intro = "El Hollín asaltó una caravana de la Liga. Quiero las cajas de vuelta, no justicia. Seis cajas y diez contrabandistas menos en sus campamentos.",
		progreso = "Los campamentos del Hollín están en los Escoriales: tres tiendas grises con su hoguera.",
		final = "Cajas enteras. La Liga paga lo que debe, esta vez.",
	},
	{
		id = "cics12", nombre = "Haz torcido", zona = Z,
		da = "Quiteria", recibe = "Quiteria", nivel = 45, nivelRec = 45, previa = "cic4",
		objetivos = {
			{ tipo = "recoger", objeto = "ojo_sol", n = 3, texto = "Orienta tres Ojos de Sol hacia su cuenco", donde = cuenco(2) },
			{ tipo = "recoger", objeto = "foco", n = 1, texto = "Enciende un Foco" },
		},
		recompensa = { exp = 16000, oro = 120 },
		intro = "Tres Ojos de Sol apuntando a un mismo cuenco encienden un Foco. Dentro, los gólems de vidrio se ablandan. Hazlo una vez: luego ya sabes cazarlos.",
		progreso = "Cada cuenco de piedra tiene tres Ojos a su alrededor. Úsalos los tres (y que no te alcance un destello).",
		final = "¿Lo has visto? El vidrio, blando como cera. Así se trabajaba en el Sol Roto.",
	},
	{
		id = "cics13", nombre = "El Abuelo Cascajo", zona = Z,
		da = "Brandal", recibe = "Brandal", nivel = 46, nivelRec = 46, previa = "cic4",
		objetivos = { { tipo = "matar", monstruo = "Abuelo Cascajo", n = 1, texto = "El Abuelo Cascajo, junto al Lago de Vidrio", donde = punto("cascajo") } },
		recompensa = { exp = 18000, oro = 200, elegir = { [1] = { con(E44.arma[1], 1) }, [2] = { con(E44.arma[2], 1) }, [3] = { con(E44.arma[3], 1) }, [4] = { con(E44.arma[4], 1) } } },
		intro = "Hay un escarabajo viejo con un caparazón de vidrio que no lo rompe ni mi mejor martillo. Solo se abre cuando le da de lleno el destello de un Ojo de Sol: que alguien oriente uno mientras está cerca.",
		progreso = "El Abuelo Cascajo sale a la orilla sur del Lago de Vidrio cada tres cuartos de hora. Hay Ojos de Sol a pocos pasos.",
		final = "¿Muerto? Con su caparazón hago un yunque que canta.",
	},
	{
		id = "cics14", nombre = "Fuelles para Brandal", zona = Z,
		da = "Brandal", recibe = "Brandal", nivel = 46, nivelRec = 46, previa = "cic7",
		objetivos = { { tipo = "botin", monstruo = "Ciclope Fundidor", n = 5, prob = 50, texto = "Fuelles de cíclope fundidor" } },
		recompensa = { exp = 16000, oro = 120 },
		intro = "Los cíclopes fundidores llevan fuelles al cinto. Cinco. Mi fragua respira mal.",
		progreso = "Los cíclopes fundidores trabajan en los Escoriales y en la Cantera.",
		final = "Ahora sí sopla. \161Por la forja!",
	},
	{
		id = "cics15", nombre = "El hierro vuelve", zona = Z,
		da = "Dagra", recibe = "Dagra", nivel = 47, nivelRec = 47, previa = "cic7",
		objetivos = { { tipo = "recoger", objeto = "lingote_cantera", n = 8, texto = "Lingotes de las vagonetas de la Cantera" } },
		recompensa = { exp = 14000, oro = 110 },
		intro = "Ese hierro lo sacó mi gente de Hondahierro. Ocho cargas de las vagonetas de la Cantera: se las mando a Ugra.",
		progreso = "Las vagonetas cargadas están en la Cantera del Sol Roto.",
		final = "Los Libres tienen su hierro. Que Ugra forje herramientas, no cadenas.",
	},
	{
		id = "cics16", nombre = "Una lámpara apagada", zona = Z,
		da = "Orsa", recibe = "Orsa", nivel = 48, nivelRec = 48, previa = "cic8",
		objetivos = { { tipo = "recoger", objeto = "sello_lampara", n = 3, texto = "Lacres con una lámpara apagada, en la Cantera" } },
		recompensa = { exp = 15000, oro = 120 },
		intro = "El libro de Zafra hablaba de pagos con una lámpara apagada. En la Cantera dejaron cajas con ese lacre. Tráeme tres: quiero ver esa lámpara con mis ojos.",
		progreso = "Las lámparas apagadas marcan las cajas de pago, en la Cantera del Sol Roto.",
		final = "Una lámpara apagada. Del otro lado del mar. ...Guárdalas. Algún día alguien sabrá de quién son.",
	},

	-- Encargos diarios del atril de Hollín Alto -------------------------------------------------------------------------
	{
		id = "cic_d1", nombre = "Escarabajos en los Escoriales", zona = Z,
		da = "tablon:hollin", recibe = "tablon:hollin", nivel = 40, nivelRec = 40, previa = "cic2", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Escarabajo de Cristal", n = 12, texto = "Escarabajos de cristal" } },
		recompensa = { exp = 9000, oro = 150 },
		intro = "SE PAGA. Doce escarabajos de cristal menos en los Escoriales. Cobrar en este atril. (Un encargo por día.)",
		progreso = "El encargo sigue en el atril: doce escarabajos de cristal.",
		final = "Brandal dejó una bolsa con monedas y un lingote sin marca.",
	},
	{
		id = "cic_d2", nombre = "Cuarzo para el vidriero", zona = Z,
		da = "tablon:hollin", recibe = "tablon:hollin", nivel = 42, nivelRec = 42, previa = "cic3", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "cuarzo", n = 8, texto = "Cuarzo ahumado" } },
		recompensa = { exp = 10000, oro = 170 },
		intro = "SE PAGA. Ocho piedras de cuarzo ahumado para el Taller del Vidrio. Cobrar en este atril. (Un encargo por día.)",
		progreso = "El cuarzo ahumado asoma en la Cicatriz y en el primer piso de las Venas.",
		final = "Quiteria dejó la paga envuelta en un trapo con olor a horno.",
	},
	{
		id = "cic_d3", nombre = "Apuntar los Ojos", zona = Z,
		da = "tablon:hollin", recibe = "tablon:hollin", nivel = 44, nivelRec = 44, previa = "cic4", repetible = "diaria",
		objetivos = { { tipo = "recoger", objeto = "ojo_sol", n = 4, texto = "Orienta cuatro Ojos de Sol hacia su cuenco" } },
		recompensa = { exp = 10000, oro = 170 },
		intro = "SE PAGA. Cuatro Ojos de Sol orientados hacia su cuenco: los fundidores quieren trabajar el vidrio blando. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los Ojos de Sol están en la Cicatriz y en la Cantera.",
		final = "La paga, y una nota: «el vidrio estaba como mantequilla».",
	},
	{
		id = "cic_d4", nombre = "Cíclopes de la Cicatriz", zona = Z,
		da = "tablon:hollin", recibe = "tablon:hollin", nivel = 46, nivelRec = 46, previa = "cic2", repetible = "diaria",
		objetivos = {
			{ tipo = "matar", monstruo = "Ciclope de Carga", n = 5, texto = "Cíclopes de carga" },
			{ tipo = "matar", monstruo = "Ciclope Fundidor", n = 5, texto = "Cíclopes fundidores" },
		},
		recompensa = { exp = 11000, oro = 190 },
		intro = "SE PAGA. Diez cíclopes menos: cinco de carga y cinco fundidores. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los cíclopes andan por los Escoriales y la Cantera.",
		final = "La guardia enana pagó sin preguntar.",
	},
	{
		id = "cic_d5", nombre = "Guardias en los hornos", zona = Z,
		da = "tablon:hollin", recibe = "tablon:hollin", nivel = 48, nivelRec = 48, previa = "cic7", repetible = "diaria",
		objetivos = { { tipo = "matar", monstruo = "Guardia Colmillo", n = 10, texto = "Guardias colmillo" } },
		recompensa = { exp = 12000, oro = 210 },
		intro = "SE PAGA. Diez guardias colmillo menos en los Hornos Muertos y la Cantera. Cobrar en este atril. (Un encargo por día.)",
		progreso = "Los guardias colmillo vigilan los Hornos Muertos y la Cantera.",
		final = "Dagra dejó la paga y un grillete roto, como recibo.",
	},
}
for _, m in ipairs(LISTA) do
	table.insert(Misiones.LISTA, m)
end
EquipoFuentes = EquipoFuentes or {}
for _, t in ipairs({ { E44, "Misiones: Cicatriz de Vidrio (nivel 44)" }, { E48, "Misiones: Cicatriz de Vidrio (nivel 48)" } }) do
	for _, tipo in pairs(t[1]) do
		for _, pieza in pairs(tipo) do
			table.insert(EquipoFuentes, { t[2], { pieza[1] } })
		end
	end
end
