-- Faros apagados (vault OT-MMO/lore/red-de-faros.md §3, aprobado el 25-oct): en cada región 3-10 un decorado pequeño del
-- faro y una PLACA DE CADENCIA. «Apuntar la cadencia» = usar la placa (barra de 2 s), una vez por personaje (storage): da
-- la hoja del Portulano de ese faro (objeto de lectura), unos 2 000 de experiencia (para no tocar el reparto 65/20/15) y el
-- aviso de que el faro queda anotado como «Faro apagado» (mapa.lua lo lista en LUGARES). Sin combate ni puerta de nivel.
-- Placas: faros/plano.lua (FarosPlano, construir_faros_apagados.mts) para las regiones 3-6 y MicelioPlano.faro_placa
-- (construir_micelio.mts) para el Faro de Levante y MesetasPlano.faro_placa (construir_mesetas.mts) para el del Viento
-- Roto (región 8, storage 47285) y ArdamarPlano.faro_placa (construir_ardamar.mts) para el de la Corona (región 9, storage
-- 47286) y UmbralPlano.faro_placa (construir_umbral.mts) para el del Umbral (región 10, storage 47287: el único que se
-- reenciende, umbral/reencendido.lua). Inerte hasta que la casilla exista (mapa publicado).
-- Misiones: Misiones.recogerExterno(player, "cadencia_<clave>") (la S9 de la región 7 pide «cadencia_levante»).
-- Sin nombrar el Pozo ni el Cónclave: los faros 2-5 son «luces que se apagaron».

Faros = Faros or {}
local AID_PLACA, ITEM_PLACA = 45390, 31518
local EXP = 2000

Faros.LISTA = {
	anegado = { storage = 47280, nombre = "Faro Anegado", region = "Marismas de Cenagal", cadencia = "dos y dos",
		hoja = "Una hoja del portulano, húmeda en los bordes. «Faro Anegado. Dos y dos. Se ve solo desde el agua.» Al margen: «la abadía guardaba su lámpara»." },
	cabo_roto = { storage = 47281, nombre = "Faro del Cabo Roto", region = "Costa de las Campanas", cadencia = "uno, uno y tres",
		hoja = "Una hoja del portulano con sal seca. «Faro del Cabo Roto. Uno, uno y tres. La campana se añadió después, para la niebla.»" },
	caido = { storage = 47282, nombre = "Faro Caído", region = "Cicatriz de Vidrio", cadencia = "cuatro",
		hoja = "Una hoja del portulano manchada de hollín. «Faro Caído. Cuatro golpes seguidos. Sus lentes se hicieron en el Sol Roto.»" },
	raiz = { storage = 47283, nombre = "Faro de la Raíz", region = "Isla de la Raíz Antigua", cadencia = "uno y dos",
		hoja = "Una hoja del portulano que huele a resina. «Faro de la Raíz. Uno y dos. Era un árbol, no una torre: el faro se apagó y el pacto siguió.»" },
	levante = { storage = 47284, nombre = "Faro de Levante", region = "Bóvedas de Micelio", cadencia = "dos, uno y uno",
		hoja = "Una hoja del portulano con un sello de balanza dentro de una lámpara apagada. «Faro de Levante. Dos, uno y uno. Su farero llevaba la cuenta del combustible.»" },
	viento_roto = { storage = 47285, nombre = "Faro del Viento Roto", region = "Mesetas del Viento Roto", cadencia = "cinco",
		hoja = "Una hoja del portulano chamuscada por un lado. «Faro del Viento Roto. Cinco golpes seguidos. No se apagó: lo derribaron desde las mesetas.»" },
	corona = { storage = 47286, nombre = "Faro de la Corona", region = "Ruinas de Ardamar", cadencia = "uno y cuatro",
		hoja = "Una hoja del portulano con el sello de una corona partida. «Faro de la Corona. Uno y cuatro. La lente reventó por dentro: desde aquí la corte tiraba de los nueve.»" },
	umbral = { storage = 47287, nombre = "Faro del Umbral", region = "Umbral de Brasa", cadencia = "tres y dos",
		hoja = "La novena hoja del portulano, tibia todavía. «Faro del Umbral. Tres y dos. No se rompió: lo dejaron solo. Se enciende entre muchos.»" },
}

local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(t))
end
local placas = {} -- «x,y,z» → clave
local function placaPos(clave)
	if clave == "levante" then
		local p = MicelioPlano and MicelioPlano.faro_placa
		return p and Position(p[1], p[2], p[3])
	end
	if clave == "viento_roto" then
		local p = MesetasPlano and MesetasPlano.faro_placa
		return p and Position(p[1], p[2], p[3])
	end
	if clave == "corona" then
		local p = ArdamarPlano and ArdamarPlano.faro_placa
		return p and Position(p[1], p[2], p[3])
	end
	if clave == "umbral" then
		local p = UmbralPlano and UmbralPlano.faro_placa
		return p and Position(p[1], p[2], p[3])
	end
	local f = FarosPlano and FarosPlano[clave]
	return f and Position(f.placa[1], f.placa[2], f.placa[3])
end

local function apuntar(player, clave)
	local f = Faros.LISTA[clave]
	if player:getStorageValue(f.storage) == 1 then
		aviso(player, ("Ya apuntaste la cadencia del %s: %s."):format(f.nombre, f.cadencia))
		return
	end
	player:setStorageValue(f.storage, 1)
	if Pistas then
		Pistas.LISTA["portulano_" .. clave] = { storage = f.storage + 10, item = 2821, nombre = "Portulano: " .. f.nombre, descripcion = f.hoja, aviso = "Apuntas la cadencia en una hoja del portulano." }
		Pistas.dar(player, "portulano_" .. clave)
	end
	player:addExperience(EXP, true)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	aviso(player, ("%s (%s): cadencia «%s». Queda anotado en tu mapa como faro apagado."):format(f.nombre, f.region, f.cadencia))
	if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(player, "cadencia_" .. clave, clave, 60) end
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local pos = item:getPosition()
	local clave = placas[pos.x .. "," .. pos.y .. "," .. pos.z]
	if not clave then return true end
	if player:getPosition():getDistance(pos) > 1 then
		aviso(player, "Acércate a la placa para apuntar la cadencia.")
		return true
	end
	if player:getStorageValue(Faros.LISTA[clave].storage) == 1 then
		apuntar(player, clave)
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Apuntando la cadencia", 2000, function(p) apuntar(p, clave) end, { danio = true })
	return true
end
usar:aid(AID_PLACA)
usar:register()

-- ¿Cuántos faros apagados ha apuntado? (para los NPC y el nivel 100: «Luces del Mundo»)
function Faros.apuntados(player)
	local n = 0
	for _, f in pairs(Faros.LISTA) do if player:getStorageValue(f.storage) == 1 then n = n + 1 end end
	return n
end

local arranque = GlobalEvent("FarosArranque")
function arranque.onStartup()
	local n = 0
	for clave, f in pairs(Faros.LISTA) do
		local p = placaPos(clave)
		local t = p and Tile(p)
		local it = t and t:getItemById(ITEM_PLACA)
		if it then
			it:setActionId(AID_PLACA)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "placa de cadencia")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, Cine.limpio(("%s. Cadencia grabada: %s. Úsala para apuntarla en el portulano."):format(f.nombre, f.cadencia)))
			placas[p.x .. "," .. p.y .. "," .. p.z] = clave
			n = n + 1
		end
	end
	if n > 0 then logger.info("[Faros] {} placas de cadencia listas", n) end
	return true
end
arranque:register()
