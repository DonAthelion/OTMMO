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
--
-- ÉLITE (27-oct, pedido del usuario: «los monstruos normales en dungeon deben ser Élite como lo hace WoW, más retadores
-- que los monstruos normales»). Todo monstruo de un PACK (Inst:pack de dungeon.lua, normal y heroica) es élite: los jefes
-- y sus adds (creados con inst:crear sueltos, o por heroicas/mecanicas.lua) no. Para un élite, DB.ELITE (o elite = {…}
-- de la dungeon) SUSTITUYE a vida/danio de la dungeon: es el multiplicador final (la Fortaleza no se multiplica dos
-- veces). El daño del élite se escala ANTES de la armadura (EventCallback creatureOnCombat, como la heroica): si no, la
-- armadura del tanque se come el multiplicador entero en los golpes cuerpo a cuerpo (balance.md, «la armadura anula a
-- los packs»). Habilidades, nombre «(Élite)» y aviso al cliente (opcode 139): dungeon_elite.lua.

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
	-- Élite (27-oct): vida ×1,5 (la de antes: con más vida el grupo de nivel 8-12 se queda sin maná y el P4 de la galería,
	-- 6 élites, mata a nivel 12 con ×1,8 o ×2,5) y daño ×1,4 ANTES de la armadura (antes ×1,3 después: el tanque recibía
	-- 0-15 en todo un pack). Nivel 8: el tanque recibe 2-7 /s y el sanador baja al 20-40 % en los packs.
	fortaleza = { vida = 1.5, danio = 1.3, elite = { vida = 1.5, danio = 1.4 }, jefes = {
		["Sargento Garra"] = { vida = 3.0, danio = 1.0 }, -- ×4 a nivel 8: 524 s y 2 caídas (demasiado)
		["Domador de Perros"] = { vida = 6.5, danio = 1.3 }, -- lo revientan en segundos: es de distancia y pega poco
		["Varg el Tuerto"] = { vida = 0.6, danio = 1.0 }, -- la jauría (4 perros) es lo que mata a nivel 8
		["Perro de Guerra"] = { vida = 1.0, danio = 1.0 }, -- también es la jauría de Varg y los perros del Domador
	} },
	gorruk = { vida = 1.0, danio = 1.0, elite = { vida = 2.5, danio = 1.7 }, jefes = {} }, -- élite SIN MEDIR: entre Fortaleza y Cripta
	-- Cripta (22-26), élite medido 27-oct: ×2,5/×1,7 seguía siendo trivial (packs 8-38 s, tanque 0-9 /s); ×4/×2,2 da
	-- packs de 10-144 s con el tanque a 2-21 /s y el sanador hasta el 43 % en P5, sin caídas ni a 22 ni a 26.
	cripta = { vida = 1.0, danio = 1.0, elite = { vida = 4.0, danio = 2.2 }, jefes = {} },
	abadia = { vida = 1.0, danio = 1.0, jefes = {} },
	-- Archivo (66-70), élite medido 27-oct: ×3,5/×2 = wipe en P2 a nivel 70 (el aullido sumó un élite más); ×3/×1,8 da
	-- packs de 22-94 s con el tanque a 73-93 /s (picos de 200 en 5 s, ~12 % de su vida por segundo) y sin caídas.
	archivo = { vida = 1.0, danio = 1.0, elite = { vida = 3.0, danio = 1.8 }, jefes = {} },
}

-- Élite: { vida, danio } final de los monstruos de pack. Por dungeon: DB.CONFIG[id].elite = { vida = …, danio = … }.
-- El general es el del Archivo (medido, el más prudente de los de base ×1): lo usan, SIN MEDIR, la Abadía, el Bastión, la
-- Fundición, el Santuario, la Batería, el Palacio y la Cámara. Tabla de mediciones: vault OT-MMO/dungeons/balance.md.
DB.ELITE = { vida = 3.0, danio = 1.8 }

local danio = {} -- [id del monstruo] = multiplicador de daño (después de la armadura)
local danioElite = {} -- [id del monstruo] = multiplicador de daño de un élite (antes de la armadura)

local function factores(dungeon, nombre)
	local c = DB.CONFIG[dungeon]
	if not c then
		return 1, 1
	end
	local j = c.jefes and c.jefes[nombre]
	return (j and j.vida) or c.vida or 1, (j and j.danio) or c.danio or 1
end

--- Multiplicadores { vida, danio } de un élite de `dungeon`.
function DB.elite(dungeon)
	local c = DB.CONFIG[dungeon]
	local e = c and c.elite or DB.ELITE
	return e.vida or DB.ELITE.vida, e.danio or DB.ELITE.danio
end

--- Escala un monstruo recién creado en la copia de `dungeon` («fortaleza», «gorruk», «cripta», «abadia»…).
--- opciones.elite = true (monstruo de pack) con opciones.inst = la copia: élite (ver arriba).
function DB.aplicar(m, dungeon, opciones)
	if not m then
		return m
	end
	local elite = opciones and opciones.elite
	local v, d
	if elite then
		v, d = DB.elite(dungeon)
	else
		v, d = factores(dungeon, m:getName())
	end
	if v ~= 1 then
		local max = math.max(1, math.floor(m:getMaxHealth() * v + 0.5))
		m:setMaxHealth(max)
		m:addHealth(max - m:getHealth())
	end
	if elite then
		danioElite[m:getId()] = d
		m:registerEvent("DungeonBalanceMuerte")
		if DungeonElite and DungeonElite.registrar then -- dungeon_elite.lua: nombre, habilidad y marca del cliente
			DungeonElite.registrar(m, dungeon, opciones.inst)
		end
	elseif d ~= 1 then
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
	return m and (danio[m:getId()] or danioElite[m:getId()]) or 1
end

--- Multiplicador de daño de un élite (o nil): lo sube la furia de dungeon_elite.lua.
function DB.danioElite(m, nuevo)
	if not m then
		return nil
	end
	if nuevo and danioElite[m:getId()] then
		danioElite[m:getId()] = nuevo
	end
	return danioElite[m:getId()]
end

local function delJugador(c)
	if not c then
		return false
	end
	if c:isPlayer() then
		return true
	end
	local amo = c:getMaster()
	return amo ~= nil and amo:isPlayer()
end

-- Élites: golpes y habilidades contra jugadores (o sus invocaciones) se escalan antes de la armadura.
local eliteGolpe = EventCallback("DungeonEliteDanio")
function eliteGolpe.creatureOnCombat(caster, target, damage)
	if not (caster and target and damage) or not caster:isMonster() then
		return
	end
	local f = danioElite[caster:getId()]
	if not f or f == 1 or not delJugador(target) then
		return
	end
	for _, e in ipairs({ damage.primary, damage.secondary }) do
		if e and e.type ~= COMBAT_HEALING and tonumber(e.value) and e.value < 0 then
			e.value = math.floor(e.value * f + 0.5)
		end
	end
end
eliteGolpe:register()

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
	danioElite[creature:getId()] = nil
	return true
end
muerte:register()
