-- La Cripta del Rey Hueco (fase 2): instancias, portales, encuentros, jefe y recompensas.
-- Diseño: vault OT-MMO/fase2/fase2.md. Los enemigos están en cripta/monstruos.lua.
--
-- Instancias: el mapa trae N copias idénticas de la cripta (scripts/generar-mapa-vacio.py). Cada grupo
-- recibe una copia libre; al terminar, al quedarse vacía o al acabarse el tiempo se limpia y se libera.
-- Todo lo que pasa dentro lo mueve UN reloj de 500 ms (Cripta.tick): el administrador, las cargas del
-- Campeón y la máquina de estados del Rey Hueco. No hay temporizadores sueltos por habilidad.
--
-- Mensajes al jugador sin acentos ni eñes: el cliente pinta cp1252 y este archivo es UTF-8.

Cripta = {}

local CFG = {
	COPIAS = 4,
	ORIGEN = { x = 1100, y = 900, z = 8 }, -- igual que CRIPTA_ORIGEN en generar-mapa-vacio.py
	PASO_Y = 40,
	PORTAL = Position(1003, 1003, 7), -- en la plaza de Refugio
	AID_PORTAL = 45001,
	AID_SALIDA = 45002,
	ITEM_PORTAL = 1949, -- «magic forcefield»
	ITEM_LUZ = 171, -- «coal basin»: luz 8 anaranjada (bajo tierra no hay otra luz que la del jugador)
	RADIO_GRUPO = 5, -- los del grupo a esta distancia del portal entran con el líder
	MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000, -- tiempo máximo de una instancia
	VACIA_MAX = 5 * 60 * 1000, -- sin nadie dentro este tiempo: se cierra (da margen para volver tras morir)
	ESPERA_FIN = 60 * 1000, -- tras matar al jefe, tiempo para recoger y salir
	BLOQUEO = 24 * 3600, -- un botín del Rey Hueco por personaje cada 24 h (segundos)
	TICK = 500,
}

-- Salas relativas a la esquina de la copia (las mismas que CRIPTA_SALAS en el generador).
local SALAS = {
	{ 0, 8, 6, 14 }, { 7, 10, 10, 12 }, { 11, 5, 23, 17 }, { 24, 10, 27, 12 },
	{ 28, 8, 50, 14 }, { 51, 10, 54, 12 }, { 55, 3, 71, 19 },
}
local TRONO = { 55, 3, 71, 19 }
local P = { -- puntos relativos
	entrada = { 3, 11 },
	esqueletos = { { 14, 8 }, { 20, 8 }, { 14, 14 }, { 20, 14 }, { 15, 11 }, { 19, 11 } },
	capitan = { 17, 11 },
	campeon = { 46, 11 },
	rey = { 66, 11 },
	salida = { 69, 11 },
	siervos = { { 60, 6 }, { 60, 16 }, { 70, 6 }, { 70, 16 } },
	luces = {
		{ 1, 9 }, { 5, 13 },
		{ 11, 5 }, { 23, 5 }, { 11, 17 }, { 23, 17 },
		{ 28, 8 }, { 37, 8 }, { 45, 8 }, { 28, 14 }, { 37, 14 }, { 45, 14 },
		{ 55, 3 }, { 63, 3 }, { 71, 3 }, { 55, 19 }, { 63, 19 }, { 71, 19 }, { 71, 11 },
		{ 59, 7 }, { 67, 7 }, { 59, 15 }, { 67, 15 }, -- el trono es grande: luz también dentro
	},
}

local instancias = {} -- [copia] = estado de la instancia (ver abrir)
local porMonstruo = {} -- [id del Rey Hueco] = copia
local siguienteId = 1

local function ahora()
	return systemTime()
end

local function pos(copia, rel)
	return Position(CFG.ORIGEN.x + rel[1], CFG.ORIGEN.y + (copia - 1) * CFG.PASO_Y + rel[2], CFG.ORIGEN.z)
end

local function enRect(copia, p, r)
	local a, b = pos(copia, { r[1], r[2] }), pos(copia, { r[3], r[4] })
	return p.z == a.z and p.x >= a.x and p.x <= b.x and p.y >= a.y and p.y <= b.y
end

local function copiaDe(p)
	for copia = 1, CFG.COPIAS do
		for _, r in ipairs(SALAS) do
			if enRect(copia, p, r) then
				return copia
			end
		end
	end
	return nil
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
end

local function alTemplo(player)
	local town = player:getTown()
	local destino = town and town:getTemplePosition() or Position(1000, 1000, 7)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_TELEPORT)
end

-- Miembros por GUID (el id de criatura cambia al reconectar). Devuelve los que están en línea.
local function miembrosEnLinea(inst)
	local lista = {}
	for _, nombre in pairs(inst.miembros) do
		local p = Player(nombre)
		if p then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function avisarGrupo(inst, texto)
	for _, p in ipairs(miembrosEnLinea(inst)) do
		aviso(p, texto)
	end
end

-- Ataques telegrafiados -----------------------------------------------------------------------------
-- Una marca = casillas fijas + momento del golpe. Mientras dura el aviso, cada tick pinta humo rojo en
-- esas casillas; al llegar el momento, golpea SOLO a quien esté sobre ellas.

local function marcar(inst, origenId, casillas, avisoMs, golpe)
	inst.marcas[#inst.marcas + 1] = { origen = origenId, casillas = casillas, en = ahora() + avisoMs, golpe = golpe }
end

local function golpear(marca)
	local origen = Creature(marca.origen)
	for _, p in ipairs(marca.casillas) do
		p:sendMagicEffect(marca.golpe.efecto)
		local tile = Tile(p)
		for _, c in ipairs(tile and tile:getCreatures() or {}) do
			if c:isPlayer() then
				doTargetCombatHealth(origen or 0, c, marca.golpe.tipo, -marca.golpe.min, -marca.golpe.max, CONST_ME_NONE)
			end
		end
	end
	if marca.golpe.despues then
		marca.golpe.despues(marca)
	end
end

local function procesarMarcas(inst)
	local quedan = {}
	for _, m in ipairs(inst.marcas) do
		if ahora() >= m.en then
			golpear(m)
		else
			for _, p in ipairs(m.casillas) do
				p:sendMagicEffect(CONST_ME_REDSMOKE)
			end
			quedan[#quedan + 1] = m
		end
	end
	inst.marcas = quedan
end

local function pisable(p)
	local tile = Tile(p)
	return tile and tile:getGround() ~= nil
end

local DELTA = { [DIRECTION_NORTH] = { 0, -1 }, [DIRECTION_EAST] = { 1, 0 }, [DIRECTION_SOUTH] = { 0, 1 }, [DIRECTION_WEST] = { -1, 0 } }

-- Cono de 3 filas delante de la criatura (1, 3 y 5 casillas de ancho).
local function cono(criatura)
	local o, d = criatura:getPosition(), DELTA[criatura:getDirection()] or DELTA[DIRECTION_SOUTH]
	local lista = {}
	for dist = 1, 3 do
		for lado = -(dist - 1), dist - 1 do
			local p = Position(o.x + d[1] * dist + d[2] * lado, o.y + d[2] * dist + d[1] * lado, o.z)
			if pisable(p) then
				lista[#lista + 1] = p
			end
		end
	end
	return lista
end

-- Línea recta de hasta 'largo' casillas hacia el objetivo, cortada por el vacío. En diagonal exacta
-- (objetivo pegado en la esquina, por ejemplo) la línea también va en diagonal para alcanzarlo.
local function signo(v)
	return v > 0 and 1 or (v < 0 and -1 or 0)
end
local function linea(criatura, objetivo, largo)
	local o, t = criatura:getPosition(), objetivo:getPosition()
	local dx, dy = t.x - o.x, t.y - o.y
	local paso
	if math.abs(dx) == math.abs(dy) then
		paso = { signo(dx), signo(dy) }
	elseif math.abs(dx) > math.abs(dy) then
		paso = { signo(dx), 0 }
	else
		paso = { 0, signo(dy) }
	end
	local lista = {}
	for i = 1, largo do
		local p = Position(o.x + paso[1] * i, o.y + paso[2] * i, o.z)
		if not pisable(p) then
			break
		end
		lista[#lista + 1] = p
	end
	return lista
end

-- Encuentro 2: el Campeón Caído carga en línea cada 12 s (aviso de 2 s) -----------------------------

local CAMPEON = { CADA = 12000, AVISO = 2000, LARGO = 6, MIN = 40, MAX = 80 }

local function tickCampeon(inst)
	local c = Creature(inst.campeonId or 0)
	local objetivo = c and c:getTarget()
	if not objetivo then
		return
	end
	inst.campeonProximo = inst.campeonProximo or ahora() + 4000
	if ahora() < inst.campeonProximo then
		return
	end
	inst.campeonProximo = ahora() + CAMPEON.CADA
	local casillas = linea(c, objetivo, CAMPEON.LARGO)
	if #casillas == 0 then
		return
	end
	c:say("Aparten!", TALKTYPE_MONSTER_YELL)
	marcar(inst, c:getId(), casillas, CAMPEON.AVISO, {
		tipo = COMBAT_PHYSICALDAMAGE, min = CAMPEON.MIN, max = CAMPEON.MAX, efecto = CONST_ME_GROUNDSHAKER,
		despues = function(m)
			local campeon = Creature(m.origen)
			if campeon then
				campeon:teleportTo(m.casillas[#m.casillas], true) -- termina la carga al final de la línea
			end
		end,
	})
end

-- Encuentro 3: el Rey Hueco, máquina de estados -----------------------------------------------------
-- Cada estado: entrar(inst, rey) al llegar y tick(inst, rey) cada 500 ms, que devuelve el siguiente
-- estado o nil para quedarse. Los tiempos viven en REY.

local REY = {
	CONO_CADA = 10000, CONO_AVISO = 1500, CONO_MIN = 40, CONO_MAX = 80,
	TRANSICION = 3000,
	INVOCAR_CADA = 20000,
	MARCA_CADA = 8000, MARCA_AVISO = 2000, MARCA_MIN = 60, MARCA_MAX = 110, MARCA_BASE = 6, MARCA_TOPE = 14,
	FASE_2 = 70, FASE_3 = 35, -- % de vida
}

local function pct(c)
	return c:getHealth() * 100 / c:getMaxHealth()
end

local function siervosVivos(inst)
	local vivos = {}
	for _, id in ipairs(inst.siervos) do
		local s = Creature(id)
		if s then
			vivos[#vivos + 1] = s
		end
	end
	inst.siervos = {}
	for _, s in ipairs(vivos) do
		inst.siervos[#inst.siervos + 1] = s:getId()
	end
	return vivos
end

local function jugadoresEnTrono(inst)
	local lista = {}
	for _, p in ipairs(miembrosEnLinea(inst)) do
		if p:getHealth() > 0 and enRect(inst.copia, p:getPosition(), TRONO) then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local ESTADOS = {}

ESTADOS.ESPERA = {} -- no hace nada; el primer golpe lo despierta (ReyHuecoDanio)

ESTADOS.FASE_1 = {
	entrar = function(inst, rey)
		inst.proximo = ahora() + 4000
		rey:say("Arrodillense ante su rey.", TALKTYPE_MONSTER_YELL)
	end,
	tick = function(inst, rey)
		if pct(rey) <= REY.FASE_2 then
			return "TRANSICION_2"
		end
		if ahora() >= inst.proximo then
			inst.proximo = ahora() + REY.CONO_CADA
			marcar(inst, rey:getId(), cono(rey), REY.CONO_AVISO,
				{ tipo = COMBAT_PHYSICALDAMAGE, min = REY.CONO_MIN, max = REY.CONO_MAX, efecto = CONST_ME_HITAREA })
		end
	end,
}

ESTADOS.TRANSICION_2 = {
	entrar = function(inst, rey)
		inst.finTransicion = ahora() + REY.TRANSICION
		inst.marcas = {}
		rey:say("Levantense, mis siervos!", TALKTYPE_MONSTER_YELL)
		rey:teleportTo(pos(inst.copia, P.rey), true)
	end,
	tick = function(inst)
		if ahora() >= inst.finTransicion then
			return "FASE_2"
		end
	end,
}

ESTADOS.FASE_2 = {
	entrar = function(inst)
		inst.proximo = ahora()
	end,
	tick = function(inst, rey)
		if pct(rey) <= REY.FASE_3 then
			return "TRANSICION_3"
		end
		if ahora() >= inst.proximo then
			inst.proximo = ahora() + REY.INVOCAR_CADA
			inst.ronda = inst.ronda + 1
			for i = 1, 2 do
				local punto = P.siervos[((inst.ronda * 2 + i) % #P.siervos) + 1]
				local s = Game.createMonster("Siervo Hueco", pos(inst.copia, punto), false, true)
				if s then
					inst.siervos[#inst.siervos + 1] = s:getId()
				end
			end
			avisarGrupo(inst, "El Rey Hueco invoca siervos: mientras vivan, recibe la mitad de dano.")
		end
	end,
}

ESTADOS.TRANSICION_3 = {
	entrar = function(inst, rey)
		inst.finTransicion = ahora() + REY.TRANSICION
		rey:say("La tumba los reclama!", TALKTYPE_MONSTER_YELL)
		for _, s in ipairs(siervosVivos(inst)) do -- los siervos que quedan revientan
			local o = s:getPosition()
			local area = {}
			for dx = -1, 1 do
				for dy = -1, 1 do
					area[#area + 1] = Position(o.x + dx, o.y + dy, o.z)
				end
			end
			s:remove()
			golpear({ origen = rey:getId(), casillas = area, golpe = { tipo = COMBAT_DEATHDAMAGE, min = 20, max = 40, efecto = CONST_ME_MORTAREA } })
		end
		inst.siervos = {}
	end,
	tick = function(inst)
		if ahora() >= inst.finTransicion then
			return "FASE_3"
		end
	end,
}

ESTADOS.FASE_3 = {
	entrar = function(inst)
		inst.proximo = ahora() + 2000
		inst.ronda = 0
	end,
	tick = function(inst, rey)
		if ahora() < inst.proximo then
			return
		end
		inst.proximo = ahora() + REY.MARCA_CADA
		local n = math.min(REY.MARCA_BASE + 2 * inst.ronda, REY.MARCA_TOPE)
		inst.ronda = inst.ronda + 1
		local casillas, usadas = {}, {}
		local function anadir(p)
			local k = p.x .. ":" .. p.y
			if not usadas[k] and pisable(p) then
				usadas[k] = true
				casillas[#casillas + 1] = p
			end
		end
		for _, j in ipairs(jugadoresEnTrono(inst)) do -- siempre una bajo cada jugador: hay que moverse
			anadir(j:getPosition())
		end
		local objetivo = #casillas + n -- las de los jugadores + n al azar
		for _ = 1, n * 3 do
			if #casillas >= objetivo then
				break
			end
			anadir(pos(inst.copia, { math.random(TRONO[1], TRONO[3]), math.random(TRONO[2], TRONO[4]) }))
		end
		marcar(inst, rey:getId(), casillas, REY.MARCA_AVISO,
			{ tipo = COMBAT_DEATHDAMAGE, min = REY.MARCA_MIN, max = REY.MARCA_MAX, efecto = CONST_ME_MORTAREA })
	end,
}

ESTADOS.DERROTA = {}

local function cambiarEstado(inst, rey, nuevo)
	logger.info("[Cripta] copia {}: Rey Hueco {} -> {}", inst.copia, inst.estado, nuevo)
	inst.estado = nuevo
	local e = ESTADOS[nuevo]
	if e.entrar then
		e.entrar(inst, rey)
	end
end

local function reiniciarRey(inst, rey)
	for _, s in ipairs(siervosVivos(inst)) do
		s:remove()
	end
	inst.siervos, inst.marcas, inst.ronda = {}, {}, 0
	rey:addHealth(rey:getMaxHealth() - rey:getHealth())
	rey:teleportTo(pos(inst.copia, P.rey), true)
	cambiarEstado(inst, rey, "ESPERA")
	avisarGrupo(inst, "El Rey Hueco vuelve a su trono. Reagrupense y vuelvan a intentarlo.")
end

local function tickRey(inst)
	local rey = Creature(inst.reyId or 0)
	if not rey or inst.estado == "ESPERA" or inst.estado == "DERROTA" then
		return
	end
	if #jugadoresEnTrono(inst) == 0 then -- el grupo murió o huyó: el jefe se reinicia
		reiniciarRey(inst, rey)
		return
	end
	local siguiente = ESTADOS[inst.estado].tick and ESTADOS[inst.estado].tick(inst, rey)
	if siguiente then
		cambiarEstado(inst, rey, siguiente)
	end
end

local reyDanio = CreatureEvent("ReyHuecoDanio")
function reyDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = instancias[porMonstruo[creature:getId()] or 0]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker and attacker:isPlayer() then
		inst.participantes[attacker:getGuid()] = attacker:getName()
	end
	if inst.estado == "ESPERA" then
		cambiarEstado(inst, creature, "FASE_1")
	elseif inst.estado == "TRANSICION_2" or inst.estado == "TRANSICION_3" then
		creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		return 0, primaryType, 0, secondaryType -- inmune durante la transición
	elseif inst.estado == "FASE_2" and #siervosVivos(inst) > 0 then
		local function mitad(v)
			return v >= 0 and math.floor(v / 2) or math.ceil(v / 2)
		end
		return mitad(primaryDamage), primaryType, mitad(secondaryDamage), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
reyDanio:register()

-- Recompensas individuales ------------------------------------------------------------------------
-- Cada participante recibe su propio botín en la mochila (o en el buzón si no cabe). Se registra en
-- otmmo_recompensas, que también sirve para el bloqueo diario y para auditar.

local BOTIN = {
	material = { id = 3115, min = 2, max = 5 }, -- «bone»: material de fabricación (fase 4)
	equipo = { 3441, 3324, 3337 }, -- bone shield, skull staff, bone club
	rarezas = { { "Comun", 80 }, { "Poco comun", 20 } },
}

local function bloqueado(guid)
	local q = db.storeQuery(("SELECT 1 FROM `otmmo_recompensas` WHERE `player_id` = %d AND `jefe` = 'Rey Hueco' AND `fecha` > %d LIMIT 1")
		:format(guid, os.time() - CFG.BLOQUEO))
	if q then
		Result.free(q)
		return true
	end
	return false
end

local function entregar(player, id, cantidad, inst)
	local item = player:addItem(id, cantidad, false)
	if not item then
		item = player:getInbox():addItem(id, cantidad)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, 'Rey Hueco', %d, %d, %d)")
		:format(player:getGuid(), inst.id, id, cantidad, os.time()))
	return item
end

local function rareza()
	local tirada, acum = math.random(100), 0
	for _, r in ipairs(BOTIN.rarezas) do
		acum = acum + r[2]
		if tirada <= acum then
			return r[1]
		end
	end
	return BOTIN.rarezas[1][1]
end

function Cripta.recompensar(inst)
	-- Participantes: quien golpeó al jefe y quien esté dentro de la copia al morir (el sanador incluido).
	local ganadores = {}
	for guid, nombre in pairs(inst.participantes) do
		ganadores[guid] = nombre
	end
	for _, p in ipairs(miembrosEnLinea(inst)) do
		if copiaDe(p:getPosition()) == inst.copia then
			ganadores[p:getGuid()] = p:getName()
		end
	end
	for guid, nombre in pairs(ganadores) do
		local p = Player(nombre)
		if p then
			if bloqueado(guid) then
				aviso(p, "Hoy ya recibiste el botin del Rey Hueco. Vuelve manana.")
			else
				entregar(p, BOTIN.material.id, math.random(BOTIN.material.min, BOTIN.material.max), inst)
				local r = rareza()
				local equipo = entregar(p, BOTIN.equipo[math.random(#BOTIN.equipo)], 1, inst)
				if equipo and equipo.setAttribute then
					equipo:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Rareza: " .. r .. ". Botin del Rey Hueco.")
				end
				p:save()
				aviso(p, "Recibes tu botin del Rey Hueco (" .. r .. "). Esta en tu mochila.")
			end
		end
	end
end

local reyMuerte = CreatureEvent("ReyHuecoMuerte")
function reyMuerte.onDeath(creature)
	local copia = porMonstruo[creature:getId()]
	local inst = copia and instancias[copia]
	porMonstruo[creature:getId()] = nil
	if not inst then
		return true
	end
	inst.estado = "DERROTA"
	inst.marcas = {}
	for _, s in ipairs(siervosVivos(inst)) do
		s:remove()
	end
	Cripta.recompensar(inst)
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, pos(copia, P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	avisarGrupo(inst, "El Rey Hueco ha caido. El portal de salida esta abierto (la cripta se cierra en 1 minuto).")
	return true
end
reyMuerte:register()

-- Administrador de instancias ----------------------------------------------------------------------

local function poblar(inst)
	local c = inst.copia
	for _, punto in ipairs(P.esqueletos) do
		Game.createMonster("Esqueleto Errante", pos(c, punto), false, true)
	end
	Game.createMonster("Capitan Osario", pos(c, P.capitan), false, true)
	local campeon = Game.createMonster("Campeon Caido", pos(c, P.campeon), false, true)
	inst.campeonId = campeon and campeon:getId()
	local rey = Game.createMonster("Rey Hueco", pos(c, P.rey), false, true)
	if rey then
		inst.reyId = rey:getId()
		porMonstruo[rey:getId()] = c
	end
end

-- Saca a los jugadores, borra criaturas y objetos movibles (cadáveres, lo que tiraron) y libera la copia.
-- ponytail: recorre todas las casillas de la copia (~1.300); basta para 4 copias.
local function cerrar(copia, motivo)
	local inst = instancias[copia]
	for _, r in ipairs(SALAS) do
		for x = r[1], r[3] do
			for y = r[2], r[4] do
				local tile = Tile(pos(copia, { x, y }))
				if tile then
					for _, c in ipairs(tile:getCreatures() or {}) do
						if c:isPlayer() then
							if motivo then
								aviso(c, motivo)
							end
							alTemplo(c)
						else
							c:remove()
						end
					end
					for _, item in ipairs(tile:getItems() or {}) do
						if item:getType():isMovable() or item:getActionId() == CFG.AID_SALIDA then
							item:remove()
						end
					end
				end
			end
		end
	end
	if inst and inst.reyId then
		porMonstruo[inst.reyId] = nil
	end
	instancias[copia] = nil
end

local function abrir(copia, lider)
	local inst = {
		id = siguienteId, copia = copia, lider = lider:getGuid(), miembros = {}, participantes = {},
		inicio = ahora(), estado = "ESPERA", marcas = {}, siervos = {}, ronda = 0,
	}
	siguienteId = siguienteId + 1
	cerrar(copia) -- por si quedó algo de una instancia anterior
	instancias[copia] = inst
	poblar(inst)
	return inst
end

local function instanciaDe(player)
	for copia, inst in pairs(instancias) do
		if inst.miembros[player:getGuid()] then
			return inst, copia
		end
	end
	return nil
end

local function meter(inst, player)
	inst.miembros[player:getGuid()] = player:getName()
	player:teleportTo(pos(inst.copia, P.entrada))
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	if bloqueado(player:getGuid()) then
		aviso(player, "Ya recibiste el botin del Rey Hueco hoy: puedes entrar, pero no habra botin para ti.")
	end
end

function Cripta.entrar(player)
	local propia = instanciaDe(player)
	if propia then -- vuelve a su instancia (por ejemplo, tras morir)
		meter(propia, player)
		return
	end
	local party = player:getParty()
	local lider = party and party:getLeader() or player
	if lider:getId() ~= player:getId() then
		aviso(player, "Solo el lider del grupo puede abrir la cripta.")
		return
	end
	local grupo = { player }
	for _, m in ipairs(party and party:getMembers() or {}) do
		if m:getPosition():getDistance(CFG.PORTAL) <= CFG.RADIO_GRUPO and m:getPosition().z == CFG.PORTAL.z then
			grupo[#grupo + 1] = m
		end
	end
	if #grupo > CFG.MAX_GRUPO then
		aviso(player, ("La cripta admite %d jugadores como maximo."):format(CFG.MAX_GRUPO))
		return
	end
	for copia = 1, CFG.COPIAS do
		if not instancias[copia] then
			local inst = abrir(copia, player)
			logger.info("[Cripta] copia {} abierta por {} ({} jugadores)", copia, player:getName(), #grupo)
			for _, m in ipairs(grupo) do
				meter(inst, m)
				aviso(m, "Entras en la Cripta del Rey Hueco. Escribe !salir para volver a Refugio.")
			end
			return
		end
	end
	aviso(player, "La cripta esta llena. Prueba en unos minutos.")
end

local function tickInstancia(copia, inst)
	if ahora() - inst.inicio > CFG.DURACION then
		return cerrar(copia, "Se acabo el tiempo de la cripta.")
	end
	if inst.terminadaEn and ahora() - inst.terminadaEn > CFG.ESPERA_FIN then
		return cerrar(copia, "La cripta se cierra.")
	end
	local dentro = 0
	for _, p in ipairs(miembrosEnLinea(inst)) do
		if copiaDe(p:getPosition()) == copia then
			dentro = dentro + 1
		end
	end
	if dentro == 0 then
		inst.vaciaDesde = inst.vaciaDesde or ahora()
		if ahora() - inst.vaciaDesde > CFG.VACIA_MAX then
			return cerrar(copia)
		end
	else
		inst.vaciaDesde = nil
	end
	procesarMarcas(inst)
	tickCampeon(inst)
	tickRey(inst)
end

function Cripta.tick()
	for copia, inst in pairs(instancias) do
		local ok, err = pcall(tickInstancia, copia, inst)
		if not ok then
			logger.error("[Cripta] copia {}: {}", copia, err)
		end
	end
	addEvent(Cripta.tick, CFG.TICK)
end

-- Eventos: arranque, portales, !salir y reconexión ----------------------------------------------------

local arranque = GlobalEvent("CriptaArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_recompensas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`player_id` INT NOT NULL, `instancia` INT NOT NULL, `jefe` VARCHAR(32) NOT NULL,
		`item` INT NOT NULL, `cantidad` INT NOT NULL, `fecha` INT NOT NULL,
		KEY `jugador_jefe_fecha` (`player_id`, `jefe`, `fecha`))]])
	local tile = Tile(CFG.PORTAL)
	if tile and not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	for copia = 1, CFG.COPIAS do
		for _, rel in ipairs(P.luces) do
			local p = pos(copia, rel)
			local t = Tile(p)
			if t and not t:getItemById(CFG.ITEM_LUZ) then
				Game.createItem(CFG.ITEM_LUZ, 1, p)
			end
		end
	end
	addEvent(Cripta.tick, CFG.TICK)
	return true
end
arranque:register()

local portal = MoveEvent()
function portal.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		Cripta.entrar(player)
	end
	return true
end
portal:type("stepin")
portal:aid(CFG.AID_PORTAL)
portal:register()

local salida = MoveEvent()
function salida.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		alTemplo(player)
	end
	return true
end
salida:type("stepin")
salida:aid(CFG.AID_SALIDA)
salida:register()

local salir = TalkAction("!salir")
function salir.onSay(player)
	if copiaDe(player:getPosition()) then
		alTemplo(player)
	else
		aviso(player, "No estas en la cripta.")
	end
	return true
end
salir:groupType("normal")
salir:register()

-- Si alguien reconecta dentro de una copia que ya no es suya (se cerró o se reinició el servidor), sale.
local login = CreatureEvent("CriptaLogin")
function login.onLogin(player)
	local copia = copiaDe(player:getPosition())
	if copia then
		local inst = instancias[copia]
		if not inst or not inst.miembros[player:getGuid()] then
			alTemplo(player)
		end
	end
	return true
end
login:register()
