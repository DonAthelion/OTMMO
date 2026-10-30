-- Abatido en vez de morir (vault OT-MMO/raids/plan-raids.md §13.9-10, aprobado el 26-oct).
-- A 0 de vida no mueres: quedas ABATIDO A.DURACION_MS en el suelo (aspecto de cadáver), a 1 de vida, sin moverte, sin
-- atacar ni lanzar conjuros (Lanzamiento.permitir lo mira), sin recibir daño ni curas, y los monstruos te sueltan.
--   · Te LEVANTA un compañero: con Revivir del Druida (clases/druida.lua llama a Abatido.levantarConHechizo) o a mano:
--     quedarse quieto a tu lado A.CANAL_MS (canalización de Lanzamiento: moverse o recibir daño la corta). Vuelves con
--     A.VIDA_PCT % de vida y sin penalización.
--   · «Ir al templo» (botón del cliente o !templo) acepta la muerte: muerte normal de Canary (penalización y templo).
--     Al acabar el tiempo pasa lo mismo. Solo, sin grupo, el botón sale enseguida; con grupo, a los A.BOTON_GRUPO_MS.
--   · PvP: si el golpe que te deja a 0 es de un jugador (o de su invocación), mueres como siempre, sin abatido: así no
--     hay que decidir si un jugador puede «rematar» a otro y las calaveras y frags de Canary siguen igual.
--   · Dungeons (Dungeon de dungeon.lua y las dos antiguas, Gorruk y Cripta): si todos los miembros que están dentro de
--     la copia quedan abatidos a la vez, es un WIPE: mueren todos (muerte normal) y cada dungeon reinicia sus jefes como
--     ya hacía al quedarse vacía su arena. Mientras un jefe está en combate, cada levantamiento gasta una de las
--     A.RES_POR_COMBATE resurrecciones de ese combate; con 0 ya no se levanta a nadie (el botón sale enseguida).
-- Cliente (modules/game_abatido): opcode extendido 131.
--   servidor → cliente  «A|restanteMs|botonMs|res|ayudante»  abatido (res = -1 si no aplica; ayudante = quien te
--                                                            levanta ahora, vacío si nadie). Se reenvía si cambia algo.
--                       «F»                                  ya no estás abatido (levantado o muerto)
--   cliente → servidor  «T» ir al templo · «P» pedir estado (al recargar el módulo)
-- ponytail: que los monstruos te ignoren se hace soltándoles el objetivo cada A.TICK ms (Lua no puede marcar a UN
-- jugador como IgnoredByMonsters: setGroupFlag cambia el grupo entero). El daño ya es 0, así que no es grave.

Abatido = Abatido or {}
local A = Abatido

A.OPCODE = 131
A.DURACION_MS = 60000
A.BOTON_GRUPO_MS = 10000
A.CANAL_MS = 4000
A.VIDA_PCT = 20
A.VIDA_HECHIZO_PCT = 40 -- Revivir (su descripción: «con el 40 % de vida»)
A.RES_POR_COMBATE = 3
A.TICK = 250
A.SUB = 47131
A.CADAVER = { [0] = 4247, [1] = 4240 } -- sexo → objeto de cadáver (ITEM_FEMALE_CORPSE / ITEM_MALE_CORPSE)

A.lista = A.lista or {} -- [guid] = { pid, nombre, desde, hasta, boton, enviado, ayudante }
A.contadores = A.contadores or {} -- [tabla del jefe en combate] = resurrecciones usadas
local aceptando = {} -- [guid] = true mientras se le mata a propósito (Ir al templo, tiempo, wipe)
local quietos = {} -- [pid ayudante] = "x,y,z" visto en el tick anterior
local avisadoSinRes = {} -- [pid ayudante] = guid del abatido (para avisar una vez)
local enMarcha = false

local function ahora()
	return systemTime()
end

local function log(fmt, ...)
	logger.info("[Abatido] " .. fmt, ...)
end

local function aviso(p, texto)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
end

function A.es(player)
	return player ~= nil and player:isPlayer() and A.lista[player:getGuid()] ~= nil
end

-- ── Instancia y combate de jefe ─────────────────────────────────────────────────────────────────────────────────
local function enCombate(t)
	return t.estado ~= nil and t.estado ~= "ESPERA" and t.estado ~= "DERROTA" and t.estado ~= "MUERTO"
end

-- { clave, dentro = { Player }, jefe = tabla del combate | nil } o nil si no está en una copia de dungeon de la que es
-- miembro. dentro = miembros en línea dentro de esa copia (abatidos incluidos).
local function instancia(player)
	local pos, guid = player:getPosition(), player:getGuid()
	if Dungeon and Dungeon.instEn and Instancias and Instancias.enRegion(pos) then
		local inst = Dungeon.instEn(pos)
		if inst and inst.miembros[guid] then
			local jefe
			for _, j in pairs(inst.datos.jefes or {}) do
				if enCombate(j) and Creature(j.id or 0) then
					jefe = j
					break
				end
			end
			local rey = inst.datos.rey -- jefe final con su propia máquina de estados (cripta/cripta.lua: FASE_1…)
			if not jefe and rey and enCombate(rey) and Creature(rey.id or 0) then
				jefe = rey
			end
			return { clave = inst, dentro = inst:dentro(), jefe = jefe }
		end
	end
	for _, M in ipairs({ Gorruk or false, Cripta or false }) do -- las dos antiguas, con su propia tabla de copias
		local copia = M and M.instancias and M.copiaDe and M.copiaDe(pos)
		local inst = copia and M.instancias[copia]
		if inst and inst.miembros[guid] then
			local dentro = {}
			for _, nombre in pairs(inst.miembros) do
				local p = Player(nombre)
				if p and M.copiaDe(p:getPosition()) == copia then
					dentro[#dentro + 1] = p
				end
			end
			return { clave = inst, dentro = dentro, jefe = enCombate(inst) and inst or nil }
		end
	end
	return nil
end
A.instancia = instancia

--- Resurrecciones que quedan en el combate de jefe en el que está el jugador, o nil si no hay combate de jefe.
local function resQuedan(player)
	local ctx = instancia(player)
	if not ctx or not ctx.jefe then
		return nil, ctx
	end
	-- una copia puede fijar las suyas (def.resPorCombate: las raids, raid/farero.lua); si no, A.RES_POR_COMBATE
	local max = ctx.clave and ctx.clave.def and ctx.clave.def.resPorCombate or A.RES_POR_COMBATE
	return max - (A.contadores[ctx.jefe] or 0), ctx
end
A.resQuedan = resQuedan

-- ── Mensajes al cliente ─────────────────────────────────────────────────────────────────────────────────────────
local function enviar(p, e)
	local res = resQuedan(p)
	local t = ahora()
	local msg = ("A|%d|%d|%d|%s"):format(math.max(0, e.hasta - t), math.max(0, (res == 0 and t or e.boton) - t), res or -1, e.ayudante or "")
	-- solo si cambió algo distinto del paso del tiempo (el cliente cuenta solo)
	local firma = ("%d|%d|%d|%s"):format(e.hasta, res == 0 and 0 or e.boton, res or -1, e.ayudante or "")
	if e.enviado ~= firma then
		e.enviado = firma
		p:sendExtendedOpcode(A.OPCODE, msg)
	end
end

-- ── Condiciones del abatido ─────────────────────────────────────────────────────────────────────────────────────
local MALOS = { CONDITION_POISON, CONDITION_FIRE, CONDITION_ENERGY, CONDITION_BLEEDING, CONDITION_PARALYZE, CONDITION_CURSED,
	CONDITION_FREEZING, CONDITION_DAZZLED, CONDITION_DROWN }

local function ponerCondiciones(p, ms)
	-- sin subid: el motor mira hasCondition(ROOTED / PACIFIED) con subid 0 al andar y al atacar
	local q = Condition(CONDITION_ROOTED, CONDITIONID_COMBAT)
	q:setParameter(CONDITION_PARAM_TICKS, ms)
	p:addCondition(q)
	local pac = Condition(CONDITION_PACIFIED, CONDITIONID_COMBAT)
	pac:setParameter(CONDITION_PARAM_TICKS, ms)
	p:addCondition(pac)
	local o = Condition(CONDITION_OUTFIT, CONDITIONID_COMBAT)
	o:setParameter(CONDITION_PARAM_SUBID, A.SUB)
	o:setParameter(CONDITION_PARAM_TICKS, ms)
	o:setOutfit({ lookTypeEx = A.CADAVER[p:getSex()] or A.CADAVER[1] })
	p:addCondition(o)
end

local function quitarCondiciones(p)
	p:removeCondition(CONDITION_ROOTED, CONDITIONID_COMBAT, 0)
	p:removeCondition(CONDITION_PACIFIED, CONDITIONID_COMBAT, 0)
	p:removeCondition(CONDITION_OUTFIT, CONDITIONID_COMBAT, A.SUB)
end

local function companeros(p)
	local party = p:getParty()
	if not party then
		return {}
	end
	local l = {}
	for _, m in ipairs({ party:getLeader(), unpack(party:getMembers()) }) do
		if m and m:getId() ~= p:getId() then
			l[#l + 1] = m
		end
	end
	return l
end

-- ── Abatir, levantar, morir ─────────────────────────────────────────────────────────────────────────────────────
local arrancar

function A.abatir(p, killer)
	local guid, t = p:getGuid(), ahora()
	local solo = p:getParty() == nil
	local e = { pid = p:getId(), nombre = p:getName(), desde = t, hasta = t + A.DURACION_MS, boton = solo and t or t + A.BOTON_GRUPO_MS }
	A.lista[guid] = e
	if Lanzamiento then
		Lanzamiento.cancelar(p)
	end
	for _, c in ipairs(MALOS) do
		p:removeCondition(c)
	end
	p:addHealth(1 - p:getHealth()) -- addHealth no pasa por onHealthChange (origen NONE): no lo frena la inmunidad
	pcall(function() p:setTarget(nil) end)
	ponerCondiciones(p, A.DURACION_MS + 2000)
	p:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
	local ctx = instancia(p)
	local res = resQuedan(p)
	aviso(p, res == 0 and "Has ca\237do y no quedan resurrecciones en este combate." or "Has ca\237do. Un compa\241ero puede levantarte: que se quede a tu lado.")
	for _, m in ipairs(ctx and ctx.dentro or companeros(p)) do
		if m:getId() ~= p:getId() and not A.es(m) then
			aviso(m, p:getName() .. (res == 0 and " est\225 abatido y no quedan resurrecciones en este combate."
				or " est\225 abatido. Qu\233date quieto a su lado para levantarlo."))
		end
	end
	log("{} abatido por {} en {} (grupo: {}, combate de jefe: {})", p:getName(), killer and killer:getName() or "-", p:getPosition():toString(),
		tostring(not solo), tostring(res ~= nil))
	enviar(p, e)
	arrancar()
end

local function terminar(p, e)
	A.lista[p:getGuid()] = nil
	quitarCondiciones(p)
	if e and e.ayudante then
		local h = Player(e.ayudante)
		if h and Lanzamiento then
			Lanzamiento.cancelar(h)
		end
	end
	p:sendExtendedOpcode(A.OPCODE, "F")
end

--- Levanta al abatido t. quien: Player que lo levanta (o nil). Devuelve true si lo levantó.
function A.levantar(t, quien, pct, como)
	local e = A.lista[t:getGuid()]
	if not e then
		return false
	end
	local res, ctx = resQuedan(t)
	if res and res <= 0 then
		if quien then
			quien:sendCancelMessage("No quedan resurrecciones en este combate.")
		end
		return false
	end
	if res then
		A.contadores[ctx.jefe] = (A.contadores[ctx.jefe] or 0) + 1
	end
	terminar(t, e)
	t:addHealth(math.max(1, math.floor(t:getMaxHealth() * (pct or A.VIDA_PCT) / 100)) - t:getHealth())
	t:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	aviso(t, quien and ("%s te levanta."):format(quien:getName()) or "Te levantas.")
	if quien then
		aviso(quien, ("Levantas a %s."):format(t:getName()))
	end
	if res and ctx then
		local quedan = res - 1
		for _, m in ipairs(ctx.dentro) do
			aviso(m, ("Resurrecciones en este combate: quedan %d."):format(quedan))
			local em = A.lista[m:getGuid()]
			if em then
				enviar(m, em)
			end
		end
	end
	log("{} levanta a {} ({}, {} %, resurrecciones que quedan: {})", quien and quien:getName() or "-", t:getName(), como or "?", pct or A.VIDA_PCT,
		res and (res - 1) or "-")
	return true
end

--- Muerte de verdad (Canary): Ir al templo, fin del tiempo o wipe.
function A.morir(p, motivo)
	local guid = p:getGuid()
	local e = A.lista[guid]
	if not e then
		return false
	end
	terminar(p, e)
	log("{} muere ({})", p:getName(), motivo)
	aceptando[guid] = true
	for _ = 1, 3 do -- el escudo de maná o un escudo de savia pueden comerse el primer golpe
		if p:getHealth() <= 0 then
			break
		end
		p:addHealth(-(p:getHealth() + p:getMana() + 1000), COMBAT_UNDEFINEDDAMAGE)
	end
	aceptando[guid] = nil
	return true
end

--- Revivir (clases/druida.lua) sobre un abatido: a 4 casillas y a la vista; vale en combate. true si lo levanta.
function A.levantarConHechizo(druida, t)
	local a, b = t:getPosition(), druida:getPosition()
	if a.z ~= b.z or a:getDistance(b) > 4 or not b:isSightClear(a) then
		druida:sendCancelMessage("Tienes que estar a 4 casillas o menos.")
		druida:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	return A.levantar(t, druida, A.VIDA_HECHIZO_PCT, "hechizo")
end

-- ── Reloj (solo mientras hay abatidos o contadores de resurrecciones) ───────────────────────────────────────────
local function soltarMonstruos(p)
	local pos = p:getPosition()
	for _, c in ipairs(Game.getSpectators(pos, false, false, 8, 8, 6, 6)) do
		local m = c:getMonster()
		if m and m:getTarget() and m:getTarget():getId() == p:getId() then
			m:removeTarget(p)
			local otro
			for _, o in ipairs(m:getTargetList() or {}) do
				if o:getId() ~= p:getId() and not A.es(o) and o:getHealth() > 0 then
					otro = o
					break
				end
			end
			pcall(function()
				if otro then
					m:selectTarget(otro)
				else
					m:setTarget(nil)
					m:setFollowCreature(nil)
				end
			end)
		end
	end
end

local function adyacente(a, b)
	return a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) <= 1
end

-- Ayuda a mano: un jugador vivo, quieto desde el tick anterior, en una casilla junto al abatido, empieza a canalizar.
local function buscarAyudante(p, e)
	if e.ayudante then
		local h = Player(e.ayudante)
		if h and Lanzamiento.cargando(h) then
			return
		end
		e.ayudante = nil
	end
	local pos = p:getPosition()
	for _, h in ipairs(Game.getSpectators(pos, false, true, 1, 1, 1, 1)) do
		local hp = h:getPosition()
		local clave = hp.x .. "," .. hp.y .. "," .. hp.z
		if h:getId() ~= p:getId() and not A.es(h) and h:getHealth() > 0 and adyacente(hp, pos) and quietos[h:getId()] == clave
			and not Lanzamiento.cargando(h) then
			local res = resQuedan(p)
			if res == 0 then
				if avisadoSinRes[h:getId()] ~= p:getGuid() then
					avisadoSinRes[h:getId()] = p:getGuid()
					h:sendCancelMessage("No quedan resurrecciones en este combate.")
				end
				return
			end
			local tguid, nombre = p:getGuid(), p:getName()
			e.ayudante = h:getName()
			aviso(h, ("Levantando a %s: no te muevas."):format(nombre))
			Lanzamiento.iniciar(h, nil, 0, "Levantando", A.CANAL_MS, function(hh)
				local t = Player(nombre)
				if t and A.lista[tguid] and adyacente(hh:getPosition(), t:getPosition()) then
					A.levantar(t, hh, A.VIDA_PCT, "a mano")
				end
			end, { danio = true })
			return
		end
	end
end

local function wipe(ctx)
	for _, m in ipairs(ctx.dentro) do
		aviso(m, "Todo el grupo ha ca\237do.")
	end
	log("wipe: {} abatidos a la vez", #ctx.dentro)
	for _, m in ipairs(ctx.dentro) do
		A.morir(m, "wipe")
	end
end

local function tick()
	local t = ahora()
	local vistas = {}
	for guid, e in pairs(A.lista) do
		local p = Player(e.pid)
		if not p then
			A.lista[guid] = nil -- salió del juego (no debería: onLogout lo impide)
		elseif t >= e.hasta then
			aviso(p, "Se acab\243 el tiempo: vuelves al templo.")
			A.morir(p, "tiempo")
		else
			if p:getHealth() ~= 1 then
				p:addHealth(1 - p:getHealth())
			end
			soltarMonstruos(p)
			local ctx = instancia(p)
			if ctx and not vistas[ctx.clave] then
				vistas[ctx.clave] = true
				local todos = #ctx.dentro > 0
				for _, m in ipairs(ctx.dentro) do
					if not A.es(m) then
						todos = false
						break
					end
				end
				if todos then
					wipe(ctx)
				end
			end
			if A.lista[guid] then
				buscarAyudante(p, e)
				enviar(p, e)
			end
		end
	end
	-- quién estaba quieto dónde (para la ayuda a mano del tick siguiente)
	quietos = {}
	for _, e in pairs(A.lista) do
		local p = Player(e.pid)
		if p then
			for _, h in ipairs(Game.getSpectators(p:getPosition(), false, true, 1, 1, 1, 1)) do
				local hp = h:getPosition()
				quietos[h:getId()] = hp.x .. "," .. hp.y .. "," .. hp.z
			end
		end
	end
	-- resurrecciones: el contador vive lo que dura el combate de ese jefe
	for j in pairs(A.contadores) do
		if not enCombate(j) then
			A.contadores[j] = nil
		end
	end
	if next(A.lista) == nil and next(A.contadores) == nil then
		enMarcha = false
		quietos, avisadoSinRes = {}, {}
		return
	end
	addEvent(tick, A.TICK)
end

arrancar = function()
	if not enMarcha then
		enMarcha = true
		addEvent(tick, A.TICK)
	end
end

-- ── Eventos ─────────────────────────────────────────────────────────────────────────────────────────────────────
local function deJugador(c)
	if not c then
		return false
	end
	if c:isPlayer() then
		return true
	end
	local m = c:getMaster()
	return m ~= nil and m:isPlayer()
end

local caer = CreatureEvent("AbatidoCaer")
function caer.onPrepareDeath(creature, killer)
	local p = creature:getPlayer()
	if not p then
		return true
	end
	local guid = p:getGuid()
	if aceptando[guid] then
		return true
	end
	if A.lista[guid] then
		return false -- ya abatido: algo sin origen (addHealth de un script) no lo remata
	end
	if deJugador(killer) or p:getGroup():getAccess() then
		return true
	end
	if PvpArena and PvpArena.enPartida(p) then -- pvp/arena.lua: en la arena no hay abatido (caes como espectador)
		return true
	end
	A.abatir(p, killer)
	return false
end
caer:register()

local danio = CreatureEvent("AbatidoInmune")
function danio.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if A.lista[creature:getGuid()] or (attacker and attacker:isPlayer() and A.lista[attacker:getGuid()]) then
		return 0, ptipo, 0, stipo -- ni daño ni curas: solo se sale levantado o muerto; y el abatido no hace daño
	end
	return primary, ptipo, secondary, stipo
end
danio:register()

local salir = CreatureEvent("AbatidoLogout")
function salir.onLogout(player)
	if A.lista[player:getGuid()] then
		player:sendCancelMessage("No puedes salir mientras est\225s abatido.")
		return false
	end
	return true
end
salir:register()

local function pedido(player, buffer)
	local e = A.lista[player:getGuid()]
	if not e then
		if buffer == "P" then
			player:sendExtendedOpcode(A.OPCODE, "F")
		end
		return
	end
	if buffer == "T" then
		if ahora() >= e.boton or resQuedan(player) == 0 then
			aviso(player, "Aceptas tu destino y vuelves al templo.")
			A.morir(player, "templo")
		else
			player:sendCancelMessage("Espera: tu grupo todav\237a puede levantarte.")
		end
	elseif buffer == "P" then
		e.enviado = nil
		enviar(player, e)
	end
end

local op = CreatureEvent("AbatidoOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode == A.OPCODE then
		pedido(player, buffer)
	end
end
op:register()

local entrar = CreatureEvent("AbatidoLogin")
function entrar.onLogin(player)
	player:registerEvent("AbatidoCaer")
	player:registerEvent("AbatidoInmune")
	player:registerEvent("AbatidoLogout")
	player:registerEvent("AbatidoOpcode")
	quitarCondiciones(player) -- por si el servidor se cayó con él abatido
	return true
end
entrar:register()

-- !templo: lo mismo que el botón (para clientes sin el módulo)
local cmd = TalkAction("!templo")
function cmd.onSay(player)
	local e = A.lista[player:getGuid()]
	if not e then
		player:sendCancelMessage("No est\225s abatido.")
		return false
	end
	pedido(player, "T")
	return false
end
cmd:groupType("normal")
cmd:register()
