-- Vida, maná y capacidad del Cazador y del Gunslinger (31-oct; vault OT-MMO/clases/cazador.md y gunslinger.md).
-- Por nivel (server/xml/vocations.xml): Gunslinger 11 / 12 / 22 (aguanta más y lleva más, gasta menos maná: su coste es
-- la recarga), Cazador 9 / 17 / 20 (más frágil, más maná para sus trampas y su control). Base de nivel 1: la de abajo,
-- igual que server/cuentas/cuentas.py, talkactions/clase.lua y admin.lua.
--
-- 1) Migración al arrancar, UNA vez (marca en el KV global «otmmo-migraciones»): los personajes que ya existían pasan a
--    tener el máximo que tendrían si hubieran subido con los números nuevos, como el cambio de clase del Admin Panel
--    (admin.lua). Canary da los niveles 2 a 8 con la ganancia de «sin clase» (5 / 5 / 10, Player::addExperience) y la
--    de la clase desde el 9: máximo = base + min(nivel - 1, 7) × sin clase + max(nivel - 8, 0) × clase. La vida y el
--    maná actuales no pasan del máximo nuevo.
--    Se hace con el servidor arrancando: no hay nadie conectado que pise la base de datos al salir.
-- 2) Al entrar por primera vez (nivel 1): la web (web/portada/plugin/otmmo/lib.php) aún crea con la base vieja; se
--    corrige aquí para que no dependa de ella.

local BASES = {
	[3] = { nombre = "Cazador", vida = 210, mana = 120, cap = 440, gvida = 9, gmana = 17, gcap = 20 },
	[13] = { nombre = "Gunslinger", vida = 220, mana = 100, cap = 440, gvida = 11, gmana = 12, gcap = 22 },
}
local SIN_CLASE = { vida = 5, mana = 5, cap = 10 } -- vocación 0 de vocations.xml
local MARCA = "vida-cazador-gunslinger-31oct"

-- Expresión SQL del máximo a un nivel (columna `level`).
local function maximo(base, sin, gana)
	return ("(%d + LEAST(`level` - 1, 7) * %d + GREATEST(`level` - 8, 0) * %d)"):format(base, sin, gana)
end

local arranque = GlobalEvent("MigracionEstadisticasClases")
function arranque.onStartup()
	local store = kv and kv.scoped and kv.scoped("otmmo-migraciones")
	if store and store:get(MARCA) then
		return true
	end
	for voc, b in pairs(BASES) do
		local vida = maximo(b.vida, SIN_CLASE.vida, b.gvida)
		local mana = maximo(b.mana, SIN_CLASE.mana, b.gmana)
		local cap = maximo(b.cap, SIN_CLASE.cap, b.gcap)
		local q = db.storeQuery(("SELECT COUNT(*) AS `n` FROM `players` WHERE `vocation` = %d"):format(voc))
		local n = 0
		if q then
			n = Result.getNumber(q, "n")
			Result.free(q)
		end
		db.query(("UPDATE `players` SET `healthmax` = %s, `health` = LEAST(`health`, %s), `manamax` = %s, `mana` = LEAST(`mana`, %s), `cap` = %s WHERE `vocation` = %d AND `level` >= 1")
			:format(vida, vida, mana, mana, cap, voc))
		logger.info("[Migraciones] {}: vida, maná y capacidad recalculados por nivel ({} personajes)", b.nombre, n)
	end
	if store then
		store:set(MARCA, true)
	end
	return true
end
arranque:register()

local entrar = CreatureEvent("EstadisticasClasePrimeraVez")
function entrar.onLogin(player)
	local b = BASES[player:getVocation():getId()]
	if b and player:getLastLoginSaved() == 0 and player:getLevel() == 1 and player:getMaxHealth() ~= b.vida then
		player:setMaxHealth(b.vida)
		player:addHealth(b.vida)
		player:setMaxMana(b.mana)
		player:addMana(b.mana)
		player:setCapacity(b.cap * 100)
		end
	return true
end
entrar:register()
