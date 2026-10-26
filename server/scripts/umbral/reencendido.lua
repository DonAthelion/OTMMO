-- El reencendido del Faro del Umbral: el CIERRE de la campaña «El Último Faro» (vault OT-MMO/mapas/region-10/plano.md §9 y
-- lore/red-de-faros.md: «el único que se puede volver a encender con contención compartida»). Tras «El Portaascuas» (T11,
-- storage 47403), el jugador reparte las ocho ascuas en el brasero del faro (UmbralPlano.faro_brasero, actionid 45437) y
-- SOSTIENE la luz: cinco golpes, la cadencia del Umbral (tres y dos), cada uno una carga que se corta si te apartas del
-- brasero. Cada golpe dura 3 s DIVIDIDOS entre los que lo sostienen contigo (jugadores a ≤ 3 del brasero, hasta 4; mínimo
-- 0,8 s): solo se puede (la historia se cierra sin grupo ni raid), juntos es más corto. En el tercer golpe la Grieta escupe una
-- Ascua Desbordada. Al terminar:
--   · personal: «reencendido» para la misión «El Último Faro» (T12) a quien la lleve en curso y esté a ≤ 3, y el storage
--     47413 (ya sostuvo su turno);
--   · mundial (KV «otmmo-umbral»): cada jugador distinto que sostiene la luz cuenta como PORTADOR (aunque ya hubiera terminado
--     la campaña: se puede volver a hacer turno, sin recompensa). El faro arde desde el primer portador; con 10 o más, la
--     lente da la cadencia (tres y dos) cada 30 s, para todos. El estado se recupera tras un reinicio.
-- Separa progreso personal, de grupo y mundial (Biblia, regla 8). Inerte hasta que exista el mapa (la casilla del brasero).

Umbral = Umbral or {}
local AID_BRASERO = 45437
local ST_PORTAASCUAS, ST_TURNO = 47403, 47413
local APAGADO, ENCENDIDO = 2114, 2110
local GOLPES, GOLPE_MS, GOLPE_MIN, RADIO = 5, 3000, 800, 3
local CADENCIA_VIVA = 10

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-umbral")
end
local activo = false
local enCurso = {} -- [guid] = golpe actual

local function brasero()
	local p = UmbralPlano and UmbralPlano.faro_brasero
	return p and Position(p[1], p[2], p[3])
end
function Umbral.portadores()
	local a = almacen()
	return a and tonumber(a:get("portadores")) or 0
end
local function cerca(pos)
	local l = {}
	for _, o in ipairs(Game.getSpectators(pos, false, true, RADIO, RADIO, RADIO, RADIO)) do
		if o:getPosition().z == pos.z then l[#l + 1] = o end
	end
	return l
end
local function encender()
	local t = Tile(brasero())
	local it = t and (t:getItemById(APAGADO) or t:getItemById(ENCENDIDO))
	if it and it:getId() == APAGADO then it:transform(ENCENDIDO) end
	it = t and t:getItemById(ENCENDIDO)
	if it then
		it:setActionId(AID_BRASERO)
		it:setAttribute(ITEM_ATTRIBUTE_NAME, "brasero del Umbral")
		it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(("Arde. Lo sostienen %d portadores. Úsalo para hacer tu turno."):format(Umbral.portadores())))
	end
end
local function contar(players)
	local a = almacen()
	if not a then return 0 end
	local nuevos = 0
	for _, p in ipairs(players) do
		local k = "portador-" .. p:getGuid()
		if not a:get(k) then a:set(k, 1); nuevos = nuevos + 1 end
	end
	local total = Umbral.portadores() + nuevos
	a:set("portadores", total)
	return total, nuevos
end

local function terminar(player)
	local pos = brasero()
	local juntos = cerca(pos)
	local conMision = {}
	for _, p in ipairs(juntos) do
		if p:getStorageValue(ST_PORTAASCUAS) == 1 and p:getStorageValue(ST_TURNO) ~= 1 then
			p:setStorageValue(ST_TURNO, 1)
			conMision[#conMision + 1] = p
		end
		if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(p, "reencendido", "faro", 86400) end
		enCurso[p:getGuid()] = nil
	end
	local primera = Umbral.portadores() == 0
	local total, nuevos = contar(juntos)
	encender()
	pos:sendMagicEffect(CONST_ME_HOLYAREA)
	for _, p in ipairs(juntos) do
		aviso(p, #juntos > 1 and ("Tres y dos. Lo sostenéis %d a la vez y casi no pesa. El Faro del Umbral arde: %d portadores lo sostienen ya."):format(#juntos, total)
			or ("Tres y dos. Pesa, pero se sostiene. El Faro del Umbral arde: %d portadores lo sostienen ya. Con alguien al lado, pesará menos."):format(total))
	end
	if nuevos > 0 then
		local nombres = {}
		for _, p in ipairs(juntos) do nombres[#nombres + 1] = p:getName() end
		local texto = primera and ("El Faro del Umbral vuelve a arder, por primera vez desde la Noche de las Cenizas. Lo encienden: %s."):format(table.concat(nombres, ", "))
			or ("%s %s un turno en el Faro del Umbral. Ya son %d portadores."):format(table.concat(nombres, ", "), #nombres > 1 and "toman" or "toma", total)
		for _, o in ipairs(Game.getPlayers()) do o:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto)) end
	end
end

local function golpe(player, n)
	local pos = brasero()
	if not player or not pos then return end
	if player:getPosition():getDistance(pos) > RADIO or player:getPosition().z ~= pos.z then
		enCurso[player:getGuid()] = nil
		aviso(player, "Te apartas del brasero y la luz se cae. Vuelve a empezar: tres y dos.")
		return
	end
	enCurso[player:getGuid()] = n
	local juntos = math.min(4, #cerca(pos))
	local ms = math.max(GOLPE_MIN, math.floor(GOLPE_MS / juntos))
	local pid = player:getId()
	Lanzamiento.iniciar(player, nil, 0, ("Sosteniendo la luz (%d/%d)"):format(n, GOLPES), ms, function(p)
		pos:sendMagicEffect(n <= 3 and CONST_ME_FIREAREA or CONST_ME_HOLYDAMAGE)
		if n == 3 then
			for _, d in ipairs({ { 2, 0 }, { -2, 0 }, { 0, 2 } }) do
				local q = Position(pos.x + d[1], pos.y + d[2], pos.z)
				local t = Tile(q)
				if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature() then
					local m = Game.createMonster("Ascua Desbordada", q, false, true)
					if m then m:setTarget(p); aviso(p, "La Grieta escupe una ascua contra el que sostiene la luz. Aguanta."); break end
				end
			end
		end
		if n >= GOLPES then terminar(p) return end
		addEvent(function() golpe(Player(pid), n + 1) end, n == 3 and 900 or 300)   -- la pausa de la cadencia: tres… y dos
	end, { danio = false })
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not activo then return true end
	if enCurso[player:getGuid()] then return true end
	if player:getStorageValue(ST_PORTAASCUAS) ~= 1 then
		aviso(player, "El brasero está frío. Sin las ocho ascuas del Portaascuas no hay qué repartir (Cámara del Noveno Sello).")
		return true
	end
	aviso(player, player:getStorageValue(ST_TURNO) == 1 and "Vuelves a hacer turno en el faro. Tres y dos: no te apartes del brasero."
		or "Repartes las ocho ascuas en el brasero. Tres y dos: no te apartes. Si alguien lo sostiene contigo, pesa menos.")
	golpe(player, 1)
	return true
end
usar:aid(AID_BRASERO)
usar:register()

local arranque = GlobalEvent("UmbralReencendidoArranque")
function arranque.onStartup()
	local pos = brasero()
	local t = pos and Tile(pos)
	local it = t and (t:getItemById(APAGADO) or t:getItemById(ENCENDIDO))
	if not it then return true end -- mapa del Umbral sin publicar
	it:setActionId(AID_BRASERO)
	it:setAttribute(ITEM_ATTRIBUTE_NAME, "brasero del Umbral")
	activo = true
	if Umbral.portadores() > 0 then encender() end
	logger.info("[Umbral] brasero del Faro del Umbral listo ({} portadores)", Umbral.portadores())
	return true
end
arranque:register()

-- la cadencia del faro encendido: con 10 portadores o más, la lente da «tres y dos» cada 30 s
local latido = GlobalEvent("UmbralLatido")
function latido.onThink(interval)
	if not activo or Umbral.portadores() < CADENCIA_VIVA then return true end
	local p = UmbralPlano.faro_lente
	local lente = Position(p[1], p[2], p[3])
	for i, ms in ipairs({ 0, 400, 800, 2000, 2400 }) do
		addEvent(function() lente:sendMagicEffect(i <= 3 and CONST_ME_FIREAREA or CONST_ME_HOLYAREA) end, ms)
	end
	return true
end
latido:interval(30000)
latido:register()
