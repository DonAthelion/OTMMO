-- Biblioteca de dungeons instanciadas (vault OT-MMO/dungeons/reglas-dungeons.md, instancias.md, fortaleza-v2.md).
-- Va encima de Instancias (instancias.lua): Instancias da el hueco y la recarga de la plantilla; aquí vive lo común de
-- cualquier dungeon de 2-4: el grupo dentro de la copia, packs enlazados con radio de aviso corto (D4/D5), barreras
-- de sección (D14/D27), luces que se encienden (D19), hogueras de control con reaparición (D29, decisión del usuario
-- 23-oct: morir dentro NO te saca: reapareces en la última hoguera encendida, debilitado), el reloj y el cierre, el
-- rescate al entrar al juego y el bono diario de experiencia.
--
-- Una dungeon se declara con Dungeon.definir(nombre, def) ya con el servidor arrancado (en su GlobalEvent onStartup;
-- los archivos de scripts se cargan en un orden cualquiera). def:
--   plantilla, filas, cada, desfase, lado, pisos, llegada {x,y,z}, precargar   → Instancias.registrar
--   salida = Position (fuera, en el mundo), duracion, vaciaMax, esperaFin (ms)
--   hogueras = { nombre = {x,y,z} }, hoguera = "nombre de la primera"
--   bono = { storage = n, xp = function(nivel) -> n }        bono diario de experiencia por personaje
--   titulo, subtitulo                                         cartel al entrar
--   poblar(inst), tick(inst), objetivos(inst) -> { { texto, hecho } }, alCerrar(inst)
-- Todo lo de la copia se escribe en coordenadas de la plantilla ({x,y,z} o {x,y,z} en array): inst:pos(rel).

Dungeon = Dungeon or {}
local D = Dungeon

D.TICK = 500
D.CAIDO_MS = 8000 -- caído: en la hoguera, sin moverse ni atacar y sin cinemáticas ni avisos de la pelea
D.DEBIL_MS = 60000 -- después, «Debilitado»: 70 % de la vida máxima durante 60 s
D.DEBIL_PCT = 70
D.SUB_DEBIL = 47101
D.AGGRO = { 6, 4 } -- radio de aviso del trash (D4): solo para ELEGIR objetivo fuera de combate (binario nuevo)
D.LUZ = { [2928] = 2929, [2930] = 2931, [30252] = 30253 } -- apagada -> encendida
D.HOGUERA = { apagada = 30252, encendida = 30254 }
D.BARRERA = 27309 -- barricada de tablones (unpass)

-- Jefe en ESPERA (común a todas las instancias): quieto en su sitio hasta que alguien lo golpea o lanza un conjuro
-- hostil (eso lo despierta en su onHealthChange). Si elige objetivo porque alguien entró en su radio, se le quita
-- (26-oct, plan de raids §7: no ataca ni se mueve hasta que lo atacan) y se le devuelve a su sitio.
-- c: la criatura; sitio: Position. despertar/puede ya no se usan aquí (se conservan para no tocar a los llamadores).
-- Al reiniciar la instancia o tras un wipe, cada módulo vuelve a poner su estado en ESPERA y teletransporta al jefe.
function D.vigilarEspera(c, sitio, despertar, puede)
	if not c then
		return
	end
	if c:getTarget() then
		pcall(function() c:setTarget(nil) end)
		pcall(function() c:setFollowCreature(nil) end)
	end
	if c:getPosition():getDistance(sitio) > 1 then
		c:teleportTo(sitio, true)
	end
end

D.tipos = D.tipos or {}
D.abiertas = D.abiertas or {} -- [id] = inst
D.serie = D.serie or 0

local function ahora()
	return systemTime()
end

local function log(fmt, ...)
	logger.info("[Dungeon] " .. fmt, ...)
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end
D.aviso = aviso

local function rel3(r)
	if r.x then
		return r.x, r.y, r.z
	end
	return r[1], r[2], r[3]
end

local function templo(player)
	local town = player:getTown()
	return town and town:getTemplePosition() or Position(1512, 1391, 7)
end

-- ── Copia en juego ──────────────────────────────────────────────────────────────────────────────────────────────
local Inst = {}
Inst.__index = Inst
D.Inst = Inst

function Inst:pos(r, dy, z)
	if type(r) == "number" then
		return self.copia:pos(r, dy, z)
	end
	return self.copia:pos(rel3(r))
end

function Inst:rel(p)
	return self.copia:rel(p)
end

function Inst:encuentro()
	return self.tipo .. ":" .. self.id
end

function Inst:miembrosEnLinea()
	local l = {}
	for _, nombre in pairs(self.miembros) do
		local p = Player(nombre)
		if p then
			l[#l + 1] = p
		end
	end
	return l
end

--- Miembros en línea que están dentro de la copia (vivos o caídos).
function Inst:dentro()
	local l = {}
	for _, p in ipairs(self:miembrosEnLinea()) do
		if self.copia:contiene(p:getPosition()) then
			l[#l + 1] = p
		end
	end
	return l
end

function Inst:caido(player)
	return self.caidos[player:getGuid()] ~= nil
end

--- Dentro y no caídos: los que pelean, reciben cinemáticas y avisos, y cobran el botín.
function Inst:vivos()
	local l = {}
	for _, p in ipairs(self:dentro()) do
		if not self:caido(p) and p:getHealth() > 0 then
			l[#l + 1] = p
		end
	end
	return l
end

--- Vivos dentro de un rectángulo de la plantilla { x0, y0, x1, y1, z }.
function Inst:en(r)
	local l = {}
	for _, p in ipairs(self:vivos()) do
		local x, y, z = self:rel(p:getPosition())
		if z == r.z and x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1 then
			l[#l + 1] = p
		end
	end
	return l
end

function Inst:avisar(texto, todos)
	for _, p in ipairs(todos and self:miembrosEnLinea() or self:vivos()) do
		aviso(p, texto)
	end
end

function Inst:objetivos()
	if self.def.objetivos then
		Cine.objetivos(self:vivos(), self.def.titulo, self.def.objetivos(self))
	end
end

-- ── Monstruos y packs ───────────────────────────────────────────────────────────────────────────────────────────
local function radioCorto(m)
	-- monster:setAggroRange solo existe en el binario nuevo (server/bin-nuevo/canary): con el de hoy no falla
	local ok = pcall(function()
		m:setAggroRange(D.AGGRO[1], D.AGGRO[2])
	end)
	return ok
end

function Inst:crear(nombre, r, corto, elite)
	local m = Game.createMonster(nombre, self:pos(r), false, true)
	if not m then
		log("{}: no se pudo crear {} en {}", self:encuentro(), nombre, self:pos(r):toString())
		return nil
	end
	if DungeonBalance then -- dungeon_balance.lua: vida y daño por dungeon; los de pack son élite
		DungeonBalance.aplicar(m, self.tipo, elite and { elite = true, inst = self } or nil)
	end
	if corto then
		self.aggroCorto = radioCorto(m) and true or false
	end
	return m
end

--- Crea un pack: lista { { m = nombre, x, y, z } } (los de plano.lua). Con 2 jugadores el primero no sale (D7).
--- Todos sus monstruos son élite (dungeon_balance.lua, dungeon_elite.lua).
function Inst:pack(nombre, lista)
	local ids = {}
	for i, d in ipairs(lista) do
		if not (i == 1 and (self.tamano or 4) <= 2) then
			local m = self:crear(d.m, d, true, true)
			if m then
				ids[#ids + 1] = m:getId()
			end
		end
	end
	self.packs[nombre] = ids
	return ids
end

function Inst:vivosDe(ids)
	local l = {}
	for _, id in ipairs(ids or {}) do
		local c = Creature(id)
		if c and c:getHealth() > 0 then
			l[#l + 1] = c
		end
	end
	return l
end

function Inst:packMuerto(nombre)
	return #self:vivosDe(self.packs[nombre]) == 0
end

-- Pack enlazado (D5): si un miembro tiene objetivo, los que no tienen lo eligen también. El objetivo lo sigue
-- decidiendo la amenaza (amenaza.lua): se les apunta un poco para que reevaluar no los suelte.
local function enlazar(inst)
	for _, ids in pairs(inst.packs) do
		local ms, objetivo = inst:vivosDe(ids), nil
		for _, m in ipairs(ms) do
			local t = m:getTarget()
			if t and t:isPlayer() and inst.copia:contiene(t:getPosition()) then
				objetivo = t
				break
			end
		end
		if objetivo then
			for _, m in ipairs(ms) do
				if not m:getTarget() then
					Amenaza.sumar(m, objetivo, 1)
					m:selectTarget(objetivo)
				end
			end
		end
	end
end

-- ── Barreras, luces y hogueras ──────────────────────────────────────────────────────────────────────────────────
--- Pone (si = true) o quita una barrera: lista de casillas de la plantilla. Quien esté en la casilla al ponerla se
--- empuja (dx, dy) para que no quede atrapado dentro de la barricada.
function Inst:barrera(nombre, casillas, si, empuje, item)
	item = item or D.BARRERA
	self.barreras[nombre] = si
	for _, r in ipairs(casillas) do
		local p = self:pos(r)
		local t = Tile(p)
		local b = t and t:getItemById(item)
		if si and t and not b then
			for _, c in ipairs(t:getCreatures() or {}) do
				local e = empuje or { 1, 0 }
				c:teleportTo(Position(p.x + e[1], p.y + e[2], p.z), true)
			end
			Game.createItem(item, 1, p)
		elseif not si and b then
			b:remove()
			p:sendMagicEffect(CONST_ME_POFF)
		end
	end
end

--- Enciende las luces de una lista de casillas (antorchas de muro y fuegos de ramas de la plantilla).
function Inst:encender(casillas)
	local n = 0
	for _, r in ipairs(casillas or {}) do
		local t = Tile(self:pos(r))
		for _, it in ipairs(t and t:getItems() or {}) do
			local a = D.LUZ[it:getId()]
			if a then
				it:transform(a)
				n = n + 1
				break
			end
		end
	end
	return n
end

local function hogueraItem(inst, nombre)
	local t = Tile(inst:pos(inst.def.hogueras[nombre]))
	return t and (t:getItemById(D.HOGUERA.apagada) or t:getItemById(D.HOGUERA.encendida))
end

--- La hoguera pasa a ser el punto de control: se enciende y ahí reaparece quien caiga.
function Inst:hoguera(nombre, silencio)
	self.punto = nombre
	local it = hogueraItem(self, nombre)
	if it and it:getId() == D.HOGUERA.apagada then
		it:transform(D.HOGUERA.encendida)
	end
	self:pos(self.def.hogueras[nombre]):sendMagicEffect(CONST_ME_FIREAREA)
	if not silencio then
		self:avisar("Una hoguera se enciende: si caes, reaparecerás aquí.", true)
	end
end

--- Casilla libre junto a la hoguera actual (la hoguera no se pisa).
function Inst:reaparicion()
	local c = self:pos(self.def.hogueras[self.punto])
	for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		local p = Position(c.x + d[1], c.y + d[2], c.z)
		local t = Tile(p)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature() then
			return p
		end
	end
	return self:pos(self.def.llegada)
end

-- ── Caer y reaparecer (sustituye a «morir te saca», decisión del usuario 23-oct) ────────────────────────────────
local debil = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
debil:setParameter(CONDITION_PARAM_SUBID, D.SUB_DEBIL)
debil:setParameter(CONDITION_PARAM_TICKS, D.DEBIL_MS)
debil:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, D.DEBIL_PCT)
local quieto = Condition(CONDITION_ROOTED, CONDITIONID_DEFAULT)
quieto:setParameter(CONDITION_PARAM_TICKS, D.CAIDO_MS)
local pacifico = Condition(CONDITION_PACIFIED, CONDITIONID_DEFAULT)
pacifico:setParameter(CONDITION_PARAM_TICKS, D.CAIDO_MS)
local MALOS = { CONDITION_POISON, CONDITION_FIRE, CONDITION_ENERGY, CONDITION_BLEEDING, CONDITION_PARALYZE, CONDITION_CURSED, CONDITION_INFIGHT }

local function levantar(inst, guid)
	inst.caidos[guid] = nil
	local p = Player(inst.miembros[guid] or "")
	if not p or not inst.copia:contiene(p:getPosition()) then
		return
	end
	p:addCondition(debil)
	p:addHealth(math.max(0, math.floor(p:getMaxHealth() * 0.6) - p:getHealth()))
	p:addMana(math.max(0, math.floor(p:getMaxMana() * 0.6) - p:getMana()))
	p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	aviso(p, ("Te levantas junto a la hoguera. Debilitado %d s: %d %% de tu vida máxima."):format(D.DEBIL_MS / 1000, D.DEBIL_PCT))
	inst:objetivos()
end

function Inst:caer(player)
	local guid = player:getGuid()
	self.caidos[guid] = ahora() + D.CAIDO_MS
	self.muertes = self.muertes + 1
	for _, c in ipairs(MALOS) do
		player:removeCondition(c)
	end
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, D.SUB_DEBIL)
	player:addHealth(1 - player:getHealth()) -- queda a 1: ya «murió»; se cura al levantarse
	Cine.escena({ player }, { { en = 0, franjas = false } }) -- fuera las franjas si caía en mitad de una escena
	Avisos.limpiarEncuentro(self:encuentro()) -- se vuelven a mandar a los vivos con la siguiente habilidad
	local destino = self:reaparicion()
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_MORTAREA)
	player:addCondition(quieto)
	player:addCondition(pacifico)
	aviso(player, ("Has caído. Reapareces en la hoguera en %d s."):format(D.CAIDO_MS / 1000))
	for _, p in ipairs(self:vivos()) do
		aviso(p, player:getName() .. " ha caído y vuelve a la última hoguera.")
	end
	log("{}: {} cae (muertes {})", self:encuentro(), player:getName(), self.muertes)
	addEvent(levantar, D.CAIDO_MS, self, guid)
end

-- ── Entrar, salir, cerrar ───────────────────────────────────────────────────────────────────────────────────────
function D.instDe(player)
	local guid = player:getGuid()
	for _, inst in pairs(D.abiertas) do
		if inst.miembros[guid] then
			return inst
		end
	end
end

function D.instEn(pos)
	local copia = Instancias.copiaEn(pos)
	if not copia then
		return nil
	end
	for _, inst in pairs(D.abiertas) do
		if inst.copia == copia then
			return inst
		end
	end
end

local function meter(inst, player, primeraVez)
	local destino = primeraVez and inst:pos(inst.def.llegada) or inst:reaparicion()
	if Viaje and Viaje.escena then Viaje.escena({ player }, "Entrando en", inst.def.titulo or inst.tipo, inst.tipo) end -- viaje.lua
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_TELEPORT)
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if not p then
			return
		end
		if primeraVez and inst.def.titulo then
			local sub = inst.heroica and "Heroica · nivel 100 · una vez cada 24 h" or inst.def.subtitulo or ""
			Cine.escena({ p }, { { en = 0, franjas = true }, { en = 300, titulo = { inst.def.titulo, sub, 4200 } }, { en = 4600, franjas = false } })
		end
		inst:objetivos()
	end, 600)
end

--- Abre una copia para el grupo (lista de Player) y los mete dentro. alListo(inst | nil, motivo) opcional.
function D.entrar(nombre, grupo, alListo)
	local def = D.tipos[nombre]
	local nombres = {}
	for _, m in ipairs(grupo) do
		nombres[#nombres + 1] = m:getName()
	end
	local heroica = Heroica ~= nil and Heroica.enCurso == nombre -- heroicas/heroicas.lua: se abre desde Heroica.entrar
	Instancias.abrir(nombre, function(copia, motivo)
		local jugadores = {}
		for _, n in ipairs(nombres) do
			local p = Player(n)
			if p then
				jugadores[#jugadores + 1] = p
			end
		end
		if not copia or #jugadores == 0 then
			for _, p in ipairs(jugadores) do
				aviso(p, "La dungeon no está disponible ahora mismo. Prueba en unos minutos.")
			end
			log("{}: no se pudo abrir ({})", nombre, tostring(motivo))
			if copia then
				Instancias.cerrar(copia, def.salida)
			end
			return alListo and alListo(nil, motivo)
		end
		D.serie = D.serie + 1
		local inst = setmetatable({ id = D.serie, tipo = nombre, def = def, copia = copia, miembros = {}, tamano = #jugadores,
			inicio = ahora(), caidos = {}, packs = {}, barreras = {}, hecho = {}, datos = {}, muertes = 0, punto = def.hoguera, heroica = heroica }, Inst)
		for _, p in ipairs(jugadores) do
			for _, otra in pairs(D.abiertas) do -- un jugador es miembro de una sola copia (la última en la que entró)
				otra.miembros[p:getGuid()] = nil
			end
			inst.miembros[p:getGuid()] = p:getName()
		end
		D.abiertas[inst.id] = inst
		local ok, err = pcall(def.poblar, inst)
		if not ok then
			logger.error("[Dungeon] {}: error al poblar: {}", nombre, tostring(err))
		end
		inst:hoguera(def.hoguera, true)
		log("{} copia {} ({}:{}) abierta para {} jugadores{}; radio de aviso corto: {}", nombre, inst.id, copia.fila, copia.col, #jugadores,
			heroica and " (HEROICA)" or "", tostring(inst.aggroCorto))
		for _, p in ipairs(jugadores) do
			meter(inst, p, true)
		end
		if alListo then
			alListo(inst)
		end
	end)
end

--- Vuelve a meter a un miembro (portal del mundo tras !salir o una desconexión): aparece en la hoguera actual.
function D.volver(player, nombre)
	local inst = D.instDe(player)
	if inst and inst.tipo == nombre and not inst.terminadaEn then
		meter(inst, player, false)
		return true
	end
	return false
end

--- !salir: fuera de la copia (sigue siendo miembro: el portal lo devuelve a la última hoguera).
function D.salir(player)
	local inst = D.instEn(player:getPosition())
	if not inst then
		return false
	end
	if Viaje and Viaje.escena then Viaje.escena({ player }, "Saliendo de", inst.def.titulo or inst.tipo, inst.tipo) end -- viaje.lua
	player:teleportTo(inst.def.salida or templo(player))
	return true
end

function D.cerrar(inst, motivo)
	if not D.abiertas[inst.id] then
		return
	end
	D.abiertas[inst.id] = nil
	if motivo then
		for _, p in ipairs(inst:dentro()) do
			aviso(p, motivo)
		end
	end
	Avisos.limpiarEncuentro(inst:encuentro())
	for _, p in ipairs(inst:dentro()) do
		Cine.objetivos({ p })
	end
	if inst.def.alCerrar then
		pcall(inst.def.alCerrar, inst)
	end
	local duracion = math.floor((ahora() - inst.inicio) / 1000)
	log("{} copia {} cerrada tras {} s ({} caídas)", inst.tipo, inst.id, duracion, inst.muertes)
	if Viaje and Viaje.escena then Viaje.escena(inst:dentro(), "Saliendo de", inst.def.titulo or inst.tipo, inst.tipo) end -- viaje.lua
	Instancias.cerrar(inst.copia, inst.def.salida)
end

-- ── Bono diario de experiencia ─────────────────────────────────────────────────────────────────────────────────
--- Una vez por día (del servidor) y personaje, al completar la dungeon. Devuelve la experiencia dada (0 si ya).
function D.bonoDiario(inst, player)
	local b = inst.def.bono
	if not b or inst.heroica then -- en heroica no hay bono de experiencia (nivel 100): no gasta el del día
		return 0
	end
	local hoy = tonumber(os.date("%Y%m%d"))
	if player:getStorageValue(b.storage) == hoy then
		aviso(player, "Hoy ya recibiste el bono de experiencia de esta dungeon. Vuelve mañana.")
		return 0
	end
	local xp = math.floor(b.xp(player:getLevel()))
	if xp <= 0 then
		return 0
	end
	player:setStorageValue(b.storage, hoy)
	player:addExperience(xp, true)
	aviso(player, ("Bono del día por completar la dungeon: %d de experiencia."):format(xp))
	log("{}: bono diario {} para {} (nivel {})", inst:encuentro(), xp, player:getName(), player:getLevel())
	return xp
end

-- ── Reloj ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function tickInst(inst)
	local def = inst.def
	if ahora() - inst.inicio > (def.duracion or 45 * 60000) then
		return D.cerrar(inst, "Se acabó el tiempo de la dungeon.")
	end
	if inst.terminadaEn and ahora() - inst.terminadaEn > (def.esperaFin or 60000) then
		return D.cerrar(inst, "La dungeon se cierra.")
	end
	if #inst:dentro() == 0 then
		inst.vaciaDesde = inst.vaciaDesde or ahora()
		if ahora() - inst.vaciaDesde > (def.vaciaMax or 5 * 60000) then
			return D.cerrar(inst)
		end
	else
		inst.vaciaDesde = nil
	end
	enlazar(inst)
	if DungeonElite then -- dungeon_elite.lua: habilidades de los élite y su marca en el cliente
		DungeonElite.tick(inst)
	end
	if def.tick then
		def.tick(inst)
	end
end

local function tick()
	for id, inst in pairs(D.abiertas) do
		local ok, err = pcall(tickInst, inst)
		if not ok then
			logger.error("[Dungeon] {} copia {}: {}", inst.tipo, id, tostring(err))
		end
	end
	if D.planoTick then -- plano sin niebla (opcode 123, más abajo)
		local ok, err = pcall(D.planoTick)
		if not ok then
			logger.error("[Dungeon] plano: {}", tostring(err))
		end
	end
	addEvent(tick, D.TICK)
end

function D.definir(nombre, def)
	def.nombre = nombre
	D.tipos[nombre] = def
	Instancias.registrar(nombre, { plantilla = def.plantilla, filas = def.filas, cada = def.cada, desfase = def.desfase, ancho = def.lado, alto = def.lado,
		pisos = def.pisos, llegada = def.llegada, precargar = def.precargar })
	Instancias.precargar(nombre, def.precargar or 2, function()
		log("{}: {} huecos precargados | {}", nombre, def.precargar or 2, Instancias.resumen())
	end)
	if not D.reloj then
		D.reloj = true
		addEvent(tick, D.TICK)
	end
end

-- ── Eventos ─────────────────────────────────────────────────────────────────────────────────────────────────────
local muerte = CreatureEvent("DungeonCaer")
function muerte.onPrepareDeath(creature, killer)
	local player = creature:getPlayer()
	if not player then
		return true
	end
	local inst = D.instEn(player:getPosition())
	if not inst or not inst.miembros[player:getGuid()] then
		return true
	end
    -- Muerte nativa: el motor aplica experiencia, equipo, cadaver y templo.
    if Lanzamiento then Lanzamiento.cancelar(player) end
    inst.caidos[player:getGuid()] = nil
    inst.muertes = (inst.muertes or 0) + 1
    return true
end
muerte:register()

-- Al entrar al juego: dentro de la región de instancias solo se queda quien es miembro de esa copia abierta; el resto
-- (copia cerrada, reinicio del servidor, hueco reciclado para otro grupo) sale a la salida de su dungeon o al templo.
local login = CreatureEvent("DungeonLogin")
function login.onLogin(player)
	player:registerEvent("DungeonCaer")
	player:registerEvent("DungeonPlanoOpcode")
	if D.plano then -- el cliente se vuelve a anunciar en esta sesión (opcode 123 «V»)
		D.plano.anunciados[player:getGuid()] = nil
		D.plano.enviado[player:getGuid()] = nil
	end
	local pos = player:getPosition()
	if not Instancias.enRegion(pos) then
		return true
	end
	local inst = D.instEn(pos)
	if inst and inst.miembros[player:getGuid()] then
		inst.caidos[player:getGuid()] = nil
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				inst:objetivos()
			end
		end, 1000, player:getId())
		return true
	end
	local h = Instancias.huecoEn(pos)
	local def = h and D.tipos[h.tipo]
	local destino = def and def.salida or templo(player)
	if not Instancias.rescatar(player, destino) then
		player:teleportTo(destino) -- copia abierta, pero de otro grupo
	end
	log("{} rescatado de la región de instancias ({})", player:getName(), pos:toString())
	return true
end
login:register()

-- ── Plano de la dungeon sin niebla (opcode 123; vault OT-MMO/dungeons/fortaleza-v2.md §6, D31) ────────────────────
-- El cliente (modules/game_plano) trae cada plantilla pintada desde (0,0) en data/planos/<tipo>.otmm
-- (tools/map-editor/scripts/generar_planos.mts) y la carga en el origen del hueco: el minimapa y el mapa M enseñan la
-- copia entera sin niebla. El servidor solo dice dónde está la copia y las marcas. Solo a clientes que se anuncian
-- (cliente → servidor «V|1» al empezar la partida): un cliente viejo no recibe nada.
--   servidor → cliente  E|tipo|ox|oy|lado|zmin|zmax|titulo|marcas    al entrar, al reconectar dentro y en cada cambio
--                       marcas = tipo,x,y,z,estado,nombre;…  (relativas a la copia)
--                       tipo: E entrada · H1..Hn hogueras (estado 1 = encendida) · J1..Jn jefes (1 = muerto) ·
--                             X salida (1 = portal abierto)
--                       S                                         al salir de la copia (vuelve el mapa del mundo)
-- La dungeon no tiene que hacer nada más: entrada = def.llegada, hogueras = def.hogueras (orden: def.ordenHogueras o
-- la primera def.hoguera y luego por nombre), salida = def.salidaRel (relativa) y jefes = def.jefes opcional
-- { clave = { x, y, z, nombre = "…" } } en el orden de def.ordenJefes. Un jefe sale tachado si se llamó a
-- Dungeon.jefeMuerto(inst, clave) o si inst.hecho[clave] es verdadero.
D.OP_PLANO = 123
D.plano = D.plano or { anunciados = {}, enviado = {} } -- [guid] = nombre · [guid] = último E mandado

--- La dungeon lo llama al matar a un jefe (la marca J del plano sale tachada).
function D.jefeMuerto(inst, clave)
	inst.planoJefes = inst.planoJefes or {}
	inst.planoJefes[clave] = true
end

local function sinSep(s)
	return (Cine.limpio(s or ""):gsub("[,;]", ""))
end

local function ordenHogueras(def)
	if def.ordenHogueras then
		return def.ordenHogueras
	end
	local l = {}
	for n in pairs(def.hogueras or {}) do
		if n ~= def.hoguera then
			l[#l + 1] = n
		end
	end
	table.sort(l)
	if def.hoguera and (def.hogueras or {})[def.hoguera] then
		table.insert(l, 1, def.hoguera)
	end
	return l
end

local function planoMensaje(inst)
	local def, m = inst.def, {}
	local function marca(t, r, estado, nombre)
		local x, y, z = rel3(r)
		m[#m + 1] = ("%s,%d,%d,%d,%d,%s"):format(t, x, y, z, estado and 1 or 0, sinSep(nombre))
	end
	marca("E", def.llegada, true, "Entrada")
	for i, n in ipairs(ordenHogueras(def)) do
		local it = hogueraItem(inst, n)
		marca("H" .. i, def.hogueras[n], (it and it:getId() == D.HOGUERA.encendida) or inst.punto == n, "Hoguera")
	end
	if def.jefes then
		local orden = def.ordenJefes
		if not orden then
			orden = {}
			for k in pairs(def.jefes) do
				orden[#orden + 1] = k
			end
			table.sort(orden)
		end
		for i, k in ipairs(orden) do
			local j = def.jefes[k]
			if j then
				marca("J" .. i, j, (inst.planoJefes and inst.planoJefes[k]) or inst.hecho[k], j.nombre or k)
			end
		end
	end
	if def.salidaRel then
		marca("X", def.salidaRel, inst.terminadaEn ~= nil, "Salida")
	end
	local o = inst.copia.origen
	local pisos = def.pisos or { def.llegada.z or def.llegada[3], def.llegada.z or def.llegada[3] }
	return ("E|%s|%d|%d|%d|%d|%d|%s|%s"):format(inst.tipo, o.x, o.y, def.lado or Instancias.HUECO, pisos[1], pisos[2],
		sinSep(def.titulo or inst.tipo), table.concat(m, ";"))
end
D.planoMensaje = planoMensaje

function D.planoTick()
	local P, cache = D.plano, {}
	for guid, nombre in pairs(P.anunciados) do
		local p = Player(nombre)
		if not p then
			P.anunciados[guid], P.enviado[guid] = nil, nil
		else
			local inst = D.instEn(p:getPosition())
			if inst and not inst.miembros[guid] then
				inst = nil
			end
			if inst then
				cache[inst.id] = cache[inst.id] or planoMensaje(inst)
				if P.enviado[guid] ~= cache[inst.id] then
					P.enviado[guid] = cache[inst.id]
					p:sendExtendedOpcode(D.OP_PLANO, cache[inst.id])
				end
			elseif P.enviado[guid] then
				P.enviado[guid] = nil
				p:sendExtendedOpcode(D.OP_PLANO, "S")
			end
		end
	end
end

local planoOp = CreatureEvent("DungeonPlanoOpcode")
function planoOp.onExtendedOpcode(player, op, buffer)
	if op == D.OP_PLANO and buffer:sub(1, 1) == "V" then
		D.plano.anunciados[player:getGuid()] = player:getName()
		D.plano.enviado[player:getGuid()] = nil -- se manda (o se vuelve a mandar) en el siguiente tick
	end
end
planoOp:register()
