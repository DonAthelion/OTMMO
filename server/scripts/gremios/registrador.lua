-- Registrador de Gremios (Maese Ivo), en la Ciudad Alta de Vigilia, frente a las sedes de gremio. Funda gremios con un
-- acta de tres firmas: el líder (nivel Gremios.NIVEL) dice {fundar} y el nombre; dos compañeros de OTRAS cuentas le dicen
-- {firmar} antes de que pasen 15 minutos; con la segunda firma se cobra el oro al líder y se funda (Gremios.fundar).
-- Se crea por script (Game.createNpc), como los NPC de npcs/vigilia.lua: no hace falta tocar el mapa.

Gremios = Gremios or {} -- lo rellena gremios.lua (Canary no carga los archivos en orden: aquí solo se usa en los callbacks)
local G = Gremios
local NOMBRE = "Maese Ivo"
local POS = Position(1575, 1372, 6) -- Ciudad Alta, plaza entre las tres sedes

local actas = {} -- guid del líder → { nombre, firmas = { guid... }, hasta }
local pide = {} -- guid → "nombre" (esperando el nombre del gremio) | { acta = guid del líder } (esperando el «sí»)

local function cp(s) -- UTF-8 → cp1252 (copia de Gremios.cp: hace falta al cargar, antes que gremios.lua)
	return (tostring(s or ""):gsub("[\194-\195][\128-\191]", function(c)
		local a, b = c:byte(1, 2)
		return string.char((a - 192) * 64 + (b - 128))
	end))
end

local function sinAcentos(s)
	return (G.u8(s):lower():gsub("\195[\160-\191]", { ["\195\161"] = "a", ["\195\169"] = "e", ["\195\173"] = "i", ["\195\179"] = "o", ["\195\186"] = "u" }))
end

local function oro(n)
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

local function vigentes()
	local l = {}
	for guid, a in pairs(actas) do
		if a.hasta < os.time() or not Player(guid) then
			actas[guid] = nil
		else
			l[#l + 1] = guid
		end
	end
	return l
end

local function nombreLibre(nombre)
	local r = db.storeQuery("SELECT id FROM guilds WHERE name = " .. db.escapeString(nombre))
	if r then
		Result.free(r)
		return false
	end
	for _, a in pairs(actas) do
		if a.nombre:lower() == nombre:lower() then
			return false
		end
	end
	return true
end

-- Requisitos del líder; devuelve el motivo si falta algo.
local function faltaLider(player)
	if G.miembro(player:getGuid()) then
		return "Ya perteneces a un gremio. Para fundar otro, antes tienes que dejar el tuyo."
	end
	if player:getLevel() < G.NIVEL then
		return "Para fundar un gremio hace falta haber llegado a nivel " .. G.NIVEL .. "."
	end
	if player:getMoney() + player:getBankBalance() < G.COSTE then
		return "El registro cuesta " .. oro(G.COSTE) .. " de oro, entre lo que llevas y tu banco. Vuelve cuando lo tengas."
	end
end

-- Cobra primero lo que lleva encima y el resto del banco (Player.removeMoneyBank de Canary avisa en inglés).
local function cobrar(player, monto)
	if player:getMoney() + player:getBankBalance() < monto then
		return false
	end
	local mano = math.min(monto, player:getMoney())
	if mano > 0 and not player:removeMoney(mano) then
		return false
	end
	if monto > mano then
		player:setBankBalance(player:getBankBalance() - (monto - mano))
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Pagas " .. oro(monto) .. " de oro por el registro del gremio" ..
		(monto > mano and (" (" .. oro(monto - mano) .. " del banco).") or ".")))
	return true
end

local function cerrar(npc, h, lider)
	local a = actas[lider:getGuid()]
	local fundadores = {}
	for _, guid in ipairs(a.firmas) do
		local p = Player(guid)
		if not p or G.miembro(guid) then
			return "Uno de los firmantes ya no está o ya tiene gremio. El acta sigue abierta: falta otra firma."
		end
		fundadores[#fundadores + 1] = p
	end
	local falta = faltaLider(lider)
	if falta then
		return "El acta de «" .. a.nombre .. "» no se puede cerrar: " .. falta
	end
	local r = db.storeQuery("SELECT id FROM guilds WHERE name = " .. db.escapeString(a.nombre))
	if r then -- el acta se abrió con el nombre libre, pero alguien lo ha registrado a mano en la BD
		Result.free(r)
		actas[lider:getGuid()] = nil
		return "«" .. a.nombre .. "» ya figura en el registro. Rompo el acta: abre otra con {fundar} y otro nombre."
	end
	if not cobrar(lider, G.COSTE) then
		return "No he podido cobrar el registro a " .. lider:getName() .. "."
	end
	actas[lider:getGuid()] = nil
	local gid = G.fundar(lider, a.nombre, fundadores)
	if not gid then
		lider:setBankBalance(lider:getBankBalance() + G.COSTE)
		return "Algo ha fallado en el registro. Te devuelvo el oro al banco."
	end
	local texto = cp("¡El gremio «" .. a.nombre .. "» queda fundado! Pulsa G para abrir su ventana.")
	for _, p in ipairs({ lider, unpack(fundadores) }) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
		p:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end
	return nil, "Hecho. «" .. a.nombre .. "» ya figura en el registro de la Ciudad Alta. Que la Llama os guarde."
end

local function responder(npc, player, msg, h)
	local guid = player:getGuid()
	local m = sinAcentos(msg):gsub("^%s+", ""):gsub("[%s%.!%?]+$", "")
	local function decir(t)
		h:say(cp(t), npc, player)
		return true
	end
	-- esperando el nombre del gremio
	if pide[guid] == "nombre" and m ~= "cancelar" and m ~= "no" then
		pide[guid] = nil
		local falta = faltaLider(player)
		if falta then
			return decir(falta)
		end
		-- «fundar Los Faroleros» mientras espera el nombre: el nombre es lo de después
		local nombre, err = G.validarNombre(G.u8((msg:gsub("^%s*[Ff][Uu][Nn][Dd][Aa][Rr]%s+", ""))))
		if not nombre then
			pide[guid] = "nombre"
			return decir(err .. " ¿Cómo se llamará?")
		end
		if not nombreLibre(nombre) then
			pide[guid] = "nombre"
			return decir("«" .. nombre .. "» ya está registrado o tiene un acta abierta. Elige otro nombre.")
		end
		actas[guid] = { nombre = nombre, firmas = {}, hasta = os.time() + G.ACTA_SEGUNDOS }
		return decir("Anoto el acta de «" .. nombre .. "». Necesito la firma de dos compañeros de otras cuentas: que vengan y me digan {firmar} en los próximos 15 minutos. Con la segunda firma te cobro " .. oro(G.COSTE) .. " de oro y el gremio queda fundado. Si cambias de idea, di {cancelar}.")
	end
	-- esperando el «sí» de un firmante
	if type(pide[guid]) == "table" then
		local lg = pide[guid].acta
		pide[guid] = nil
		if m == "si" or m == "sí" then
			local a = actas[lg]
			local lider = Player(lg)
			if not a or not lider or a.hasta < os.time() then
				return decir("Esa acta ya no está abierta.")
			end
			if G.miembro(guid) then
				return decir("Ya perteneces a un gremio: no puedes firmar como fundador.")
			end
			if lider:getAccountId() == player:getAccountId() then
				return decir("Eres de la misma cuenta que " .. lider:getName() .. ". Hacen falta tres personas distintas.")
			end
			for _, f in ipairs(a.firmas) do
				if f == guid then
					return decir("Ya firmaste esa acta.")
				end
				local p = Player(f)
				if p and p:getAccountId() == player:getAccountId() then
					return decir("Ya firmó un personaje de tu misma cuenta. Hacen falta tres personas distintas.")
				end
			end
			a.firmas[#a.firmas + 1] = guid
			lider:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(player:getName() .. " ha firmado el acta de «" .. a.nombre .. "» (" .. #a.firmas .. " de " .. G.FIRMAS .. ")."))
			if #a.firmas < G.FIRMAS then
				return decir("Firmado. Falta " .. (G.FIRMAS - #a.firmas) .. " firma más para «" .. a.nombre .. "».")
			end
			local err, ok = cerrar(npc, h, lider)
			if err then
				table.remove(a.firmas)
			end
			return decir(err or ok)
		end
		return decir("Como quieras. El acta sigue donde estaba.")
	end

	if m == "fundar" or m:find("^fundar ") or m == "gremio" or m == "gremios" or m == "registro" then
		local resto = msg:gsub("^%s*[Ff][Uu][Nn][Dd][Aa][Rr]%s*", "")
		if m == "gremio" or m == "gremios" or m == "registro" then
			return decir("Llevo el registro de los gremios del reino. Un gremio necesita un líder de nivel " .. G.NIVEL .. " o más, " .. oro(G.COSTE)
				.. " de oro y dos fundadores que firmen el acta. Di {fundar} para abrir un acta o {firmar} para firmar la de otro. Los miembros se gestionan luego en la ventana del gremio (G).")
		end
		local falta = faltaLider(player)
		if falta then
			return decir(falta)
		end
		if actas[guid] and actas[guid].hasta >= os.time() then
			return decir("Ya tienes abierta el acta de «" .. actas[guid].nombre .. "», con " .. #actas[guid].firmas .. " de " .. G.FIRMAS .. " firmas. Di {cancelar} para romperla.")
		end
		if m:find("^fundar ") and resto ~= "" then
			pide[guid] = "nombre"
			return responder(npc, player, resto, h)
		end
		pide[guid] = "nombre"
		return decir("Bien. ¿Cómo se llamará el gremio? Solo letras sin tilde y espacios, de 4 a 24.")
	elseif m == "firmar" then
		local l = {}
		for _, lg in ipairs(vigentes()) do
			if lg ~= guid then
				l[#l + 1] = lg
			end
		end
		if #l == 0 then
			return decir("Ahora mismo no hay ninguna acta abierta que firmar.")
		end
		table.sort(l, function(a, b) return actas[a].hasta < actas[b].hasta end)
		-- la del líder que esté más cerca de mí
		local mejor, dist = l[1], math.huge
		for _, lg in ipairs(l) do
			local p = Player(lg)
			local d = p and p:getPosition():getDistance(npc:getPosition()) or 99
			if d < dist then
				mejor, dist = lg, d
			end
		end
		pide[guid] = { acta = mejor }
		local a, lider = actas[mejor], Player(mejor)
		return decir("¿Firmas como fundador el acta de «" .. a.nombre .. "», de " .. (lider and lider:getName() or "?") .. "? {sí} o {no}.")
	elseif m == "cancelar" then
		pide[guid] = nil
		if actas[guid] then
			local n = actas[guid].nombre
			actas[guid] = nil
			return decir("Rompo el acta de «" .. n .. "». No se ha cobrado nada.")
		end
		return decir("No tienes ninguna acta abierta.")
	end
	return false
end

-- NPC (mismo armazón que npcs/vigilia.lua) -----------------------------------------------------------------------------
local npcType = Game.createNpcType(NOMBRE)
local config = {
	name = NOMBRE, description = cp("Maese Ivo, el Registrador de Gremios"), health = 100, maxHealth = 100,
	walkInterval = 0, walkRadius = 0, flags = { floorchange = false },
	outfit = { lookType = 133, lookHead = 115, lookBody = 76, lookLegs = 79, lookFeet = 114, lookAddons = 1 },
	voices = { interval = 40000, chance = 20, { text = cp("Gremios, actas y firmas. Todo en orden, como manda la Ciudad Alta.") } },
}
local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, from, to) npcHandler:onMove(npc, creature, from, to) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, player) npcHandler:onCloseChannel(npc, player) end
npcHandler:setMessage(MESSAGE_GREET, cp("Bienvenido al registro de gremios, |PLAYERNAME|. ¿Quieres {fundar} uno, {firmar} el acta de otro o saber qué es un {gremio}?"))
npcHandler:setMessage(MESSAGE_FAREWELL, cp("Que tu gremio crezca."))
npcHandler:setMessage(MESSAGE_WALKAWAY, cp("Que tu gremio crezca."))
npcHandler:setCallback(CALLBACK_REMOVE_INTERACTION, function(npc, player)
	pide[player:getGuid()] = nil
	return true
end)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, function(npc, player, type, msg)
	if not npcHandler:checkInteraction(npc, player) then
		return false
	end
	return responder(npc, player, msg, npcHandler)
end)
local foco = FocusModule:new()
npcHandler:addModule(foco, NOMBRE, true, true, false)
local function exacto(keywords, message)
	local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!\161]+$", "")
	return m == keywords[1] or m == keywords[1] .. " " .. NOMBRE:lower()
end
for _, w in ipairs({ "hola", "buenas", "hi" }) do
	keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onGreet, { module = foco })
end
for _, w in ipairs({ "adios", "chao", "bye" }) do
	keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onFarewell, { module = foco })
end
npcType:register(config)

local arranque = GlobalEvent("RegistradorGremiosArranque")
function arranque.onStartup()
	local tile = Tile(POS)
	if not (tile and tile:getGround()) then
		logger.error("[Gremios] no hay suelo en {} para el Registrador", POS:toString())
	elseif not Game.createNpc(NOMBRE, POS) then
		logger.error("[Gremios] no se pudo crear al Registrador en {}", POS:toString())
	end
	return true
end
arranque:register()
