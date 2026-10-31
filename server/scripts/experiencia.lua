-- Reparto de la experiencia (vault OT-MMO/progresion-1-100.md, decisión del 22-oct «como en WoW, las misiones
-- mandan»): 65 % misiones, 20 % monstruos, 15 % dungeons. Los monstruos conservan su experiencia de Tibia en la ficha
-- y aquí se multiplica por MONSTRUOS; misiones y recompensas (player:addExperience, sin «target») no se tocan.
-- El tope de nivel 100 está en events/scripts/player.lua, que corre después de esto para toda la experiencia.
-- Revision (23-oct): mitad de la experiencia previa (0,175). Un solo multiplicador global para TODOS los monstruos, también en el 1-10.
-- 31-oct: se aplica en Player:onGainExperience (server/canary/data/events/scripts/player.lua). El EventCallback que lo
-- hacía antes no servía: Canary descarta su valor de vuelta, y los monstruos daban el 100 %.
Experiencia = Experiencia or {}
Experiencia.MONSTRUOS = 0.175 -- ponytail: un solo número; ajustarlo tras medir con las líneas [Ritmo] (ritmo.lua)
