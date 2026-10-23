-- Marcos de grupo (estilo WoW): el servidor manda a cada miembro la lista completa de su grupo, también
-- de quienes están fuera de la vista, con vida y maná. El cliente (modules/game_grupo) solo dibuja.
-- Opcode extendido 105:  «G|m1~m2~...»  miembro: id^nombre^vocacion^vida%^mana%^lider^cerca
--                        «G|»           ya no estás en un grupo
-- Solo se envía cuando algo cambió para ese jugador.
-- ponytail: sondeo cada 500 ms sobre los jugadores en grupo; pasar a eventos si los grupos crecen mucho.

local OPCODE = 105
local CADA = 500
local CERCA = 8 -- casillas: «cerca» = al alcance para curar (Curación Directa no tiene más alcance que la vista)

local ultimo = {} -- [playerId] = último texto enviado

local function pct(a, b)
	return b > 0 and math.floor(a * 100 / b) or 0
end

local function lineaDe(m, lider, quien)
	local mp, qp = m:getPosition(), quien:getPosition()
	local cerca = mp.z == qp.z and mp:getDistance(qp) <= CERCA
	return table.concat({
		m:getId(), m:getName(), m:getVocation():getId(), pct(m:getHealth(), m:getMaxHealth()),
		pct(m:getMana(), m:getMaxMana()), m == lider and 1 or 0, cerca and 1 or 0,
        m:getLevel(), m:getHealth(), m:getMaxHealth(), mp.x, mp.y, mp.z,
	}, "^")
end

local function enviar(player, texto)
	if ultimo[player:getId()] ~= texto then
		ultimo[player:getId()] = texto
		player:sendExtendedOpcode(OPCODE, texto)
	end
end

local function tick()
	for _, player in ipairs(Game.getPlayers()) do
		local party = player:getParty()
		if party then
			local lider = party:getLeader()
			local miembros = { lider }
            local vistos = { [lider:getGuid()] = true }
			for _, m in ipairs(party:getMembers()) do
				if not vistos[m:getGuid()] and m:getParty() == party then
                    vistos[m:getGuid()] = true
                    miembros[#miembros + 1] = m
                end
			end
			local lineas = {}
			for _, m in ipairs(miembros) do
				lineas[#lineas + 1] = lineaDe(m, lider, player)
			end
			enviar(player, "G|" .. table.concat(lineas, "~"))
		elseif ultimo[player:getId()] then
			enviar(player, "G|")
			ultimo[player:getId()] = nil
		end
	end
	addEvent(tick, CADA)
end

local arranque = GlobalEvent("GrupoArranque")
function arranque.onStartup()
	addEvent(tick, CADA)
	return true
end
arranque:register()

-- Al entrar, el cliente empieza vacío: que reciba la lista aunque no haya cambiado. Se repite a los 3 s
-- porque lo enviado en el primer instante del login puede llegar antes de que el cliente esté listo.
local login = CreatureEvent("GrupoLogin")
function login.onLogin(player)
	local id = player:getId()
	ultimo[id] = nil
	player:registerEvent("GrupoOpcode")
	addEvent(function()
		ultimo[id] = nil
	end, 3000)
	return true
end
login:register()

-- El cliente pide la lista al entrar («P»): se olvida lo último enviado y el próximo paso la manda entera.
local pide = CreatureEvent("GrupoOpcode")
function pide.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "P" then
		ultimo[player:getId()] = nil
	end
end
pide:register()

local logout = CreatureEvent("GrupoLogout")
function logout.onLogout(player)
	ultimo[player:getId()] = nil
	return true
end
logout:register()
