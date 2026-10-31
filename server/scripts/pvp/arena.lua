-- ARENAS 2v2 / 3v3 / 4v4 de nivel 100 (vault OT-MMO/pvp/plan-pvp.md §3 y §5 paso 2, pvp/arenas.md). Sobre Instancias
-- (instancias.lua): cada partida abre una copia de una de las dos plantillas propias (tools/map-editor/scripts/
-- construir_arenas.mts: Patio del Faro y Cantera de Basalto; puntos en pvp/plano_arenas.lua). La cola (pvp/cola.lua)
-- arma los equipos y llama a PvpArena.iniciar.
--   · Preparación 30 s en la sala de salida de cada equipo (puertas cerradas con barricadas, no se puede atacar).
--   · Gana el último equipo en pie. Al morir NO mueres: quedas de ESPECTADOR (invisible, sin atacar ni curar) hasta el
--     final; sin pérdida de experiencia ni de objetos. Las casillas son ZONA PvP del OTBM: Canary no pone calaveras.
--   · Minuto 8: «Ceniza que asfixia», daño creciente a todos cada 2 s para que no haya empates eternos.
--   · Fuego amigo apagado (creatureOnTargetCombat) y nada de curar al rival.
--   · Al terminar: rating de la modalidad (Pvp.resolverRating), Puntos de arena con tope semanal y marcador final; a los
--     45 s (o con «Salir» del marcador) cada uno vuelve a donde estaba al entrar.
--   · Salir del juego a mitad de partida = desertor (15 min) y cuenta como caído.
-- Opcode 135 (HUD de arena, cliente modules/game_pvp):
--   «H|mapa^modo^fase^segundos^ceniza|aliados|rivales»   fase P (preparación: segundos que faltan), C (combate: segundos
--      transcurridos), F (fin). Cada miembro: nombre^voc^vida%^maná%^vivo^carga  (carga: lanzamiento en curso o vacío)
--   «S» quita el HUD
-- Opcode 136 (marcador final):
--   «F|resultado^modo^mapa^duracion^ratingAntes^ratingDespues^puntos|filas»  resultado V/D/E desde TU equipo;
--      filas: equipo(A/B, A = el tuyo)^nombre^voc^daño^curación^derribos^caído^cambioRating~…
--   «X» lo cierra · cliente → «S» salir ya de la arena

PvpArena = PvpArena or {}
local A = PvpArena
local P = Pvp

A.OP_HUD, A.OP_FIN = 135, 136
A.TICK = 500
A.PREPARACION_MS = 30000
A.CENIZA_MS = 8 * 60000
A.CENIZA_CADA = 2000
A.CENIZA_PCT = { 2, 1 } -- % de la vida máxima del primer golpe y lo que crece cada golpe
A.MAX_MS = 15 * 60000
A.FIN_MS = 45000
A.BARRERA = 27309
A.FILAS = { arena_patio = { 9 }, arena_cantera = { 11 } }
A.PUNTOS = { victoria = 40, derrota = 15, empate = 20, porTam = 5 } -- + porTam × (tam - 2): 3v3 y 4v4 dan algo más
A.NOMBRE_MODO = { arena2 = "Arena 2c2", arena3 = "Arena 3c3", arena4 = "Arena 4c4" }

A.partidas = A.partidas or {} -- [id] = partida
A.porGuid = A.porGuid or {} -- [guid] = partida
A.serie = A.serie or 0
local mapas = {} -- ids de plantilla cargables

local log, aviso, limpio = P.log, P.aviso, P.limpio

local function ahora()
	return systemTime()
end

function A.enPartida(player)
	local m = player and A.porGuid[player:getGuid()]
	return m ~= nil and m.fase ~= "F" and m.copia:contiene(player:getPosition())
end

local function rel(m, r)
	return m.copia:pos(r.x, r.y, r.z)
end

local function jug(m, guid)
	local j = m.jugadores[guid]
	return j and Player(j.nombre) or nil
end

local function todos(m)
	local l = {}
	for guid, j in pairs(m.jugadores) do
		local p = Player(j.nombre)
		if p then
			l[#l + 1] = p
		end
	end
	return l
end

local function avisarTodos(m, texto)
	for _, p in ipairs(todos(m)) do
		aviso(p, texto)
	end
end

local function puertas(m, cerrar)
	local plano = ArenasPlano[m.mapa]
	for _, lado in ipairs({ plano.puertaA, plano.puertaB }) do
		for _, r in ipairs(lado) do
			local pos = rel(m, r)
			local t = Tile(pos)
			local b = t and t:getItemById(A.BARRERA)
			if cerrar and t and not b then
				Game.createItem(A.BARRERA, 1, pos)
			elseif not cerrar and b then
				b:remove()
				pos:sendMagicEffect(CONST_ME_POFF)
			end
		end
	end
end

local MALOS = { CONDITION_POISON, CONDITION_FIRE, CONDITION_ENERGY, CONDITION_BLEEDING, CONDITION_PARALYZE, CONDITION_CURSED,
	CONDITION_DROWN, CONDITION_FREEZING, CONDITION_DAZZLED }

local function sanar(p)
	for _, c in ipairs(MALOS) do
		p:removeCondition(c)
	end
	p:addHealth(p:getMaxHealth() - p:getHealth())
	p:addMana(p:getMaxMana() - p:getMana())
end

local pacifico = Condition(CONDITION_PACIFIED, CONDITIONID_DEFAULT)
pacifico:setParameter(CONDITION_PARAM_SUBID, P.SUB_PACIFICO)
pacifico:setParameter(CONDITION_PARAM_TICKS, A.MAX_MS + A.FIN_MS)

-- ── Estado ──────────────────────────────────────────────────────────────────────────────────────────────────────
local function vivosDe(m, equipo)
	local n = 0
	for guid, j in pairs(m.jugadores) do
		if j.equipo == equipo and j.vivo then
			n = n + 1
		end
	end
	return n
end

local function filaHud(m, guid, j)
	local p = Player(j.nombre)
	local vida, mana, carga = 0, 0, ""
	if p and j.vivo then
		vida = math.floor(100 * p:getHealth() / math.max(1, p:getMaxHealth()) + 0.5)
		mana = math.floor(100 * p:getMana() / math.max(1, p:getMaxMana()) + 0.5)
		carga = Lanzamiento and Lanzamiento.carga and Lanzamiento.carga(p) or ""
	end
	return table.concat({ limpio(j.nombre), j.voc, vida, mana, j.vivo and 1 or 0, limpio(carga) }, "^")
end

local function enviarHud(m)
	local seg
	if m.fase == "P" then
		seg = math.max(0, math.ceil((m.inicio + A.PREPARACION_MS - ahora()) / 1000))
	else
		seg = math.floor((ahora() - (m.combate or m.inicio)) / 1000)
	end
	local filas = { A = {}, B = {} }
	for guid, j in pairs(m.jugadores) do
		table.insert(filas[j.equipo], filaHud(m, guid, j))
	end
	local cab = table.concat({ limpio(ArenasPlano[m.mapa].nombre), limpio(A.NOMBRE_MODO[m.modo] or m.modo), m.fase, seg, m.ceniza and 1 or 0 }, "^")
	local txt = {
		A = ("H|%s|%s|%s"):format(cab, table.concat(filas.A, "~"), table.concat(filas.B, "~")),
		B = ("H|%s|%s|%s"):format(cab, table.concat(filas.B, "~"), table.concat(filas.A, "~")),
	}
	for guid, j in pairs(m.jugadores) do
		local p = Player(j.nombre)
		if p and m.copia:contiene(p:getPosition()) then
			p:sendExtendedOpcode(A.OP_HUD, txt[j.equipo])
		end
	end
end

-- ── Caer, desertar, terminar ────────────────────────────────────────────────────────────────────────────────────
local function caer(m, p, matador)
	local j = m.jugadores[p:getGuid()]
	if not j or not j.vivo then
		return
	end
	j.vivo = false
	local mj = matador and m.jugadores[matador:getGuid()]
	if mj and mj ~= j then
		mj.derribos = mj.derribos + 1
	end
	if Lanzamiento then
		Lanzamiento.cancelar(p)
	end
	p:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
	sanar(p)
	p:addCondition(pacifico)
	p:setGhostMode(true)
	aviso(p, "Has caído. Miras el resto de la ronda como espectador (nadie te ve y no puedes atacar).")
	for _, q in ipairs(todos(m)) do
		if q ~= p then
			aviso(q, ("%s ha caído%s."):format(j.nombre, mj and mj ~= j and (" a manos de " .. mj.nombre) or ""))
		end
	end
	log("partida {}: cae {}", m.id, j.nombre)
end

local function devolver(m, guid)
	local j = m.jugadores[guid]
	local p = j and Player(j.nombre)
	if not p or j.fuera then
		return
	end
	j.fuera = true
	p:setGhostMode(false)
	p:removeCondition(CONDITION_PACIFIED, CONDITIONID_DEFAULT, P.SUB_PACIFICO)
	p:removeCondition(CONDITION_INFIGHT)
	sanar(p)
	p:sendExtendedOpcode(A.OP_HUD, "S")
	p:sendExtendedOpcode(A.OP_FIN, "X")
	if m.copia:contiene(p:getPosition()) then
		local destino = j.origen or p:getTown():getTemplePosition()
		if Viaje and Viaje.escena then Viaje.escena({ p }, "Saliendo de", ArenasPlano[m.mapa] and ArenasPlano[m.mapa].nombre or "la arena", m.mapa) end -- viaje.lua
		p:teleportTo(destino)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
	end
	A.porGuid[guid] = nil
end

local function cerrar(m)
	if not A.partidas[m.id] then
		return
	end
	for guid in pairs(m.jugadores) do
		devolver(m, guid)
		A.porGuid[guid] = nil
	end
	A.partidas[m.id] = nil
	Instancias.cerrar(m.copia, Position(1512, 1391, 7))
	log("partida {} cerrada", m.id)
end

local function terminar(m, ganador)
	m.fase, m.fin = "F", ahora()
	local guids = { A = {}, B = {} }
	for guid, j in pairs(m.jugadores) do
		table.insert(guids[j.equipo], guid)
	end
	local cambios = P.resolverRating(m.modo, guids.A, guids.B, ganador == "A" and 1 or ganador == "B" and 0 or 0.5)
	local tam = P.modos[m.modo] and P.modos[m.modo].tam or 2
	local extra = A.PUNTOS.porTam * (tam - 2)
	for guid, j in pairs(m.jugadores) do
		local p = Player(j.nombre)
		local res = ganador == "E" and "E" or (ganador == j.equipo and "V" or "D")
		j.resultado = res
		local base = res == "V" and A.PUNTOS.victoria or res == "D" and A.PUNTOS.derrota or A.PUNTOS.empate
		j.puntos = 0
		if p and not j.desertor then
			j.puntos = P.sumar(p, "arena", base + extra)
			p:save()
		end
		j.cambio = cambios[guid]
	end
	local duracion = math.floor((m.fin - (m.combate or m.inicio)) / 1000)
	-- marcador: el equipo del que lo mira va primero (A)
	for guid, j in pairs(m.jugadores) do
		local p = Player(j.nombre)
		if p then
			local filas = {}
			for g2, k in pairs(m.jugadores) do
				local c = k.cambio or { antes = 0, despues = 0 }
				filas[#filas + 1] = table.concat({ k.equipo == j.equipo and "A" or "B", limpio(k.nombre), k.voc, k.danio, k.cura, k.derribos,
					k.vivo and 0 or 1, c.despues - c.antes }, "^")
			end
			local c = j.cambio or { antes = 0, despues = 0 }
			p:sendExtendedOpcode(A.OP_FIN, ("F|%s^%s^%s^%d^%d^%d^%d|%s"):format(j.resultado, limpio(A.NOMBRE_MODO[m.modo] or m.modo),
				limpio(ArenasPlano[m.mapa].nombre), duracion, c.antes, c.despues, j.puntos, table.concat(filas, "~")))
			aviso(p, j.resultado == "V" and "¡Victoria!" or j.resultado == "D" and "Derrota." or "Empate.")
		end
	end
	enviarHud(m)
	local nombres = { A = {}, B = {} }
	for guid, j in pairs(m.jugadores) do
		table.insert(nombres[j.equipo], j.nombre)
	end
	pcall(db.query, ("INSERT INTO `otmmo_pvp_partidas` (`temporada`, `modo`, `mapa`, `inicio`, `duracion`, `resultado`, `equipo_a`, `equipo_b`) VALUES (%d, %s, %s, %d, %d, %s, %s, %s)")
		:format(P.TEMPORADA, db.escapeString(m.modo), db.escapeString(m.mapa), m.inicioOs, duracion, db.escapeString(ganador),
			db.escapeString(table.concat(nombres.A, ", "):sub(1, 255)), db.escapeString(table.concat(nombres.B, ", "):sub(1, 255))))
	log("partida {} ({} en {}): gana {} tras {} s", m.id, m.modo, m.mapa, ganador, duracion)
end

local function ceniza(m)
	m.cenizaN = (m.cenizaN or 0) + 1
	local pct = A.CENIZA_PCT[1] + A.CENIZA_PCT[2] * (m.cenizaN - 1)
	for guid, j in pairs(m.jugadores) do
		local p = j.vivo and Player(j.nombre)
		if p then
			local d = math.max(1, math.floor(p:getMaxHealth() * pct / 100))
			doTargetCombatHealth(0, p, COMBAT_FIREDAMAGE, -d, -d, CONST_ME_HITBYFIRE)
		end
	end
end

local function tickPartida(m)
	local t = ahora()
	-- quien ya no está (desconectado o fuera de la copia: un teletransporte, la Piedra de Hogar) sale de la partida; si
	-- seguía en pie antes del final, cuenta como caído y es desertor
	for guid, j in pairs(m.jugadores) do
		local p = Player(j.nombre)
		if not j.fuera and (not p or not m.copia:contiene(p:getPosition())) then
			if j.vivo and m.fase ~= "F" then
				j.vivo = false
				avisarTodos(m, j.nombre .. " abandonó la arena.")
				if p and not j.desertor then
					j.desertor = true
					P.marcarDesertor(p)
				end
			end
			if p then
				devolver(m, guid)
			else
				j.fuera, A.porGuid[guid] = true, nil
			end
		end
	end
	if m.fase == "P" then
		if t >= m.inicio + A.PREPARACION_MS then
			m.fase, m.combate = "C", t
			puertas(m, false)
			avisarTodos(m, "¡Las puertas se abren! Último equipo en pie gana.")
		end
	elseif m.fase == "C" then
		if not m.ceniza and t >= m.combate + A.CENIZA_MS then
			m.ceniza, m.proximaCeniza = true, t
			avisarTodos(m, "Ceniza que asfixia: la arena se llena de ceniza y cada vez quema más.")
		end
		if m.ceniza and t >= m.proximaCeniza then
			m.proximaCeniza = t + A.CENIZA_CADA
			ceniza(m)
		end
		local va, vb = vivosDe(m, "A"), vivosDe(m, "B")
		if va == 0 or vb == 0 or t >= m.combate + A.MAX_MS then
			terminar(m, (va == 0 and vb == 0) and "E" or va == 0 and "B" or vb == 0 and "A" or "E")
			return
		end
	elseif m.fase == "F" then
		if t >= m.fin + A.FIN_MS then
			return cerrar(m)
		end
		return
	end
	if t >= (m.hudEn or 0) then
		m.hudEn = t + 1000
		enviarHud(m)
	end
end

local function tick()
	for id, m in pairs(A.partidas) do
		local ok, err = pcall(tickPartida, m)
		if not ok then
			logger.error("[PvP] arena {}: {}", id, tostring(err))
		end
	end
	addEvent(tick, A.TICK)
end

-- ── Empezar ─────────────────────────────────────────────────────────────────────────────────────────────────────
function A.iniciar(modo, equipoA, equipoB)
	local mapa = mapas[math.random(#mapas)]
	local nombres = { A = {}, B = {} }
	for _, p in ipairs(equipoA) do
		nombres.A[#nombres.A + 1] = p:getName()
	end
	for _, p in ipairs(equipoB) do
		nombres.B[#nombres.B + 1] = p:getName()
	end
	Instancias.abrir(mapa, function(copia, motivo)
		if not copia then
			log("arena {}: no se pudo abrir ({})", mapa, tostring(motivo))
			for _, lado in pairs(nombres) do
				for _, n in ipairs(lado) do
					local p = Player(n)
					if p then
						aviso(p, "La arena no está disponible ahora mismo. Vuelve a apuntarte en unos minutos.")
					end
				end
			end
			return
		end
		A.serie = A.serie + 1
		local m = { id = A.serie, modo = modo, mapa = mapa, copia = copia, jugadores = {}, fase = "P", inicio = ahora(), inicioOs = os.time() }
		A.partidas[m.id] = m
		puertas(m, true)
		local plano = ArenasPlano[mapa]
		for equipo, lado in pairs(nombres) do
			for i, n in ipairs(lado) do
				local p = Player(n)
				if p then
					m.jugadores[p:getGuid()] = { nombre = n, equipo = equipo, voc = p:getVocation():getId(), vivo = true, danio = 0, cura = 0,
						derribos = 0, origen = p:getPosition() }
					A.porGuid[p:getGuid()] = m
					p:registerEvent("PvpArenaCaer")
					p:registerEvent("PvpArenaVida")
					p:registerEvent("PvpArenaOpcode")
					local s = (equipo == "A" and plano.salidaA or plano.salidaB)
					local destino = rel(m, s[(i - 1) % #s + 1])
					if Viaje and Viaje.escena then Viaje.escena({ p }, "Entrando en", plano.nombre, mapa) end -- viaje.lua
					p:teleportTo(destino)
					destino:sendMagicEffect(CONST_ME_TELEPORT)
					sanar(p)
					aviso(p, ("%s · %s. Preparación: %d s. Gana el último equipo en pie."):format(A.NOMBRE_MODO[modo] or modo, plano.nombre, A.PREPARACION_MS / 1000))
					if Cine then
						Cine.escena({ p }, { { en = 300, titulo = { plano.nombre, A.NOMBRE_MODO[modo] or modo, 3500 } } })
					end
				end
			end
		end
		log("partida {} ({}) en {} {}:{}: {} contra {}", m.id, modo, mapa, copia.fila, copia.col, #nombres.A, #nombres.B)
		enviarHud(m)
	end)
end

-- ── Combate dentro de la arena ──────────────────────────────────────────────────────────────────────────────────
local function enMismaPartida(a, b)
	local ma, mb = A.porGuid[a:getGuid()], A.porGuid[b:getGuid()]
	if ma and ma == mb then
		return ma
	end
end

-- Fuego amigo, preparación y espectadores: no se puede atacar.
local objetivo = EventCallback("PvpArenaObjetivo")
function objetivo.creatureOnTargetCombat(attacker, target)
	local a = P.jugadorDe(attacker)
	local t = target and P.jugadorDe(target)
	if not a and not (target and target:isPlayer() and A.porGuid[target:getGuid()]) then
		return RETURNVALUE_NOERROR
	end
	local m = (a and A.porGuid[a:getGuid()]) or (t and A.porGuid[t:getGuid()])
	if not m or not ((a and m.copia:contiene(a:getPosition())) or (t and m.copia:contiene(t:getPosition()))) then
		return RETURNVALUE_NOERROR
	end
	if m.fase ~= "C" then
		return RETURNVALUE_YOUMAYNOTATTACKTHISPLAYER
	end
	local ja, jt = a and m.jugadores[a:getGuid()], t and m.jugadores[t:getGuid()]
	if (ja and not ja.vivo) or (jt and not jt.vivo) then
		return RETURNVALUE_YOUMAYNOTATTACKTHISPLAYER
	end
	if ja and jt and ja.equipo == jt.equipo then
		return RETURNVALUE_YOUMAYNOTATTACKTHISPLAYER
	end
	return RETURNVALUE_NOERROR
end
objetivo:register()

-- El mismo filtro sobre el golpe ya calculado: los hechizos de clase que pegan con doTargetCombatHealth no pasan por
-- creatureOnTargetCombat. Daño: nada en la preparación, entre compañeros ni de/a espectadores. Curas: ni de espectadores
-- ni al equipo rival.
local filtro = EventCallback("PvpArenaFiltro")
function filtro.creatureOnCombat(caster, target, damage)
	if not (damage and target and target:isPlayer()) then
		return
	end
	local a = P.jugadorDe(caster)
	local m = A.porGuid[target:getGuid()]
	if not m or not m.copia:contiene(target:getPosition()) or (a and A.porGuid[a:getGuid()] ~= m) then
		return
	end
	local jt, ja = m.jugadores[target:getGuid()], a and m.jugadores[a:getGuid()]
	local cura = damage.primary.type == COMBAT_HEALING
	local bloquear
	if cura then
		bloquear = ja ~= nil and (not ja.vivo or not jt.vivo or ja.equipo ~= jt.equipo)
	else
		bloquear = m.fase ~= "C" or not jt.vivo or (ja ~= nil and (not ja.vivo or (ja.equipo == jt.equipo and a ~= target)))
	end
	if bloquear then
		damage.primary.value, damage.secondary.value = 0, 0
	end
end
filtro:register()

-- Daño y curación para el marcador (después de armaduras y atributos).
local vida = CreatureEvent("PvpArenaVida")
function vida.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	local m = creature:isPlayer() and A.porGuid[creature:getGuid()]
	local a = P.jugadorDe(attacker)
	local ja = m and a and m.jugadores[a:getGuid()]
	if ja and m.fase == "C" then
		if ptipo == COMBAT_HEALING then
			local falta = creature:getMaxHealth() - creature:getHealth()
			ja.cura = ja.cura + math.min(math.max(primary, 0), falta)
		elseif a ~= creature then
			ja.danio = ja.danio + math.min(math.abs(primary) + math.abs(secondary), creature:getHealth())
		end
	end
	return primary, ptipo, secondary, stipo
end
vida:register()

local muerte = CreatureEvent("PvpArenaCaer")
function muerte.onPrepareDeath(creature, killer)
	local p = creature:getPlayer()
	local m = p and A.porGuid[p:getGuid()]
	if not m or not m.copia:contiene(p:getPosition()) then
		return true
	end
	if m.fase == "C" then
		caer(m, p, P.jugadorDe(killer))
	else
		sanar(p)
	end
	return false
end
muerte:register()

local opFin = CreatureEvent("PvpArenaOpcode")
function opFin.onExtendedOpcode(player, op, buffer)
	if op ~= A.OP_FIN or buffer ~= "S" then
		return
	end
	local m = A.porGuid[player:getGuid()]
	if m and m.fase == "F" then
		devolver(m, player:getGuid())
	end
end
opFin:register()

local salida = CreatureEvent("PvpArenaLogout")
function salida.onLogout(player)
	local m = A.porGuid[player:getGuid()]
	if m and m.fase == "F" then
		devolver(m, player:getGuid())
	elseif m then
		local j = m.jugadores[player:getGuid()]
		if j and j.vivo or m.fase == "P" then
			j.desertor = true
			P.marcarDesertor(player)
		end
		j.vivo = false
		devolver(m, player:getGuid())
	end
	return true
end
salida:register()

local entrada = CreatureEvent("PvpArenaLogin")
function entrada.onLogin(player)
	player:registerEvent("PvpArenaLogout")
	return true
end
entrada:register()

-- ── Arranque ────────────────────────────────────────────────────────────────────────────────────────────────────
local arranque = GlobalEvent("PvpArenaArranque")
function arranque.onStartup()
	for _, id in ipairs({ "arena_patio", "arena_cantera" }) do
		local plano = ArenasPlano and ArenasPlano[id]
		local f = io.open(Instancias.RUTA .. id .. ".otbm", "rb")
		if f and plano then
			f:close()
			Instancias.registrar(id, { plantilla = id .. ".otbm", filas = A.FILAS[id], cada = 2, ancho = plano.lado, alto = plano.lado,
				pisos = plano.pisos, llegada = plano.llegada, precargar = 1 })
			Instancias.precargar(id, 1)
			mapas[#mapas + 1] = id
		end
	end
	log("arenas: {} plantillas ({})", #mapas, #mapas > 0 and table.concat(mapas, ", ") or "sin publicar")
	local function disponible()
		return #mapas == 0 and "Arenas sin publicar" or nil
	end
	for _, n in ipairs({ 2, 3, 4 }) do
		P.registrarModo("arena" .. n, { nombre = A.NOMBRE_MODO["arena" .. n], tipo = "A", tam = n, nivel = { 100, 100 }, disponible = disponible,
			iniciar = A.iniciar })
	end
	addEvent(tick, A.TICK)
	return true
end
arranque:register()

-- Para probar (MODO_PRUEBAS o el arnés; personajes Qa/Prueba/Kit): !arena estado
local cmd = TalkAction("!arena")
function cmd.onSay(player, words, param)
	local nombre = player:getName()
	if not ((MODO_PRUEBAS or PRUEBA_JUEGO) and (nombre:find("^Qa ") or nombre:find("^Prueba ") or nombre:find("^Kit"))) then
		return false
	end
	if param == "ceniza" then -- adelanta la Ceniza que asfixia de su partida
		local m = A.porGuid[player:getGuid()]
		if m and m.fase == "C" then
			m.combate = ahora() - A.CENIZA_MS
		end
	end
	local l = {}
	for id, m in pairs(A.partidas) do
		l[#l + 1] = ("#%d %s %s fase %s vivos %d-%d"):format(id, m.modo, m.mapa, m.fase, vivosDe(m, "A"), vivosDe(m, "B"))
	end
	aviso(player, #l > 0 and table.concat(l, " | ") or "Sin partidas.")
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
