-- Reparto de la experiencia (vault OT-MMO/progresion-1-100.md, decisión del 22-oct «como en WoW, las misiones
-- mandan»): 65 % misiones, 20 % monstruos, 15 % dungeons. Los monstruos conservan su experiencia de Tibia en la ficha
-- y aquí se multiplica por MONSTRUOS; misiones y recompensas (player:addExperience, sin «target») no se tocan.
-- El tope de nivel 100 está en events/scripts/player.lua, que corre después de esto para toda la experiencia.
-- Revision (23-oct): mitad de la experiencia previa (0,175). Un solo multiplicador global para TODOS los monstruos, también en el 1-10.
local MONSTRUOS = 0.175 -- ponytail: un solo número; ajustarlo tras medir con las líneas [Ritmo] (ritmo.lua)

local cb = EventCallback("OtmmoExperiencia")
function cb.playerOnGainExperience(player, target, exp, rawExp)
	if target and target:isMonster() then
		return math.max(1, math.floor(exp * MONSTRUOS + 0.5))
	end
	return exp
end
cb:register()
