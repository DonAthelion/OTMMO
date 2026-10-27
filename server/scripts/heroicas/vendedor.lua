-- Aurelia, la intendente de los emblemas del Faro (Vigilia, templo): cambia Emblemas del Faro (saldo del personaje,
-- Heroica.saldo) por el equipo de
-- índice 110 de las heroicas (heroicas/heroicas.lua, Heroica.PIEZAS: piezas y precios). Es la red contra la mala suerte en
-- los dados (plan de raids §13.8): vende la pieza de TU tipo de armadura y clase, en calidad poco común; en los jefes
-- heroicos la misma pieza puede salir rara o épica. Diálogo: {lista}, o la ranura ({cabeza}, {cuerpo}, {piernas}, {pies},
-- {arma}, {escudo}, {anillo}, {amuleto}) y luego {sí}.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

local NOMBRE = "Aurelia"
local POS = Position(1520, 1400, 7) -- templo de Vigilia, pared este (lejos de Hermana Lys y Corvo: «hola» no saluda a dos)
local RANURAS = { "cabeza", "cuerpo", "piernas", "pies", "arma", "escudo", "anillo", "amuleto" }
local oferta = {} -- [player id] = pieza que espera el «sí»

local function piezaDe(player, ranura)
	local voc = player:getVocation():getBaseId()
	local primera
	-- el Bardo tiene tres instrumentos y el Gunslinger tres armas: la de la familia de su rama (sin rama, la primera)
	local familia = voc == 12 and Bardo and Bardo.familiaRama(player) or voc == 13 and Gunslinger and Gunslinger.familiaRama(player)
	for _, p in ipairs(Heroica.PIEZAS) do
		if p.ranura == ranura and table.contains(p.clases, voc) then
			if not p.familia or p.familia == familia then
				return p
			end
			primera = primera or p
		end
	end
	return primera
end

local npcType = Game.createNpcType(NOMBRE)
local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, from, to) npcHandler:onMove(npc, creature, from, to) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, player) npcHandler:onCloseChannel(npc, player) end

local function decir(npc, player, texto)
	npcHandler:say(cp(texto), npc, player)
	return true
end

local function comprar(npc, player, p)
	oferta[player:getId()] = nil
	local tengo = Heroica.saldo(player)
	if tengo < p.precio then
		return decir(npc, player, ("Te faltan emblemas: %s cuesta %d y llevas %d."):format(p.nombre, p.precio, tengo))
	end
	local item, buzon = Equipo.dar(player, p.id, 1, p.nombre,
		("Calidad poco común. Comprada a Aurelia por %d emblemas del Faro · índice de objeto %d."):format(p.precio, Heroica.INDICE))
	if not item then
		return decir(npc, player, "No puedo dártela ahora. Haz sitio y vuelve.")
	end
	if not Heroica.gastar(player, p.precio) then -- no debería pasar: ya se miró el saldo
		item:remove()
		return decir(npc, player, "Algo no cuadra con tus emblemas. Vuelve a intentarlo.")
	end
	pcall(db.query, ("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, 0, %s, %d, 1, %d)")
		:format(player:getGuid(), db.escapeString("Aurelia (emblemas)"), p.id, os.time()))
	player:save()
	logger.info("[Heroica] {} compra {} ({}) por {} emblemas", player:getName(), p.nombre, p.id, p.precio)
	return decir(npc, player, ("Aquí tienes: %s.%s Te quedan %d emblemas."):format(p.nombre, buzon and " Va a tu buzón." or "",
		Heroica.saldo(player)))
end

local SALUDO = "La luz te reciba, |PLAYERNAME|. Tienes %d emblemas del Faro. Los cambio por equipo de las heroicas: di {lista}, o la pieza: {cabeza}, {cuerpo}, {piernas}, {pies}, {arma}, {escudo}, {anillo} o {amuleto}."
npcHandler:setMessage(MESSAGE_GREET, cp(SALUDO:format(0)))
-- el saludo lleva el saldo de quien saluda (se pone justo antes de decirlo: npc_handler.lua llama antes a este callback)
npcHandler:setCallback(CALLBACK_GREET, function(npc, player)
	Heroica.convertir(player)
	npcHandler:setMessage(MESSAGE_GREET, cp(SALUDO:format(Heroica.saldo(player))))
	return true
end)
npcHandler:setMessage(MESSAGE_FAREWELL, cp("Que el Faro te guíe."))
npcHandler:setMessage(MESSAGE_WALKAWAY, cp("Que el Faro te guíe."))
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, function(npc, player, type, msg)
	if not npcHandler:checkInteraction(npc, player) then
		return false
	end
	msg = sinAcentos(msg)
	Heroica.convertir(player) -- emblemas-objeto que queden: al saldo
	if msg:find("^%s*si%s*$") or msg:find("^%s*vale") then
		local p = oferta[player:getId()]
		if p then
			return comprar(npc, player, p)
		end
		return decir(npc, player, "¿Sí qué? Dime la pieza.")
	elseif msg:find("^%s*no%s*$") then
		oferta[player:getId()] = nil
		return decir(npc, player, "Como quieras.")
	elseif msg:find("lista") or msg:find("emblema") then
		local l = {}
		for _, r in ipairs(RANURAS) do
			local p = piezaDe(player, r)
			if p then
				l[#l + 1] = ("%s %d"):format(p.nombre, p.precio)
			end
		end
		return decir(npc, player, ("Para ti (nivel %d, índice %d): %s. Llevas %d emblemas. Los dan los jefes de las dungeons heroicas.")
			:format(Heroica.NIVEL, Heroica.INDICE, table.concat(l, ", "), Heroica.saldo(player)))
	end
	for _, r in ipairs(RANURAS) do
		if msg:find(r) then
			local p = piezaDe(player, r)
			if not p then
				return decir(npc, player, "Para tu clase no tengo eso.")
			end
			oferta[player:getId()] = p
			return decir(npc, player, ("%s (%s, nivel %d, índice %d) cuesta %d emblemas del Faro. ¿La quieres? {sí}")
				:format(p.nombre, p.tipo, Heroica.NIVEL, Heroica.INDICE, p.precio))
		end
	end
	return false
end)
local foco = FocusModule:new()
npcHandler:addModule(foco, NOMBRE, true, true, false)
local function exacto(keywords, message)
	local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!\161]+$", "")
	return m == keywords[1] or m == keywords[1] .. " " .. NOMBRE:lower()
end
for _, w in ipairs({ "hola", "buenas" }) do
	keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onGreet, { module = foco })
end
for _, w in ipairs({ "adios", "chao" }) do
	keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onFarewell, { module = foco })
end
npcType:register({
	name = NOMBRE, description = cp("Aurelia, intendente de los emblemas del Faro"), health = 100, maxHealth = 100,
	walkInterval = 0, walkRadius = 0, flags = { floorchange = false },
	outfit = { lookType = 139, lookHead = 0, lookBody = 86, lookLegs = 86, lookFeet = 114, lookAddons = 1 },
	voices = { interval = 40000, chance = 20, { text = cp("Emblemas del Faro: los jefes heroicos los dan, yo los cambio.") } },
})

local arranque = GlobalEvent("HeroicaVendedorArranque")
function arranque.onStartup()
	local t = Tile(POS)
	if not (t and t:getGround()) then
		logger.error("[Heroica] no hay suelo para {} en {}", NOMBRE, POS:toString())
	elseif not Game.createNpc(NOMBRE, POS) then
		logger.error("[Heroica] no se pudo crear a {} en {}", NOMBRE, POS:toString())
	end
	return true
end
arranque:register()

local salida = CreatureEvent("HeroicaVendedorLogout")
function salida.onLogout(player)
	oferta[player:getId()] = nil
	return true
end
salida:register()
local entrada = CreatureEvent("HeroicaVendedorLogin")
function entrada.onLogin(player)
	player:registerEvent("HeroicaVendedorLogout")
	return true
end
entrada:register()
