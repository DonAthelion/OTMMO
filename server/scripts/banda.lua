-- Bandas (como las raids de WoW): un equipo grande partido en subgrupos de 5. La arman los campos de batalla (un bando =
-- una banda) y la usará el Buscador de Raid. Reglas (decisión del usuario, 2-nov):
--   · cada grupo que entró junto a la cola es un subgrupo PROPIO: nunca se parte ni se mezcla con sueltos;
--   · los sueltos se reparten en subgrupos de 5; cada uno pasa a ser un grupo del juego (chat y escudos de grupo);
--   · al disolverse se deshacen solo los grupos que creó la banda: los grupos originales no se tocan nunca.
--
-- Uso: local id = Banda.crear(entradas, nombre) con las entradas de pvp/cola.lua ({ guids, nombres, grupo }) ·
--      Banda.de(player) → banda, nº de subgrupo · Banda.salir(player) · Banda.disolver(id)
--
-- Opcode 144 (marco de banda del cliente, modules/game_banda):
--   servidor → «B|id|nombre|subgrupos»  subgrupos separados por «~», miembros por «;»
--                miembro = nombre^vocación^vida%^maná%^en línea (1/0)^líder del subgrupo (1/0)
--              «C» cierra el marco
--   Se reenvía cada segundo solo si algo cambió, y entero a quien vuelve a entrar al juego.

Banda = Banda or {}
local B = Banda
B.OP = 144
B.TAM_SUB = 5
local TICK = 1000

local bandas, deGuid, siguiente = {}, {}, 0

local function limpio(s)
	return (tostring(s):gsub("[|^~;]", ""))
end

local function jugador(b, guid)
	return Player(b.nombres[guid])
end

--- entradas: { guids = {...}, nombres = {[guid] = nombre}, grupo = bool } (el líder del grupo, el primero de guids).
function B.crear(entradas, nombre)
	siguiente = siguiente + 1
	local b = { id = siguiente, nombre = nombre or "Banda", subs = {}, nombres = {}, firma = nil }
	local sueltos = {}
	for _, e in ipairs(entradas) do
		for _, g in ipairs(e.guids) do
			b.nombres[g] = e.nombres[g]
		end
		if e.grupo and #e.guids > 1 then
			b.subs[#b.subs + 1] = { guids = { (table.unpack or unpack)(e.guids) }, original = true }
		else
			for _, g in ipairs(e.guids) do
				sueltos[#sueltos + 1] = g
			end
		end
	end
	for i = 1, #sueltos, B.TAM_SUB do
		local s = { guids = {} }
		for j = i, math.min(i + B.TAM_SUB - 1, #sueltos) do
			s.guids[#s.guids + 1] = sueltos[j]
		end
		b.subs[#b.subs + 1] = s
	end
	for n, s in ipairs(b.subs) do
		for _, g in ipairs(s.guids) do
			deGuid[g] = { b = b, sub = n }
		end
		-- los sueltos de un subgrupo pasan a ser un grupo del juego (el primero, líder)
		if not s.original and #s.guids > 1 then
			local lider = jugador(b, s.guids[1])
			if lider and not lider:getParty() then
				local party = Party(lider)
				s.lider = s.guids[1]
				for i = 2, #s.guids do
					local p = jugador(b, s.guids[i])
					if p and not p:getParty() then
						party:addInvite(p)
						party:addMember(p)
					end
				end
			end
		end
	end
	bandas[b.id] = b
	B.enviar(b, true)
	return b.id
end

function B.de(player)
	local d = deGuid[player:getGuid()]
	if d then
		return d.b, d.sub
	end
end

local function texto(b)
	local subs = {}
	for _, s in ipairs(b.subs) do
		local ms = {}
		for i, g in ipairs(s.guids) do
			local p = jugador(b, g)
			local vida = p and math.floor(p:getHealth() * 100 / math.max(1, p:getMaxHealth())) or 0
			local mana = p and math.floor(p:getMana() * 100 / math.max(1, p:getMaxMana())) or 0
			ms[#ms + 1] = table.concat({ limpio(b.nombres[g]), p and p:getVocation():getId() or 0, vida, mana, p and 1 or 0, i == 1 and 1 or 0 }, "^")
		end
		subs[#subs + 1] = table.concat(ms, ";")
	end
	return ("B|%d|%s|%s"):format(b.id, limpio(b.nombre), table.concat(subs, "~"))
end

--- Manda el marco a los miembros en línea (si cambió, o siempre con `forzar`; `solo` = solo a ese jugador).
function B.enviar(b, forzar, solo)
	local t = texto(b)
	if solo then
		return solo:sendExtendedOpcode(B.OP, t)
	end
	if not forzar and t == b.firma then
		return
	end
	b.firma = t
	for g in pairs(b.nombres) do
		local p = deGuid[g] and deGuid[g].b == b and jugador(b, g)
		if p then
			p:sendExtendedOpcode(B.OP, t)
		end
	end
end

local function quitarDeParty(b, s, p)
	if not s.original and s.lider and p then
		local party = p:getParty()
		if party then
			party:removeMember(p)
		end
	end
end

--- Saca a un jugador de su banda (abandona el campo, lo expulsan…). Su grupo original, si lo tiene, no se toca.
function B.salir(player)
	local g = player:getGuid()
	local d = deGuid[g]
	if not d then
		return
	end
	local s = d.b.subs[d.sub]
	quitarDeParty(d.b, s, player)
	for i, x in ipairs(s.guids) do
		if x == g then
			table.remove(s.guids, i)
			break
		end
	end
	deGuid[g] = nil
	player:sendExtendedOpcode(B.OP, "C")
	B.enviar(d.b, true)
end

--- El grupo del juego de un subgrupo: el de algún miembro en línea cuyos integrantes sean todos de ese subgrupo (el
--- líder pudo cambiar si el primero se desconectó). nil si no queda ninguno.
local function grupoDelSub(b, s, salvo)
	local del = {}
	for _, g in ipairs(s.guids) do
		del[g] = true
	end
	for _, g in ipairs(s.guids) do
		local p = g ~= salvo and jugador(b, g)
		local party = p and p:getParty()
		if party then
			for _, x in ipairs({ party:getLeader(), (table.unpack or unpack)(party:getMembers()) }) do
				if not del[x:getGuid()] then
					return nil
				end
			end
			return party
		end
	end
end

--- Disuelve la banda: cierra el marco y deshace solo los grupos que creó (los originales siguen como estaban).
function B.disolver(id)
	local b = bandas[id]
	if not b then
		return
	end
	bandas[id] = nil
	for _, s in ipairs(b.subs) do
		if not s.original and s.lider then
			local party = grupoDelSub(b, s)
			if party then
				party:disband()
			end
		end
		for _, g in ipairs(s.guids) do
			local p = jugador(b, g)
			if p then
				p:sendExtendedOpcode(B.OP, "C")
			end
			deGuid[g] = nil
		end
	end
end

local function tick()
	for _, b in pairs(bandas) do
		B.enviar(b)
	end
	addEvent(tick, TICK)
end

local arranque = GlobalEvent("BandaArranque")
function arranque.onStartup()
	addEvent(tick, TICK)
	return true
end
arranque:register()

local login = CreatureEvent("BandaLogin")
function login.onLogin(player)
	local d = deGuid[player:getGuid()]
	if d then
		-- quien se desconectó salió del grupo del juego (así es Tibia): vuelve al de su subgrupo si sigue en pie
		-- (un grupo de dos se deshace cuando uno se va: entonces se rehace con un compañero en línea que esté sin grupo)
		local s = d.b.subs[d.sub]
		local party = not player:getParty() and grupoDelSub(d.b, s, player:getGuid())
		if not party and not player:getParty() then
			for _, g in ipairs(s.guids) do
				local p = g ~= player:getGuid() and jugador(d.b, g)
				if p and not p:getParty() then
					party = Party(p)
					break
				end
			end
		end
		if party then
			party:addInvite(player)
			party:addMember(player)
		end
		B.enviar(d.b, false, player)
	end
	return true
end
login:register()

-- !banda muestra · !banda cerrar: vista previa del marco SOLO para quien la pide (administradores). Nombres de ejemplo;
-- no arma ninguna banda ni toca grupos. Sirve para revisar el aspecto del marco sin un campo de batalla.
local muestra = TalkAction("!banda")
function muestra.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	if param == "cerrar" then
		player:sendExtendedOpcode(B.OP, "C")
		return false
	end
	local yo = limpio(player:getName())
	local subs = {
		{ yo .. "^4^100^90^1^1", "Isolde Varga^2^64^80^1^0", "Brannoc^1^100^35^1^0", "Teodric Ash^3^22^60^1^0", "Mirela^12^100^100^0^0" },
		{ "Corvin Hale^11^88^70^1^1", "Ysolde^13^100^50^1^0", "Ardo Petrel^4^47^20^1^0" },
		{ "Lenne Duran^2^100^95^1^1", "Hask^3^12^40^1^0", "Odila Fenn^1^75^60^1^0", "Rurik^4^100^10^1^0", "Sabela^12^91^85^1^0" },
		{ "Gaspar Ruiz^13^55^55^1^1", "Nell^11^0^0^0^0" },
	}
	for i, s in ipairs(subs) do
		subs[i] = table.concat(s, ";")
	end
	player:sendExtendedOpcode(B.OP, "B|0|Bando del Faro (muestra)|" .. table.concat(subs, "~"))
	return false
end
muestra:separator(" ")
muestra:groupType("normal")
muestra:register()
