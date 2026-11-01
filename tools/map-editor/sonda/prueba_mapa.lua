-- Sonda de probar-en-canary.sh: al arrancar compara casillas de muestra (tabla generada por validar_otbm.py) con lo
-- que Canary tiene realmente cargado. Solo se monta en el Canary aislado «otmmo-mapas», nunca en el servidor real.
local arranque = GlobalEvent("PruebaMapaSonda")
function arranque.onStartup()
	local ok, M = pcall(dofile, "data-canary/world/otmmo/muestra.lua")
	if not ok then
		logger.error("[PruebaMapa] no se pudo leer la muestra: {}", tostring(M))
		return true
	end
	local bien, mal, pvp = 0, 0, 0
	for _, c in ipairs(M.casillas) do
		local pos = Position(c[1], c[2], c[3])
		local tile = Tile(pos)
		local fallo = nil
		if not tile then
			fallo = "casilla inexistente"
		else
			local suelo = tile:getGround()
			local id = suelo and suelo:getId() or 0
			if id ~= c[4] then fallo = string.format("suelo %d, se esperaba %d", id, c[4]) end
			-- Banderas de zona (OTBM: 1 = PZ, 4 = sin PvP, 16 = PvP); Canary aplica solo una (PZ > sin PvP > PvP)
			local f = c[6] or 0
			local quiere = bit.band(f, 1) ~= 0 and TILESTATE_PROTECTIONZONE or bit.band(f, 4) ~= 0 and TILESTATE_NOPVPZONE or bit.band(f, 16) ~= 0 and TILESTATE_PVPZONE or nil
			for _, est in ipairs({ TILESTATE_PROTECTIONZONE, TILESTATE_NOPVPZONE, TILESTATE_PVPZONE }) do
				if not fallo and tile:hasFlag(est) ~= (est == quiere) then fallo = string.format("bandera de zona %d distinta (OTBM %d)", est, f) end
			end
			if not fallo and quiere == TILESTATE_PVPZONE then pvp = pvp + 1 end
			for _, iid in ipairs(c[5]) do
				if not fallo and not tile:getItemById(iid) then fallo = string.format("falta el objeto %d", iid) end
			end
		end
		if fallo then
			mal = mal + 1
			logger.error("[PruebaMapa] ({}, {}, {}): {}", c[1], c[2], c[3], fallo)
		else
			bien = bien + 1
		end
	end
	for _, t in ipairs(M.pueblos) do
		local town = Town(t[1])
		if not town or town:getName() ~= t[2] then
			mal = mal + 1
			logger.error("[PruebaMapa] pueblo {} «{}» no cargado", t[1], t[2])
		end
	end
	local casas = #Game.getHouses()
	if M.casas and casas ~= M.casas then
		mal = mal + 1
		logger.error("[PruebaMapa] casas cargadas {}, el mapa tiene {}", casas, M.casas)
	end
	for _, c in ipairs(M.casillas_casa or {}) do Tile(Position(c[1], c[2], c[3])) end   -- materializar (MapCache perezoso)
	local conPuerta, camas = 0, 0
	for _, h in ipairs(Game.getHouses()) do
		if h:getDoorCount() > 0 then conPuerta = conPuerta + 1 end
		camas = camas + h:getBedCount()
	end
	if M.casas_con_puerta and conPuerta ~= M.casas_con_puerta then
		mal = mal + 1
		logger.error("[PruebaMapa] casas con puerta reconocida por Canary {}, en el mapa {}", conPuerta, M.casas_con_puerta)
	end
	-- Casilla del templo de cada pueblo: tiene que poder pisarse
	for _, t in ipairs(M.pueblos) do
		local tile = Tile(Position(t[3], t[4], t[5]))
		if not tile or not tile:getGround() or tile:hasFlag(TILESTATE_BLOCKSOLID) then
			mal = mal + 1
			logger.error("[PruebaMapa] el templo del pueblo {} ({},{},{}) no es transitable", t[2], t[3], t[4], t[5])
		end
	end
	-- Objetos con actionId esperados (estaciones de crafteo)
	for _, a in ipairs(M.aids or {}) do
		local tile = Tile(Position(a[1], a[2], a[3]))
		local item = tile and tile:getItemById(a[4])
		if not item or item:getActionId() ~= a[5] then
			mal = mal + 1
			logger.error("[PruebaMapa] ({},{},{}): falta {} con actionId {}", a[1], a[2], a[3], a[4], a[5])
		end
	end
	-- Escaleras/agujeros: Canary debe ver el cambio de piso y el destino (reglas de Tile::queryDestination) debe
	-- existir y poder pisarse. Sube: z-1 desplazado según la dirección; baja: z+1 desplazado según la casilla de abajo.
	local escalerasOk = 0
	local d = { north = { 0, -1 }, south = { 0, 1 }, east = { 1, 0 }, west = { -1, 0 } }
	for _, f in ipairs(M.floorchange or {}) do
		local x, y, z, dir = f[1], f[2], f[3], f[4]
		local tile = Tile(Position(x, y, z))
		local destino
		if not tile or not tile:hasFlag(TILESTATE_FLOORCHANGE) then
			destino = nil
		elseif dir == "down" then
			local abajo = Tile(Position(x, y, z + 1))
			local dx, dy = 0, 0
			if abajo then
				if abajo:hasFlag(TILESTATE_FLOORCHANGE_NORTH) then dy = 1 end
				if abajo:hasFlag(TILESTATE_FLOORCHANGE_SOUTH) then dy = -1 end
				if abajo:hasFlag(TILESTATE_FLOORCHANGE_EAST) then dx = -1 end
				if abajo:hasFlag(TILESTATE_FLOORCHANGE_WEST) then dx = 1 end
			end
			destino = Tile(Position(x + dx, y + dy, z + 1))
		elseif d[dir] then
			destino = Tile(Position(x + d[dir][1], y + d[dir][2], z - 1))
		end
		if destino and destino:getGround() and not destino:hasFlag(TILESTATE_BLOCKSOLID) then
			escalerasOk = escalerasOk + 1
		else
			mal = mal + 1
			logger.error("[PruebaMapa] cambio de piso ({},{},{}) «{}» sin destino transitable", x, y, z, dir)
		end
	end
	local exteriores = 0
	for _, n in ipairs(Misiones and Misiones.NODOS or {}) do
		if n.soloExterior then
			local t = Tile(n.pos)
			if not t or t:getHouse() or not t:getGround() or t:getGround():getName() ~= "grass" or not t:getItemById(n.item) then
				mal = mal + 1
				logger.error("[PruebaMapa] nodo exterior inválido {} en {}", n.clave, n.pos:toString())
			else exteriores = exteriores + 1 end
		end
	end
	local casaArandano = Tile(Position(1437,1393,7))
	if casaArandano and casaArandano:getHouse() and casaArandano:getItemById(3699) then
		mal = mal + 1
		logger.error("[PruebaMapa] arándano reapareció dentro de Calle Mayor 1")
	end
	logger.info("[PruebaMapa] nodos_exteriores_ok={}", exteriores)
	logger.info("[PruebaMapa] cambios_de_piso={}/{} casillas_pvp_comprobadas={}", escalerasOk, #(M.floorchange or {}), pvp)
	logger.info("[PruebaMapa] casas={} con_puerta={} camas={} aids={}", casas, conPuerta, camas, #(M.aids or {}))
	logger.info("[PruebaMapa] RESUMEN casillas_ok={} fallos={} muestra={} total_mapa={}", bien, mal, #M.casillas, M.total)
	return true
end
arranque:register()
