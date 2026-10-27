-- Brillo de objetivos (26-oct): un destello dorado, visible SOLO para quien tiene la misión, sobre lo que hay que
-- activar, recoger o alcanzar, sobre los cadáveres que llevan un objeto de misión y (más espaciado) sobre los
-- monstruos que hay que matar. Un único temporizador global de 2 s:
--  · los nodos de «recoger» (Misiones.NODO_POR_POS: arbustos, cepos, sacos, atriles...) se indexan una vez por celdas de
--    16 × 16 casillas; cada jugador mira solo sus 9 celdas y solo los nodos de lo que le falta (Misiones.necesidades);
--  · «llegar»: el punto más cercano del área, si está a RADIO casillas o menos y el jugador aún no está dentro;
--  · cadáveres: monsterPostDropLoot apunta el cadáver si lleva un objeto de «traer» que algún jugador cercano necesita;
--    brilla para ese jugador hasta que lo saque (también con el botín automático: ya no queda nada) o pasen 60 s;
--  · monstruos de «matar»/«botin»: cada 4 s, un destello pequeño solo para quien los necesita.
-- No brillan: nodo en su espera de 60 s, objetivo cumplido, misión no aceptada o ya entregada. Las acciones propias
-- que cuentan con Misiones.recogerExterno (campanas, pararrayos...) no tienen posición registrada y no brillan.
-- «!brillo [on|off]»: por jugador (encendido por defecto), en el KV «brillo» del jugador.

Brillo = Brillo or {}

local RADIO = 8 -- casillas (cuadrado, mismo piso)
local CELDA = 16
local VIDA_CUERPO = 60 -- s que brilla un cadáver
local EFECTO = CONST_ME_YELLOWENERGY -- chispa amarilla de una casilla; cambiarlo aquí si no gusta en pantalla
local EFECTO_MONSTRUO = CONST_ME_YELLOW_RINGS -- aro amarillo pequeño
local CON_MONSTRUOS = true
Brillo.depurar = false

local celdas -- [«cx,cy,z»] = { nodo, ... }, se arma en el primer repaso tras el arranque
local cuerpos = {} -- { pos, id, items = { [id] = true }, fin }
local pref = {} -- [guid] = true (encendido) / false
local ticks, ms, ms_max, efectos = 0, 0, 0, 0

local function indexar()
	celdas = {}
	for clave, n in pairs(Misiones.NODO_POR_POS) do
		local k = ("%d,%d,%d"):format(math.floor(n.pos.x / CELDA), math.floor(n.pos.y / CELDA), n.pos.z)
		celdas[k] = celdas[k] or {}
		table.insert(celdas[k], { n = n, clave = clave })
	end
end

local function activo(player)
	local g = player:getGuid()
	local v = pref[g]
	if v == nil then
		v = tonumber(player:kv():get("brillo")) ~= 0
		pref[g] = v
	end
	return v
end

local function fx(pos, efecto, player)
	efectos = efectos + 1
	pos:sendMagicEffect(efecto, player)
end

local function cerca(a, b)
	return a.z == b.z and math.abs(a.x - b.x) <= RADIO and math.abs(a.y - b.y) <= RADIO
end

local function cuerpoDe(c)
	local tile = Tile(c.pos)
	return tile and tile:getItemById(c.id)
end

local function puedeSacar(player, cuerpo)
	local dueno = cuerpo.getCorpseOwner and cuerpo:getCorpseOwner() or 0
	if dueno == 0 or dueno == player:getId() then
		return true
	end
	local o = Player(dueno)
	return o ~= nil and o:getParty() ~= nil and o:getParty() == player:getParty()
end

local function repaso()
	if not Misiones.NODOS_LISTOS then
		return
	end
	if not celdas then
		indexar()
	end
	local ahora = os.time()
	local t0 = os.clock()
	ticks = ticks + 1
	local con_monstruos = CON_MONSTRUOS and ticks % 2 == 0
	for _, player in ipairs(Game.getPlayers()) do
		local nec = Misiones.necesidades(player)
		if nec and nec.alguno and activo(player) then
			local pos = player:getPosition()
			if next(nec.rec) then
				local cx0, cx1 = math.floor((pos.x - RADIO) / CELDA), math.floor((pos.x + RADIO) / CELDA)
				local cy0, cy1 = math.floor((pos.y - RADIO) / CELDA), math.floor((pos.y + RADIO) / CELDA)
				for cx = cx0, cx1 do
					for cy = cy0, cy1 do
						for _, e in ipairs(celdas[("%d,%d,%d"):format(cx, cy, pos.z)] or {}) do
							if nec.rec[e.n.clave] and cerca(pos, e.n.pos) and Misiones.nodoServible(player, e.clave) then
								fx(e.n.pos, EFECTO, player)
							end
						end
					end
				end
			end
			for _, l in ipairs(nec.lleg) do
				local a = l[1]
				if a[5] == pos.z and not (pos.x >= a[1] and pos.x <= a[3] and pos.y >= a[2] and pos.y <= a[4]) then
					local x, y = math.max(a[1], math.min(a[3], pos.x)), math.max(a[2], math.min(a[4], pos.y))
					if math.abs(x - pos.x) <= RADIO and math.abs(y - pos.y) <= RADIO and (not l[2] or l[2](player)) then
						fx(Position(x, y, pos.z), EFECTO, player)
					end
				end
			end
			if con_monstruos and next(nec.caza) then
				for _, c in ipairs(Game.getSpectators(pos, false, false, RADIO, RADIO, RADIO, RADIO)) do
					if c:isMonster() and nec.caza[c:getName()] and not c:getMaster() then
						fx(c:getPosition(), EFECTO_MONSTRUO, player)
					end
				end
			end
			if next(nec.traer) then
				for _, c in ipairs(cuerpos) do
					if cerca(pos, c.pos) then
						local cuerpo = cuerpoDe(c)
						if cuerpo and puedeSacar(player, cuerpo) then
							for id, n in pairs(nec.traer) do
								if c.items[id] and cuerpo:getItemCountById(id) > 0 and player:getItemCount(id) < n then
									fx(c.pos, EFECTO, player)
									break
								end
							end
						end
					end
				end
			end
		end
	end
	for i = #cuerpos, 1, -1 do -- fuera los que vencieron o ya no están
		local c = cuerpos[i]
		if ahora >= c.fin or not cuerpoDe(c) then
			table.remove(cuerpos, i)
		end
	end
	local dt = (os.clock() - t0) * 1000
	ms, ms_max = ms + dt, math.max(ms_max, dt)
	if Brillo.depurar and ticks % 150 == 0 then
		logger.info("[Brillo] {} repasos: media {} ms, max {} ms, {} destellos, {} cadáveres", ticks, ("%.3f"):format(ms / ticks), ("%.3f"):format(ms_max), efectos, #cuerpos)
	end
end

local reloj = GlobalEvent("MisionesBrillo")
function reloj.onThink()
	local ok, err = pcall(repaso)
	if not ok then
		logger.error("[Brillo] {}", err)
	end
	return true
end
reloj:interval(2000)
reloj:register()

-- Cadáveres con un objeto de misión que alguien cerca necesita.
local cb = EventCallback("BrilloCuerpoMision")
function cb.monsterPostDropLoot(monster, corpse)
	if not corpse or not Misiones or not Misiones.necesidades then
		return
	end
	local items = {}
	local alguno = false
	for _, it in ipairs(corpse:getItems(false) or {}) do
		items[it:getId()] = true
		alguno = true
	end
	if not alguno then
		return
	end
	local pos = corpse:getPosition()
	for _, p in ipairs(Game.getSpectators(pos, false, true, 12, 12, 12, 12)) do
		local nec = Misiones.necesidades(p)
		for id, n in pairs(nec and nec.traer or {}) do
			if items[id] and p:getItemCount(id) < n then
				cuerpos[#cuerpos + 1] = { pos = pos, id = corpse:getId(), items = items, fin = os.time() + VIDA_CUERPO }
				return
			end
		end
	end
end
cb:register()

local cmd = TalkAction("!brillo")
function cmd.onSay(player, words, param)
	param = (param or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local nuevo
	if param == "on" or param == "si" or param == "s\237" then
		nuevo = true
	elseif param == "off" or param == "no" then
		nuevo = false
	elseif param == "" then
		nuevo = not activo(player)
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Uso: !brillo [on|off]. Sin par\225metro, alterna.")
		return true
	end
	pref[player:getGuid()] = nuevo
	player:kv():set("brillo", nuevo and 1 or 0)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, nuevo
		and "Brillo de objetivos activado: lo que necesitas para tus misiones destella cerca de ti."
		or "Brillo de objetivos desactivado.")
	return true
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
