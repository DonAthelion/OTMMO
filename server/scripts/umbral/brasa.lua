-- «La Brasa del Umbral»: la regla del Umbral de Brasa (región 10; vault OT-MMO/mapas/region-10/plano.md §2.1). La Grieta
-- carga de brasa a quien anda al raso, y la brasa ENTRE VARIOS PESA MENOS: es una carga que se reparte, no un pacto (región
-- 6), una deuda (7), el clima (8) ni una ley (9). Anticipa el final de la campaña (la contención compartida). Obligatoria
-- pero esquivable: en el pueblo, en los Túneles y en la Cámara no carga.
--   · Cada 20 s, al raso (pisos 6-7, dentro de la caja, fuera de la Guardia de la Grieta y de zona protegida), cada jugador
--     recibe 1 punto de brasa REPARTIDO entre los que van juntos: con k jugadores a ≤ 3 (él incluido, hasta 4), 1/k.
--     Matar un monstruo del Umbral suma medio punto más a quien lo mata (el carbón vivo salta).
--   · A 7 puntos, aviso; a 9, aviso fuerte; a 10, DESBORDE: un 25 % de la vida a él y un 15 % a quien tenga a ≤ 2, sale una
--     Ascua Desbordada a su lado y la brasa vuelve a 0.
--   · Linternas de contención (9, UmbralPlano.linternas; actionid 45436): usarlas con 3 puntos o más descarga toda la brasa:
--     1 ascua contenida (22724) por cada 3 puntos y Templado 5 min (los monstruos del Umbral hacen un 15 % menos). Si otro
--     jugador descargó en la MISMA linterna en los últimos 15 s, contención compartida: +1 ascua a los dos y Templado 8 min.
--   · Se guarda en el personaje (storage 47414, en décimas): salir del juego no la vacía.
-- Misiones (Misiones.recogerExterno): «descarga», «descarga_compartida», «linternas_distintas», «templado_mata».
-- Inerte hasta que exista el mapa (las casillas de UmbralPlano.linternas).

Umbral = Umbral or {}
Umbral.BRASA_CADA, Umbral.BRASA_RADIO, Umbral.BRASA_MAX = 20, 3, 100      -- décimas: 100 = 10 puntos
Umbral.BRASA_MATAR, Umbral.BRASA_MIN_DESCARGA = 5, 30
Umbral.DESBORDE_PCT, Umbral.DESBORDE_VECINOS_PCT = 25, 15
Umbral.TEMPLADO_S, Umbral.TEMPLADO_COMPARTIDO_S, Umbral.TEMPLADO_PCT, Umbral.COMPARTIDA_S = 5 * 60, 8 * 60, 15, 15
Umbral.ASCUA = 22724
Umbral.ST_BRASA = 47414
local AID_LINTERNA, ITEM_LINTERNA = 45436, 2114

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end

local activa = false
local templados = {} -- [guid] = os.time() de fin
local ultimaDescarga = {} -- [i linterna] = { guid, t }
local proximo = 0

local function alRasoEn(pos)
	local c, u = UmbralPlano.caja, UmbralPlano.ciudad
	if pos.z < 6 or pos.z > 7 or pos.x < c[1] or pos.x > c[3] or pos.y < c[2] or pos.y > c[4] then return false end
	if pos.x >= u[1] and pos.x <= u[3] and pos.y >= u[2] and pos.y <= u[4] then return false end
	local t = Tile(pos)
	return t ~= nil and not t:hasFlag(TILESTATE_PROTECTIONZONE)
end
Umbral.alRasoEn = alRasoEn

function Umbral.brasa(player)
	return math.max(0, player:getStorageValue(Umbral.ST_BRASA))
end
local function fijar(player, d)
	player:setStorageValue(Umbral.ST_BRASA, math.max(0, math.min(Umbral.BRASA_MAX, d)))
end
function Umbral.templado(player)
	return player and player:isPlayer() and (templados[player:getGuid()] or 0) > os.time() or false
end

local function desborde(p)
	local pos = p:getPosition()
	fijar(p, 0)
	local d = math.floor(p:getMaxHealth() * Umbral.DESBORDE_PCT / 100)
	doTargetCombatHealth(0, p, COMBAT_FIREDAMAGE, -d, -d, CONST_ME_FIREAREA)
	for _, o in ipairs(Game.getSpectators(pos, false, true, 2, 2, 2, 2)) do
		if o:getId() ~= p:getId() then
			local dd = math.floor(o:getMaxHealth() * Umbral.DESBORDE_VECINOS_PCT / 100)
			doTargetCombatHealth(0, o, COMBAT_FIREDAMAGE, -dd, -dd, CONST_ME_HITBYFIRE)
			aviso(o, ("La brasa de %s se desborda y te alcanza."):format(p:getName()))
		end
	end
	for _, dlt in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 } }) do
		local q = Position(pos.x + dlt[1], pos.y + dlt[2], pos.z)
		local t = Tile(q)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature() then
			local m = Game.createMonster("Ascua Desbordada", q, false, true)
			if m then m:setTarget(p); if Amenaza and Amenaza.sumar then Amenaza.sumar(m, p, 300) end; break end
		end
	end
	aviso(p, "¡Desborde! La brasa que llevabas encima estalla. Descárgala antes en una linterna de contención, y mejor acompañado.")
end

-- suma décimas y avisa al cruzar 7, 9 y 10 puntos
local function cargar(p, dec)
	local antes = Umbral.brasa(p)
	local ahora = math.min(Umbral.BRASA_MAX, antes + dec)
	fijar(p, ahora)
	if ahora >= Umbral.BRASA_MAX then desborde(p); return end
	local a, b = math.floor(antes / 10), math.floor(ahora / 10)
	if b > a then
		if b >= 9 then
			aviso(p, ("Brasa %d/10: estás a punto de desbordarte. ¡Descárgala en una linterna de contención!"):format(b))
			if Avisos and Avisos.anunciar then Avisos.anunciar({ encuentro = "brasa-" .. p:getGuid(), tipo = "INTERRUMPE", habilidad = "Brasa 9/10: a una linterna", ms = 4000, jugadores = { p } }) end
			p:getPosition():sendMagicEffect(CONST_ME_HITBYFIRE)
		elseif b >= 7 then
			aviso(p, ("Brasa %d/10: te pesa. Las linternas de contención la descargan."):format(b))
		elseif b >= 3 and a < 3 then
			aviso(p, "Brasa 3/10: ya puedes descargarla en una linterna de contención. Entre varios carga menos.")
		end
	end
end
Umbral.cargar = cargar

local function cuantosJuntos(p)
	local pos, n = p:getPosition(), 1
	for _, o in ipairs(Game.getSpectators(pos, false, true, Umbral.BRASA_RADIO, Umbral.BRASA_RADIO, Umbral.BRASA_RADIO, Umbral.BRASA_RADIO)) do
		if o:getId() ~= p:getId() and o:getPosition().z == pos.z and alRasoEn(o:getPosition()) then n = n + 1 end
	end
	return math.min(4, n)
end

local reloj = GlobalEvent("UmbralBrasa")
function reloj.onThink(interval)
	if not activa or os.time() < proximo then return true end
	proximo = os.time() + Umbral.BRASA_CADA
	for _, p in ipairs(Game.getPlayers()) do
		if alRasoEn(p:getPosition()) and not p:isInGhostMode() then
			cargar(p, math.floor(10 / cuantosJuntos(p) + 0.5))
		end
	end
	return true
end
reloj:interval(1000)
reloj:register()

-- los monstruos del Umbral: Templado = un 15 % menos de su daño
local DE_LA_REGION = {
	["Sabueso de Ceniza"] = true, ["Bestia de Brasa"] = true, ["Reptante de Magma"] = true, ["Golem de Escoria"] = true, ["Elector del Conclave"] = true,
	["Portaantorchas del Conclave"] = true, ["Hongo de Ceniza"] = true, ["Gusano de Lava"] = true, ["Acechador de la Grieta"] = true, ["Custodio de Basalto"] = true,
	["Igneo del Umbral"] = true, ["Ascua Desbordada"] = true,
}
Umbral.DE_LA_REGION = DE_LA_REGION
local temple = CreatureEvent("UmbralTemplado")
function temple.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isMonster() and DE_LA_REGION[attacker:getName()] and Umbral.templado(creature) then
		local f = 1 - Umbral.TEMPLADO_PCT / 100
		return math.floor(primaryDamage * f), primaryType, math.floor(secondaryDamage * f), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
temple:register()
local entrar = CreatureEvent("UmbralLogin")
function entrar.onLogin(player)
	player:registerEvent("UmbralTemplado")
	return true
end
entrar:register()

-- matar: medio punto de brasa al que mata (al raso) y la misión «templado_mata»
local matar = EventCallback("UmbralBrasaMatar")
function matar.playerOnKill(player, monster)
	if not activa or not player or not monster or not monster:isMonster() or not DE_LA_REGION[monster:getName()] then return end
	if alRasoEn(player:getPosition()) and monster:getName() ~= "Ascua Desbordada" then cargar(player, Umbral.BRASA_MATAR) end
	if Umbral.templado(player) and Misiones and Misiones.recogerExterno then Misiones.recogerExterno(player, "templado_mata", tostring(monster:getId()), 3600) end
end
matar:register()

local function linternaEn(pos)
	for i, l in ipairs(UmbralPlano.linternas) do
		if l[1] == pos.x and l[2] == pos.y and l[3] == pos.z then return i end
	end
end
function Umbral.descargar(player, i)
	local b = Umbral.brasa(player)
	if b < Umbral.BRASA_MIN_DESCARGA then
		aviso(player, ("Tu brasa (%d/10) aún no llena la linterna: hacen falta 3 puntos."):format(math.floor(b / 10)))
		return false
	end
	local g, ahora = player:getGuid(), os.time()
	local n = math.floor(b / Umbral.BRASA_MIN_DESCARGA)
	local u = ultimaDescarga[i]
	local compartida = u and u.guid ~= g and ahora - u.t <= Umbral.COMPARTIDA_S and Player(u.guid) ~= nil
	fijar(player, 0)
	player:addItem(Umbral.ASCUA, n + (compartida and 1 or 0))
	templados[g] = ahora + (compartida and Umbral.TEMPLADO_COMPARTIDO_S or Umbral.TEMPLADO_S)
	local p = UmbralPlano.linternas[i]
	Position(p[1], p[2], p[3]):sendMagicEffect(compartida and CONST_ME_HOLYAREA or CONST_ME_FIREAREA)
	local lugar = tostring(ahora)
	if Misiones and Misiones.recogerExterno then
		Misiones.recogerExterno(player, "descarga", lugar, 60)
		Misiones.recogerExterno(player, "linternas_distintas", tostring(i), 86400)
	end
	if compartida then
		local otro = Player(u.guid)
		otro:addItem(Umbral.ASCUA, 1)
		templados[u.guid] = math.max(templados[u.guid] or 0, ahora + Umbral.TEMPLADO_COMPARTIDO_S)
		aviso(otro, ("Contención compartida: %s descarga en la misma linterna. Una ascua más y Templado %d minutos."):format(player:getName(), math.floor(Umbral.TEMPLADO_COMPARTIDO_S / 60)))
		if Misiones and Misiones.recogerExterno then
			Misiones.recogerExterno(player, "descarga_compartida", lugar, 60)
			Misiones.recogerExterno(otro, "descarga_compartida", lugar, 60)
		end
		ultimaDescarga[i] = nil
		aviso(player, ("Contención compartida con %s: %d ascuas contenidas y Templado %d minutos (los monstruos del Umbral te hacen un %d %% menos)."):format(otro:getName(), n + 1, math.floor(Umbral.TEMPLADO_COMPARTIDO_S / 60), Umbral.TEMPLADO_PCT))
	else
		ultimaDescarga[i] = { guid = g, t = ahora }
		aviso(player, ("Descargas la brasa en la linterna: %d ascuas contenidas y Templado %d minutos (los monstruos del Umbral te hacen un %d %% menos). Si alguien descarga aquí en %d s, pesa menos para los dos."):format(n, math.floor(Umbral.TEMPLADO_S / 60), Umbral.TEMPLADO_PCT, Umbral.COMPARTIDA_S))
	end
	return true
end
local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local i = activa and linternaEn(item:getPosition())
	if i then Umbral.descargar(player, i) end
	return true
end
usar:aid(AID_LINTERNA)
usar:register()

local arranque = GlobalEvent("UmbralBrasaArranque")
function arranque.onStartup()
	if not UmbralPlano then return true end
	local n = 0
	for _, l in ipairs(UmbralPlano.linternas) do
		local t = Tile(Position(l[1], l[2], l[3]))
		local it = t and t:getItemById(ITEM_LINTERNA)
		if it then
			it:setActionId(AID_LINTERNA)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "linterna de contención")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Un brasero de la Guardia de la Grieta. Úsalo con 3 puntos de brasa o más para descargarla. Si otro descarga en la misma en 15 s, pesa menos para los dos."))
			n = n + 1
		end
	end
	if n == 0 then return true end -- mapa del Umbral sin publicar
	activa = true
	logger.info("[Umbral] {} linternas de contención listas (la Brasa del Umbral)", n)
	return true
end
arranque:register()

-- !brasa: estado (cualquiera). SOLO PRUEBAS con «Qa …» o «Prueba …»: «!brasa N» fija N puntos; «!brasa tic» fuerza un pulso.
local cmd = TalkAction("!brasa")
function cmd.onSay(player, words, param)
	if not activa then return false end
	local qa = (MODO_PRUEBAS or PRUEBA_JUEGO) and (player:getName():find("^Qa ") or player:getName():find("^Prueba "))
	if qa and tonumber(param) then
		fijar(player, math.floor(tonumber(param) * 10))
	elseif qa and param == "tic" then
		proximo = 0
	end
	aviso(player, ("Brasa: %.1f/10; al raso: %s; juntos: %d; templado: %s"):format(Umbral.brasa(player) / 10, alRasoEn(player:getPosition()) and "sí" or "no",
		cuantosJuntos(player), Umbral.templado(player) and ((templados[player:getGuid()] - os.time()) .. " s") or "no"))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
