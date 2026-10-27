-- Razas jugables (25-oct, fase de pruebas): Humano (por defecto), Orco, Elfo y Enano. Diseño y decisiones: vault
-- OT-MMO/diseno/razas-jugables.md. Cualquier raza con cualquier clase. La raza va en `players.race` (migración
-- server/sql/20261025_players_race.sql); la elige la creación de personaje (server/cuentas/cuentas.py) y NO se cambia
-- en el juego.
--
-- Cada raza: 1 habilidad activa (botón en la barra, como las de clase; cliente: gamelib/spells.lua «raza = …») y
-- 2 pasivas pequeñas: 5 % menos daño de UN elemento y +10 % de experiencia en UN oficio. Sin daño, vida ni XP de
-- combate permanentes: las activas tienen la misma espera (2 min) y un efecto corto de peso parecido.
--
-- ⚠ ARTE: los atuendos de Orco/Elfo/Enano son criaturas de CipSoft (Tibia). Solo para las pruebas en el repo privado:
--   hay que cambiarlos por arte propio antes del lanzamiento público (licencia).
-- La tabla de atuendos está también en server/cuentas/cuentas.py (RAZAS) y en
-- client/otclient/modules/client_entergame/crearPersonaje.lua (RAZAS): mantener las tres iguales. El Humano usa los de
-- clase (server/scripts/apariencias.lua). Los de raza están en server/xml/outfits.xml (unlocked="no").

Razas = Razas or {}

-- CONFIGURACIÓN: todos los valores de las razas están aquí ---------------------------------------------------------
Razas.ESPERA = 120 -- s, la de las cuatro activas
Razas.DATOS = {
	humano = {
		nombre = "Humano",
		atuendos = nil, -- los de clase (apariencias.lua)
		resiste = { tipo = COMBAT_DEATHDAMAGE, f = 0.05 }, -- Temple de Vigilia: 5 % menos daño de muerte
		oficio = { prof = "sastreria", nombre = "Sastrería", f = 0.10 }, -- Gente del puerto: +10 % de XP de Sastrería
		activa = { nombre = "Voluntad de Vigilia", palabras = "voluntad de vigilia", id = 340 },
	},
	orco = {
		nombre = "Orco",
		atuendos = { 5, 7, 50, 8, 59, 2 }, -- Orco, Guerrero, Lancero, Berserker, Caudillo, Jefe de guerra (no se tiñen)
		resiste = { tipo = COMBAT_FIREDAMAGE, f = 0.05 }, -- Sangre de forja: 5 % menos daño de fuego
		oficio = { prof = "carpinteria", nombre = "Carpintería", f = 0.10 }, -- Puntales de mina: +10 % de XP de Carpintería
		activa = { nombre = "Furia de Hondahierro", palabras = "furia de hondahierro", id = 341,
			mult = 1.10, ms = 10000 }, -- +10 % de daño a monstruos durante 10 s
	},
	elfo = {
		nombre = "Elfo",
		atuendos = { 159, 62, 63, 64 }, -- Elfo de la Raíz (se tiñe), Elfo, Arcanista, Explorador
		resiste = { tipo = COMBAT_ENERGYDAMAGE, f = 0.05 }, -- Savia de tormenta: 5 % menos daño de energía
		oficio = { prof = "alquimia", nombre = "Alquimia", f = 0.10 }, -- Herbolaria antigua: +10 % de XP de Alquimia
		activa = { nombre = "Don de la Raiz", palabras = "don de la raiz", id = 343,
			cura = 0.03, golpes = 5 }, -- cura el 3 % de la vida máxima cada segundo, 5 s (15 %)
	},
	enano = {
		nombre = "Enano",
		atuendos = { 160, 69, 70, 71, 66 }, -- Enano minero (se tiñe), Enano, Guardia, Soldado, Geomante
		resiste = { tipo = COMBAT_EARTHDAMAGE, f = 0.05 }, -- Piel de roca: 5 % menos daño de tierra (veneno)
		oficio = { prof = "herreria", nombre = "Herrería", f = 0.10 }, -- Fragua de las Tierras Altas: +10 % de XP de Herrería
		activa = { nombre = "Forma de Piedra", palabras = "forma de piedra", id = 342,
			f = 0.10, ms = 8000 }, -- 10 % menos daño recibido 8 s y quita veneno, fuego y sangrado
	},
}
-- La activa se pone sola una vez en la barra (storage = ya puesta).
local STORAGE_BARRA = 47190
-- Fin de la configuración -------------------------------------------------------------------------------------------

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local raza = {} -- [guid] = id
local hayColumna = nil

-- Raza del jugador ("humano" si no hay columna todavía, si el valor no existe o para personajes antiguos).
function Razas.de(player)
	local guid = player:getGuid()
	if raza[guid] then
		return raza[guid]
	end
	if hayColumna == nil then
		local q = db.storeQuery("SELECT COUNT(*) AS `n` FROM `information_schema`.`COLUMNS` WHERE `TABLE_SCHEMA` = DATABASE()"
			.. " AND `TABLE_NAME` = 'players' AND `COLUMN_NAME` = 'race'")
		hayColumna = q and Result.getNumber(q, "n") > 0 or false
		if q then
			Result.free(q)
		end
		if not hayColumna then
			logger.warn("[Razas] falta la columna players.race (server/sql/20261025_players_race.sql): todos son humanos")
		end
	end
	local r = "humano"
	if hayColumna then
		local q = db.storeQuery(("SELECT `race` FROM `players` WHERE `id` = %d"):format(guid))
		if q then
			r = Result.getString(q, "race")
			Result.free(q)
		end
	end
	if not Razas.DATOS[r] then
		r = "humano"
	end
	raza[guid] = r
	return r
end

function Razas.datos(player)
	return Razas.DATOS[Razas.de(player)]
end

-- Atuendos propios de la raza (nil para el Humano: usa los de clase).
function Razas.atuendos(player)
	return Razas.datos(player).atuendos
end

-- XP de oficio con el bono racial (crafteo.lua). Lo que no llega a entero se tira al azar: 5 XP con +10 % = 5,5.
function Razas.xpOficio(player, prof, xp)
	local o = Razas.datos(player).oficio
	if not o or o.prof ~= prof then
		return xp
	end
	local v = xp * (1 + o.f)
	local base = math.floor(v)
	return base + ((math.random() < v - base) and 1 or 0)
end

-- Activas ------------------------------------------------------------------------------------------------------------
local piedra = {} -- [playerId] = hasta (Forma de Piedra)

local function cancelar(player, texto)
	player:sendCancelMessage(cp(texto))
	player:getPosition():sendMagicEffect(CONST_ME_POFF)
	return false
end

local EFECTO = {
	humano = function(p)
		p:removeCondition(CONDITION_PARALYZE)
		if CONDITION_ROOTED then
			p:removeCondition(CONDITION_ROOTED)
		end
		p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		return true
	end,
	orco = function(p, a)
		Magia.bono(p, "raza_furia", a.ms, a.mult) -- clases/magia.lua; lo aplica Talentos.alGolpear (solo a monstruos)
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end,
	elfo = function(p, a)
		local pid = p:getId()
		Magia.repetir(a.golpes, 1000, function()
			local yo = Player(pid)
			if not yo or yo:getHealth() <= 0 then
				return false
			end
			yo:addHealth(math.max(1, math.floor(yo:getMaxHealth() * a.cura)))
			yo:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end, true)
		return true
	end,
	enano = function(p, a)
		piedra[p:getId()] = systemTime() + a.ms
		for _, c in ipairs({ CONDITION_POISON, CONDITION_FIRE, CONDITION_BLEEDING }) do
			p:removeCondition(c)
		end
		p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		return true
	end,
}

for id, d in pairs(Razas.DATOS) do
	local a = d.activa
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not creature:isPlayer() then
			return false
		end
		if Razas.de(creature) ~= id then
			return cancelar(creature, "Esa habilidad es de otra raza.")
		end
		if not Lanzamiento.permitir(creature) then
			return false
		end
		return EFECTO[id](creature, a)
	end
	spell:name(a.nombre)
	spell:words(a.palabras)
	spell:group("support")
	spell:id(a.id)
	spell:cooldown(Razas.ESPERA * 1000)
	spell:groupCooldown(0) -- como en WoW: la racial no gasta el tiempo global
	spell:level(1)
	spell:mana(0)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:vocation("hechicero;true", "druida;true", "cazador;true", "guardian;true", "brujo;true", "bardo;true", "gunslinger;true")
	spell:register()
end

-- Pasivas de daño y Forma de Piedra -----------------------------------------------------------------------------------
local defensa = CreatureEvent("RazasDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo == COMBAT_HEALING or not creature:isPlayer() then
		return primary, ptipo, secondary, stipo
	end
	local d = Razas.datos(creature)
	local function factor(tipo)
		local f = 1
		if d.resiste and d.resiste.tipo == tipo then
			f = f - d.resiste.f
		end
		local h = piedra[creature:getId()]
		if h then
			if systemTime() < h then
				f = f * (1 - Razas.DATOS.enano.activa.f)
			else
				piedra[creature:getId()] = nil
			end
		end
		return f
	end
	-- el daño llega en negativo (talentos/efectos.lua); se redondea hacia cero
	local f1, f2 = factor(ptipo), factor(stipo)
	if f1 ~= 1 then
		primary = -math.floor(-primary * f1)
	end
	if f2 ~= 1 and secondary ~= 0 then
		secondary = -math.floor(-secondary * f2)
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

-- Atuendos: un Orco/Elfo/Enano solo viste los de su raza; el Humano no puede vestir los de raza. ------------------
local esDeRaza = {}
for _, d in pairs(Razas.DATOS) do
	for _, lt in ipairs(d.atuendos or {}) do
		esDeRaza[lt] = true
	end
end

function Razas.puedeVestir(player, lookType)
	local propios = Razas.atuendos(player)
	if not propios then
		return not esDeRaza[lookType]
	end
	return table.contains(propios, lookType) or not player:hasOutfit(lookType) -- lo que no es atuendo de jugador (ilusiones)
end

local vestir = EventCallback("RazasAtuendo")
function vestir.creatureOnChangeOutfit(creature, outfit)
	if not creature or not creature:isPlayer() or not outfit or not outfit.lookType or outfit.lookType == 0 then
		return true
	end
	if Razas.puedeVestir(creature, outfit.lookType) then
		return true
	end
	creature:sendCancelMessage(cp("Ese atuendo no es de tu raza."))
	return false
end
vestir:register()

local entrar = CreatureEvent("RazasLogin")
function entrar.onLogin(player)
	player:registerEvent("RazasDefensa")
	local id = Razas.de(player)
	local d = Razas.DATOS[id]
	if d.atuendos then
		for _, lt in ipairs(d.atuendos) do
			player:addOutfit(lt)
		end
		local o = player:getOutfit()
		if not table.contains(d.atuendos, o.lookType) then -- personaje con un atuendo humano guardado
			o.lookType = d.atuendos[1]
			player:setOutfit(o)
		end
	end
	-- el cliente sabe la raza (libro de hechizos) y, la primera vez, pone la activa en la barra (game_talentos, 115)
	player:sendExtendedOpcode(115, "Z|" .. id)
	if player:getStorageValue(STORAGE_BARRA) ~= 1 then
		player:setStorageValue(STORAGE_BARRA, 1)
		local pid = player:getId()
		addEvent(function()
			local p = Player(pid)
			if p then
				p:sendExtendedOpcode(115, "B|" .. d.activa.palabras)
			end
		end, 3000)
	end
	return true
end
entrar:register()

local salir = CreatureEvent("RazasLogout")
function salir.onLogout(player)
	raza[player:getGuid()] = nil
	piedra[player:getId()] = nil
	return true
end
salir:register()

-- !raza: tu raza y sus habilidades.
local cmd = TalkAction("!raza")
function cmd.onSay(player)
	local d = Razas.datos(player)
	local nombres = { [COMBAT_DEATHDAMAGE] = "muerte", [COMBAT_FIREDAMAGE] = "fuego", [COMBAT_ENERGYDAMAGE] = "energía",
		[COMBAT_EARTHDAMAGE] = "tierra", [COMBAT_ICEDAMAGE] = "hielo", [COMBAT_PHYSICALDAMAGE] = "físico" }
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Raza: %s. Activa: %s (cada %d s). Pasivas: %d %% menos daño de %s; +%d %% de experiencia de %s.")
		:format(d.nombre, d.activa.nombre, Razas.ESPERA, math.floor(d.resiste.f * 100 + 0.5), nombres[d.resiste.tipo] or "?",
			math.floor(d.oficio.f * 100 + 0.5), d.oficio.nombre)))
	return false
end
cmd:groupType("normal")
cmd:register()
