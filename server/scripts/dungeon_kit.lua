-- DungeonKit: piezas de encuentro comunes a las dungeons instanciadas de la biblioteca dungeon.lua (Gorruk v2, Cripta
-- v2; la Fortaleza v2 tiene las suyas copiadas dentro y no usa esto). Solo funciones: no registra eventos ni guarda
-- estado propio (todo vive en inst.datos), así que cargar este archivo no cambia nada hasta que una dungeon lo usa.
--   · marcas en el suelo: lo que se ve (Avisos.zona) es exactamente lo que golpea
--   · jefes: espera quieto en su sitio (D16) → combate al primer golpe o al elegir objetivo → reinicio si la arena se
--     queda sin vivos (D14) → derrota
--   · trash con rol: canalizadores (cura del pack que hay que INTERRUMPIR) y embestidas (carga corta telegrafiada),
--     para que cada sección enseñe lo que su jefe gira (D3b)
-- Vault: OT-MMO/dungeons/reglas-dungeons.md, gorruk-v2.md, cripta-v2.md.

DungeonKit = DungeonKit or {}
local K = DungeonKit

local function ahora()
	return systemTime()
end

-- ── Marcas ──────────────────────────────────────────────────────────────────────────────────────────────────
--- Marca casillas durante ms y, al vencer, llama golpe(jugador) para cada vivo encima. efecto = efecto al estallar.
function K.marcar(inst, casillas, ms, golpe, efecto, tipo)
	inst.datos.marcas = inst.datos.marcas or {}
	local id = Avisos.zona({ encuentro = inst:encuentro(), tipo = tipo or "PELIGRO", ms = ms, jugadores = inst:vivos(), casillas = casillas })
	inst.datos.marcas[#inst.datos.marcas + 1] = { id = id, fin = ahora() + ms, casillas = casillas, golpe = golpe, efecto = efecto or CONST_ME_GROUNDSHAKER }
end

function K.procesarMarcas(inst)
	local quedan = {}
	for _, m in ipairs(inst.datos.marcas or {}) do
		if ahora() >= m.fin then
			Avisos.cancelar(m.id)
			local tocadas = {}
			for _, p in ipairs(m.casillas) do
				tocadas[p.x .. "," .. p.y .. "," .. p.z] = true
				p:sendMagicEffect(m.efecto)
			end
			for _, j in ipairs(inst:vivos()) do
				local q = j:getPosition()
				if tocadas[q.x .. "," .. q.y .. "," .. q.z] then
					m.golpe(j)
				end
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.datos.marcas = quedan
end

function K.limpiarMarcas(inst)
	for _, m in ipairs(inst.datos.marcas or {}) do
		Avisos.cancelar(m.id)
	end
	inst.datos.marcas = {}
end

--- Casillas con suelo y que se pisan en un cuadrado de radio r alrededor de c (Position absoluta).
function K.cuadro(c, r, sinCentro)
	local l = {}
	for dy = -r, r do
		for dx = -r, r do
			if not (sinCentro and dx == 0 and dy == 0) then
				local p = Position(c.x + dx, c.y + dy, c.z)
				local t = Tile(p)
				if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
					l[#l + 1] = p
				end
			end
		end
	end
	return l
end

--- Casillas pisables de un rectángulo de la plantilla { x0, y0, x1, y1, z }.
function K.rect(inst, r)
	local l = {}
	for y = r.y0, r.y1 do
		for x = r.x0, r.x1 do
			local p = inst:pos(x, y, r.z)
			local t = Tile(p)
			if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
				l[#l + 1] = p
			end
		end
	end
	return l
end

function K.quitar(inst, ids)
	for _, c in ipairs(inst:vivosDe(ids or {})) do
		c:remove()
	end
end

--- El vivo al que ir: el primero con ese rol si se pide («sanador», «tanque»: Combate.rol, por rama o rol), si no el
--- más herido (en %).
function K.objetivo(inst, preferir)
	local vivos = inst:vivos()
	for _, p in ipairs(vivos) do
		if preferir and Combate.rol(p) == preferir then
			return p
		end
	end
	table.sort(vivos, function(a, b)
		return a:getHealth() / a:getMaxHealth() < b:getHealth() / b:getMaxHealth()
	end)
	return vivos[1]
end

--- Crea un add que va directo a un jugador (no espera a «verlo»).
function K.add(inst, nombre, r, lista, presa)
	local m = inst:crear(nombre, r)
	if not m then
		return nil
	end
	lista[#lista + 1] = m:getId()
	m:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	presa = presa or K.objetivo(inst)
	if presa then
		Amenaza.sumar(m, presa, 50)
		m:selectTarget(presa)
	end
	return m
end

-- ── Jefes ───────────────────────────────────────────────────────────────────────────────────────────────────
-- inst.datos.jefes[clave] = { id, estado = "ESPERA"|"COMBATE"|"DERROTA", sitio = {x,y,z} (plantilla), arena = rect,
-- adds = {} }; def.inicio(inst, j), def.reinicio(inst, j)
function K.jefe(inst, clave)
	local j = inst.datos.jefes and inst.datos.jefes[clave]
	return j, j and Creature(j.id)
end

--- Empieza el encuentro (primer golpe o el jefe eligió objetivo): una sola vez por intento.
function K.empezar(inst, clave, inicio)
	local j = inst.datos.jefes[clave]
	if j and j.estado == "ESPERA" then
		j.estado = "COMBATE"
		j.inicio = ahora()
		if inicio then
			inicio(inst, j)
		end
		return true
	end
	return false
end

function K.reiniciar(inst, clave, alReiniciar)
	local j, c = K.jefe(inst, clave)
	j.estado, j.vacia, j.presentado = "ESPERA", nil, false
	K.limpiarMarcas(inst)
	Avisos.limpiarEncuentro(inst:encuentro())
	K.quitar(inst, j.adds)
	j.adds = {}
	if c then
		Combate.quitarInterrumpible(c)
		c:addHealth(c:getMaxHealth() - c:getHealth())
		c:teleportTo(inst:pos(j.sitio), true)
	end
	if alReiniciar then
		alReiniciar(inst, j)
	end
end

--- Arena sin vivos durante ms = reinicio. Devuelve true si reinició.
function K.vigilarArena(inst, clave, ms, alReiniciar)
	local j = inst.datos.jefes[clave]
	if #inst:en(j.arena) > 0 then
		j.vacia = nil
		return false
	end
	j.vacia = j.vacia or ahora()
	if ahora() - j.vacia > (ms or 3000) then
		K.reiniciar(inst, clave, alReiniciar)
		return true
	end
	return false
end

--- D16: en ESPERA el jefe se queda en su sitio y no se despierta por ver a nadie (26-oct, plan de raids §7: solo el
--- daño de un jugador lo despierta, en su onHealthChange → K.empezar). Si elige objetivo se le quita (Dungeon.vigilarEspera).
--- `inicios` ya no se usa; se conserva para no tocar a los llamadores.
function K.vigilarEspera(inst, inicios)
	for _, j in pairs(inst.datos.jefes or {}) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			Dungeon.vigilarEspera(c, inst:pos(j.sitio))
		end
	end
end

--- Presentación (diálogo) la primera vez que alguien pisa la arena.
function K.presentar(inst, clave, nombre, look, texto)
	local j = inst.datos.jefes[clave]
	if j and not j.presentado and Creature(j.id) and #inst:en(j.arena) > 0 then
		j.presentado = true
		Cine.dialogo(inst:vivos(), nombre, look, texto, 3500)
	end
end

-- ── Trash con rol ───────────────────────────────────────────────────────────────────────────────────────────
-- Canalizador: cada `cada` ms, en combate, canaliza `ms` una cura del pack (pct de la vida máxima) que se corta con
-- una interrupción (Golpe Aturdidor…). Presenta el ¡INTERRUMPE! de un jefe. lista = { { id, pack = ids, proxima } }
function K.canalizadores(inst, lista, cfg)
	for _, d in ipairs(lista) do
		local c = Creature(d.id)
		if c and c:getHealth() > 0 then
			local t = c:getTarget()
			if d.canal then
				if ahora() >= d.canal.fin then
					Combate.quitarInterrumpible(c)
					Avisos.cancelar(d.canal.aviso)
					d.canal = nil
					d.proxima = ahora() + cfg.cada
					for _, m in ipairs(inst:vivosDe(d.pack)) do
						m:addHealth(math.floor(m:getMaxHealth() * cfg.pct / 100))
						m:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
					end
					c:say(cfg.grito or "*termina el ritual*", TALKTYPE_MONSTER_SAY)
				end
			elseif t and t:isPlayer() then
				if not d.proxima then
					d.proxima = ahora() + 4000 -- el primer ritual, a los 4 s de empezar la pelea
				elseif ahora() >= d.proxima then
					local cerca = {}
					for _, p in ipairs(inst:vivos()) do
						if p:getPosition():getDistance(c:getPosition()) <= 8 then
							cerca[#cerca + 1] = p
						end
					end
					d.canal = { fin = ahora() + cfg.ms, aviso = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = cfg.nombre, ms = cfg.ms, jugadores = cerca }) }
					c:say(cfg.frase or "*canaliza*", TALKTYPE_MONSTER_SAY)
					Combate.registrarInterrumpible(c, function(fuente)
						if not d.canal then
							return false
						end
						Avisos.cancelar(d.canal.aviso)
						d.canal = nil
						d.proxima = ahora() + cfg.cada
						c:getPosition():sendMagicEffect(CONST_ME_STUN)
						inst:avisar(("%s corta %s."):format(fuente and fuente:getName() or "Alguien", cfg.nombre))
						return true
					end)
				end
			end
		end
	end
end

-- Embestida: cada `cada` ms, con aviso de `ms`, una carga de `largo` casillas hacia su objetivo; golpea a quien quede
-- en la línea y el monstruo acaba al final. Presenta la carga de un jefe. lista = { { id } }
local function signo(v)
	return v > 0 and 1 or (v < 0 and -1 or 0)
end

function K.linea(desde, hacia, largo)
	local dx, dy = hacia.x - desde.x, hacia.y - desde.y
	local paso
	if math.abs(dx) == math.abs(dy) then
		paso = { signo(dx), signo(dy) }
	elseif math.abs(dx) > math.abs(dy) then
		paso = { signo(dx), 0 }
	else
		paso = { 0, signo(dy) }
	end
	local l = {}
	for i = 1, largo do
		local p = Position(desde.x + paso[1] * i, desde.y + paso[2] * i, desde.z)
		local t = Tile(p)
		if not t or not t:getGround() or t:hasFlag(TILESTATE_BLOCKSOLID) then
			break
		end
		l[#l + 1] = p
	end
	return l
end

function K.embestidas(inst, lista, cfg)
	for _, d in ipairs(lista) do
		local c = Creature(d.id)
		local t = c and c:getHealth() > 0 and c:getTarget()
		if t and t:isPlayer() and not inst:caido(t) then
			if not d.proxima then
				d.proxima = ahora() + 4000
			elseif ahora() >= d.proxima and t:getPosition():getDistance(c:getPosition()) <= cfg.largo + 1 then
				d.proxima = ahora() + cfg.cada
				local casillas = K.linea(c:getPosition(), t:getPosition(), cfg.largo)
				if #casillas > 0 then
					c:say(cfg.frase or "*carga*", TALKTYPE_MONSTER_SAY)
					local cid = c:getId()
					K.marcar(inst, casillas, cfg.ms, function(v)
						Combate.golpe(Creature(cid) or v, v, cfg.pct, COMBAT_PHYSICALDAMAGE, CONST_ME_HITAREA, {})
					end, CONST_ME_GROUNDSHAKER)
					local fin = casillas[#casillas]
					addEvent(function()
						local m = Creature(cid)
						local tile = Tile(fin)
						if m and tile and not tile:getTopCreature() then
							m:teleportTo(fin, true)
						end
					end, cfg.ms)
				end
			end
		end
	end
end

-- ── Utilidades de la copia ──────────────────────────────────────────────────────────────────────────────────
--- Pone el actionid a un objeto de la plantilla (o lo crea si `crear` y no está). Devuelve el objeto.
function K.conAid(inst, r, id, aid, crear)
	local p = inst:pos(r)
	local t = Tile(p)
	local it = t and t:getItemById(id)
	if not it and crear then
		it = Game.createItem(id, 1, p)
	end
	if it then
		it:setActionId(aid)
	else
		logger.error("[DungeonKit] {}: falta el objeto {} en {}", inst:encuentro(), id, p:toString())
	end
	return it
end

--- actionid a todo lo que no es suelo en una casilla (set-pieces usables: el esclavo, la inscripción…).
function K.aidCasilla(inst, r, aid)
	local t = Tile(inst:pos(r))
	local n = 0
	for _, it in ipairs(t and t:getItems() or {}) do
		if not it:getType():isGroundTile() then
			it:setActionId(aid)
			n = n + 1
		end
	end
	return n
end

--- Entrega a un jugador (mochila o buzón) y lo apunta en otmmo_recompensas.
function K.entregar(player, id, cantidad, inst, jefe)
	local item = player:addItem(id, cantidad, false)
	if not item then
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, %d, %d)")
		:format(player:getGuid(), inst.id, db.escapeString(jefe), id, cantidad, os.time()))
	return item
end

--- Bebida de una vez por jugador: +pct % de vida máxima durante ms (barriles de respiro, D3c).
function K.vigor(player, subid, pct, ms)
	local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
	c:setParameter(CONDITION_PARAM_SUBID, subid)
	c:setParameter(CONDITION_PARAM_TICKS, ms)
	c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 100 + pct)
	c:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
	player:addCondition(c)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
end
