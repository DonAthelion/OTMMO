-- Los Ojos de Sol de la Cicatriz de Vidrio (región 5; vault OT-MMO/mapas/cicatriz/plano.md §2.1 y la decisión 7 del
-- usuario: estado POR ZONA con fecha de fin, recuperable tras un reinicio). «Donde cae el sol, el vidrio se ablanda.»
--   · 9 Ojos (lentes rotas, CicatrizPlano.ojos = { x, y, z, zona }) en 3 zonas, cada una con su cuenco de piedra.
--   · Peligro: cada 12 s cada Ojo que no apunta a su cuenco suelta un DESTELLO: cono de 5 casillas en una dirección al
--     azar, con 1,8 s de aviso (línea brillante) y 20 % de la vida.
--   · Uso: barra de 2 s para orientarlo hacia su cuenco (actionid 45344; sin Foco se vuelve a torcer a los 3 min). Con los TRES Ojos de una zona apuntando, se
--     enciende un FOCO de radio 8 durante 2 min: dentro, los Golems de Vidrio pierden el muro (monstruos/cicatriz.lua,
--     OjosSol.enFoco). Al apagarse, los Ojos de esa zona vuelven a torcerse.
--   · El destello de un Ojo recién orientado abre el caparazón del Abuelo Cascajo si está a ≤ 10 casillas.
--   · Estado: OjosSol.zonas[i] = { fin, apuntan = { [ojo] = fecha de fin } }; se guarda en el KV global («otmmo-cicatriz») y se
--     recupera al arrancar si el Foco aún no ha caducado.
-- Misiones: Misiones.recogerExterno con «esquirla» (H4), «ojo_sol» (S12, D3) y «foco» (S12).
-- También aquí (por ser lo que se ve en el páramo): los montones de hollín que no son ceniza (S6, actionid 45346: llaman a
-- un Eco) y el humo de las chimeneas de Hollín Alto. Inerte hasta que exista el mapa (la casilla del primer Ojo).

OjosSol = OjosSol or {}
local AID_OJO, AID_CUENCO, AID_HOLLIN = 45344, 45345, 45346
local OJO, CUENCO, HOLLIN = 7805, 1940, 20897
local CADA_MS, AVISO_MS, PCT, LARGO = 12000, 1800, 20, 5
local FOCO_S, RADIO, APUNTA_S = 120, 8, 180
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\195][\128-\191]", function(c) return CP[c] or c end))
end
local activa = false
OjosSol.zonas = OjosSol.zonas or {}
local proximo = {} -- [i ojo] = systemTime() del próximo destello

local function P(t)
	return Position(t[1], t[2], t[3])
end
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-cicatriz")
end
local function guardar(z)
	local a = almacen()
	if not a then return end
	local s = OjosSol.zonas[z]
	local l = {}
	for i, fin in pairs(s.apuntan) do l[#l + 1] = i .. ":" .. fin end
	a:set("foco" .. z, s.fin or 0)
	a:set("apuntan" .. z, table.concat(l, ","))
end
local function zonaDe(i)
	return CicatrizPlano.ojos[i][4]
end
local function cuenco(z)
	return P(CicatrizPlano.cuencos[z])
end
function OjosSol.focoActivo(z)
	local s = OjosSol.zonas[z]
	return s and (s.fin or 0) > os.time()
end
function OjosSol.enFoco(pos)
	if not activa then return false end
	for z = 1, #CicatrizPlano.cuencos do
		if OjosSol.focoActivo(z) then
			local c = cuenco(z)
			if pos.z == c.z and math.max(math.abs(pos.x - c.x), math.abs(pos.y - c.y)) <= RADIO then return true end
		end
	end
	return false
end
local function cerca(pos, r)
	return Game.getSpectators(pos, false, true, r, r, r, r)
end

local arranque = GlobalEvent("OjosSolArranque")
function arranque.onStartup()
	local o = CicatrizPlano and CicatrizPlano.ojos and CicatrizPlano.ojos[1]
	local t = o and Tile(P(o))
	if not (t and t:getGround()) then
		return true -- mapa de la Cicatriz sin publicar
	end
	for i, oo in ipairs(CicatrizPlano.ojos) do
		local tile = Tile(P(oo))
		local it = tile and (tile:getItemById(OJO) or Game.createItem(OJO, 1, P(oo)))
		if it then
			it:setActionId(AID_OJO)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "Ojo de Sol")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Una lente rota medio enterrada que concentra la luz. Úsala para orientarla hacia su cuenco de piedra."))
		end
		proximo[i] = systemTime() + math.random(0, CADA_MS)
	end
	for z, c in ipairs(CicatrizPlano.cuencos) do
		local tile = Tile(P(c))
		local it = tile and (tile:getItemById(CUENCO) or Game.createItem(CUENCO, 1, P(c)))
		if it then
			it:setActionId(AID_CUENCO)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "cuenco de piedra")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Un cuenco de piedra con el fondo vitrificado. Con tres Ojos de Sol apuntando aquí, se enciende un Foco."))
		end
		-- estado recuperado (decisión 7): el Foco sigue si aún no ha caducado
		local s = { fin = 0, apuntan = {} }
		local a = almacen()
		if a then
			local fin = tonumber(a:get("foco" .. z) or 0) or 0
			if fin > os.time() then s.fin = fin end
			for i, f in tostring(a:get("apuntan" .. z) or ""):gmatch("(%d+):(%d+)") do
				if tonumber(f) > os.time() then s.apuntan[tonumber(i)] = tonumber(f) end
			end
		end
		OjosSol.zonas[z] = s
	end
	for _, h in ipairs(CicatrizPlano.hollin or {}) do
		local tile = Tile(P(h))
		local it = tile and tile:getItemById(HOLLIN)
		if it then
			it:setActionId(AID_HOLLIN)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, cp("montón de hollín"))
		end
	end
	activa = true
	logger.info("[OjosSol] {} Ojos de Sol en {} zonas; {} montones de hollín", #CicatrizPlano.ojos, #CicatrizPlano.cuencos, #(CicatrizPlano.hollin or {}))
	return true
end
arranque:register()

-- cono de 5 casillas desde el Ojo en una dirección (de 1 de ancho junto al Ojo a 5 al final)
local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function cono(o, d)
	local l = {}
	for k = 1, LARGO do
		local a = math.floor((k - 1) / 2)
		for s = -a, a do
			local q = Position(o.x + d[1] * k + d[2] * s, o.y + d[2] * k + d[1] * s, o.z)
			local t = Tile(q)
			if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then l[#l + 1] = q end
		end
	end
	return l
end
local function destello(i)
	local o = P(CicatrizPlano.ojos[i])
	local jug = cerca(o, LARGO + 6)
	if #jug == 0 then return end
	local cas = cono(o, DIRS[math.random(4)])
	if #cas == 0 then return end
	Avisos.anunciar({ encuentro = "ojo:" .. i, tipo = "MUEVETE", habilidad = "Destello del Ojo de Sol", ms = AVISO_MS, jugadores = jug })
	Avisos.zona({ encuentro = "ojo:" .. i, tipo = "PELIGRO", ms = AVISO_MS, jugadores = jug, casillas = cas })
	addEvent(function()
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_YELLOW_RINGS)
			local t = Tile(q)
			for _, c in ipairs(t and t:getCreatures() or {}) do
				if c:isPlayer() then
					local d = math.floor(c:getMaxHealth() * PCT / 100)
					doTargetCombatHealth(0, c, COMBAT_FIREDAMAGE, -d, -d, CONST_ME_HITBYFIRE)
				end
			end
		end
	end, AVISO_MS)
end

local reloj = GlobalEvent("OjosSolReloj")
function reloj.onThink(interval)
	if not activa then return true end
	local t, ahora = systemTime(), os.time()
	for z, s in ipairs(OjosSol.zonas) do
		if (s.fin or 0) > 0 and s.fin <= ahora then   -- se apaga el Foco: los Ojos de la zona vuelven a torcerse
			s.fin, s.apuntan = 0, {}
			guardar(z)
			cuenco(z):sendMagicEffect(CONST_ME_POFF)
			for _, p in ipairs(cerca(cuenco(z), 12)) do p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "El Foco se apaga: los Ojos de Sol vuelven a torcerse.") end
		elseif (s.fin or 0) <= ahora then   -- un Ojo orientado sin Foco se vuelve a torcer a los 3 min
			for i, fin in pairs(s.apuntan) do
				if fin <= ahora then s.apuntan[i] = nil; guardar(z) end
			end
		end
		if (s.fin or 0) > ahora then
			local c = cuenco(z)
			c:sendMagicEffect(CONST_ME_HOLYAREA)
			for _ = 1, 3 do Position(c.x + math.random(-RADIO, RADIO), c.y + math.random(-RADIO, RADIO), c.z):sendMagicEffect(CONST_ME_YELLOWENERGY) end
		end
	end
	for i in ipairs(CicatrizPlano.ojos) do
		local s = OjosSol.zonas[zonaDe(i)]
		if not s.apuntan[i] and t >= (proximo[i] or 0) then
			proximo[i] = t + CADA_MS
			destello(i)
		end
	end
	-- humo de las chimeneas de Hollín Alto (la cola de humo que orienta desde la Llanura)
	for _, ch in ipairs(CicatrizPlano.chimeneas or {}) do
		local p = P(ch)
		if math.random(3) == 1 and #cerca(p, 14) > 0 then Position(p.x, p.y - 1, p.z):sendMagicEffect(CONST_ME_SMOKE) end
	end
	return true
end
reloj:interval(1000)
reloj:register()

local function encender(z, quien)
	local s = OjosSol.zonas[z]
	s.fin = os.time() + FOCO_S
	for i in pairs(s.apuntan) do s.apuntan[i] = s.fin end
	guardar(z)
	local c = cuenco(z)
	c:sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	for _, p in ipairs(cerca(c, 12)) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("¡Tres haces en el cuenco! Se enciende un Foco: durante dos minutos, el vidrio se ablanda a su alrededor."))
		if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(p, "foco", ("foco%d"):format(z), 120) end
	end
end

local ojo = Action()
function ojo.onUse(player, item)
	local pos = item:getPosition()
	if player:getPosition():getDistance(pos) > 1 then
		player:sendCancelMessage("Acercate al Ojo de Sol.")
		return true
	end
	local i
	for k, o in ipairs(CicatrizPlano.ojos) do
		if o[1] == pos.x and o[2] == pos.y and o[3] == pos.z then i = k end
	end
	if not i then return true end
	local z = zonaDe(i)
	local s = OjosSol.zonas[z]
	if s.apuntan[i] then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Este Ojo ya apunta a su cuenco."))
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Orientando el Ojo de Sol", 2000, function(p)
		if s.apuntan[i] then return end
		s.apuntan[i] = os.time() + APUNTA_S
		guardar(z)
		local c = cuenco(z)
		pos:sendDistanceEffect(c, CONST_ANI_HOLY)
		c:sendMagicEffect(CONST_ME_HOLYDAMAGE)
		if Cicatriz and Cicatriz.abrirCascajo then Cicatriz.abrirCascajo(pos) end
		local lugar = ("%d,%d,%d"):format(pos.x, pos.y, pos.z)
		if Misiones and Misiones.recogerExterno then
			Misiones.recogerExterno(p, "esquirla", lugar, 600)
			Misiones.recogerExterno(p, "ojo_sol", lugar, 600)
		end
		local n = 0
		for k in ipairs(CicatrizPlano.ojos) do if zonaDe(k) == z and s.apuntan[k] then n = n + 1 end end
		if n >= 3 and not OjosSol.focoActivo(z) then
			encender(z, p)
		else
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("El haz cae en el cuenco (%d de 3)."):format(n)))
		end
	end, { danio = true })
	return true
end
ojo:aid(AID_OJO)
ojo:register()

local cuencoEv = Action()
function cuencoEv.onUse(player, item)
	local pos = item:getPosition()
	for z, c in ipairs(CicatrizPlano.cuencos) do
		if c[1] == pos.x and c[2] == pos.y then
			local s, n = OjosSol.zonas[z], 0
			for k in ipairs(CicatrizPlano.ojos) do if zonaDe(k) == z and s.apuntan[k] then n = n + 1 end end
			local resto = OjosSol.focoActivo(z) and (" El Foco arde todavía %d s."):format(s.fin - os.time()) or ""
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Cuenco de piedra: %d de 3 Ojos de Sol apuntan aquí.%s"):format(n, resto)))
		end
	end
	return true
end
cuencoEv:aid(AID_CUENCO)
cuencoEv:register()

-- «Ceniza no es hollín (otra vez)» (S6): el hollín no cuenta y despierta a un Eco
local hollin = Action()
function hollin.onUse(player, item)
	local pos = item:getPosition()
	if player:getPosition():getDistance(pos) > 1 then
		player:sendCancelMessage("Acercate al monton.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Tomando una muestra de ceniza", 2000, function(p)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Esto es hollín, no ceniza: se mancha los dedos y no pesa. Algo se mueve en el humo."))
		local m = Game.createMonster("Eco de Ceniza Antiguo", pos, true, true)
		if m then m:getPosition():sendMagicEffect(CONST_ME_POFF) end
	end, { danio = true })
	return true
end
hollin:aid(AID_HOLLIN)
hollin:register()
