-- BOT (solo Canary aislado, tools/map-editor/balance.sh): se antepone a cada script que define hechizos para guardar su
-- onCastSpell por palabras (BOT_HECHIZOS) y que los bots de sonda/bot_balance.lua puedan lanzarlos sin cliente.
if not BOT_HECHIZOS then
	BOT_HECHIZOS = {}
	local pend = {}
	local mt = rawgetmetatable("Spell")
	local ni = mt.__newindex
	mt.__newindex = function(self, k, v)
		if k == "onCastSpell" then
			pend[self] = v
		end
		return ni(self, k, v)
	end
	local reg = Spell.register
	Spell.register = function(self, ...)
		local fn = pend[self]
		if fn then
			local ok, w = pcall(function() return self:words() end)
			if ok and w then
				BOT_HECHIZOS[w] = { fn = fn, mana = self:mana() or 0, nivel = self:level() or 1, espera = self:cooldown() or 0,
					id = self:id() or 0, objetivo = self:needTarget() and true or false, nombre = self:name(), rango = self:range() or 7 }
			end
		end
		return reg(self, ...)
	end
end
