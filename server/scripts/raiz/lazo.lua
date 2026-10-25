-- El Lazo de las Piedras de Juramento: la regla de la Isla de la Raíz Antigua (región 6; vault
-- OT-MMO/mapas/region-6/plano.md §2.1). «Lo que se jura, se comparte.»
--   · Jurar: usar una Piedra (barra de 2 s, junto a ella) deja al jugador Ligado a esa piedra 5 minutos (hilo verde).
--   · El Lazo: con dos o más Ligados a la MISMA piedra a ≤ 15 casillas entre sí (mismo piso), el 30 % del daño que recibe
--     uno se reparte a partes iguales entre todos ellos (él incluido). No cura más ni pega más: solo aguanta más. Un
--     Ligado sin compañero no gana ni pierde nada («un juramento pide a otro»).
--   · El juramento roto: si un Ligado muere, el hilo se corta; los demás Ligados a esa piedra reciben «Hilo roto» (-10 %
--     de vida máxima 60 s), cae una mancha de ceniza gris 90 s donde cayó y de ella se levanta un Eco de Juramento.
--   · Estado de zona en el KV del servidor (como los Focos de los Ojos de Sol): cada piedra recuerda sus Ligados con su
--     fecha de fin; tras un reinicio, quien vuelve antes de que venza sigue Ligado.
--   · Decisión del 25-oct (§15.7): un ELFO puede jurar una vez al día sin la barra (al instante). Solo comodidad: el
--     Lazo es el mismo para todas las razas.
-- Misiones (Misiones.recogerExterno): «juramento» (jurar en piedras distintas, H3), «ligado_mantis» (H3), «lazo_lobo»
-- (S12) y «lazo_bosque» (D3), estos dos solo con otro Ligado a la misma piedra a ≤ 15. El Olvidado y el Tronco Gimiente
-- preguntan Raiz.ligado (monstruos/raiz.lua). Señuelos del S6 (polvo seco): actionid 45366, llaman a un Eco.
-- Inerte hasta que exista el mapa (las casillas de RaizPlano.piedras).

Raiz = Raiz or {}
Raiz.LAZO_S, Raiz.LAZO_PCT, Raiz.LAZO_RADIO = 5 * 60, 30, 15
Raiz.HILO_ROTO_MS, Raiz.CENIZA_MS = 60 * 1000, 90 * 1000
local AID_PIEDRA, AID_POLVO = 45362, 45366
local ITEM_PIEDRA, ITEM_CENIZA = 2255, 2140

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end

local activa = false
local ligados = {} -- [guid] = { piedra = i, fin = os.time() }
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-raiz")
end
local function guardar(i)
	local a = almacen()
	if not a then return end
	local l = {}
	for g, s in pairs(ligados) do
		if s.piedra == i and s.fin > os.time() then l[#l + 1] = g .. ":" .. s.fin end
	end
	a:set("piedra" .. i, table.concat(l, ","))
end
local function recuperar()
	local a = almacen()
	if not a then return end
	for i = 1, #RaizPlano.piedras do
		local v = a:get("piedra" .. i)
		if type(v) == "string" then
			for g, fin in v:gmatch("(%d+):(%d+)") do
				if tonumber(fin) > os.time() then ligados[tonumber(g)] = { piedra = i, fin = tonumber(fin) } end
			end
		end
	end
end
local function piedraPos(i)
	local p = RaizPlano.piedras[i]
	return Position(p[1], p[2], p[3])
end
local function piedraEn(pos)
	for i, p in ipairs(RaizPlano and RaizPlano.piedras or {}) do
		if p[1] == pos.x and p[2] == pos.y and p[3] == pos.z then return i end
	end
end

-- ¿Ligado a alguna piedra? (y a cuál)
function Raiz.ligado(player)
	local s = player and ligados[player:getGuid()]
	if s and s.fin > os.time() then return true, s.piedra end
	return false
end
-- Compañeros de Lazo: los otros Ligados a la misma piedra a ≤ 15 casillas, en el mismo piso
function Raiz.companeros(player)
	local si, i = Raiz.ligado(player)
	local l = {}
	if not si then return l end
	local pos = player:getPosition()
	for g, s in pairs(ligados) do
		if g ~= player:getGuid() and s.piedra == i and s.fin > os.time() then
			local q = Player(g)
			if q and q:getPosition().z == pos.z and q:getPosition():getDistance(pos) <= Raiz.LAZO_RADIO then l[#l + 1] = q end
		end
	end
	return l
end

local function jurar(player, i, instante)
	local antes = ligados[player:getGuid()]
	ligados[player:getGuid()] = { piedra = i, fin = os.time() + Raiz.LAZO_S }
	if antes and antes.piedra ~= i then guardar(antes.piedra) end
	guardar(i)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	piedraPos(i):sendMagicEffect(CONST_ME_SMALLPLANTS)
	local n = #Raiz.companeros(player)
	if n > 0 then
		aviso(player, ("Juras sobre la piedra. Quedas Ligado %d minutos: el Lazo te une a %d más. Lo que se jura, se comparte."):format(math.floor(Raiz.LAZO_S / 60), n))
		for _, q in ipairs(Raiz.companeros(player)) do aviso(q, player:getName() .. " jura sobre tu piedra: el Lazo os une.") end
	else
		aviso(player, ("Juras sobre la piedra. Quedas Ligado %d minutos. La piedra susurra: «un juramento pide a otro»."):format(math.floor(Raiz.LAZO_S / 60)))
	end
	if instante then aviso(player, "La Raíz reconoce a uno de los suyos: juras sin esperar (una vez al día).") end
	if Misiones and Misiones.recogerExterno then
		local p = piedraPos(i)
		Misiones.recogerExterno(player, "juramento", ("%d,%d,%d"):format(p.x, p.y, p.z), 3600)
	end
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not activa then return true end
	local pos = item:getPosition()
	local i = piedraEn(pos)
	if not i then return true end
	if player:getPosition():getDistance(pos) > 1 then
		aviso(player, "Acércate a la piedra para jurar.")
		return true
	end
	local si, j = Raiz.ligado(player)
	if si and j == i and ligados[player:getGuid()].fin - os.time() > Raiz.LAZO_S - 30 then
		aviso(player, "Acabas de jurar aquí.")
		return true
	end
	-- el elfo jura una vez al día sin la barra (decisión 15.7: comodidad, nunca estadística)
	local hoy = os.date("%Y%m%d")
	if Razas and Razas.de and Razas.de(player) == "elfo" and player:kv():get("raiz-jura-elfo") ~= hoy then
		player:kv():set("raiz-jura-elfo", hoy)
		jurar(player, i, true)
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Jurando", 2000, function(p) jurar(p, i, false) end, { danio = true })
	return true
end
usar:aid(AID_PIEDRA)
usar:register()

-- El Lazo: el 30 % del daño se reparte entre los Ligados de la misma piedra a ≤ 15
local repartiendo = false
local lazo = CreatureEvent("RaizLazo")
function lazo.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if repartiendo or not activa or ptipo == COMBAT_HEALING or primary >= 0 or not creature:isPlayer() then
		return primary, ptipo, secondary, stipo
	end
	local otros = Raiz.companeros(creature)
	if #otros == 0 then
		return primary, ptipo, secondary, stipo
	end
	local total = -(primary + (secondary < 0 and secondary or 0))
	local parte = math.floor(total * Raiz.LAZO_PCT / 100 / (#otros + 1))
	if parte <= 0 then
		return primary, ptipo, secondary, stipo
	end
	repartiendo = true
	for _, q in ipairs(otros) do
		q:addHealth(-parte)
		q:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
	end
	repartiendo = false
	-- lo que reciben los demás sale del golpe del Ligado (primero del daño principal)
	local quita = parte * #otros
	local p2 = math.min(-primary, quita)
	primary = primary + p2
	if quita > p2 and secondary < 0 then secondary = math.min(0, secondary + (quita - p2)) end
	return primary, ptipo, secondary, stipo
end
lazo:register()

-- El juramento roto: muere un Ligado
local muerte = CreatureEvent("RaizLazoMuerte")
function muerte.onDeath(creature)
	local player = creature:getPlayer()
	if not player or not activa then return true end
	local si, i = Raiz.ligado(player)
	if not si then return true end
	local pos = player:getPosition()
	local otros = Raiz.companeros(player)
	ligados[player:getGuid()] = nil
	guardar(i)
	for _, q in ipairs(otros) do
		local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, 47390)
		c:setParameter(CONDITION_PARAM_TICKS, Raiz.HILO_ROTO_MS)
		c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 90)
		q:addCondition(c)
		q:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		aviso(q, "El hilo se rompe: " .. player:getName() .. " ha caído. Hilo roto: -10 % de vida máxima durante 60 s.")
	end
	-- la mancha de ceniza y el Eco que se levanta de ella
	local t = Tile(pos)
	if t and t:getGround() and not t:hasFlag(TILESTATE_PROTECTIONZONE) then
		local it = Game.createItem(ITEM_CENIZA, 1, pos)
		if it then
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "mancha de ceniza gris")
			addEvent(function(p)
				local tt = Tile(p)
				local x = tt and tt:getItemById(ITEM_CENIZA)
				if x then x:remove() end
			end, Raiz.CENIZA_MS, pos)
		end
		addEvent(function(p)
			local e = Game.createMonster("Eco de Juramento", p, false, true)
			if e then e:getPosition():sendMagicEffect(CONST_ME_MORTAREA) end
		end, 1500, pos)
	end
	return true
end
muerte:register()

local entrar = CreatureEvent("RaizLazoLogin")
function entrar.onLogin(player)
	player:registerEvent("RaizLazo")
	player:registerEvent("RaizLazoMuerte")
	return true
end
entrar:register()

-- Misiones con el Lazo: matar estando Ligado (H3) o con compañeros (S12, D3)
local DEL_BOSQUE = { ["Retono Arraigado"] = true, ["Zarcillo Errante"] = true, ["Oso de Musgo"] = true }
local matar = EventCallback("RaizLazoMatar")
function matar.playerOnKill(player, monster)
	if not activa or not player or not monster or not monster:isMonster() or not (Misiones and Misiones.recogerExterno) then return end
	if not Raiz.ligado(player) then return end
	local lugar = tostring(monster:getId())
	local nombre = monster:getName()
	if nombre == "Mantis de Hoja" then Misiones.recogerExterno(player, "ligado_mantis", lugar, 3600) end
	if #Raiz.companeros(player) == 0 then return end
	if nombre == "Lobo de Corteza" then Misiones.recogerExterno(player, "lazo_lobo", lugar, 3600) end
	if DEL_BOSQUE[nombre] then Misiones.recogerExterno(player, "lazo_bosque", lugar, 3600) end
end
matar:register()

-- S6 (Ceniza no es polvo, otra vez): el polvo seco no cuenta y despierta a un Eco
local polvo = {}
local senuelo = Action()
function senuelo.onUse(player, item)
	local pos = item:getPosition()
	if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate."); return true end
	local k = pos.x .. "," .. pos.y
	if (polvo[k] or 0) > os.time() then aviso(player, "Solo es polvo seco."); return true end
	polvo[k] = os.time() + 60
	aviso(player, "Esto es polvo seco, no ceniza: no guarda nada. Algo se levanta al removerlo...")
	pos:sendMagicEffect(CONST_ME_POFF)
	Game.createMonster("Eco de Juramento", Position(pos.x + 1, pos.y, pos.z), false, true)
	return true
end
senuelo:aid(AID_POLVO)
senuelo:register()

-- Arranque y limpieza de los Lazos vencidos
local arranque = GlobalEvent("RaizLazoArranque")
function arranque.onStartup()
	if not RaizPlano then return true end
	local n = 0
	for i = 1, #RaizPlano.piedras do
		local p = piedraPos(i)
		local t = Tile(p)
		local it = t and t:getItemById(ITEM_PIEDRA)
		if it then
			it:setActionId(AID_PIEDRA)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "Piedra de Juramento")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Columna baja de piedra y madera con una mano grabada. Úsala para jurar: lo que se jura, se comparte."))
			n = n + 1
		end
	end
	if n == 0 then return true end -- mapa de la Raíz sin publicar
	for _, p in ipairs(RaizPlano.polvo or {}) do
		local t = Tile(Position(p[1], p[2], p[3]))
		local it = t and t:getItemById(20897)
		if it then it:setActionId(AID_POLVO); it:setAttribute(ITEM_ATTRIBUTE_NAME, "polvo seco") end
	end
	activa = true
	recuperar()
	logger.info("[Raiz] {} Piedras de Juramento listas (el Lazo)", n)
	return true
end
arranque:register()

local limpieza = GlobalEvent("RaizLazoLimpieza")
function limpieza.onThink(interval)
	if not activa then return true end
	local tocadas = {}
	for g, s in pairs(ligados) do
		if s.fin <= os.time() then
			ligados[g] = nil
			tocadas[s.piedra] = true
			local p = Player(g)
			if p then aviso(p, "Tu juramento en la piedra se suelta de buena gana. Ya no estás Ligado.") end
		else
			local p = Player(g)
			if p then p:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS) end
		end
	end
	for i in pairs(tocadas) do guardar(i) end
	return true
end
limpieza:interval(10000)
limpieza:register()

-- !lazo: SOLO PRUEBAS (estado del jugador)
local cmd = TalkAction("!lazo")
function cmd.onSay(player)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) then return false end
	local si, i = Raiz.ligado(player)
	aviso(player, si and ("Ligado a la piedra %d, %d s, %d compañeros"):format(i, ligados[player:getGuid()].fin - os.time(), #Raiz.companeros(player)) or "No estás Ligado.")
	return false
end
cmd:groupType("normal")
cmd:register()
