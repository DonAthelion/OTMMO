-- Objetivo del objetivo y quién te ataca (vault OT-MMO/diseno/objetivo.md). El servidor manda; el cliente solo pinta:
-- modules/game_objetivo (fila «Ataca a» del marco de objetivo) y modules/game_apuntar (prioridad del Tab).
-- Opcode extendido 155:
--   «T|id|nombre»  a quién ataca tu objetivo; «T|-» si a nadie o no tienes objetivo
--   «P|id,id,...»  criaturas en tu pantalla que atacan a ti o a alguien de tu grupo; «P|» si ninguna
--   cliente «R»    vuelve a mandarlo todo en el próximo paso (al cargar el módulo a mitad de partida)
-- Barato: cada 500 ms, solo a jugadores con objetivo o en combate (los demás reciben «T|-» y «P|» una vez), y solo
-- cuando el texto cambia. El cliente lee la vida del objetivo del objetivo de su propia criatura (no viaja aquí).

local OPCODE = 155
local CADA = 500
local RX, RY = 15, 9 -- la vista del cliente (MAP_MAX_CLIENT_VIEW_PORT_X/Y del motor)

local ultimoT, ultimoP = {}, {}

local function enviar(player, ultimo, texto)
	local id = player:getId()
	if ultimo[id] ~= texto then
		ultimo[id] = texto
		player:sendExtendedOpcode(OPCODE, texto)
	end
end

local function objetivoDelObjetivo(player)
	local t = player:getTarget()
	local tt = t and t:getTarget()
	if not tt then
		return "T|-"
	end
	return ("T|%d|%s"):format(tt:getId(), (tt:getName():gsub("|", "")))
end

-- Tú y tu grupo (ids de criatura).
local function grupoDe(player)
	local g = { [player:getId()] = true }
	local party = player:getParty()
	if party then
		local lider = party:getLeader()
		if lider then
			g[lider:getId()] = true
		end
		for _, m in ipairs(party:getMembers()) do
			g[m:getId()] = true
		end
	end
	return g
end

local function teAtacan(player)
	local g = grupoDe(player)
	local ids = {}
	for _, c in ipairs(Game.getSpectators(player:getPosition(), false, false, RX, RX, RY, RY)) do
		if not g[c:getId()] and (c:isMonster() or c:isPlayer()) then
			local t = c:getTarget()
			if t and g[t:getId()] then
				ids[#ids + 1] = c:getId()
			end
		end
	end
	table.sort(ids)
	return "P|" .. table.concat(ids, ",")
end

local medidor = GlobalEvent("ObjetivoDelObjetivo")
function medidor.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		if p:getTarget() or p:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) then
			enviar(p, ultimoT, objetivoDelObjetivo(p))
			enviar(p, ultimoP, teAtacan(p))
		else
			enviar(p, ultimoT, "T|-")
			enviar(p, ultimoP, "P|")
		end
	end
	return true
end
medidor:interval(CADA)
medidor:register()

local salir = CreatureEvent("ObjetivoDelObjetivoSalir")
function salir.onLogout(player)
	ultimoT[player:getId()], ultimoP[player:getId()] = nil, nil
	return true
end
salir:register()

local entrar = CreatureEvent("ObjetivoDelObjetivoEntrar")
function entrar.onLogin(player)
	local id = player:getId()
	ultimoT[id], ultimoP[id] = nil, nil
	player:registerEvent("ObjetivoDelObjetivoPide")
	addEvent(function() -- lo del primer instante puede llegar antes de que el cliente esté listo (como grupo.lua)
		ultimoT[id], ultimoP[id] = nil, nil
	end, 3000)
	return true
end
entrar:register()

local pide = CreatureEvent("ObjetivoDelObjetivoPide")
function pide.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "R" then
		ultimoT[player:getId()], ultimoP[player:getId()] = nil, nil
	end
end
pide:register()
