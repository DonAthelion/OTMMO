-- «El cielo dispara»: la regla de las Mesetas del Viento Roto (región 8; vault OT-MMO/mapas/region-8/plano.md §2.1). La
-- Batería del Cielo sigue disparando sola: es el clima, no un pacto (región 6) ni una deuda (región 7), y la respuesta es
-- juntarse. Obligatoria pero esquivable.
--   · Reloj: cada 6 min, 60 s de Tormenta, con aviso 15 s antes a quien está al raso en la región. KV del servidor: la hora
--     de la próxima tormenta (tras un reinicio el reloj sigue donde iba).
--   · Rayos: durante la tormenta, cada 6 s, a cada jugador al raso (pisos 6-7, dentro de la caja, fuera de Rocavento y de
--     zona protegida) se le marca su casilla (aviso 1,5 s); si sigue en ella, un 20 % de su vida en energía. En las cuevas
--     y en la ciudad no cae nada.
--   · Pararrayos (9 postes de cobre, MesetasPlano.pararrayos): usar uno (barra de 2 s, a ≤ 2) ANCLA al jugador hasta el
--     final de la siguiente tormenta mientras siga a ≤ 4 del poste; hasta 4 anclados por poste. A un anclado no le caen
--     rayos: el poste se los lleva y se carga (+1 por rayo).
--   · Al acabar la tormenta, los anclados que siguen junto a su poste se reparten Chispas (1 por carga, mínimo 1 cada uno)
--     y quedan Cargados 5 min: +20 % de daño a los monstruos de las Mesetas (monstruos/mesetas.lua, «MesetasCargado»).
-- Misiones (Misiones.recogerExterno): «anclarse», «pararrayos_distintos» (S4), «chispas_tormenta» (terminar una tormenta
-- anclado), «ancla_compartida» (S12: terminarla con otro jugador en el mismo poste), «al_raso» (S8: una tormenta entera sin
-- ancla y sin caer), «cargado_mata» (D2: monstruos de la región muertos estando Cargado).
-- Inerte hasta que exista el mapa (las casillas de MesetasPlano.pararrayos).

Mesetas = Mesetas or {}
Mesetas.TORMENTA_CADA, Mesetas.TORMENTA_DURA, Mesetas.TORMENTA_AVISO = 6 * 60, 60, 15
Mesetas.RAYO_CADA, Mesetas.RAYO_AVISO, Mesetas.RAYO_PCT = 6000, 1500, 20
Mesetas.ANCLA_RADIO, Mesetas.ANCLA_MAX = 4, 4
Mesetas.CARGADO_S, Mesetas.CARGADO_PCT = 5 * 60, 20
Mesetas.CHISPA = 22722
local AID_POSTE, ITEM_POSTE = 45402, 2199

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end

local activa = false
local estado = { proxima = nil, fin = nil, avisada = false, rayo = 0 }
local anclados = {} -- [guid] = poste
local cargas = {} -- [poste] = rayos absorbidos en esta tormenta
local cargados = {} -- [guid] = os.time() de fin
local alRaso = {} -- [guid] = true mientras siga valiendo para «al_raso»
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-mesetas")
end
local function postePos(i)
	local p = MesetasPlano.pararrayos[i]
	return Position(p[1], p[2], p[3])
end
local function posteEn(pos)
	for i, p in ipairs(MesetasPlano and MesetasPlano.pararrayos or {}) do
		if p[1] == pos.x and p[2] == pos.y and p[3] == pos.z then return i end
	end
end
-- ¿al raso en la región? (pisos 6-7, dentro de la caja, fuera de Rocavento y de zona protegida)
local function alRasoEn(pos)
	local c, u = MesetasPlano.caja, MesetasPlano.ciudad
	if pos.z < 6 or pos.z > 7 or pos.x < c[1] or pos.x > c[3] or pos.y < c[2] or pos.y > c[4] then return false end
	if pos.x >= u[1] and pos.x <= u[3] and pos.y >= u[2] and pos.y <= u[4] then return false end
	local t = Tile(pos)
	return t ~= nil and not t:hasFlag(TILESTATE_PROTECTIONZONE)
end
local function enLaRegion()
	local l = {}
	for _, p in ipairs(Game.getPlayers()) do
		if alRasoEn(p:getPosition()) then l[#l + 1] = p end
	end
	return l
end
local function anclaValida(p)
	local i = anclados[p:getGuid()]
	if not i then return nil end
	local q = postePos(i)
	if q.z ~= p:getPosition().z or q:getDistance(p:getPosition()) > Mesetas.ANCLA_RADIO then return nil end
	return i
end
local function ancladosDe(i)
	local l = {}
	for g, j in pairs(anclados) do
		local p = Player(g)
		if j == i and p and anclaValida(p) == i then l[#l + 1] = p end
	end
	return l
end

function Mesetas.tormenta()
	return estado.fin ~= nil and os.time() < estado.fin
end
function Mesetas.cargado(player)
	return player and player:isPlayer() and (cargados[player:getGuid()] or 0) > os.time() or false
end
function Mesetas.anclado(player)
	return anclados[player:getGuid()]
end

local function empezar()
	estado.fin, estado.avisada, estado.rayo = os.time() + Mesetas.TORMENTA_DURA, false, 0
	cargas = {}
	alRaso = {}
	local l = enLaRegion()
	for _, p in ipairs(l) do
		if not anclaValida(p) then alRaso[p:getGuid()] = true end
		aviso(p, "¡Tormenta! La Batería del Cielo dispara. Muévete cuando veas la marca del rayo, o quédate junto a tu pararrayos.")
	end
	Avisos.anunciar({ encuentro = "tormenta-mesetas", tipo = "DEFIENDETE", habilidad = "Tormenta", ms = Mesetas.TORMENTA_DURA * 1000, jugadores = l })
end
local function rayo(p)
	local i = anclaValida(p)
	if i then
		cargas[i] = (cargas[i] or 0) + 1
		postePos(i):sendMagicEffect(CONST_ME_ENERGYAREA)
		p:getPosition():sendMagicEffect(CONST_ME_ENERGYHIT)
		return
	end
	local pos = p:getPosition()
	local gid = p:getGuid()
	Avisos.zona({ encuentro = "rayo:" .. gid, tipo = "PELIGRO", ms = Mesetas.RAYO_AVISO, jugadores = { p }, casillas = { pos } })
	addEvent(function()
		local pj = Player(gid)
		pos:sendMagicEffect(CONST_ME_BIGCLOUDS)
		if pj and pj:getPosition() == pos and not anclaValida(pj) then
			local d = math.floor(pj:getMaxHealth() * Mesetas.RAYO_PCT / 100)
			doTargetCombatHealth(0, pj, COMBAT_ENERGYDAMAGE, -d, -d, CONST_ME_ENERGYAREA)
		end
	end, Mesetas.RAYO_AVISO)
end
local function terminar()
	estado.fin = nil
	local usados = {}
	for i = 1, #MesetasPlano.pararrayos do
		local l = ancladosDe(i)
		if #l > 0 then
			local total = cargas[i] or 0
			local cada = math.max(1, math.floor(total / #l))
			for _, p in ipairs(l) do
				usados[p:getGuid()] = true
				p:addItem(Mesetas.CHISPA, cada)
				cargados[p:getGuid()] = os.time() + Mesetas.CARGADO_S
				p:getPosition():sendMagicEffect(CONST_ME_ENERGYHIT)
				aviso(p, ("Pasa la tormenta. El cobre reparte: %d Chispa%s para ti. Quedas Cargado %d minutos: +%d %% de daño a los monstruos de las Mesetas.")
					:format(cada, cada == 1 and "" or "s", math.floor(Mesetas.CARGADO_S / 60), Mesetas.CARGADO_PCT))
				if Misiones and Misiones.recogerExterno then
					Misiones.recogerExterno(p, "chispas_tormenta", tostring(estado.proxima or os.time()), 60)
					if #l >= 2 then Misiones.recogerExterno(p, "ancla_compartida", tostring(estado.proxima or os.time()), 60) end
				end
			end
		end
	end
	anclados = {}
	for g in pairs(alRaso) do
		local p = Player(g)
		if p and not usados[g] and alRasoEn(p:getPosition()) and Misiones and Misiones.recogerExterno then
			if Misiones.recogerExterno(p, "al_raso", tostring(estado.proxima or os.time()), 60) then aviso(p, "Aguantaste la tormenta entera al raso.") end
		end
	end
	alRaso = {}
	estado.proxima = (estado.proxima or os.time()) + Mesetas.TORMENTA_CADA
	while estado.proxima <= os.time() do estado.proxima = estado.proxima + Mesetas.TORMENTA_CADA end
	local a = almacen(); if a then a:set("proxima", estado.proxima) end
end

local reloj = GlobalEvent("MesetasTormenta")
function reloj.onThink(interval)
	if not activa then return true end
	local ahora = os.time()
	if not estado.proxima then
		local a = almacen()
		local v = a and tonumber(a:get("proxima"))
		estado.proxima = v and v > ahora and v or ahora + Mesetas.TORMENTA_CADA
		if a then a:set("proxima", estado.proxima) end
	end
	if estado.fin then
		if ahora >= estado.fin then
			terminar()
		elseif systemTime() >= estado.rayo then
			estado.rayo = systemTime() + Mesetas.RAYO_CADA
			for _, p in ipairs(enLaRegion()) do rayo(p) end
		end
		return true
	end
	if not estado.avisada and ahora >= estado.proxima - Mesetas.TORMENTA_AVISO then
		estado.avisada = true
		for _, p in ipairs(enLaRegion()) do aviso(p, "Truena sobre la Batería del Cielo: en 15 segundos, tormenta. Busca un pararrayos o prepárate para moverte.") end
	end
	if ahora >= estado.proxima then empezar() end
	return true
end
reloj:interval(1000)
reloj:register()

-- Pararrayos: usar (barra de 2 s) para anclarse
local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not activa then return true end
	local pos = item:getPosition()
	local i = posteEn(pos)
	if not i then return true end
	if player:getPosition():getDistance(pos) > 2 then
		aviso(player, "Acércate al pararrayos para anclarte.")
		return true
	end
	if anclaValida(player) == i then
		aviso(player, "Ya estás anclado a este pararrayos. Quédate a cuatro pasos o menos.")
		return true
	end
	if #ancladosDe(i) >= Mesetas.ANCLA_MAX then
		aviso(player, "Este pararrayos ya sujeta a cuatro. Busca otro.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Anclándote", 2000, function(p)
		anclados[p:getGuid()] = i
		alRaso[p:getGuid()] = nil
		p:getPosition():sendMagicEffect(CONST_ME_ENERGYHIT)
		aviso(p, "Te anclas al pararrayos con una cadena de cobre. En la próxima tormenta el rayo irá al poste y no a ti, mientras sigas a cuatro pasos o menos.")
		if Misiones and Misiones.recogerExterno then
			Misiones.recogerExterno(p, "anclarse", tostring(i), 60)
			Misiones.recogerExterno(p, "pararrayos_distintos", tostring(i), 86400)
		end
	end, { danio = true })
	return true
end
usar:aid(AID_POSTE)
usar:register()

-- Matar estando Cargado (D2)
local DE_LA_REGION = {
	["Ogro de los Pecios"] = true, ["Chispa Errante"] = true, ["Arpia del Viento"] = true, ["Grifo de las Mesetas"] = true, ["Rinoceronte de Piedra"] = true,
	["Buscador del Conclave"] = true, ["Ciclope de las Fallas"] = true, ["Centinela Perdido"] = true, ["Elemental de Tormenta"] = true, ["Behemot del Trueno"] = true,
}
local matar = EventCallback("MesetasTormentaMatar")
function matar.playerOnKill(player, monster)
	if not activa or not player or not monster or not monster:isMonster() or not DE_LA_REGION[monster:getName()] then return end
	if Mesetas.cargado(player) and Misiones and Misiones.recogerExterno then Misiones.recogerExterno(player, "cargado_mata", tostring(monster:getId()), 3600) end
end
matar:register()

local arranque = GlobalEvent("MesetasTormentaArranque")
function arranque.onStartup()
	if not MesetasPlano then return true end
	local n = 0
	for i = 1, #MesetasPlano.pararrayos do
		local t = Tile(postePos(i))
		local it = t and t:getItemById(ITEM_POSTE)
		if it then
			it:setActionId(AID_POSTE)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "pararrayos")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Un poste de cobre de la Guarnición. Úsalo para anclarte: en la tormenta, el rayo irá al cobre y no a ti."))
			n = n + 1
		end
	end
	if n == 0 then return true end -- mapa de las Mesetas sin publicar
	activa = true
	logger.info("[Mesetas] {} pararrayos listos (el cielo dispara)", n)
	return true
end
arranque:register()

-- !tormenta: SOLO PRUEBAS. Sin nada: estado. «ya»: la tormenta empieza ahora. «fin»: termina ahora.
local cmd = TalkAction("!tormenta")
function cmd.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not activa then return false end
	if param == "ya" and (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		estado.proxima = os.time()
		empezar()
	elseif param == "fin" and estado.fin and (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		terminar()
	end
	local i = anclaValida(player)
	aviso(player, ("Tormenta: %s; próxima en %d s; anclado: %s (cargas %d); cargado: %s; al raso: %s"):format(
		Mesetas.tormenta() and ("sí, quedan " .. (estado.fin - os.time()) .. " s") or "no", math.max(0, (estado.proxima or 0) - os.time()),
		i and tostring(i) or "no", i and (cargas[i] or 0) or 0, Mesetas.cargado(player) and ((cargados[player:getGuid()] - os.time()) .. " s") or "no",
		alRaso[player:getGuid()] and "sí" or "no"))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
