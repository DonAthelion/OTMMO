-- Regeneración de vida y maná al estilo WoW (22-oct, «creo que el maná no sube nunca»): en Canary, como en Tibia, solo
-- se regenera con la condición de comida y en OT-MMO nadie come. Aquí se regenera siempre, en % del máximo cada 2 s:
--   fuera de combate: vida 3 %, maná 4 %  (de 0 a lleno en ~70 s y ~50 s)
--   en combate:       vida 0 %, maná 1 %  (la vida en pelea la ponen el sanador y las pociones)
-- «En combate» = lo mismo que la Piedra de Hogar y las pociones (Hogar.enCombate: golpe dado o recibido hace < 10 s).
-- ponytail: números provisionales; ajustarlos con la prueba de jugadores.
local FUERA = { vida = 3, mana = 4 }
local DENTRO = { vida = 0, mana = 1 }

local regen = GlobalEvent("OtmmoRegeneracion")
function regen.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		if p:getHealth() > 0 then
			local enCombate = Hogar and Hogar.enCombate and Hogar.enCombate(p) or p:isPzLocked()
			local t = enCombate and DENTRO or FUERA
			if t.vida > 0 and p:getHealth() < p:getMaxHealth() then
				p:addHealth(math.max(1, math.floor(p:getMaxHealth() * t.vida / 100)))
			end
			if t.mana > 0 and p:getMana() < p:getMaxMana() then
				p:addMana(math.max(1, math.floor(p:getMaxMana() * t.mana / 100)))
			end
		end
	end
	return true
end
regen:interval(2000)
regen:register()
