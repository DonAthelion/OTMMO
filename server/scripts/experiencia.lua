-- Reparto de la experiencia (vault OT-MMO/progresion-1-100.md, decisión del 22-oct «como en WoW, las misiones
-- mandan»): 65 % misiones, 20 % monstruos, 15 % dungeons. Los monstruos conservan su experiencia de Tibia en la ficha
-- y aquí se multiplica por MONSTRUOS; misiones y recompensas (player:addExperience, sin «target») no se tocan.
-- El tope de nivel 100 está en events/scripts/player.lua, que corre después de esto para toda la experiencia.
-- Decidido 0.35; queda en 1 hasta que el 1-10 tenga sus misiones nuevas (la prueba del 22-oct mide el ritmo de hoy).
local MONSTRUOS = 1 -- ponytail: un solo número; ajustarlo con las líneas [Ritmo] de la prueba (ritmo.lua)

local cb = EventCallback("OtmmoExperiencia")
function cb.playerOnGainExperience(player, target, exp, rawExp)
	if target and target:isMonster() then
		return math.max(1, math.floor(exp * MONSTRUOS + 0.5))
	end
	return exp
end
cb:register()
