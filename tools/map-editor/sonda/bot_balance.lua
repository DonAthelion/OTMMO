-- BOTS de balance para el Canary AISLADO (tools/map-editor/balance.sh). NUNCA va al servidor real.
-- Cuatro personajes «Qa …» (Guardián, Druida, Cazador, Hechicero) recorren una dungeon solos: el tanque guía y
-- provoca, el sanador cura al más herido y cuida el maná, el daño sigue su rotación; todos se salen de las zonas
-- que el script pinta (Avisos, opcode 106) con un retardo de reacción humano. Los hechizos se lanzan con su propio
-- onCastSpell (capturado por sonda/bot_cabecera.lua); maná, esperas y espera global los lleva el bot.
-- Mide por paso: tiempo de pelea, daño recibido por el tanque, curación, maná del sanador, caídas; y el total.
--   !bot equipar N       equipo de misiones/botín del tramo del nivel N (lo llama el escenario por cada Qa)
--   !bot iniciar DUNGEON  mete a los Qa en la dungeon y la recorre (fortaleza | gorruk | cripta | abadia | archivo)
--   !bot parar

Bot = Bot or {}
local B = Bot

local function log(fmt, ...)
	logger.info("[BOT] " .. fmt, ...)
end
local function ahora()
	return systemTime()
end

local TICK = 200
local REACCION = 700 -- ms que tarda un jugador en ver una zona y empezar a moverse
local GCD = 1000

-- ── Equipo por tramo (misiones de clase y botín de la dungeon anterior; calidad normal) ───────────────────────────
-- Tramos: T8 misión de nivel 8 (datos.lua) · T12 + botín de la Fortaleza · T13/T17 misiones de Tierras Altas y Gorruk ·
-- T24/T28 misiones del Cenagal.
local KITS = {
	[4] = {
		{ 8, { 3316, 3359, 3351 } },
		{ 12, { 3316, 3359, 3351, 3409, 3372 } },
		{ 13, { 3316, 3409, 3396, 3377, 3398 } },
		{ 17, { 3323, 7460, 7462, 3357, 3371 } },
		{ 24, { 7449, 7460, 3390, 3370, 3557 } },
		{ 28, { 7387, 7460, 3368, 21166, 3364 } },
	},
	[2] = {
		{ 8, { 3070, 7991, 7992 } },
		{ 12, { 3070, 7991, 7992, 3401 } },
		{ 13, { 3070, 7458, 8042, 19366 } },
		{ 17, { 3069, 829, 8043, 823 } },
		{ 24, { 3065, 830, 8064, 823 } },
		{ 28, { 3065, 828, 3567, 823 } },
	},
	[1] = {
		{ 8, { 3075, 7991, 7992 } },
		{ 12, { 3075, 7991, 7992, 3401 } },
		{ 13, { 3075, 7458, 8042, 19366 } },
		{ 17, { 3072, 829, 8043, 823 } },
		{ 24, { 3073, 830, 8064, 823 } },
		{ 28, { 3073, 828, 3567, 823 } },
	},
	[3] = {
		{ 8, { 7438, 3571, 3575 } },
		{ 12, { 7438, 3571, 3575, 8095 } },
		{ 13, { 7438, 3376, 3402, 3362 } },
		{ 17, { 7438, 22129, 7463, 7464, 7457 } },
		{ 24, { 9378, 10385, 8044, 32097, 7457 } },
		{ 28, { 19362, 5917, 8063, 32097, 7457 } },
	},
}

local SLOTP = { -- bit de ItemType:getSlotPosition() -> ranura
	{ 1, CONST_SLOT_HEAD }, { 2, CONST_SLOT_NECKLACE }, { 8, CONST_SLOT_ARMOR }, { 64, CONST_SLOT_LEGS },
	{ 128, CONST_SLOT_FEET }, { 256, CONST_SLOT_RING },
}

-- Por encima del nivel 28 (Archivo, Cámara…): el mejor objeto de cada ranura de equipo/semilla.lua (EquipoSemilla) que
-- su clase puede llevar con nivel ≤ N (lo que traería quien llega a ese nivel con misiones y crafteo del tramo).
local TELA = { [1] = "tela", [2] = "tela", [3] = "cuero", [4] = "placas" }
local function kitSemilla(voc, nivel)
	local mejor = {}
	local function puede(f)
		local cl = f[5]
		return cl == "" or (("," .. cl .. ","):find("," .. voc .. ",", 1, true) ~= nil)
	end
	for _, f in ipairs(EquipoSemilla or {}) do
		local ranura, tipo, nv = f[3], f[4], f[6]
		local clave = ranura
		if ranura == "mano" then
			clave = tipo == "arma" and "arma" or ((tipo == "escudo" or tipo == "libro") and "mano2" or nil)
			if clave == "mano2" and not ((voc == 4 and tipo == "escudo") or ((voc == 1 or voc == 2) and tipo == "libro")) then clave = nil end
		elseif ranura == "municion" then
			clave = nil
		elseif tipo ~= "accesorio" and tipo ~= "" and TELA[voc] ~= tipo then
			clave = nil
		end
		if clave and nv <= nivel and puede(f) then
			local valor = nv * 1000 + f[17] + f[18] + f[19] + f[11]
			if not mejor[clave] or valor > mejor[clave][2] then
				mejor[clave] = { f[1], valor }
			end
		end
	end
	local l = {}
	for _, v in pairs(mejor) do l[#l + 1] = v[1] end
	return l
end

local function equipar(p, nivel)
	local voc = p:getVocation():getBaseId()
	local kit
	for _, k in ipairs(KITS[voc] or {}) do
		if nivel >= k[1] then
			kit = k[2]
		end
	end
	if nivel > 30 then
		kit = kitSemilla(voc, nivel)
	end
	local puestos = {}
	for _, id in ipairs(kit or {}) do
		local t = ItemType(id)
		local slot
		if t:getWeaponType() == WEAPON_SHIELD then
			slot = CONST_SLOT_RIGHT
		elseif t:getWeaponType() ~= WEAPON_NONE and t:getWeaponType() ~= WEAPON_AMMO then
			slot = CONST_SLOT_LEFT
		else
			local sp = t:getSlotPosition()
			for _, s in ipairs(SLOTP) do
				if bit.band(sp, s[1]) ~= 0 then
					slot = s[2]
				end
			end
		end
		if slot then
			local viejo = p:getSlotItem(slot)
			if viejo then
				viejo:remove()
			end
			local it = p:addItem(id, 1, false, 1, slot)
			if it and Equipo and Equipo.ajustarPieza then
				Equipo.ajustarPieza(it)
			end
			puestos[#puestos + 1] = id .. "@" .. slot .. (p:getSlotItem(slot) and p:getSlotItem(slot):getId() == id and "" or "!")
		end
	end
	if voc == 3 then
		local a = p:getSlotItem(CONST_SLOT_AMMO)
		if a then a:remove() end
		p:addItem(3447, 100, false, 1, CONST_SLOT_AMMO)
		p:addItem(3447, 100) -- de repuesto
	end
	for _, id in ipairs({ 266, 268 }) do -- pociones (la espera compartida la emula el bot)
		p:addItem(id, 5)
	end
	log("{} equipo nivel {}: {}", p:getName(), nivel, table.concat(puestos, " "))
end

-- ── Rutas (coordenadas de la plantilla de cada dungeon) ─────────────────────────────────────────────────────────
-- ir = punto de la plantilla (nombre de P o {x,y,z}); tp = cambio de piso (escalera, trampilla: se teletransporta y
-- se suma el tiempo estimado); pack = nombre del pack que debe quedar muerto; jefe = nombre del monstruo.
local RUTAS = {}
RUTAS.fortaleza = function()
	local P = FortalezaPlano.P
	return {
		{ ir = P.P1, pack = "P1", nombre = "P1 bandidos" },
		{ ir = P.P2, pack = "P2", nombre = "P2 perro y veteranos" },
		{ ir = { x = 30, y = 21, z = 7 }, junto = FortalezaPlano.arenas.garra, nombre = "entrar al patio" },
		{ ir = P.garra, jefe = "Sargento Garra", nombre = "JEFE Sargento Garra" },
		{ ir = P.trampilla, nombre = "a la trampilla" },
		{ tp = P.escalaSotano, nombre = "baja al sótano" },
		{ ir = P.P3, pack = "P3", nombre = "P3 galería" },
		{ ir = P.P4, pack = "P4", nombre = "P4 galería" },
		{ ir = P.agujero, nombre = "al foso" },
		{ tp = P.llegadaFoso, nombre = "baja al foso" },
		{ ir = P.domador, jefe = "Domador de Perros", nombre = "JEFE Domador" },
		{ ir = P.escalaFoso, nombre = "a la escala" },
		{ tp = P.llegadaTunel, nombre = "sube al túnel" },
		{ ir = P.rampaTorre, nombre = "a la torre" },
		{ tp = P.llegadaTorre, nombre = "sube a la torre" },
		{ ir = P.P5, pack = "P5", nombre = "P5 torre" },
		{ ir = P.escaleraTorre, nombre = "a la escalera" },
		{ tp = P.llegadaAdarve, nombre = "sube al adarve" },
		{ ir = P.P6, pack = "P6", nombre = "P6 adarve" },
		{ ir = { x = 42, y = 20, z = 6 }, junto = FortalezaPlano.arenas.varg, nombre = "entrar al salón" },
		{ ir = P.varg, jefe = "Varg el Tuerto", nombre = "JEFE Varg" },
	}
end

RUTAS.abadia = function()
	local A = AbadiaPlano
	local P = A.P
	return {
		{ ir = P.bajada7, nombre = "a la bajada" },
		{ tp = P.llegada8, nombre = "baja al claustro" },
		{ ir = P.P1, pack = "P1", nombre = "P1 claustro" },
		{ ir = P.P2, pack = "P2", nombre = "P2 claustro" },
		{ ir = { x = 27, y = 20, z = 8 }, junto = A.arenas.sacristan, nombre = "ante el Sacristán" },
		{ ir = P.sacristan, jefe = "El Sacristan", nombre = "JEFE Sacristán" },
		{ ir = P.P3, pack = "P3", nombre = "P3 sacristía" },
		{ ir = P.bajada8, nombre = "a la cripta" },
		{ tp = P.llegada9, nombre = "baja a la nave" },
		{ ir = P.P4, pack = "P4", nombre = "P4 nave" },
		{ ir = P.P5, pack = "P5", nombre = "P5 nave" },
		{ ir = { x = 35, y = 27, z = 9 }, junto = A.arenas.campanero, nombre = "entrar al crucero" },
		{ ir = P.campanero, jefe = "El Campanero", nombre = "JEFE Campanero" },
		{ ir = { x = 41, y = 13, z = 9 }, junto = A.arenas.madre, nombre = "entrar a la sala" },
		{ ir = P.madre, jefe = "Madre Sorda", nombre = "JEFE Madre" },
	}
end

-- Gorruk y la Cripta son dungeons v1 (sin Dungeon.definir): copia en el mapa, un piso, sin hogueras. Coordenadas
-- relativas a la esquina de la copia (las de P en gorruk.lua / cripta.lua); z = la de la copia.
RUTAS.gorruk = function()
	local function r(x, y) return { x = x, y = y } end
	return {
		{ ir = r(10, 15), limpiar = 9, nombre = "Galería: berserkers y chamán" },
		{ ir = r(21, 15), junto = { x0 = 18, y0 = 1, x1 = 33, y1 = 28 }, nombre = "entrar al pozo" },
		{ ir = r(27, 15), jefe = "Rompehielo", nombre = "JEFE Rompehielo" },
		{ ir = r(37, 15), junto = { x0 = 35, y0 = 1, x1 = 50, y1 = 28 }, nombre = "entrar al salón" },
		{ ir = r(46, 15), jefe = "Gorruk Rompehielos", nombre = "JEFE Gorruk" },
	}
end
-- Cripta v2 (instanciada desde el 27-oct): tres pisos.
RUTAS.cripta = function()
	local C = CriptaPlano
	local P = C.P
	return {
		{ ir = P.P1, pack = "P1", nombre = "P1 galería" },
		{ ir = P.P2, pack = "P2", nombre = "P2 capilla" },
		{ ir = { x = 41, y = 27, z = 8 }, nombre = "entrar a la guardia" },
		{ ir = P.capitan, jefe = "Capitan Osario", nombre = "JEFE Capitán Osario" },
		{ ir = P.agujero, nombre = "al suelo roto" },
		{ tp = P.llegadaOsario, nombre = "baja al osario" },
		{ ir = P.P3, pack = "P3", nombre = "P3 osario" },
		{ ir = P.P4, pack = "P4", nombre = "P4 osario" },
		{ ir = P.campeon, jefe = "Campeon Caido", nombre = "JEFE Campeón Caído" },
		{ ir = P.escaleraArriba, nombre = "a la escalinata" },
		{ tp = P.llegadaCamara, nombre = "baja a la cámara" },
		{ ir = P.P5, pack = "P5", nombre = "P5 cámara" },
		{ ir = P.P6, pack = "P6", nombre = "P6 cámara" },
		{ ir = P.rey, jefe = "Rey Hueco", nombre = "JEFE Rey Hueco" },
	}
end
-- Archivo (66-70): solo el trash con bots; los jefes (pedestales, platos, lámparas: mecánicas que el bot no sabe) se
-- matan al llegar («matar») para abrir el paso. Mide packs, no jefes.
RUTAS.archivo = function()
	local P = ArchivoPlano.P
	return {
		{ ir = P.P1, pack = "P1", nombre = "P1 estantes" },
		{ ir = P.P2, pack = "P2", nombre = "P2 estantes" },
		{ ir = { x = 9, y = 16, z = 7 }, matar = "Hifa la Archivera", centro = P.hifa, nombre = "(Hifa: se mata)" },
		{ ir = P.bajada7, nombre = "a la bajada" },
		{ tp = P.llegada8, nombre = "baja al pesaje" },
		{ ir = P.P3, pack = "P3", nombre = "P3 pesaje" },
		{ ir = P.P4, pack = "P4", nombre = "P4 pesaje" },
		{ ir = { x = 47, y = 30, z = 8 }, matar = "El Fiel de la Balanza", centro = P.fiel, nombre = "(Fiel: se mata)" },
		{ ir = P.agujero8, nombre = "al agujero" },
		{ tp = P.llegada9, nombre = "baja a la tasación" },
		{ ir = P.P5, pack = "P5", nombre = "P5 tasación" },
		{ ir = P.P6, pack = "P6", nombre = "P6 tasación" },
		{ ir = { x = 15, y = 5, z = 9 }, matar = "El Tasador", centro = P.tasador, nombre = "(Tasador: se mata)" },
	}
end
local ENTRADA_V1 = { gorruk = { x = 3, y = 15 }, cripta = { x = 3, y = 11 } }

local function adaptador(tq, e)
	local p = tq:getPosition()
	local o = Position(p.x - e.x, p.y - e.y, p.z)
	local A = { copia = { origen = o }, def = { lado = 76, llegada = { x = e.x, y = e.y, z = p.z } } }
	function A:pos(r)
		return Position(o.x + (r.x or r[1]), o.y + (r.y or r[2]), r.z or r[3] or o.z)
	end
	function A:rel(q)
		return q.x - o.x, q.y - o.y, q.z
	end
	return A
end

-- ── Hechizos ────────────────────────────────────────────────────────────────────────────────────────────────────
local cdTrago = {} -- [pid] = ms de la próxima poción (espera compartida 60 s en combate)

local function sabe(p, w)
	local s = BOT_HECHIZOS and BOT_HECHIZOS[w]
	return s and p:getLevel() >= s.nivel and s or nil
end

local gcd = {}
local function listo(p, w)
	local s = sabe(p, w)
	if not s or p:getMana() < s.mana then
		return false
	end
	if (gcd[p:getId()] or 0) > ahora() then
		return false
	end
	if s.id > 0 and p:hasCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, s.id) then
		return false
	end
	return s
end

local function cargando(p)
	return Lanzamiento and Lanzamiento.cargando and Lanzamiento.cargando(p)
end

local function lanzar(p, w, objetivo)
	local s = listo(p, w)
	if not s or cargando(p) then
		return false
	end
	local v
	if objetivo then
		local a, b = p:getPosition(), objetivo:getPosition()
		if a.z ~= b.z or a:getDistance(b) > (s.rango > 0 and s.rango or 7) or not a:isSightClear(b) then
			return false
		end
		if objetivo:isMonster() then
			p:setTarget(objetivo)
		end
		v = s.objetivo and Variant(objetivo:getId()) or Variant(p:getPosition())
		if not s.objetivo and objetivo:isPlayer() then
			v = Variant(objetivo:getName())
		end
	else
		v = Variant(p:getPosition())
	end
	local ok, r = pcall(s.fn, p, v)
	if not ok then
		log("{} error en {}: {}", p:getName(), w, tostring(r))
		return false
	end
	if r == false then
		return false
	end
	p:addMana(-s.mana)
	gcd[p:getId()] = ahora() + GCD
	if s.id > 0 and s.espera > 0 and not p:hasCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, s.id) then
		local c = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, s.id)
		c:setParameter(CONDITION_PARAM_SUBID, s.id)
		c:setParameter(CONDITION_PARAM_TICKS, s.espera)
		p:addCondition(c)
	end
	B.run.lanzados[w] = (B.run.lanzados[w] or 0) + 1
	return true
end

local function enCombate(p)
	return Hogar and Hogar.enCombate and Hogar.enCombate(p) or p:isPzLocked()
end

local function trago(p, tipo)
	if (cdTrago[p:getId()] or 0) > ahora() then
		return false
	end
	if tipo == "vida" then
		local pct = p:getLevel() >= 10 and 25 or 15
		p:addHealth(math.floor(p:getMaxHealth() * pct / 100 * 0.95))
	else
		p:addMana(math.floor(p:getMaxMana() * 20 / 100 * 0.95))
	end
	cdTrago[p:getId()] = ahora() + (enCombate(p) and 60000 or 10000)
	B.run.pociones = B.run.pociones + 1
	return true
end

-- ── Avisos del script (lo que ve el jugador) ────────────────────────────────────────────────────────────────────
local zonas = {} -- [id] = { tipo, fin, visto, z, casillas = { ["x,y"] = true }, sigue, radio }
local avisos = {} -- [id] = { tipo, fin, visto }
do
	local op = Player.sendExtendedOpcode
	function Player.sendExtendedOpcode(self, opcode, buffer, ...)
		if opcode == 106 and B.run and B.run.activo then
			local s = tostring(buffer)
			local t = {}
			for parte in (s .. "|"):gmatch("([^|]*)|") do
				t[#t + 1] = parte
			end
			local id = tonumber(t[2])
			if t[1] == "Z" and id and not zonas[id] then
				local z = { tipo = t[3], fin = ahora() + (tonumber(t[4]) or 0), visto = ahora() + REACCION }
				if t[5] and t[5]:sub(1, 1) == "@" then
					z.sigue, z.radio = tonumber(t[5]:sub(2)), tonumber(t[6]) or 1
				else
					z.z, z.casillas = tonumber(t[5]), {}
					for xy in (t[6] or ""):gmatch("[^;]+") do
						z.casillas[xy] = true
					end
				end
				zonas[id] = z
			elseif t[1] == "A" and id and not avisos[id] then
				avisos[id] = { tipo = t[3], hab = t[4], fin = ahora() + (tonumber(t[5]) or 0), visto = ahora() + REACCION }
				B.run.avisosVistos[t[4] or "?"] = (B.run.avisosVistos[t[4] or "?"] or 0) + 1
			elseif t[1] == "C" and id then
				zonas[id], avisos[id] = nil, nil
			end
		end
		return op(self, opcode, buffer, ...)
	end
end

local function purgarAvisos()
	local t = ahora()
	for id, z in pairs(zonas) do
		if t > z.fin + 300 then zonas[id] = nil end
	end
	for id, a in pairs(avisos) do
		if t > a.fin + 300 then avisos[id] = nil end
	end
end

local PELIGROSAS = { PELIGRO = true, MUEVETE = true, SEPARENSE = true, DEFIENDETE = false, INTERRUMPE = false, AGRUPENSE = false }

-- ¿Pisar (x, y, z) es peligroso para p? (zonas ya vistas)
local function peligro(p, pos)
	local t = ahora()
	local hay = false
	for _, z in pairs(zonas) do
		if t >= z.visto and t <= z.fin and PELIGROSAS[z.tipo] then
			if z.casillas then
				if z.z == pos.z and z.casillas[pos.x .. "," .. pos.y] then
					hay = true
				end
			elseif z.sigue then
				local c = Creature(z.sigue)
				if c and c:getId() ~= p:getId() then
					local cp = c:getPosition()
					if cp.z == pos.z and math.max(math.abs(cp.x - pos.x), math.abs(cp.y - pos.y)) <= z.radio then
						hay = true
					end
				end
			end
		end
	end
	return hay
end

local function seguras()
	local t, l = ahora(), {}
	for _, z in pairs(zonas) do
		if z.tipo == "SEGURO" and t >= z.visto and t <= z.fin and z.casillas then
			l[#l + 1] = z
		end
	end
	return l
end

local function avisoActivo(tipo)
	local t = ahora()
	for _, a in pairs(avisos) do
		if a.tipo == tipo and t >= a.visto and t <= a.fin then
			return a
		end
	end
end

-- ── Movimiento ──────────────────────────────────────────────────────────────────────────────────────────────────
local proxPaso = {}
local DIRS = { [DIRECTION_NORTH] = { 0, -1 }, [DIRECTION_EAST] = { 1, 0 }, [DIRECTION_SOUTH] = { 0, 1 }, [DIRECTION_WEST] = { -1, 0 },
	[DIRECTION_NORTHEAST] = { 1, -1 }, [DIRECTION_SOUTHEAST] = { 1, 1 }, [DIRECTION_SOUTHWEST] = { -1, 1 }, [DIRECTION_NORTHWEST] = { -1, -1 } }

local function msPaso(p, diagonal)
	local t = Tile(p:getPosition())
	local suelo = t and t:getGround()
	local gs = suelo and ItemType(suelo:getId()):getSpeed() or 150
	if not gs or gs <= 0 then gs = 150 end
	local sp = p:getSpeed()
	local calc = math.max(1, math.floor(857.36 * math.log(sp + 261.29) - 4795.01 + 0.5))
	local d = math.ceil(math.floor(1000 * gs / calc) / 50) * 50
	return diagonal and d * 3 or d
end

local function libre(pos)
	local t = Tile(pos)
	if not (t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_FLOORCHANGE)
		and not t:hasProperty(CONST_PROP_BLOCKPATH)) then
		return false
	end
	-- el lobo del cazador (invocación de un jugador) no tapa el paso: se le adelanta como en el cliente
	for _, c in ipairs(t:getCreatures() or {}) do
		local m = c:getMaster()
		if not (m and m:isPlayer()) then
			return false
		end
	end
	return true
end

-- Navegación: campo de distancias (BFS en 4 direcciones, como anda un jugador) desde el destino por las casillas
-- pisables de la copia; se cachea (paredes y barreras 4 s, campo 1 s). Las criaturas no cuentan en el campo: si la
-- casilla siguiente está ocupada se prueba otra que también acerque.
local pisableCache, pisableT = {}, 0
local function clave(x, y, z)
	return (z * 70000 + y) * 70000 + x
end
local function pisable(x, y, z)
	local k = clave(x, y, z)
	local v = pisableCache[k]
	if v == nil then
		local t = Tile(Position(x, y, z))
		v = (t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_FLOORCHANGE)
			and not t:hasProperty(CONST_PROP_BLOCKPATH)) and true or false
		pisableCache[k] = v
	end
	return v
end
local campos = {}
local N4 = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local function campo(destino, limite)
	if ahora() - pisableT > 4000 then
		pisableCache, pisableT, campos = {}, ahora(), {}
	end
	local kd = clave(destino.x, destino.y, destino.z) + (limite and 0.5 or 0)
	local c = campos[kd]
	if c and ahora() - c.t < 1000 then
		return c.d
	end
	local o = B.run.inst and B.run.inst.copia and B.run.inst.copia.origen
	local lado = B.run.lado or 64
	local d = { [clave(destino.x, destino.y, destino.z)] = 0 }
	local cola, i = { { destino.x, destino.y } }, 1
	local z = destino.z
	while i <= #cola and #cola < 6000 do
		local x, y = cola[i][1], cola[i][2]
		local n = d[clave(x, y, z)]
		i = i + 1
		if limite and n >= limite then goto siguiente end
		for _, e in ipairs(N4) do
			local nx, ny = x + e[1], y + e[2]
			local k = clave(nx, ny, z)
			if d[k] == nil and (not o or (nx >= o.x and ny >= o.y and nx < o.x + lado and ny < o.y + lado)) and pisable(nx, ny, z) then
				d[k] = n + 1
				cola[#cola + 1] = { nx, ny }
			end
		end
		::siguiente::
	end
	campos[kd] = { t = ahora(), d = d }
	return d
end

-- Un paso hacia destino (a distancia <= dmax). true si ya está.
local function paso(p, destino, dmax)
	local pp = p:getPosition()
	if pp.z == destino.z and pp:getDistance(destino) <= (dmax or 1) then
		return true
	end
	if ahora() < (proxPaso[p:getId()] or 0) or cargando(p) or p:hasCondition(CONDITION_ROOTED) then
		return false
	end
	local atasco = function()
		B.run.atascos[p:getId()] = (B.run.atascos[p:getId()] or 0) + 1
		return false
	end
	if pp.z ~= destino.z then
		return atasco()
	end
	local d = campo(destino)
	local aqui = d[clave(pp.x, pp.y, pp.z)]
	local mejor, mv, diag
	for dir, e in pairs(DIRS) do
		local nx, ny = pp.x + e[1], pp.y + e[2]
		local v = d[clave(nx, ny, pp.z)]
		local dg = e[1] ~= 0 and e[2] ~= 0
		if v then
			v = v + (dg and 1.5 or 0) -- en diagonal se tarda el triple: solo si lo recto está ocupado
			if (not aqui or v < aqui) and (not mv or v < mv) and libre(Position(nx, ny, pp.z)) then
				-- en diagonal, que no corte esquinas de pared
				if not dg or (pisable(pp.x + e[1], pp.y, pp.z) and pisable(pp.x, pp.y + e[2], pp.z)) then
					mejor, mv, diag = dir, v, dg
				end
			end
		end
	end
	if not mejor then
		return atasco()
	end
	p:move(mejor)
	B.run.atascos[p:getId()] = 0
	proxPaso[p:getId()] = ahora() + msPaso(p, diag)
	return false
end

-- Paso a la casilla libre más cercana (radio 4) que cumpla ok(pos), sin pasar por paredes (camino real).
local function huir(p, ok)
	if ahora() < (proxPaso[p:getId()] or 0) or p:hasCondition(CONDITION_ROOTED) then
		return
	end
	local pp = p:getPosition()
	local mejor, md
	for r = 1, 4 do
		for dx = -r, r do
			for dy = -r, r do
				if math.max(math.abs(dx), math.abs(dy)) == r then
					local q = Position(pp.x + dx, pp.y + dy, pp.z)
					if libre(q) and ok(q) and pp:isSightClear(q) then
						local d = math.abs(dx) + math.abs(dy)
						if not md or d < md then
							mejor, md = q, d
						end
					end
				end
			end
		end
		if mejor then break end
	end
	if mejor then
		paso(p, mejor, 0)
	end
end

-- ── Monstruos ───────────────────────────────────────────────────────────────────────────────────────────────────
local function esBot(c)
	return c and c:isPlayer() and B.run and B.run.ids[c:getId()]
end

local function hostiles(centro, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(centro, false, false, r, r, r, r)) do
		if c:isMonster() and c:getHealth() > 0 and c:getPosition().z == centro.z then
			local m = c:getMaster()
			if not (m and m:isPlayer()) then
				l[#l + 1] = c
			end
		end
	end
	return l
end

local function activos(centro, r)
	local l = {}
	local d = campo(centro, 14)
	for _, c in ipairs(hostiles(centro, r)) do
		local cp = c:getPosition()
		local llega = d[clave(cp.x, cp.y, cp.z)] or c:getPosition():getDistance(centro) <= 1
		if llega then
		local t = c:getTarget()
		if t and not (B.run.ignorar and B.run.ignorar[c:getId()]) and (esBot(t) or (t:getMaster() and esBot(t:getMaster()))) and c:getPosition():isSightClear(t:getPosition()) then
			l[#l + 1] = c
		end
		end
	end
	return l
end

local function cuentaCerca(lista, pos, r)
	local n = 0
	for _, c in ipairs(lista) do
		if c:getPosition():getDistance(pos) <= r then
			n = n + 1
		end
	end
	return n
end

local function masCercano(lista, pos)
	local m, md
	for _, c in ipairs(lista) do
		local d = c:getPosition():getDistance(pos)
		if not md or d < md then
			m, md = c, d
		end
	end
	return m
end

-- ── Roles ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function pct(c)
	return c:getHealth() * 100 / math.max(1, c:getMaxHealth())
end
local function pctMana(c)
	return c:getMana() * 100 / math.max(1, c:getMaxMana())
end

-- Muerte: desde el 23-oct la muerte en la dungeon es la nativa (templo, volver por el portal). El bot no puede
-- reconectar al jugador, así que la emula: queda fuera MUERTO_MS (pantalla de muerte, templo y vuelta por el portal
-- hasta la última hoguera) y reaparece en la hoguera con vida y maná llenos.
local MUERTO_MS = 60000
local function caido(p)
	local inst = B.run.inst
	if B.run.muertos and (B.run.muertos[p:getId()] or 0) > ahora() then
		return true
	end
	return inst and inst.caido and inst:caido(p) or p:getHealth() <= 1
end

local morir = CreatureEvent("BotMorir")
function morir.onPrepareDeath(creature, killer)
	local run = B.run
	if not (run and run.activo and run.ids[creature:getId()]) then
		return true
	end
	local p = creature:getPlayer()
	p:addHealth(1)
	run.muertos[p:getId()] = ahora() + MUERTO_MS
	local inst = run.inst
	local destino = inst.reaparicion and inst:reaparicion() or inst:pos(inst.def.llegada)
	p:teleportTo(destino, false)
	for _, c in ipairs({ CONDITION_ROOTED, CONDITION_PACIFIED }) do
		local k = Condition(c, CONDITIONID_DEFAULT)
		k:setParameter(CONDITION_PARAM_TICKS, MUERTO_MS)
		p:addCondition(k)
	end
	addEvent(function(pid)
		local q = Player(pid)
		if q then
			q:addHealth(q:getMaxHealth())
			q:addMana(q:getMaxMana())
		end
	end, MUERTO_MS, p:getId())
	return false
end
morir:register()

local function vivos()
	local l = {}
	for _, p in ipairs(B.run.grupo) do
		local c = Player(p)
		if c and not caido(c) then
			l[#l + 1] = c
		end
	end
	return l
end

local function rol(nombre)
	local id = B.run.rol[nombre]
	return id and Player(id)
end

local function tanque(p, lista, ctx)
	local yo = p:getPosition()
	if avisoActivo("DEFIENDETE") and pct(p) < 90 then
		lanzar(p, "muro de escudos")
	end
	if pct(p) < 45 then
		if not lanzar(p, "muro de escudos") and pct(p) < 30 then
			trago(p, "vida")
		end
	end
	local sueltos = {}
	for _, m in ipairs(lista) do
		local t = m:getTarget()
		if t and t:getId() ~= p:getId() then
			sueltos[#sueltos + 1] = m
		end
	end
	if #sueltos >= 2 and cuentaCerca(sueltos, yo, 3) >= 2 then
		lanzar(p, "grito de guerra")
	end
	if #sueltos >= 1 and cuentaCerca(sueltos, yo, 1) >= 1 then
		lanzar(p, "provocar")
	end
	local inter = avisoActivo("INTERRUMPE")
	-- objetivo: el jefe o el más cercano; un suelto solo si está a 4 o menos (los de distancia vienen solos o los
	-- matan los de daño: perseguir a un arquero que se aparta saca al tanque del grupo)
	local obj = ctx.jefe or masCercano(lista, yo)
	local s = masCercano(sueltos, yo)
	if s and s:getPosition():getDistance(yo) <= 4 and not ctx.jefe then
		obj = s
	end
	if not obj then return end
	p:setTarget(obj)
	if inter and ctx.jefe then
		lanzar(p, "gran golpe aturdidor", ctx.jefe)
		lanzar(p, "golpe aturdidor", ctx.jefe)
	end
	local d = yo:getDistance(obj:getPosition())
	if d >= 3 then
		lanzar(p, "embestida", obj)
	end
	if d <= 1 then
		lanzar(p, "golpe de escudo", obj)
		if not ctx.jefe then -- con jefe se guarda para interrumpir
			lanzar(p, "golpe aturdidor", obj)
		end
	end
	if not ctx.moverse then
		paso(p, obj:getPosition(), 1)
	end
end

local function sanador(p, lista, ctx)
	local grupo = vivos()
	local peor, pp = nil, 101
	local heridos = 0
	for _, a in ipairs(grupo) do
		local x = pct(a)
		if x < 70 then heridos = heridos + 1 end
		if x < pp and a:getPosition():getDistance(p:getPosition()) <= 7 then
			peor, pp = a, x
		end
	end
	local m = pctMana(p)
	if m < 25 then
		trago(p, "mana")
	end
	if pct(p) < 30 then
		trago(p, "vida")
	end
	local ahorro = m < 35
	if heridos >= 3 then
		lanzar(p, "circulo de sanacion")
	end
	if peor and pp < (ahorro and 50 or 65) then
		if not lanzar(p, "floracion", peor) then
			if not lanzar(p, "gran curacion", peor) then
				lanzar(p, "curar", peor)
			end
		end
	end
	local t = ctx.tanque
	if t and not caido(t) and #lista > 0 then
		if pct(t) < 80 and not ahorro then
			lanzar(p, "regenerar", t)
		end
		if ctx.jefe and not ahorro then
			lanzar(p, "semilla de vida", t)
		end
	end
	-- posición: a 3-4 del tanque, lejos de los monstruos
	if not ctx.moverse then
		local cerca = cuentaCerca(lista, p:getPosition(), 1)
		if cerca > 0 then
			huir(p, function(q) return cuentaCerca(lista, q, 1) == 0 and (not t or q:getDistance(t:getPosition()) <= 5) end)
		elseif t then
			paso(p, t:getPosition(), 3)
		end
	end
end

local function cazador(p, lista, ctx)
	local obj = ctx.objetivo
	if pct(p) < 30 then trago(p, "vida") end
	if not obj then return end
	p:setTarget(obj)
	if #lista > 0 and not ctx.lobo[p:getId()] then
		if lanzar(p, "llamar lobo") then ctx.lobo[p:getId()] = true end
	end
	local op = obj:getPosition()
	if cuentaCerca(lista, op, 2) >= 3 then
		lanzar(p, "lluvia de flechas", obj)
	end
	if ctx.jefe and obj == ctx.jefe then
		lanzar(p, "marca del cazador", obj)
	end
	local amenazado = cuentaCerca(lista, p:getPosition(), 1) > 0
	if not amenazado and not ctx.moverse then
		lanzar(p, "tiro tensado", obj)
	end
	lanzar(p, "salva implacable", obj)
	lanzar(p, "gran disparo certero", obj)
	lanzar(p, "disparo certero", obj)
	lanzar(p, "disparo conmocionante", obj)
	if not ctx.moverse and not cargando(p) then
		local t = ctx.tanque
		if amenazado and t then
			paso(p, t:getPosition(), 1) -- lleva el monstruo al tanque
		else
			local d = p:getPosition():getDistance(op)
			if d > 5 or not p:getPosition():isSightClear(op) then
				paso(p, op, 4)
			end
		end
	end
end

local function hechicero(p, lista, ctx)
	local obj = ctx.objetivo
	if pct(p) < 50 then lanzar(p, "escudo arcano") end
	if avisoActivo("DEFIENDETE") then lanzar(p, "escudo arcano") end
	if pct(p) < 30 then trago(p, "vida") end
	if not obj then return end
	p:setTarget(obj)
	local yo = p:getPosition()
	local m = pctMana(p)
	if cuentaCerca(lista, yo, 1) >= 2 then
		lanzar(p, "nova de hielo")
	end
	local op = obj:getPosition()
	if cuentaCerca(lista, op, 2) >= 3 and m > 30 then
		lanzar(p, "esfera inestable", obj)
		lanzar(p, "cadena de rayos", obj)
	end
	local amenazado = cuentaCerca(lista, yo, 1) > 0
	if not amenazado and not ctx.moverse and m > 20 then
		lanzar(p, "bola de fuego", obj)
	end
	if m > 15 then
		lanzar(p, "gran proyectil arcano", obj)
		lanzar(p, "proyectil arcano", obj)
	end
	lanzar(p, "chispa", obj)
	if not ctx.moverse and not cargando(p) then
		local t = ctx.tanque
		if amenazado and t then
			paso(p, t:getPosition(), 1)
		else
			local d = yo:getDistance(op)
			if d > 4 or not yo:isSightClear(op) then
				paso(p, op, 3)
			end
		end
	end
end

local ROLES = { [4] = tanque, [2] = sanador, [3] = cazador, [1] = hechicero }

-- Reacción a las zonas: true si este tick se está apartando.
local function esquivar(p, lista)
	local yo = p:getPosition()
	local seg = seguras()
	if #seg > 0 then
		local dentro = false
		for _, z in ipairs(seg) do
			if z.z == yo.z and z.casillas[yo.x .. "," .. yo.y] then dentro = true end
		end
		if not dentro then
			-- la casilla segura más cercana
			local mejor, md
			for _, z in ipairs(seg) do
				for xy in pairs(z.casillas) do
					local x, y = xy:match("(-?%d+),(-?%d+)")
					local q = Position(tonumber(x), tonumber(y), z.z)
					local d = q:getDistance(yo)
					if (not md or d < md) and (libre(q) or d == 0) then mejor, md = q, d end
				end
			end
			if mejor then
				paso(p, mejor, 0)
				return true
			end
		end
	end
	if peligro(p, yo) then
		huir(p, function(q) return not peligro(p, q) end)
		B.run.esquivas = B.run.esquivas + 1
		return true
	end
	-- me sigue una zona a mí (golpe dirigido / SEPARENSE): lejos de los aliados
	local t = ahora()
	for _, z in pairs(zonas) do
		if z.sigue == p:getId() and t >= z.visto and t <= z.fin then
			local cerca = false
			for _, a in ipairs(vivos()) do
				if a:getId() ~= p:getId() and a:getPosition():getDistance(yo) <= z.radio then cerca = true end
			end
			if cerca then
				huir(p, function(q)
					for _, a in ipairs(vivos()) do
						if a:getId() ~= p:getId() and a:getPosition():getDistance(q) <= z.radio then return false end
					end
					return true
				end)
				return true
			end
		end
	end
	if avisoActivo("AGRUPENSE") then
		local tq = rol("tanque")
		if tq and tq:getId() ~= p:getId() then
			paso(p, tq:getPosition(), 1)
			return true
		end
	end
	return false
end

-- ── Medición ────────────────────────────────────────────────────────────────────────────────────────────────────
local function nuevaMedida(nombre)
	return { nombre = nombre, t0 = nil, t1 = nil, danioTanque = 0, curaTanque = 0, danioGrupo = 0, cura = 0, manaIni = nil, manaMin = 100,
		caidas = 0, pico = 0, ventana = {} }
end

local function muestrear(run)
	local med = run.med
	for _, pid in ipairs(run.grupo) do
		local p = Player(pid)
		if p then
			local h = p:getHealth()
			local antes = run.vida[pid] or h
			local dif = h - antes
			if not caido(p) and run.caidoAntes[pid] ~= true then
				if dif < 0 then
					med.danioGrupo = med.danioGrupo - dif
					if pid == run.rol.tanque then
						med.danioTanque = med.danioTanque - dif
						med.ventana[#med.ventana + 1] = { ahora(), -dif }
					end
				elseif dif > 0 then
					med.cura = med.cura + dif
					if pid == run.rol.tanque then med.curaTanque = med.curaTanque + dif end
				end
			end
			run.vida[pid] = h
			local c = caido(p)
			if c and not run.caidoAntes[pid] then
				med.caidas = med.caidas + 1
				run.caidas = run.caidas + 1
				log("CAE {} en «{}» (s {})", p:getName(), med.nombre, math.floor((ahora() - run.t0) / 1000))
			end
			run.caidoAntes[pid] = c
			if pid == run.rol.sanador then
				local m = math.floor(pctMana(p))
				med.manaMin = math.min(med.manaMin, m)
				run.manaMin = math.min(run.manaMin, m)
			end
		end
	end
	-- pico de daño al tanque en 5 s
	local v, suma = med.ventana, 0
	while #v > 0 and v[1][1] < ahora() - 5000 do table.remove(v, 1) end
	for _, e in ipairs(v) do suma = suma + e[2] end
	med.pico = math.max(med.pico, suma / 5)
end

local function cerrarMedida(run, extra)
	local med = run.med
	if not med or not med.t0 then
		return
	end
	med.t1 = med.t1 or ahora()
	local s = math.max(1, (med.t1 - med.t0) / 1000)
	local san = Player(run.rol.sanador or 0)
	log("PASO «{}»: pelea {} s | tanque recibe {} ({} /s, pico 5s {} /s) | curación grupo {} ({} /s) | daño grupo {} | maná sanador {}% -> {}% (mín {}%) | caídas {}{}",
		med.nombre, math.floor(s), med.danioTanque, math.floor(med.danioTanque / s), math.floor(med.pico), med.cura, math.floor(med.cura / s),
		med.danioGrupo, med.manaIni or -1, san and math.floor(pctMana(san)) or -1, med.manaMin, med.caidas, extra or "")
	run.medidas[#run.medidas + 1] = { nombre = med.nombre, s = s, caidas = med.caidas, dt = med.danioTanque, cura = med.cura, mana = med.manaMin }
end

-- ── Director ────────────────────────────────────────────────────────────────────────────────────────────────────
B.run = B.run or { activo = false }

local function relPos(run, r)
	return run.inst:pos(r)
end

local function teleGrupo(run, destino)
	local lider = Player(run.rol.tanque)
	local d0 = lider and lider:getPosition() or destino
	local est = 0
	if d0.z == destino.z then
		est = d0:getDistance(destino) * (lider and msPaso(lider) or 400)
	else
		est = 3000
	end
	run.caminoEst = run.caminoEst + est
	local offs = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 } }
	for i, pid in ipairs(run.grupo) do
		local p = Player(pid)
		if p then
			local o = offs[i] or { 0, 0 }
			local q = Position(destino.x + o[1], destino.y + o[2], destino.z)
			if not libre(q) then q = destino end
			p:teleportTo(q, false)
		end
	end
	return est
end

local function jefeVivo(run, nombre, centro)
	for _, c in ipairs(hostiles(centro, 14)) do
		if c:getName() == nombre then
			return c
		end
	end
end

local function packVivo(run, nombre)
	local inst = run.inst
	if inst and inst.packMuerto then
		return not inst:packMuerto(nombre)
	end
	return false
end

local function grupoListo(run)
	for _, pid in ipairs(run.grupo) do
		local p = Player(pid)
		if not p or caido(p) then return false end
		if pct(p) < 85 then return false end
		if pid == run.rol.sanador and pctMana(p) < 70 then return false end
		if pctMana(p) < 30 then return false end
	end
	return true
end

local function fin(run, motivo)
	cerrarMedida(run)
	run.activo = false
	local total = (ahora() - run.t0) / 1000
	local pelea, descanso = 0, run.descanso / 1000
	local jefes = {}
	for _, m in ipairs(run.medidas) do
		pelea = pelea + m.s
		if m.nombre:find("^JEFE") then jefes[#jefes + 1] = ("%s %ds"):format(m.nombre:sub(6), math.floor(m.s)) end
	end
	local lz = {}
	for w, n in pairs(run.lanzados) do lz[#lz + 1] = w .. "=" .. n end
	table.sort(lz)
	local av = {}
	for h, n in pairs(run.avisosVistos) do av[#av + 1] = h .. "=" .. n end
	log("RESUMEN {} nivel {} ({}): real {} s + camino teletransportado {} s = {} min | pelea {} s, descanso {} s | jefes: {} | caídas {} wipes {} | maná mín sanador {}% | pociones {} | esquivas {} | paso {}/{}",
		run.dungeon, run.nivel, motivo, math.floor(total), math.floor(run.caminoEst / 1000), ("%.1f"):format((total + run.caminoEst / 1000) / 60),
		math.floor(pelea), math.floor(descanso), table.concat(jefes, ", "), run.caidas, run.wipes, run.manaMin, run.pociones, run.esquivas, run.i, #run.ruta)
	log("HECHIZOS {}", table.concat(lz, " "))
	log("AVISOS {}", table.concat(av, " "))
end

local function tick()
	local run = B.run
	if not run.activo then
		return
	end
	addEvent(tick, TICK)
	local ok, err = pcall(function()
		purgarAvisos()
		if ahora() - run.t0 > run.limite then
			fin(run, "tiempo agotado")
			return
		end
		muestrear(run)
		local paso_ = run.ruta[run.i]
		if not paso_ then
			fin(run, "completa")
			return
		end
		local tq = Player(run.rol.tanque)
		if not tq then
			fin(run, "sin tanque")
			return
		end
		local grupoV = vivos()
		-- wipe: todos caídos
		if #grupoV == 0 then
			if not run.enWipe then
				run.enWipe = true
				run.wipes = run.wipes + 1
				log("WIPE {} en «{}» (s {})", run.wipes, paso_.nombre, math.floor((ahora() - run.t0) / 1000))
				cerrarMedida(run, " [WIPE]")
				run.med = nuevaMedida(paso_.nombre .. " (reintento)")
				if run.wipes >= run.maxWipes then
					fin(run, "demasiados wipes")
				end
			end
			return
		end
		run.enWipe = false
		local centro = tq:getPosition()
		if caido(tq) and #grupoV > 0 then centro = grupoV[1]:getPosition() end
		local lista = activos(centro, 9)
		local jefe = paso_.jefe and jefeVivo(run, paso_.jefe, relPos(run, paso_.ir))
		local enPelea = #lista > 0
		-- el jefe se ha enganchado mientras el grupo entraba en la arena: la pelea ya es la del jefe
		local sig = run.ruta[run.i + 1]
		if paso_.junto and enPelea and sig and sig.jefe then
			for _, m in ipairs(lista) do
				if m:getName() == sig.jefe then
					run.i = run.i + 1
					paso_ = sig
					run.med.nombre = sig.nombre
					jefe = m
					break
				end
			end
		end
		-- pelea sin cambios (monstruo que no llega ni se le llega): se ignora tras 25 s
		local firma = 0
		for _, m in ipairs(lista) do firma = firma + m:getHealth() end
		for _, p in ipairs(grupoV) do firma = firma + p:getHealth() * 7 end
		if not enPelea or firma ~= run.firma then
			run.firma, run.firmaT = firma, ahora()
		elseif ahora() - run.firmaT > 25000 then
			local nombres = {}
			for _, m in ipairs(lista) do
				run.ignorar[m:getId()] = true
				nombres[#nombres + 1] = m:getName()
			end
			log("PELEA ATASCADA en «{}»: se ignoran {}", paso_.nombre, table.concat(nombres, ", "))
			run.firmaT = ahora()
		end
		if enPelea and not run.med.t0 then
			run.med.t0 = ahora()
			local san = Player(run.rol.sanador or 0)
			run.med.manaIni = san and math.floor(pctMana(san)) or -1
		end
		-- ¿terminado el paso?
		if not enPelea then
			local hecho
			if paso_.tp then
				hecho = true
			elseif paso_.matar then
				local j = jefeVivo(run, paso_.matar, relPos(run, paso_.centro or paso_.ir))
				if j then
					local v = j:getHealth() + 1000000
					doTargetCombatHealth(tq:getId(), j, COMBAT_PHYSICALDAMAGE, -v, -v, CONST_ME_NONE)
				end
				hecho = not jefeVivo(run, paso_.matar, relPos(run, paso_.centro or paso_.ir))
				if not hecho and j then
					paso_.intentos = (paso_.intentos or 0) + 1
					if paso_.intentos > 20 then
						log("MATAR {}: no muere; se quita", paso_.matar)
						j:remove()
						hecho = true
					end
				end
			elseif paso_.jefe then
				hecho = not jefe
			elseif paso_.pack then
				hecho = not packVivo(run, paso_.pack) and tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 3
				-- quedan del pack fuera de la vista: el tanque va a por el más cercano; si en 40 s no se llega, se sigue
				if not hecho and tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 3 then
					run.packEspera = run.packEspera or ahora()
					local resto = run.inst:vivosDe(run.inst.packs[paso_.pack])
					if #resto > 0 then
						paso_.ir = { run.inst:rel(resto[1]:getPosition()) }
						paso_.ir = { x = paso_.ir[1], y = paso_.ir[2], z = paso_.ir[3] }
					end
					if ahora() - run.packEspera > 40000 then
						log("PACK {} sin terminar ({} vivos lejos): se sigue", paso_.pack, #resto)
						hecho = true
					end
				end
			elseif paso_.limpiar then
				paso_.c0 = paso_.c0 or paso_.ir
				local resto = hostiles(relPos(run, paso_.c0), paso_.limpiar)
				hecho = tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 2 and #resto == 0
				if not hecho and tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 2 then
					local m = masCercano(resto, tq:getPosition())
					if m then
						local x, y, z = run.inst:rel(m:getPosition())
						paso_.ir = { x = x, y = y, z = z }
					end
				end
			elseif paso_.junto then
				hecho = true
				local r = paso_.junto
				for _, o in ipairs(grupoV) do
					local x, y, z = run.inst:rel(o:getPosition())
					if z ~= r.z or x < r.x0 or x > r.x1 or y < r.y0 or y > r.y1 then hecho = false end
				end
			else
				hecho = tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 2
			end
			if hecho then
				if run.med.t0 then
					cerrarMedida(run)
				end
				run.i = run.i + 1
				run.vioJefe = false
				run.packEspera = nil
				run.atascoDesde = nil
				local sig = run.ruta[run.i]
				run.med = nuevaMedida(sig and sig.nombre or "fin")
				if sig and sig.tp then
					teleGrupo(run, relPos(run, sig.tp))
				end
				return
			end
		end
		if jefe then run.vioJefe = true end
		-- descanso antes de tirar (packs y jefes)
		if not enPelea and (paso_.pack or paso_.jefe) and not grupoListo(run) then
			run.descanso = run.descanso + TICK
			for _, p in ipairs(grupoV) do
				if p:getId() ~= tq:getId() then paso(p, tq:getPosition(), 2) end
			end
			return
		end
		local obj = tq:getTarget()
		if not obj or not obj:isMonster() or obj:getHealth() <= 0 then
			obj = jefe or masCercano(lista, centro)
		end
		-- con jefe, los de daño matan primero los adds (el de menos vida); sin jefe, ayudan al tanque
		if jefe then
			local mejor
			for _, m in ipairs(lista) do
				if m ~= jefe and (not mejor or m:getHealth() < mejor:getHealth()) then mejor = m end
			end
			obj = mejor or jefe
		end
		local ctx = { jefe = jefe, objetivo = obj, tanque = tq, lobo = run.lobo }
		if ahora() >= (run.proxEstado or 0) then
			run.proxEstado = ahora() + (enPelea and 5000 or 10000)
			run.ultimoI = run.i
			local l = {}
			for _, m in ipairs(hostiles(centro, 9)) do
				local t = m:getTarget()
				l[#l + 1] = ("%s %d/%d->%s"):format(m:getName(), m:getHealth(), m:getMaxHealth(), t and t:getName() or "-")
			end
			local b = {}
			for _, pid in ipairs(run.grupo) do
				local p = Player(pid)
				if p then
					local x, y, z = run.inst:rel(p:getPosition())
					b[#b + 1] = ("%s %d/%d m%d (%d,%d,%d)%s"):format(p:getName():sub(4), p:getHealth(), p:getMaxHealth(), p:getMana(), x, y, z, caido(p) and " CAIDO" or "")
				end
			end
			log("ESTADO «{}» s{}{}: {} || {}", paso_.nombre, math.floor((ahora() - run.t0) / 1000), enPelea and " PELEA" or (grupoListo(run) and "" or " DESCANSO"), table.concat(b, ", "), table.concat(l, ", "))
		end
		for _, p in ipairs(grupoV) do
			ctx.moverse = esquivar(p, lista)
			local f = ROLES[p:getVocation():getBaseId()]
			if enPelea and f then
				f(p, lista, ctx)
			elseif not ctx.moverse then
				if p:getId() == tq:getId() then
					local destino = relPos(run, paso_.ir)
					-- el tanque espera a que el grupo esté a 3 casillas (entrar juntos en las arenas)
					local junto = true
					for _, o in ipairs(grupoV) do
						if o:getId() ~= p:getId() and (o:getPosition().z ~= p:getPosition().z or o:getPosition():getDistance(p:getPosition()) > 5) then
							junto = false
						end
					end
					if not paso_.tp and junto then
						paso(p, destino, paso_.junto and 0 or 1)
					end
				elseif paso_.junto and tq:getPosition():getDistance(relPos(run, paso_.ir)) <= 3 then
					paso(p, relPos(run, paso_.ir), 2)
				else
					paso(p, tq:getPosition(), 1)
				end
			end
			if not enPelea then p:setTarget(nil) end
		end
		if not enPelea then
			run.lobo = {}
			ctx.lobo = run.lobo
		end
		-- atasco del tanque fuera de pelea: teletransporte (se suma el camino estimado)
		if not enPelea and not paso_.tp then
			if (run.atascos[tq:getId()] or 0) > 15 then
				local d = relPos(run, paso_.ir)
				local est = teleGrupo(run, d)
				log("ATASCO en «{}»: teletransporte ({} ms estimados)", paso_.nombre, est)
				run.atascos[tq:getId()] = 0
			end
		end
	end)
	if not ok then
		log("error en tick: {}", tostring(err))
	end
end

function B.iniciar(lider, dungeon, nivel, desde)
	local grupo = {}
	for _, p in ipairs(Game.getPlayers()) do
		if p:getName():find("^Qa ") and ROLES[p:getVocation():getBaseId()] then
			grupo[#grupo + 1] = p
		end
	end
	local d = ({ fortaleza = Fortaleza, gorruk = Gorruk, cripta = Cripta, abadia = Abadia, archivo = Archivo, camara = Camara })[dungeon]
	if not d or not RUTAS[dungeon] then
		log("dungeon desconocida {}", tostring(dungeon))
		return
	end
	table.sort(grupo, function(a, b) return a:getVocation():getBaseId() == 4 and b:getVocation():getBaseId() ~= 4 end)
	local run = { activo = true, dungeon = dungeon, nivel = nivel, grupo = {}, ids = {}, rol = {}, i = 1, t0 = ahora(), limite = 60 * 60 * 1000,
		vida = {}, caidoAntes = {}, caidas = 0, wipes = 0, maxWipes = 6, medidas = {}, descanso = 0, caminoEst = 0, manaMin = 100,
		lanzados = {}, ignorar = {}, muertos = {}, firmaT = 0, pociones = 0, esquivas = 0, atascos = {}, lobo = {}, avisosVistos = {} }
	local ROLN = { [4] = "tanque", [2] = "sanador", [3] = "cazador", [1] = "hechicero" }
	for _, p in ipairs(grupo) do
		run.grupo[#run.grupo + 1] = p:getId()
		run.ids[p:getId()] = true
		run.rol[ROLN[p:getVocation():getBaseId()]] = p:getId()
		p:unregisterEvent("QaInmortal")
		p:registerEvent("BotMorir")
		p:addHealth(p:getMaxHealth())
		p:addMana(p:getMaxMana())
	end
	run.desde = desde
	B.run = run
	d.entrar(grupo)
	addEvent(function()
		local tq = Player(run.rol.tanque)
		run.inst = tq and Dungeon and Dungeon.instDe and Dungeon.instDe(tq)
		if not run.inst and tq and ENTRADA_V1[dungeon] then
			run.inst = adaptador(tq, ENTRADA_V1[dungeon])
		end
		if not run.inst then
			log("no se encontró la copia")
			run.activo = false
			return
		end
		run.lado = (run.inst.def and run.inst.def.lado) or 64
		-- el pack opcional (almacén, relicario) no entra en la ruta: sus monstruos no cuentan como pelea
		for _, id in ipairs(run.inst.packs and run.inst.packs.Op or {}) do
			run.ignorar[id] = true
		end
		run.ruta = RUTAS[dungeon]()
		-- «desde N»: para medir un tramo sin rehacer lo anterior: mata (como autor el tanque) packs y jefes de los pasos
		-- previos y lleva al grupo al paso N
		if run.desde and run.desde > 1 then
			for k = 1, run.desde - 1 do
				local st = run.ruta[k]
				local vict = {}
				if st.pack and run.inst.packs then
					for _, m in ipairs(run.inst:vivosDe(run.inst.packs[st.pack])) do vict[#vict + 1] = m end
				elseif st.jefe then
					local j = jefeVivo(run, st.jefe, relPos(run, st.ir))
					if j then vict[#vict + 1] = j end
				elseif st.limpiar then
					for _, m in ipairs(hostiles(relPos(run, st.ir), st.limpiar)) do vict[#vict + 1] = m end
				end
				for _, m in ipairs(vict) do
					local v = m:getHealth() + 100000
					doTargetCombatHealth(tq:getId(), m, COMBAT_PHYSICALDAMAGE, -v, -v, CONST_ME_NONE)
				end
			end
			run.i = run.desde
			local st = run.ruta[run.desde]
			addEvent(function()
				teleGrupo(run, relPos(run, st.tp or st.ir))
				run.caminoEst = 0
				for _, pid in ipairs(run.grupo) do
					local q = Player(pid)
					if q then q:addHealth(q:getMaxHealth()); q:addMana(q:getMaxMana()) end
				end
			end, 1500)
		end
		run.med = nuevaMedida(run.ruta[run.i].nombre)
		run.t0 = ahora()
		local txt = {}
		for _, p in ipairs(grupo) do
			txt[#txt + 1] = ("%s nv%d vida %d maná %d"):format(p:getName(), p:getLevel(), p:getMaxHealth(), p:getMaxMana())
		end
		log("INICIO {} nivel {}: {} | paso tanque {} ms (velocidad {})", dungeon, nivel, table.concat(txt, " | "), msPaso(tq), tq:getSpeed())
		tick()
	end, 3000)
end

local ta = TalkAction("!bot")
function ta.onSay(player, words, param)
	if not player:getName():find("^Qa ") then
		return true
	end
	local a = {}
	for w in param:gmatch("%S+") do a[#a + 1] = w end
	if a[1] == "equipar" then
		equipar(player, tonumber(a[2]) or player:getLevel())
	elseif a[1] == "iniciar" then
		B.iniciar(player, a[2], tonumber(a[3]) or player:getLevel(), tonumber(a[4]))
	elseif a[1] == "parar" then
		if B.run.activo then fin(B.run, "parado") end
	elseif a[1] == "hechizos" then
		local l = {}
		for w in pairs(BOT_HECHIZOS or {}) do l[#l + 1] = w end
		log("hechizos capturados: {}", #l)
	end
	return false
end
ta:separator(" ")
ta:groupType("normal")
ta:register()
