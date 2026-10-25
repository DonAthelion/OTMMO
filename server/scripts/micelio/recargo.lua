-- El Recargo de las Setas Tasadoras: la regla de las Bóvedas de Micelio (región 7; vault OT-MMO/mapas/region-7/plano.md
-- §2.1). «Lo que se mide, se debe.» Es OPCIONAL (decisión 15.6): quien no se tasa, caza normal.
--   · Tasarse: usar una Seta Tasadora (barra de 2 s, junto a ella) deja al jugador Tasado 10 minutos; la seta anuncia
--     «tu cuenta: N» (N sube cada vez que te tasas) y se ve una marca sobre el personaje.
--   · Recargo: mientras estés Tasado recibes +15 % de daño y el botín sube un 25 % (oro extra al matar en la isla). En las
--     zonas con Setas aparecen Cobradores (élite, uno por cada Tasado cerca, nunca más de 2 por grupo) que sueltan
--     Pagarés.
--   · Embargo: si un Cobrador mata a un Tasado, se lleva uno de sus Pagarés.
--   · Absolver: otro jugador usa un Pagaré SOBRE el Tasado (junto a él, sin barra): el Tasado pierde la marca y el que
--     absuelve conserva su Pagaré y gana otro. Es la parte social.
--   · Estado en el KV del servidor (como el Lazo de la Raíz): cada seta recuerda sus Tasados con su fecha de fin; tras un
--     reinicio, quien vuelve antes de que venza sigue Tasado.
-- Misiones (Misiones.recogerExterno): «tasarse» (T4, S8, D2), «sobrevivir_tasado» (S8: 5 min Tasado sin caer),
-- «cobrador_tasado» (T4, D2: Cobradores muertos estando Tasado), «absolver» (S2), «fungo_tasado» (S12: Fungosaurios con
-- un compañero Tasado a ≤ 15). Cuidado de equilibrio (§2.1): el +25 % de botín es oro, provisional; si sale mal, +15 %.
-- Inerte hasta que exista el mapa (las casillas de MicelioPlano.setas).

Micelio = Micelio or {}
Micelio.TASADO_S, Micelio.DANIO_PCT, Micelio.BOTIN_PCT = 10 * 60, 15, 25
Micelio.COBRO_RADIO, Micelio.COBRO_CADA, Micelio.COBRADORES_GRUPO = 80, 45, 2
Micelio.PAGARE = 22721
local AID_SETA = 45382
local ITEM_SETA = 3908
local ORO = 3031

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end

local activa = false
local tasados = {} -- [guid] = { seta = i, fin = os.time(), desde = os.time(), sobrevivio = bool }
local cobradores = {} -- [id del Cobrador] = guid del Tasado al que cobra
local ultimoCobro = {} -- [guid] = os.time()
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-micelio")
end
local function guardar(i)
	local a = almacen()
	if not a then return end
	local l = {}
	for g, s in pairs(tasados) do
		if s.seta == i and s.fin > os.time() then l[#l + 1] = g .. ":" .. s.fin end
	end
	a:set("seta" .. i, table.concat(l, ","))
end
local function recuperar()
	local a = almacen()
	if not a then return end
	for i = 1, #MicelioPlano.setas do
		local v = a:get("seta" .. i)
		if type(v) == "string" then
			for g, fin in v:gmatch("(%d+):(%d+)") do
				if tonumber(fin) > os.time() then tasados[tonumber(g)] = { seta = i, fin = tonumber(fin), desde = os.time(), sobrevivio = true } end
			end
		end
	end
end
local function setaPos(i)
	local p = MicelioPlano.setas[i]
	return Position(p[1], p[2], p[3])
end
local function setaEn(pos)
	for i, p in ipairs(MicelioPlano and MicelioPlano.setas or {}) do
		if p[1] == pos.x and p[2] == pos.y and p[3] == pos.z then return i end
	end
end
local function cercaDeSetas(pos)
	for i = 1, #(MicelioPlano and MicelioPlano.setas or {}) do
		local s = setaPos(i)
		if s.z == pos.z and s:getDistance(pos) <= Micelio.COBRO_RADIO then return true end
	end
	return false
end

-- ¿Tasado? (y en qué seta)
function Micelio.tasado(player)
	local s = player and player:isPlayer() and tasados[player:getGuid()]
	if s and s.fin > os.time() then return true, s.seta end
	return false
end
-- Tasados a ≤ r casillas de una posición (mismo piso)
function Micelio.tasadosCerca(pos, r)
	local l = {}
	for g, s in pairs(tasados) do
		local p = s.fin > os.time() and Player(g)
		if p and p:getPosition().z == pos.z and p:getPosition():getDistance(pos) <= r then l[#l + 1] = p end
	end
	return l
end
function Micelio.absolver(player, motivo)
	local s = tasados[player:getGuid()]
	if not s then return false end
	tasados[player:getGuid()] = nil
	guardar(s.seta)
	if motivo then aviso(player, motivo) end
	return true
end

local function tasar(player, i)
	local antes = tasados[player:getGuid()]
	tasados[player:getGuid()] = { seta = i, fin = os.time() + Micelio.TASADO_S, desde = os.time(), sobrevivio = false }
	if antes and antes.seta ~= i then guardar(antes.seta) end
	guardar(i)
	local cuenta = (tonumber(player:kv():get("micelio-cuenta")) or 0) + 1
	player:kv():set("micelio-cuenta", cuenta)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	setaPos(i):sendMagicEffect(CONST_ME_POFF)
	aviso(player, ("La seta te mide de arriba abajo. «Tu cuenta: %d.» Quedas Tasado %d minutos: recibes un %d %% más de daño, sacas un %d %% más de botín y los Cobradores te huelen. Lo que se mide, se debe.")
		:format(cuenta, math.floor(Micelio.TASADO_S / 60), Micelio.DANIO_PCT, Micelio.BOTIN_PCT))
	if Misiones and Misiones.recogerExterno then
		local p = setaPos(i)
		Misiones.recogerExterno(player, "tasarse", ("%d,%d,%d"):format(p.x, p.y, p.z), 60)
	end
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not activa then return true end
	local pos = item:getPosition()
	local i = setaEn(pos)
	if not i then return true end
	if player:getPosition():getDistance(pos) > 1 then
		aviso(player, "Acércate a la seta para tasarte.")
		return true
	end
	local si = Micelio.tasado(player)
	if si and tasados[player:getGuid()].fin - os.time() > Micelio.TASADO_S - 30 then
		aviso(player, "La seta ya te tasó. Vuelve cuando la cuenta esté más vieja.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Tasándote", 2000, function(p) tasar(p, i) end, { danio = true })
	return true
end
usar:aid(AID_SETA)
usar:register()

-- El Recargo: +15 % de daño recibido mientras se está Tasado (y +20 % si un Olisqueador te marcó: monstruos/micelio.lua)
Micelio.marcados = Micelio.marcados or {}
local recargo = CreatureEvent("MicelioRecargo")
function recargo.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if not activa or ptipo == COMBAT_HEALING or primary >= 0 or not creature:isPlayer() then
		return primary, ptipo, secondary, stipo
	end
	local f = 1 + (Micelio.tasado(creature) and Micelio.DANIO_PCT / 100 or 0) + ((Micelio.marcados[creature:getGuid()] or 0) > os.time() and 0.2 or 0)
	if f == 1 then return primary, ptipo, secondary, stipo end
	return math.floor(primary * f), ptipo, secondary < 0 and math.floor(secondary * f) or secondary, stipo
end
recargo:register()

-- Muerte de un Tasado: la cuenta se cierra; si lo mató un Cobrador, el Embargo se lleva un Pagaré
local muerte = CreatureEvent("MicelioRecargoMuerte")
function muerte.onDeath(creature, corpse, killer)
	local player = creature:getPlayer()
	if not player or not activa or not Micelio.tasado(player) then return true end
	Micelio.absolver(player)
	if killer and killer:isMonster() and (killer:getName() == "Cobrador" or killer:getName() == "Cobrador Mayor") then
		if player:removeItem(Micelio.PAGARE, 1) then
			aviso(player, "Embargo: el Cobrador se lleva uno de tus Pagarés. Lo que se mide, se debe.")
		end
	end
	return true
end
muerte:register()

local entrar = CreatureEvent("MicelioRecargoLogin")
function entrar.onLogin(player)
	player:registerEvent("MicelioRecargo")
	player:registerEvent("MicelioRecargoMuerte")
	return true
end
entrar:register()

-- Absolver: usar un Pagaré junto a un Tasado (el Pagaré no es «usar con» en el cliente: se usa y absuelve al Tasado
-- que está pegado a ti; si hay varios, al primero)
local absolver = Action()
function absolver.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not activa then return false end
	local otro
	for _, q in ipairs(Micelio.tasadosCerca(player:getPosition(), 1)) do
		if q:getId() ~= player:getId() then otro = q; break end
	end
	if not otro then
		aviso(player, Micelio.tasado(player) and "Nadie se absuelve a sí mismo: que otro use un Pagaré a tu lado."
			or "Un Pagaré se usa junto a un Tasado para absolverlo. También se cambia en Candela Baja, con Gresh.")
		return true
	end
	Micelio.absolver(otro, player:getName() .. " paga la mitad de tu cuenta: quedas absuelto.")
	player:addItem(Micelio.PAGARE, 1)
	otro:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	aviso(player, "Absuelves a " .. otro:getName() .. ". La seta anota la mitad a tu nombre y te devuelve un Pagaré de más.")
	if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(player, "absolver", tostring(otro:getGuid()), 600) end
	return true
end
absolver:id(Micelio.PAGARE)
absolver:register()

-- Botín y misiones al matar: oro extra estando Tasado; Pagarés de los Cobradores; S12 y D2
local DE_LA_ISLA = {
	["Seta Ambulante"] = true, ["Escarabajo Micobionte"] = true, ["Olisqueador"] = true, ["Hongo Hediondo"] = true, ["Fantasma de Moho"] = true,
	["Ojo de Eco"] = true, ["Fungosaurio"] = true, ["Escultor Sordo"] = true, ["Cobrador Menor"] = true, ["Cobrador"] = true,
}
local matar = EventCallback("MicelioRecargoMatar")
function matar.playerOnKill(player, monster)
	if not activa or not player or not monster or not monster:isMonster() then return end
	local nombre = monster:getName()
	if not DE_LA_ISLA[nombre] then return end
	local lugar = tostring(monster:getId())
	local tasado = Micelio.tasado(player)
	if nombre == "Cobrador" then
		player:addItem(Micelio.PAGARE, 1)
		aviso(player, "El Cobrador suelta un Pagaré.")
		cobradores[monster:getId()] = nil
	elseif nombre == "Cobrador Menor" and math.random(100) <= 30 then
		player:addItem(Micelio.PAGARE, 1)
	end
	if tasado then
		local extra = math.random(6, 18)
		player:addItem(ORO, extra)
		if Misiones and Misiones.recogerExterno and nombre == "Cobrador" then Misiones.recogerExterno(player, "cobrador_tasado", lugar, 3600) end
	end
	if nombre == "Fungosaurio" and Misiones and Misiones.recogerExterno then
		local p = player:getPosition()
		for _, q in ipairs(Micelio.tasadosCerca(p, 15)) do
			if q:getId() ~= player:getId() then Misiones.recogerExterno(player, "fungo_tasado", lugar, 3600); break end
		end
	end
end
matar:register()

-- Cobradores: aparecen junto a los Tasados que cazan cerca de las Setas (uno por Tasado, nunca más de 2 por grupo)
local function grupoDe(player)
	local party = player:getParty()
	if not party then return { player } end
	local l = { party:getLeader() }
	for _, m in ipairs(party:getMembers()) do l[#l + 1] = m end
	return l
end
local function cobradoresDe(lista)
	local n = 0
	local ids = {}
	for _, p in ipairs(lista) do ids[p:getGuid()] = true end
	for cid, g in pairs(cobradores) do
		if Creature(cid) then
			if ids[g] then n = n + 1 end
		else
			cobradores[cid] = nil
		end
	end
	return n
end
local function sitioJunto(pos)
	for _ = 1, 12 do
		local q = Position(pos.x + math.random(-6, 6), pos.y + math.random(-6, 6), pos.z)
		local t = Tile(q)
		if q:getDistance(pos) >= 3 and t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_PROTECTIONZONE) and not t:getTopCreature() then return q end
	end
end
local cobro = GlobalEvent("MicelioCobro")
function cobro.onThink(interval)
	if not activa then return true end
	local ahora = os.time()
	local vistos = {}
	for g, s in pairs(tasados) do
		local p = Player(g)
		if s.fin <= ahora then
			tasados[g] = nil
			guardar(s.seta)
			if p then aviso(p, "Tu cuenta con la seta vence. Ya no estás Tasado.") end
		elseif p then
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			-- S8: cinco minutos Tasado sin caer
			if not s.sobrevivio and ahora - s.desde >= 300 then
				s.sobrevivio = true
				if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(p, "sobrevivir_tasado", tostring(s.desde), 60) end
			end
			local pos = p:getPosition()
			if not vistos[g] and cercaDeSetas(pos) and ahora - (ultimoCobro[g] or 0) >= Micelio.COBRO_CADA and not Tile(pos):hasFlag(TILESTATE_PROTECTIONZONE) then
				local grupo = grupoDe(p)
				for _, q in ipairs(grupo) do vistos[q:getGuid()] = true end
				local mios = 0
				for _, g2 in pairs(cobradores) do if g2 == g then mios = mios + 1 end end
				if mios == 0 and cobradoresDe(grupo) < Micelio.COBRADORES_GRUPO then
					local q = sitioJunto(pos)
					local m = q and Game.createMonster("Cobrador", q, false, true)
					if m then
						ultimoCobro[g] = ahora
						cobradores[m:getId()] = g
						q:sendMagicEffect(CONST_ME_POFF)
						m:say(cp("Tu cuenta, por favor."), TALKTYPE_MONSTER_SAY)
						if Amenaza and Amenaza.sumar then Amenaza.sumar(m, p, 200) end
						m:selectTarget(p)
					end
				end
			end
		end
	end
	return true
end
cobro:interval(10000)
cobro:register()

-- Arranque: nombra las setas y recupera las cuentas
local arranque = GlobalEvent("MicelioRecargoArranque")
function arranque.onStartup()
	if not MicelioPlano then return true end
	local n = 0
	for i = 1, #MicelioPlano.setas do
		local t = Tile(setaPos(i))
		local it = t and t:getItemById(ITEM_SETA)
		if it then
			it:setActionId(AID_SETA)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "Seta Tasadora")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Una seta grande con una balanza de hueso clavada al pie. Úsala para tasarte: lo que se mide, se debe."))
			n = n + 1
		end
	end
	if n == 0 then return true end -- mapa de las Bóvedas sin publicar
	activa = true
	recuperar()
	logger.info("[Micelio] {} Setas Tasadoras listas (el Recargo)", n)
	return true
end
arranque:register()

-- !tasado: SOLO PRUEBAS (estado del jugador)
local cmd = TalkAction("!tasado")
function cmd.onSay(player)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) then return false end
	local si, i = Micelio.tasado(player)
	aviso(player, si and ("Tasado en la seta %d, %d s; Cobradores tuyos: %d"):format(i, tasados[player:getGuid()].fin - os.time(), cobradoresDe({ player })) or "No estás Tasado.")
	return false
end
cmd:groupType("normal")
cmd:register()
