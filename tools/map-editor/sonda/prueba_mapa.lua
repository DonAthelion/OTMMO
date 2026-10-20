-- Sonda de probar-en-canary.sh: al arrancar compara casillas de muestra (tabla generada por validar_otbm.py) con lo
-- que Canary tiene realmente cargado. Solo se monta en el Canary aislado «otmmo-mapas», nunca en el servidor real.
local arranque = GlobalEvent("PruebaMapaSonda")
function arranque.onStartup()
	local ok, M = pcall(dofile, "data-canary/world/otmmo/muestra.lua")
	if not ok then
		logger.error("[PruebaMapa] no se pudo leer la muestra: {}", tostring(M))
		return true
	end
	local bien, mal = 0, 0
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
	logger.info("[PruebaMapa] casas={}", casas)
	logger.info("[PruebaMapa] RESUMEN casillas_ok={} fallos={} muestra={} total_mapa={}", bien, mal, #M.casillas, M.total)
	return true
end
arranque:register()
