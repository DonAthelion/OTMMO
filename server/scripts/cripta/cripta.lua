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
	PORTAL = Position(1556, 1432, 7), -- en el malecón del puerto de Vigilia
	AID_PORTAL = 45001,
	AID_SALIDA = 45002,
	ITEM_PORTAL = 1949, -- «magic forcefield»
	ITEM_COLUMNA = 2152, -- «stone pillar»; la cobertura la da el actionid LineaVision.AID_COBERTURA
	ITEM_BARRERA = 25798, -- «energy barrier»: sella la sala del trono durante el combate (no caduca, da luz)
	ITEM_LUZ = 171, -- «coal basin»: luz 8 anaranjada (bajo tierra no hay otra luz que la del jugador)
	RADIO_GRUPO = 5, -- los del grupo a esta distancia del portal entran con el líder
	MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000, -- tiempo máximo de una instancia
	VACIA_MAX = 5 * 60 * 1000, -- sin nadie dentro este tiempo: se cierra (margen para quien sale con !salir o se desconecta; quien muere ya no vuelve)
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
	columnas = { { 62, 7 }, { 62, 15 }, { 58, 11 } },
	sello = { { 54, 10 }, { 54, 11 }, { 54, 12 } }, -- final del pasillo que entra al trono -- cobertura del Grito Sepulcral (LineaVision)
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
	local destino = town and town:getTemplePosition() or Position(1512, 1397, 7)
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

local function encuentro(inst)
	return "cripta" .. inst.copia
end

-- tipoZona: color del suelo en el cliente (Avisos.ZONAS), PELIGRO por defecto.
local function marcar(inst, origenId, casillas, avisoMs, golpe, tipoZona)
	local zona = Avisos.zona({ encuentro = encuentro(inst), tipo = tipoZona or "PELIGRO", ms = avisoMs, casillas = casillas,
		jugadores = miembrosEnLinea(inst) })
	inst.marcas[#inst.marcas + 1] = { origen = origenId, casillas = casillas, en = ahora() + avisoMs, golpe = golpe, zona = zona }
end

local function limpiarMarcas(inst)
	for _, m in ipairs(inst.marcas) do
		Avisos.cancelar(m.zona)
	end
	inst.marcas = {}
end

local function golpear(marca)
	Avisos.cancelar(marca.zona)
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
			quedan[#quedan + 1] = m -- el suelo lo pinta el cliente (Avisos.zona)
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

-- Cinemáticas y objetivos (estilo FFXIV) ---------------------------------------------------------------
-- Solo presentación (combate/cine.lua). El encuentro no espera a las escenas para nada.

local REY_LOOK = 300

local function objetivos(inst)
	Cine.objetivos(miembrosEnLinea(inst), "La Cripta del Rey Hueco", {
		{ "Derrota a la Guardia de Huesos", inst.hecho.guardia },
		{ "Supera el Osario", inst.hecho.osario },
		{ "Derrota al Rey Hueco", inst.hecho.rey },
	})
end

local function revisarObjetivos(inst)
	local cambio = false
	if not inst.hecho.guardia and not Creature(inst.capitanId or 0) then
		inst.hecho.guardia, cambio = true, true
	end
	if not inst.hecho.osario and not Creature(inst.campeonId or 0) then
		inst.hecho.osario, cambio = true, true
	end
	if cambio then
		objetivos(inst)
		Cine.dialogo(miembrosEnLinea(inst), "Rey Hueco", REY_LOOK,
			inst.hecho.osario and "El campeón cae… como cayeron todos. Vengan. Alguien tiene que sostenerla…" or "Huesos que montan guardia… sin recordar para quién.", 4000)
	end
end

local function sellar(inst, si)
	for _, rel in ipairs(P.sello) do
		local p = pos(inst.copia, rel)
		local t = Tile(p)
		local b = t and t:getItemById(CFG.ITEM_BARRERA)
		if si and t and not b then
			Game.createItem(CFG.ITEM_BARRERA, 1, p)
			p:sendMagicEffect(CONST_ME_ENERGYAREA)
		elseif not si and b then
			b:remove()
			p:sendMagicEffect(CONST_ME_POFF)
		end
	end
end

-- Presentación del jefe la primera vez que alguien pisa el trono: franjas, la cámara va al rey, su nombre
-- y su frase; luego vuelve todo. Dura unos 5 s.
local function presentarRey(inst)
	local rey = Creature(inst.reyId or 0)
	if inst.presentado or not rey then
		return
	end
	inst.presentado = true
	local j = miembrosEnLinea(inst)
	Cine.escena(j, {
		{ en = 0, franjas = true },
		{ en = 100, camara = rey:getPosition(), ms = 900 },
		{ en = 900, titulo = { "Rey Hueco", "Eco de un juramento", 3200 } },
		{ en = 1400, dialogo = { "Rey Hueco", REY_LOOK, "¿Quién… me llama? No recuerdo… el nombre. Solo la promesa.", 3800 } },
		{ en = 5000, camara = false },
		{ en = 5200, franjas = false },
	})
end

-- Encuentro 2: el Campeón Caído carga en línea cada 12 s (aviso de 2 s) -----------------------------

local CAMPEON = { CADA = 12000, AVISO = 2000, LARGO = 6, MIN = 70, MAX = 140 } -- pensado para nivel 18-22 (antes 40-80); la dungeon pasó a 22-26: el ajuste va en dungeon_balance.lua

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
	TRANSICION = 3000,
	FASE_2 = 70, FASE_3 = 35, -- % de vida
	ESPACIO = 5000, -- ms entre habilidades (fase 3: baja con la Furia hasta ESPACIO_MIN)
	ESPACIO_MIN = 2500, FURIA = 400,
	MARCA_BASE = 6, MARCA_TOPE = 14,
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

local function casillasTrono(inst)
	local lista = {}
	for x = TRONO[1], TRONO[3] do
		for y = TRONO[2], TRONO[4] do
			local p = pos(inst.copia, { x, y })
			local t = Tile(p)
			if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
				lista[#lista + 1] = p
			end
		end
	end
	return lista
end

local function menos(lista, quien)
	local r = {}
	for _, p in ipairs(lista) do
		if p:getId() ~= quien:getId() then
			r[#r + 1] = p
		end
	end
	return r
end

-- Habilidades del Rey Hueco (BOSS_REY_HUECO.md). inicio() anuncia y guarda datos en `c`, fin() resuelve.
-- Toda pista visual (banda, barras, suelo) sale de las MISMAS casillas/objetivos con que se resuelve.
local HAB = {}

HAB.golpe = { -- Golpe del Monarca: cono delante del rey; se evita apartándose del frente
	nombre = "Golpe del Monarca", icono = "golpe", canaliza = 1500,
	inicio = function(inst, rey, j, c)
		marcar(inst, rey:getId(), cono(rey), 1500, { tipo = COMBAT_PHYSICALDAMAGE, min = 70, max = 140, efecto = CONST_ME_HITAREA }) -- antes 40-80
	end,
	fin = function() end,
}

HAB.mazazo = { -- Mazazo del Monarca: al objetivo; ¡DEFIÉNDETE! (Muro de Escudos lo reduce)
	nombre = "Mazazo del Monarca", tipo = "DEFIENDETE", icono = "mazazo", canaliza = 3000,
	inicio = function(inst, rey, j, c)
		local t = rey:getTarget()
		local obj = nil
		for _, p in ipairs(j) do
			if t and p:getId() == t:getId() then obj = p end
		end
		for _, p in ipairs(j) do
			if not obj and Combate.rol(p) == "tanque" then obj = p end
		end
		obj = obj or j[1]
		c.objetivo = obj:getId()
		c.avisos = {
			Avisos.anunciar({ encuentro = encuentro(inst), tipo = "DEFIENDETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = { obj } }),
			Avisos.secundario({ encuentro = encuentro(inst), texto = c.h.nombre .. " sobre " .. obj:getName(), ms = c.h.canaliza, jugadores = menos(j, obj) }),
			Avisos.zona({ encuentro = encuentro(inst), tipo = "DEFIENDETE", ms = c.h.canaliza, sigue = obj, radio = 1, jugadores = j }),
		}
	end,
	fin = function(inst, rey, j, c)
		local obj = Player(c.objetivo)
		if obj and enRect(inst.copia, obj:getPosition(), TRONO) then
			local usada = Combate.golpe(rey, obj, { 45, 55 }, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, { "muro" })
			aviso(obj, usada and (usada .. " absorbe parte del Mazazo.") or "El Mazazo te golpea de lleno: no te defendiste.")
		end
	end,
}

HAB.grito = { -- Grito Sepulcral: desde el trono; ¡ESCÓNDETE! tras una columna
	nombre = "Grito Sepulcral", tipo = "ESCONDETE", icono = "grito", canaliza = 4000,
	inicio = function(inst, rey, j, c)
		c.origen = pos(inst.copia, P.rey)
		rey:teleportTo(c.origen, true) -- grita desde el trono: el origen no se mueve durante la canalización
		rey:say("Silencio! Que no se apague!", TALKTYPE_MONSTER_YELL)
		local peligro, seguras = {}, {}
		for _, p in ipairs(casillasTrono(inst)) do
			if LineaVision.expuesto(c.origen, p) then peligro[#peligro + 1] = p else seguras[#seguras + 1] = p end
		end
		c.avisos = {
			Avisos.anunciar({ encuentro = encuentro(inst), tipo = "ESCONDETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = j }),
			Avisos.zona({ encuentro = encuentro(inst), tipo = "PELIGRO", ms = c.h.canaliza, casillas = peligro, jugadores = j }),
			Avisos.zona({ encuentro = encuentro(inst), tipo = "SEGURO", ms = c.h.canaliza, casillas = seguras, jugadores = j }),
		}
	end,
	fin = function(inst, rey, j, c)
		c.origen:sendMagicEffect(CONST_ME_MORTAREA)
		for _, p in ipairs(jugadoresEnTrono(inst)) do
			if LineaVision.expuesto(c.origen, p:getPosition()) then
				Combate.golpe(rey, p, { 30, 40 }, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, {})
				aviso(p, "El Grito Sepulcral te alcanzo: no estabas a cubierto.")
			else
				p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			end
		end
	end,
}

HAB.llamado = { -- Llamado de los Muertos: dos siervos; mientras vivan, el rey recibe la mitad de daño
	nombre = "Llamado de los Muertos", icono = "llamado", canaliza = 2000,
	inicio = function(inst, rey, j, c)
		rey:say("Levantense! La guardia no termina!", TALKTYPE_MONSTER_YELL)
		c.avisos = { Avisos.secundario({ encuentro = encuentro(inst), texto = "Llamado de los Muertos: ¡cambia de objetivo a los siervos!", ms = c.h.canaliza, jugadores = j }) }
	end,
	fin = function(inst, rey, j, c)
		inst.ronda = inst.ronda + 1
		for i = 1, 2 do
			local punto = P.siervos[((inst.ronda * 2 + i) % #P.siervos) + 1]
			local s = DungeonBalance.crear("cripta", "Siervo Hueco", pos(inst.copia, punto), false, true)
			if s then
				inst.siervos[#inst.siervos + 1] = s:getId()
			end
		end
		avisarGrupo(inst, "El Rey Hueco invoca siervos: mientras vivan, recibe la mitad de dano.")
	end,
}

HAB.maldicion = { -- Maldición del Sepulcro: ¡INTERRUMPE! (Golpe Aturdidor); si no, daña a todos
	nombre = "Maldición del Sepulcro", tipo = "INTERRUMPE", icono = "maldicion", canaliza = 3000,
	inicio = function(inst, rey, j, c)
		local cortan, otros = {}, {}
		for _, p in ipairs(j) do
			local rol = Combate.rol(p)
			if rol == "tanque" or rol == "danio" then cortan[#cortan + 1] = p else otros[#otros + 1] = p end
		end
		if #cortan == 0 then cortan, otros = j, {} end
		c.avisos = {
			Avisos.anunciar({ encuentro = encuentro(inst), tipo = "INTERRUMPE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = cortan }),
			Avisos.secundario({ encuentro = encuentro(inst), texto = c.h.nombre .. ": prepara curación", ms = c.h.canaliza, jugadores = otros }),
			Avisos.zona({ encuentro = encuentro(inst), tipo = "INTERRUMPE", ms = c.h.canaliza, casillas = casillasTrono(inst), jugadores = j }),
		}
		Combate.registrarInterrumpible(rey, function(fuente)
			c.interrumpida = fuente and fuente:getName() or "alguien"
			inst.cast.hasta = ahora() -- se resuelve en el próximo tick
			return true
		end)
	end,
	fin = function(inst, rey, j, c)
		Combate.quitarInterrumpible(rey)
		if c.interrumpida then
			avisarGrupo(inst, c.interrumpida .. " interrumpe la Maldicion del Sepulcro.")
			logger.info("[Cripta] copia {}: Maldicion interrumpida por {}", inst.copia, c.interrumpida)
			return
		end
		for _, p in ipairs(jugadoresEnTrono(inst)) do
			Combate.golpe(rey, p, { 20, 25 }, COMBAT_DEATHDAMAGE, CONST_ME_SMALLCLOUDS, {})
		end
		avisarGrupo(inst, "Nadie interrumpio la Maldicion del Sepulcro: los alcanza a todos.")
	end,
}

HAB.marca = { -- Marca de la Muerte: ¡ALÉJATE DE TUS COMPAÑEROS! Explota en 3x3 alrededor del marcado
	nombre = "Marca de la Muerte", tipo = "SEPARENSE", icono = "marca", canaliza = 5000,
	inicio = function(inst, rey, j, c)
		local candidatos = {}
		for _, p in ipairs(j) do
			if Combate.rol(p) ~= "tanque" then candidatos[#candidatos + 1] = p end
		end
		if #candidatos == 0 then candidatos = j end
		local obj = candidatos[math.random(#candidatos)]
		c.objetivo = obj:getId()
		c.avisos = {
			Avisos.anunciar({ encuentro = encuentro(inst), tipo = "SEPARENSE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = { obj } }),
			Avisos.secundario({ encuentro = encuentro(inst), texto = c.h.nombre .. " sobre " .. obj:getName() .. ": ¡aléjate de él!", ms = c.h.canaliza, jugadores = menos(j, obj) }),
			Avisos.zona({ encuentro = encuentro(inst), tipo = "SEPARENSE", ms = c.h.canaliza, sigue = obj, radio = 1, jugadores = j }),
		}
	end,
	fin = function(inst, rey, j, c)
		local obj = Player(c.objetivo)
		if not obj then return end
		local o = obj:getPosition()
		for dx = -1, 1 do
			for dy = -1, 1 do
				Position(o.x + dx, o.y + dy, o.z):sendMagicEffect(CONST_ME_MORTAREA)
			end
		end
		for _, p in ipairs(jugadoresEnTrono(inst)) do
			local q = p:getPosition()
			if q.z == o.z and math.abs(q.x - o.x) <= 1 and math.abs(q.y - o.y) <= 1 then
				if p:getId() == obj:getId() then
					Combate.golpe(rey, p, { 15, 20 }, COMBAT_DEATHDAMAGE, CONST_ME_NONE, {})
				else
					Combate.golpe(rey, p, { 40, 50 }, COMBAT_DEATHDAMAGE, CONST_ME_NONE, {})
					aviso(p, "Estabas junto al marcado: la Marca de la Muerte te alcanza.")
				end
			end
		end
	end,
}

HAB.estallido = { -- Estallido de la Cripta: ¡SAL DEL ÁREA! Una casilla bajo cada jugador + varias al azar
	nombre = "Estallido de la Cripta", tipo = "MUEVETE", icono = "estallido", canaliza = 2500,
	inicio = function(inst, rey, j, c)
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
		for _, p in ipairs(j) do
			anadir(p:getPosition())
		end
		local objetivo = #casillas + n
		for _ = 1, n * 3 do
			if #casillas >= objetivo then break end
			anadir(pos(inst.copia, { math.random(TRONO[1], TRONO[3]), math.random(TRONO[2], TRONO[4]) }))
		end
		c.avisos = { Avisos.anunciar({ encuentro = encuentro(inst), tipo = "MUEVETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = j }) }
		marcar(inst, rey:getId(), casillas, c.h.canaliza, { tipo = COMBAT_DEATHDAMAGE, min = 100, max = 180, efecto = CONST_ME_MORTAREA }) -- antes 60-110
	end,
	fin = function() end,
}

-- Rotación por fase y ms entre habilidades.
local ROTACION = {
	FASE_1 = { HAB.golpe, HAB.mazazo, HAB.golpe },
	FASE_2 = { HAB.grito, HAB.llamado, HAB.maldicion, HAB.mazazo },
	FASE_3 = { HAB.marca, HAB.estallido, HAB.golpe, HAB.estallido },
}

local function espacio(inst)
	if inst.estado == "FASE_3" then -- Furia del Rey Hueco: cada vez más seguido
		return math.max(REY.ESPACIO_MIN, REY.ESPACIO - REY.FURIA * inst.ronda)
	end
	return REY.ESPACIO
end

-- Anuncia la próxima habilidad (barra) con el mismo tiempo con que se lanzará.
local function programar(inst, ms)
	local lista = ROTACION[inst.estado]
	local h = lista[inst.turno % #lista + 1]
	inst.proximo = ahora() + ms
	Avisos.cancelar(inst.barra)
	inst.barra = Avisos.temporizador({ encuentro = encuentro(inst), habilidad = h.nombre, tipo = h.tipo, icono = h.icono, ms = ms,
		jugadores = miembrosEnLinea(inst) })
end

local function cortar(inst, rey)
	if inst.cast then
		for _, id in ipairs(inst.cast.c.avisos or {}) do
			Avisos.cancelar(id)
		end
		inst.cast = nil
	end
	if rey then
		Combate.quitarInterrumpible(rey)
	end
	Avisos.cancelar(inst.barra)
	inst.barra = nil
end

local function tickHabilidades(inst, rey)
	if inst.cast then
		if ahora() >= inst.cast.hasta then
			local cast = inst.cast
			inst.cast = nil
			for _, id in ipairs(cast.c.avisos or {}) do
				Avisos.cancelar(id)
			end
			cast.h.fin(inst, rey, jugadoresEnTrono(inst), cast.c)
			programar(inst, espacio(inst))
		end
		return
	end
	if ahora() < inst.proximo then
		return
	end
	local j = jugadoresEnTrono(inst)
	if #j == 0 then
		return
	end
	local lista = ROTACION[inst.estado]
	local h = lista[inst.turno % #lista + 1]
	inst.turno = inst.turno + 1
	Avisos.cancelar(inst.barra)
	inst.barra = nil
	local c = { h = h }
	inst.cast = { h = h, hasta = ahora() + h.canaliza, c = c }
	h.inicio(inst, rey, j, c)
end

local function anunciarFase(inst, texto)
	Avisos.secundario({ encuentro = encuentro(inst), texto = texto, ms = REY.TRANSICION, jugadores = miembrosEnLinea(inst) })
end

local ESTADOS = {}

ESTADOS.ESPERA = {} -- no hace nada; el primer golpe lo despierta (ReyHuecoDanio)

local function fase(nombre, siguiente, umbral)
	return {
		entrar = function(inst, rey)
			inst.turno = 0
			programar(inst, 3000)
		end,
		tick = function(inst, rey)
			if umbral and pct(rey) <= umbral then
				return siguiente
			end
			tickHabilidades(inst, rey)
		end,
	}
end

ESTADOS.FASE_1 = fase("FASE_1", "TRANSICION_2", REY.FASE_2)
local entrarFase1 = ESTADOS.FASE_1.entrar
ESTADOS.FASE_1.entrar = function(inst, rey)
	rey:say("Nadie pasa. Lo jure.", TALKTYPE_MONSTER_YELL)
	sellar(inst, true)
	Avisos.secundario({ encuentro = encuentro(inst), texto = "La entrada del trono se ha sellado.", ms = 3000, jugadores = miembrosEnLinea(inst) })
	entrarFase1(inst, rey)
end

ESTADOS.TRANSICION_2 = {
	entrar = function(inst, rey)
		cortar(inst, rey)
		limpiarMarcas(inst)
		inst.finTransicion = ahora() + REY.TRANSICION
		rey:say("Los que juraron conmigo... responden!", TALKTYPE_MONSTER_YELL)
		rey:teleportTo(pos(inst.copia, P.rey), true)
		anunciarFase(inst, "Fase 2: el Rey Hueco llama a los muertos. Busquen las columnas.")
		Cine.dialogo(miembrosEnLinea(inst), "Rey Hueco", REY_LOOK, "Juramos… todos juramos… ¡Levántense y cumplan!", 3500)
	end,
	tick = function(inst)
		if ahora() >= inst.finTransicion then
			return "FASE_2"
		end
	end,
}

ESTADOS.FASE_2 = fase("FASE_2", "TRANSICION_3", REY.FASE_3)

ESTADOS.TRANSICION_3 = {
	entrar = function(inst, rey)
		cortar(inst, rey)
		limpiarMarcas(inst)
		inst.finTransicion = ahora() + REY.TRANSICION
		rey:say("Mi nombre... no esta... solo la promesa!", TALKTYPE_MONSTER_YELL)
		anunciarFase(inst, "Fase 3: Furia del Rey Hueco. ¡Muévanse y sepárense!")
		Cine.dialogo(miembrosEnLinea(inst), "Rey Hueco", REY_LOOK, "No recuerdo quién fui… pero recuerdo lo que juré. ¡No pasarán!", 3500)
		for _, s in ipairs(siervosVivos(inst)) do -- los siervos que quedan revientan
			local o = s:getPosition()
			local area = {}
			for dx = -1, 1 do
				for dy = -1, 1 do
					area[#area + 1] = Position(o.x + dx, o.y + dy, o.z)
				end
			end
			s:remove()
			golpear({ origen = rey:getId(), casillas = area, golpe = { tipo = COMBAT_DEATHDAMAGE, min = 35, max = 70, efecto = CONST_ME_MORTAREA } }) -- antes 20-40
		end
		inst.siervos = {}
		inst.ronda = 0
	end,
	tick = function(inst)
		if ahora() >= inst.finTransicion then
			return "FASE_3"
		end
	end,
}

ESTADOS.FASE_3 = fase("FASE_3")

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
	cortar(inst, rey)
	limpiarMarcas(inst)
	Avisos.limpiarEncuentro(encuentro(inst))
	sellar(inst, false)
	inst.siervos, inst.ronda = {}, 0
	inst.presentado = false -- al volver tras un wipe, el rey se presenta otra vez
	rey:addHealth(rey:getMaxHealth() - rey:getHealth())
	rey:teleportTo(pos(inst.copia, P.rey), true)
	cambiarEstado(inst, rey, "ESPERA")
	avisarGrupo(inst, "El Rey Hueco vuelve a su trono. Reagrupense y vuelvan a intentarlo.")
end

local function tickRey(inst)
	local rey = Creature(inst.reyId or 0)
	if rey and inst.estado == "ESPERA" then -- quieto en el trono hasta el primer golpe o conjuro (Dungeon.vigilarEspera)
		Dungeon.vigilarEspera(rey, pos(inst.copia, P.rey), function()
			cambiarEstado(inst, rey, "FASE_1")
		end)
		return
	end
	if not rey or inst.estado == "DERROTA" then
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

-- Recompensas ----------------------------------------------------------------------------------------------------
-- Solo cobran los que siguen vivos dentro de la copia (morir te saca de inst.miembros) y no tienen el bloqueo diario:
-- material para cada uno y su tirada personal de montura (1 %); el equipo, 2 o 3 piezas para el grupo, a dados entre
-- ellos (botin_dados.lua). Todo queda en otmmo_recompensas, que también sirve para el bloqueo diario y para auditar.

local BOTIN = {
	material = { id = 3115, min = 2, max = 5 }, -- «bone»: material de fabricación (fase 4)
	-- equipo del Rey Hueco para los dados (Etapa B, cierre 23-oct: nivel 20 para las cinco clases; el Brujo viste tela y
	-- usa varita como el Hechicero). Quién puede pedirlo por Necesidad lo dice Equipo (tipo de armadura y armas por clase);
	-- niveles y bonus en scripts/generar-items.py (AJUSTES_ETAPA_B). El garrote de hueso (ataque 12) salió de la lista.
	equipo = {
		[4] = { { 5741, "yelmo de calavera" }, { 3381, "armadura de la corona" }, { 3382, "grebas de la corona" }, { 3441, "escudo de hueso" }, { 3324, "bastón de calavera" } },
		[1] = { { 8093, "varita del eco" }, { 22757, "sudario del osario" }, { 8037, "manto de la corte caída" }, { 32618, "calzas del juramento" } },
		[2] = { { 8083, "vara del viento norte" }, { 22757, "sudario del osario" }, { 8037, "manto de la corte caída" }, { 32618, "calzas del juramento" } },
		[3] = { { 7378, "lanza real" }, { 51260, "máscara de calavera" }, { 17846, "arnés del osario" }, { 10387, "pantalones de la guardia hueca" } },
	},
}
BOTIN.equipo[11] = BOTIN.equipo[1]
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN.equipo) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "La Cripta del Rey Hueco", { pieza[1] } })
	end
end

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
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, 'Rey Hueco', %d, %d, %d)")
		:format(player:getGuid(), inst.id, id, cantidad, os.time()))
	return item
end

function Cripta.recompensar(inst)
	local vivos, conBotin = {}, {}
	for _, p in ipairs(miembrosEnLinea(inst)) do
		if copiaDe(p:getPosition()) == inst.copia then
			vivos[#vivos + 1] = p
		end
	end
	for _, p in ipairs(vivos) do -- el bloqueo se mira ANTES de entregar nada (lo entregado ya cuenta como botín del día)
		if not inst.heroica and bloqueado(p:getGuid()) then -- la heroica tiene su propio bloqueo (heroicas/heroicas.lua)
			aviso(p, "Hoy ya recibiste el botin del Rey Hueco. Vuelve manana.")
		else
			conBotin[#conBotin + 1] = p
		end
	end
	for _, p in ipairs(conBotin) do
		entregar(p, BOTIN.material.id, math.random(BOTIN.material.min, BOTIN.material.max), inst)
		p:save()
		aviso(p, "Tu botin del Rey Hueco: huesos para fabricar. El equipo se reparte a dados.")
	end
	-- la pista del faro es progreso de misión, no botín: también para quien golpeó al jefe y murió, haya botín o no
	local pista = {}
	for _, nombre in pairs(inst.participantes) do
		pista[nombre] = true
	end
	for _, p in ipairs(vivos) do
		pista[p:getName()] = true
	end
	for nombre in pairs(pista) do
		local p = Player(nombre)
		if p and Pistas then -- pista del faro (pistas_faro.lua): una vez por personaje
			Pistas.dar(p, "medallon")
		end
	end
	BotinDados.repartir({ jefe = "Rey Hueco", inst = inst.id, origen = "Botín del Rey Hueco", jugadores = conBotin,
		pool = BOTIN.equipo, piezas = BotinDados.cuantas(inst.tamano) })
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
	cortar(inst, creature)
	limpiarMarcas(inst)
	Avisos.limpiarEncuentro(encuentro(inst))
	sellar(inst, false)
	inst.hecho.rey = true
	objetivos(inst)
	local j = miembrosEnLinea(inst)
	Cine.dialogo(j, "Rey Hueco", REY_LOOK, "La luz… que no se apague… ceniza…", 3000)
	Cine.escena(j, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(j, "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	for _, s in ipairs(siervosVivos(inst)) do
		s:remove()
	end
	Cripta.recompensar(inst)
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, pos(copia, P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("cripta", inst) end
	avisarGrupo(inst, "El Rey Hueco ha caido. El portal de salida esta abierto (la cripta se cierra en 1 minuto).")
	return true
end
reyMuerte:register()

-- Administrador de instancias ----------------------------------------------------------------------

local function poblar(inst)
	local c = inst.copia
	for _, punto in ipairs(P.esqueletos) do
		DungeonBalance.crear("cripta", "Esqueleto Errante", pos(c, punto), false, true)
	end
	local capitan = DungeonBalance.crear("cripta", "Capitan Osario", pos(c, P.capitan), false, true)
	inst.capitanId = capitan and capitan:getId()
	local campeon = DungeonBalance.crear("cripta", "Campeon Caido", pos(c, P.campeon), false, true)
	inst.campeonId = campeon and campeon:getId()
	local rey = DungeonBalance.crear("cripta", "Rey Hueco", pos(c, P.rey), false, true)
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
	if inst then
		Avisos.limpiarEncuentro(encuentro(inst))
		sellar(inst, false)
	end
	instancias[copia] = nil
end

local function abrir(copia, lider)
	local inst = {
		id = siguienteId, copia = copia, lider = lider:getGuid(), miembros = {}, participantes = {},
		inicio = ahora(), estado = "ESPERA", marcas = {}, siervos = {}, ronda = 0, turno = 0, proximo = 0,
		hecho = { guardia = false, osario = false, rey = false },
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

-- Morir te saca del dungeon para siempre (decisión del usuario, 23-oct; mismo patrón que fortaleza.lua y gorruk.lua):
-- el jugador deja de ser miembro, así que ya no recibe cinemáticas ni avisos de la copia y el portal no lo devuelve.
-- Ya no cobra botín (solo los vivos dentro); si había golpeado al jefe, sigue recibiendo la pista del faro.
local muerteJugador = CreatureEvent("CriptaMuerteJugador")
function muerteJugador.onDeath(player)
	local inst = instanciaDe(player)
	if inst then
		inst.miembros[player:getGuid()] = nil
	end
	return true
end
muerteJugador:register()

local registroMuerte = CreatureEvent("CriptaMuerteLogin")
function registroMuerte.onLogin(player)
	player:registerEvent("CriptaMuerteJugador")
	return true
end
registroMuerte:register()

local function meter(inst, player)
	inst.miembros[player:getGuid()] = player:getName()
	if Viaje and Viaje.escena then Viaje.escena({ player }, "Entrando en", "La Cripta del Rey Hueco", "cripta") end -- viaje.lua
	player:teleportTo(pos(inst.copia, P.entrada))
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	local yo = player:getId()
	addEvent(function() -- tras la carga del mapa nuevo
		local p = Player(yo)
		if p then
			Cine.escena({ p }, { { en = 0, franjas = true }, { en = 300, titulo = { "La Cripta del Rey Hueco", "Mazmorra · nivel 22-26 · grupo de 4", 4200 } }, { en = 4600, franjas = false } })
			objetivos(inst)
		end
	end, 600)
	if not inst.heroica and bloqueado(player:getGuid()) then
		aviso(player, "Ya recibiste el botin del Rey Hueco hoy: puedes entrar, pero no habra botin para ti.")
	end
end

-- Mete al grupo en una copia libre. Lo llama la sala de entrada (sala_dungeon.lua) cuando todos están listos;
-- el primero de la lista es el líder.
function Cripta.copiasActivas()
	local n = 0
	for _ in pairs(instancias) do
		n = n + 1
	end
	return n
end

function Cripta.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("cripta") end
	for copia = 1, CFG.COPIAS do
		if not instancias[copia] then
			local inst = abrir(copia, grupo[1])
			inst.tamano = #grupo -- cuántas piezas suelta el Rey Hueco (BotinDados.cuantas)
			logger.info("[Cripta] copia {} abierta por {} ({} jugadores)", copia, grupo[1]:getName(), #grupo)
			for _, m in ipairs(grupo) do
				meter(inst, m)
				aviso(m, "Entras en la Cripta del Rey Hueco. Escribe !salir para volver a Vigilia.")
			end
			return
		end
	end
	for _, m in ipairs(grupo) do
		aviso(m, "La cripta esta llena. Prueba en unos minutos.")
	end
end

-- Ficha para la ventana de entrada. Nivel 22-26 desde el 24-oct (balance de dungeons; antes 18-22, y 1-99 provisional).
-- Grupo pensado de 4 (1 tanque, 1 sanador, 2 de daño); como la Fortaleza y Gorruk, el mínimo para entrar es 2.
local FICHA = {
	nombre = "La Cripta del Rey Hueco", dificultad = "Normal", nivel = { 22, 26 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Bajo el puerto duerme un rey que ya no recuerda quién fue.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = { { "Esqueleto Errante", { lookType = 33 } }, { "Capitán Osario", { lookType = 298 } }, { "Campeón Caído", { lookType = 306 } } },
	jefe = { "Rey Hueco", { lookType = REY_LOOK }, "Tajo · siervos · Marca de la Muerte" },
	encuentros = { "La Guardia de Huesos", "El Osario", "El trono del Rey Hueco" },
	botin = {}, -- [vocación] = { { objeto, rareza 0 común … 3 épica } }: lo que cada clase puede pedir por Necesidad (Equipo); se llena abajo
	entrar = function(grupo)
		Cripta.entrar(grupo)
	end,
}
for voc, lista in pairs(BOTIN.equipo) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do
		FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 }
	end
	FICHA.botin[voc][#FICHA.botin[voc] + 1] = { BOTIN.material.id, 0 }
end
Cripta.FICHA, Cripta.bloqueado = FICHA, bloqueado -- el buscador de grupo (buscador.lua): entrada y bloqueo diario
Cripta.instancias, Cripta.copiaDe = instancias, copiaDe -- abatido.lua: wipe y resurrecciones en combate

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
	revisarObjetivos(inst)
	if not inst.presentado and #jugadoresEnTrono(inst) > 0 then
		presentarRey(inst)
	end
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
		for _, rel in ipairs(P.columnas) do
			local p = pos(copia, rel)
			local t = Tile(p)
			if t and not t:getItemById(CFG.ITEM_COLUMNA) then
				local c = Game.createItem(CFG.ITEM_COLUMNA, 1, p)
				if c then
					c:setActionId(LineaVision.AID_COBERTURA)
				end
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
		local propia = instanciaDe(player)
		if propia then -- vuelve a su instancia (salió con !salir o se desconectó; quien murió ya no es miembro)
			meter(propia, player)
		else
			Sala.pedir(player, FICHA)
		end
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
	elseif not (Fortaleza and Fortaleza.salir(player)) and not (Gorruk and Gorruk.salir(player)) then
		aviso(player, "No estas en ningun dungeon.")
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

-- !trono: SOLO PRUEBAS (Prueba Uno/Dos), quitar antes de abrir como !sala, !evento, !materiales y !carga.
-- Lleva a la sala del trono de la instancia propia (hay que haber entrado por el portal).
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local trono = TalkAction("!trono")
function trono.onSay(player)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] then
		return false
	end
	local inst = instanciaDe(player)
	if not inst then
		aviso(player, "Primero entra a la cripta por el portal.")
		return false
	end
	player:teleportTo(pos(inst.copia, { 57, 11 }))
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	return false
end
trono:separator(" ")
trono:groupType("normal")
trono:register()

-- !vidarey N: SOLO PRUEBAS, deja al Rey Hueco de la instancia propia en N% de vida para probar fase 3 y la victoria
-- sin un grupo real. Quitar antes de abrir junto con !trono.
local vidarey = TalkAction("!vidarey")
function vidarey.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] then
		return false
	end
	local inst = instanciaDe(player)
	local rey = inst and Creature(inst.reyId or 0)
	local n = tonumber(param)
	if not rey or not n then
		aviso(player, "Uso: !vidarey 30 (dentro de tu cripta, con el rey vivo).")
		return false
	end
	local objetivo = math.max(1, math.floor(rey:getMaxHealth() * math.min(100, n) / 100))
	rey:addHealth(objetivo - rey:getHealth())
	aviso(player, ("Rey Hueco: %d / %d."):format(rey:getHealth(), rey:getMaxHealth()))
	return false
end
vidarey:separator(" ")
vidarey:groupType("normal")
vidarey:register()
