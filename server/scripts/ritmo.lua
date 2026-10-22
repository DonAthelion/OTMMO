-- Medición del ritmo de subida (vault OT-MMO/progresion-1-100.md): cada 5 min, una línea por jugador conectado en el
-- registro del servidor. Experiencia por hora = diferencia entre dos líneas del mismo jugador.
--   docker logs otmmo-server-1 2>&1 | grep '\[Ritmo\]'
-- Se omiten los personajes de prueba (Kit*) y los del grupo de administración.
local ritmo = GlobalEvent("Ritmo")
function ritmo.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		local nombre = p:getName()
		if not nombre:find("^Kit") and p:getGroup():getId() == 1 then
			local pos = p:getPosition()
			logger.info("[Ritmo] {} nivel={} exp={} vida={}/{} pos={},{},{}", nombre, p:getLevel(), p:getExperience(),
				p:getHealth(), p:getMaxHealth(), pos.x, pos.y, pos.z)
		end
	end
	return true
end
ritmo:interval(300000)
ritmo:register()
