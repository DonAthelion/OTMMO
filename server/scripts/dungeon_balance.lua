-- Balance de las dungeons: UN solo sitio con multiplicadores de vida y daño de los monstruos de cada copia.
-- Se aplican al CREAR el monstruo dentro de la copia (dungeon.lua Inst:crear para Fortaleza y Abadía; gorruk.lua y
-- cripta.lua llaman a DungeonBalance.crear). Las mecánicas no se tocan: solo cuánta vida tiene cada monstruo y cuánto
-- pega (el daño se escala al llegar al jugador, también el de las habilidades de jefe que el script lanza con el jefe
-- como autor; los golpes de zona sin autor NO se escalan).
--
-- Cómo se midió: grupo de 4 bots (Guardián, Druida, Cazador, Hechicero) en el Canary aislado
-- (tools/map-editor/balance.sh y sonda/bot_balance.lua), con el equipo de misiones/botín de su tramo, talentos de su
-- nivel y los hechizos que podrían haber comprado. Una pasada al nivel mínimo y otra al máximo del rango. Tabla de
-- mediciones antes/después: vault OT-MMO/dungeons/balance.md.
-- Objetivo (encargo del usuario, 23-oct): nivel mínimo difícil (algún wipe posible), máximo cómodo con atención;
-- jefes 2-4 min; dungeon completa 15-25 min.
--
-- vida/danio: multiplicador de toda la dungeon. jefes[nombre] = { vida, danio }: sustituye al general para ese monstruo.

DungeonBalance = DungeonBalance or {}
local DB = DungeonBalance

DB.CONFIG = {
	-- Fortaleza (8-12), medido 23/24-oct. Antes (todo ×1): a nivel 12 Garra 11 s, Domador 4 s, Varg 116 s, 9,5 min en
	-- total; a nivel 8 Garra 40-107 s, Domador 13-25 s y Varg imposible (502 s, 7 caídas, sin matarlo). Los packs no
	-- le hacen casi nada al tanque (la armadura para casi todo golpe cuerpo a cuerpo: el daño ×1,3 solo pesa en arqueros
	-- y el Contable). El daño sostenido del grupo lo limita el maná (1 %/2 s en combate): con más vida el combate no
	-- escala lineal, a nivel 8 se queda sin maná y cae a ~10 de daño por segundo.
	-- Después: nivel 12 Garra 56 s, Domador 100 s, Varg 94 s (con ×0,65), 10,7 min, sin caídas; nivel 8 Garra 114 s,
	-- Domador 253 s, Varg con ×0,65 = 2 wipes por la jauría (le quedaba 35-40 %) → ×0,6: 96 s sin caídas desde fresco.
	fortaleza = { vida = 1.5, danio = 1.3, jefes = {
		["Sargento Garra"] = { vida = 3.0, danio = 1.0 }, -- ×4 a nivel 8: 524 s y 2 caídas (demasiado)
		["Domador de Perros"] = { vida = 6.5, danio = 1.3 }, -- lo revientan en segundos: es de distancia y pega poco
		["Varg el Tuerto"] = { vida = 0.6, danio = 1.0 }, -- la jauría (4 perros) es lo que mata a nivel 8
		["Perro de Guerra"] = { vida = 1.0, danio = 1.0 }, -- también es la jauría de Varg y los perros del Domador
	} },
	gorruk = { vida = 1.0, danio = 1.0, jefes = {} },
	cripta = { vida = 1.0, danio = 1.0, jefes = {} },
	abadia = { vida = 1.0, danio = 1.0, jefes = {} },
}

local danio = {} -- [id del monstruo] = multiplicador de daño

local function factores(dungeon, nombre)
	local c = DB.CONFIG[dungeon]
	if not c then
		return 1, 1
	end
	local j = c.jefes and c.jefes[nombre]
	return (j and j.vida) or c.vida or 1, (j and j.danio) or c.danio or 1
end

--- Escala un monstruo recién creado en la copia de `dungeon` («fortaleza», «gorruk», «cripta», «abadia»).
function DB.aplicar(m, dungeon)
	if not m then
		return m
	end
	local v, d = factores(dungeon, m:getName())
	if v ~= 1 then
		local max = math.max(1, math.floor(m:getMaxHealth() * v + 0.5))
		m:setMaxHealth(max)
		m:addHealth(max - m:getHealth())
	end
	if d ~= 1 then
		danio[m:getId()] = d
		m:registerEvent("DungeonBalanceMuerte")
	end
	if Heroica and Heroica.escalar then -- heroicas/heroicas.lua: en una copia heroica, además, al nivel 100
		Heroica.escalar(m, dungeon)
	end
	return m
end

--- Game.createMonster + aplicar, para las dungeons que crean sus monstruos a mano (gorruk.lua, cripta.lua).
function DB.crear(dungeon, nombre, pos, extendido, forzar)
	return DB.aplicar(Game.createMonster(nombre, pos, extendido, forzar), dungeon)
end

function DB.multDanio(m)
	return m and danio[m:getId()] or 1
end

local ev = CreatureEvent("DungeonBalanceDanio")
function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo == COMBAT_HEALING or not attacker or not attacker:isMonster() then
		return primary, ptipo, secondary, stipo
	end
	local f = danio[attacker:getId()]
	if f and f ~= 1 then
		primary, secondary = math.floor(primary * f), math.floor(secondary * f)
	end
	return primary, ptipo, secondary, stipo
end
ev:register()

local entrar = CreatureEvent("DungeonBalanceLogin")
function entrar.onLogin(player)
	player:registerEvent("DungeonBalanceDanio")
	return true
end
entrar:register()

local muerte = CreatureEvent("DungeonBalanceMuerte")
function muerte.onDeath(creature)
	danio[creature:getId()] = nil
	return true
end
muerte:register()
