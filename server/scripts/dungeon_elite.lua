-- Monstruos ÉLITE de las dungeons (27-oct, pedido del usuario: «los monstruos normales en dungeon deben ser Élite como
-- lo hace WoW, más retadores que los monstruos normales»). Vault: OT-MMO/dungeons/balance.md, sección «Élite».
--   · Quién: todo monstruo de un PACK de una copia (Inst:pack de dungeon.lua), normal o heroica. Jefes y adds no.
--   · Vida y daño: dungeon_balance.lua (DB.ELITE y elite = {…} por dungeon), que llama a DungeonElite.registrar.
--   · Se nota: al mirarlo, «un bandido veterano (Élite)»; el cliente (modules/game_elite) le pone el marco dorado en la
--     barra de vida y en el marco de objetivo. Opcode 139 «E|id,id,…»: los élite vivos de la copia, a cada miembro que
--     está dentro (otra vez al reconectar o si nacen más). El cliente solo pinta.
--   · UNA habilidad pequeña por tipo, con los avisos de jefe de siempre (combate/avisos.lua) a escala pequeña:
--       cuerpo    Furia: bajo el 30 %, una vez, +50 % de daño y más velocidad (aviso DEFIÉNDETE a su objetivo).
--       distancia Golpe cargado: cada 14 s, zona roja en cruz sobre su objetivo (2 s); quien siga dentro recibe el golpe.
--       sanador   Sanar aliado: cada 12 s, si un élite cercano está bajo el 70 %, canaliza 2 s (INTERRUMPE) y le cura un 30 %.
--       bestia    Aullido: al entrar en combate, una vez, llama a la pelea al élite quieto más cercano (≤ 5 casillas).
-- El tipo sale de TIPOS (por nombre) y, si no está, del tipo de monstruo: a distancia (targetDistance > 1) o cuerpo a
-- cuerpo. «ninguna»: el monstruo ya hace eso mismo con su script (p. ej. los chamanes de Gorruk canalizan la cura del
-- pack en gorruk.lua) y una segunda canalización pisaría su interrupción.
-- Canary carga los scripts en orden cualquiera: aquí no se usa nada de otros archivos al cargar.

DungeonElite = DungeonElite or {}
local E = DungeonElite

E.OPCODE = 139
E.ETIQUETA = " (\201lite)" -- cp1252: «(Élite)»

E.CFG = {
	furia = { umbral = 30, extra = 1.5, velocidad = 60 },
	cargado = { cada = 14000, primero = 6000, ms = 2000, alcance = 7, pct = { 12, 16 } }, -- % de la vida máx. (antes del ×élite)
	sanar = { cada = 12000, primero = 5000, ms = 2000, radio = 6, umbral = 70, pct = 30 },
	aullido = { radio = 5, max = 1 },
}

-- Por nombre (clave ASCII de createMonsterType). Lo que no está: distancia si targetDistance > 1, si no cuerpo.
E.TIPOS = {
	-- bestias
	["Perro de Guerra"] = "bestia", ["Troll de Escarcha"] = "bestia", ["Necrofago del Osario"] = "bestia",
	["Arana de Cristal de la Fundicion"] = "bestia", ["Gusano de Fulgurita de la Fundicion"] = "bestia",
	["Lobo de Corteza del Santuario"] = "bestia", ["Oso de Musgo del Santuario"] = "bestia",
	["Escarabajo Micobionte del Archivo"] = "bestia", ["Fungosaurio del Archivo"] = "bestia",
	["Grifo de la Bateria"] = "bestia", ["Rinoceronte de la Bateria"] = "bestia", ["Arpia de la Bateria"] = "bestia",
	["Behemot de la Bateria"] = "bestia", ["Acechador de la Camara"] = "bestia", ["Gargola del Bastion"] = "bestia",
	-- sanadores
	["Hermana de la Abadia"] = "sanador", ["Doliente"] = "sanador", ["Driada Marchita del Santuario"] = "sanador",
	["Elector de la Camara"] = "sanador", ["Penitente del Palacio"] = "sanador", ["Hongo Hediondo del Archivo"] = "sanador",
	-- a distancia o magos que no llevan targetDistance
	["Orco Lancero"] = "distancia", ["Igneo de la Camara"] = "distancia", ["Elemental de Destello de la Fundicion"] = "distancia",
	["Elemental de la Bateria"] = "distancia", ["Chispa de la Bateria"] = "distancia", ["Anima del Palacio"] = "distancia",
	["Portaantorchas de la Camara"] = "distancia", ["Eco de Juramento del Santuario"] = "distancia",
	-- ya lo hacen con su script
	["Chaman Orco"] = "ninguna", -- gorruk.lua: canaliza la cura del pack (INTERRUMPE)
	["Farolero del Bastion"] = "ninguna", -- monstruos/costa.lua: su propia canalización interrumpible
}

local elites = {} -- [id] = { tipo, dungeon, inst, proxima, ... }
local enviado = {} -- [guid] = { [inst.id] = versión enviada }

local function ahora()
	return systemTime()
end

local function tipoDe(m)
	local t = E.TIPOS[m:getName()]
	if t then
		return t
	end
	local mt = m:getType()
	local ok, d = pcall(function() return mt:targetDistance() end)
	return (ok and tonumber(d) and d > 1) and "distancia" or "cuerpo"
end
E.tipoDe = tipoDe

function E.es(m)
	return m ~= nil and elites[m:getId()] ~= nil
end

--- Lo llama DungeonBalance.aplicar al crear un monstruo de pack. inst = la copia (dungeon.lua).
function E.registrar(m, dungeon, inst)
	local mt = m:getType()
	local desc = mt and mt:nameDescription()
	if mt and desc and desc ~= "" then
		m:setName(mt:name(), desc:lower() .. E.ETIQUETA) -- mismo nombre (no recarga la criatura), otra descripción
	end
	elites[m:getId()] = { tipo = tipoDe(m), dungeon = dungeon, inst = inst }
	m:registerEvent("DungeonEliteMuerte")
	if inst then
		inst.eliteVer = (inst.eliteVer or 0) + 1
	end
end

-- ── Marca en el cliente ─────────────────────────────────────────────────────────────────────────────────────────
local function enviar(inst)
	local ids
	for _, p in ipairs(inst:dentro()) do
		local g = p:getGuid()
		enviado[g] = enviado[g] or {}
		if enviado[g][inst.id] ~= inst.eliteVer then
			if not ids then
				ids = {}
				for id, e in pairs(elites) do
					if e.inst == inst and Creature(id) then
						ids[#ids + 1] = id
					end
				end
			end
			enviado[g][inst.id] = inst.eliteVer
			-- trozos cortos: un paquete extendido no debe pasar de unos pocos KB
			for i = 1, #ids, 120 do
				p:sendExtendedOpcode(E.OPCODE, "E|" .. table.concat(ids, ",", i, math.min(#ids, i + 119)))
			end
		end
	end
end

-- ── Habilidades ─────────────────────────────────────────────────────────────────────────────────────────────────
local function vivo(c)
	return c and c:getHealth() > 0
end

local function objetivoJugador(inst, c)
	local t = c:getTarget()
	if t and t:isPlayer() and inst.copia:contiene(t:getPosition()) and not inst:caido(t) then
		return t
	end
end

local function cercanos(inst, c, r)
	local l = {}
	for _, p in ipairs(inst:vivos()) do
		if p:getPosition():getDistance(c:getPosition()) <= r then
			l[#l + 1] = p
		end
	end
	return l
end

local function furia(inst, c, e)
	if e.furia or c:getHealth() * 100 > c:getMaxHealth() * E.CFG.furia.umbral then
		return
	end
	e.furia = true
	local f = DungeonBalance and DungeonBalance.danioElite(c)
	if f then
		DungeonBalance.danioElite(c, f * E.CFG.furia.extra)
	end
	c:changeSpeed(E.CFG.furia.velocidad)
	c:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	c:say("*se enfurece*", TALKTYPE_MONSTER_SAY)
	local t = objetivoJugador(inst, c)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", habilidad = "Furia de " .. c:getName(), ms = 2500, jugadores = t and { t } or cercanos(inst, c, 8) })
end

local function cruz(p)
	local l = {}
	for _, d in ipairs({ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local q = Position(p.x + d[1], p.y + d[2], p.z)
		local t = Tile(q)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
			l[#l + 1] = q
		end
	end
	return l
end

local function cargado(inst, c, e)
	local cfg = E.CFG.cargado
	local t = objetivoJugador(inst, c)
	if not t then
		return
	end
	if not e.proxima then
		e.proxima = ahora() + cfg.primero
		return
	end
	if ahora() < e.proxima or t:getPosition():getDistance(c:getPosition()) > cfg.alcance then
		return
	end
	e.proxima = ahora() + cfg.cada
	local casillas = cruz(t:getPosition())
	c:say("*apunta con calma*", TALKTYPE_MONSTER_SAY)
	local cid = c:getId()
	-- lista propia (inst.eliteMarcas): cada dungeon guarda las suyas en inst.datos.marcas con su propio formato
	inst.eliteMarcas = inst.eliteMarcas or {}
	inst.eliteMarcas[#inst.eliteMarcas + 1] = { fin = ahora() + cfg.ms, casillas = casillas, autor = cid,
		id = Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = cfg.ms, jugadores = inst:vivos(), casillas = casillas }) }
end

-- Al vencer una zona del golpe cargado: golpea a quien siga encima (lo visto es lo que cuenta).
local function procesarMarcas(inst)
	local quedan = {}
	for _, mk in ipairs(inst.eliteMarcas or {}) do
		if ahora() >= mk.fin then
			Avisos.cancelar(mk.id)
			local tocadas = {}
			for _, p in ipairs(mk.casillas) do
				tocadas[p.x .. "," .. p.y .. "," .. p.z] = true
				p:sendMagicEffect(CONST_ME_EXPLOSIONAREA)
			end
			local m = Creature(mk.autor)
			for _, j in ipairs(inst:vivos()) do
				local q = j:getPosition()
				if m and vivo(m) and tocadas[q.x .. "," .. q.y .. "," .. q.z] then
					m:getPosition():sendDistanceEffect(q, CONST_ANI_ENERGYBALL)
					Combate.golpe(m, j, E.CFG.cargado.pct, COMBAT_PHYSICALDAMAGE, CONST_ME_EXPLOSIONHIT, { "muro" })
				end
			end
		else
			quedan[#quedan + 1] = mk
		end
	end
	inst.eliteMarcas = quedan
end

local function sanar(inst, c, e)
	local cfg = E.CFG.sanar
	if e.canal then
		if ahora() < e.canal.fin then
			return
		end
		Combate.quitarInterrumpible(c)
		Avisos.cancelar(e.canal.aviso)
		local a = Creature(e.canal.aliado)
		e.canal = nil
		e.proxima = ahora() + cfg.cada
		if vivo(a) then
			a:addHealth(math.floor(a:getMaxHealth() * cfg.pct / 100))
			a:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			c:getPosition():sendDistanceEffect(a:getPosition(), CONST_ANI_SMALLHOLY)
		end
		return
	end
	if not objetivoJugador(inst, c) then
		return
	end
	if not e.proxima then
		e.proxima = ahora() + cfg.primero
		return
	end
	if ahora() < e.proxima then
		return
	end
	-- el élite cercano más herido (él incluido) bajo el umbral
	local mejor, pctMejor
	for id, o in pairs(elites) do
		local a = o.inst == inst and Creature(id)
		if a and vivo(a) and a:getPosition():getDistance(c:getPosition()) <= cfg.radio then
			local pct = a:getHealth() * 100 / a:getMaxHealth()
			if pct < cfg.umbral and (not pctMejor or pct < pctMejor) then
				mejor, pctMejor = a, pct
			end
		end
	end
	if not mejor then
		e.proxima = ahora() + 1500
		return
	end
	e.canal = { fin = ahora() + cfg.ms, aliado = mejor:getId(),
		aviso = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Sanar aliado", ms = cfg.ms, lanza = c:getId(), jugadores = cercanos(inst, c, 9) }) }
	c:say("*reza por " .. (mejor == c and "s\237" or "un aliado") .. "*", TALKTYPE_MONSTER_SAY)
	Combate.registrarInterrumpible(c, function(fuente)
		if not e.canal then
			return false
		end
		Avisos.cancelar(e.canal.aviso)
		e.canal = nil
		e.proxima = ahora() + cfg.cada
		c:getPosition():sendMagicEffect(CONST_ME_STUN)
		inst:avisar(("%s corta Sanar aliado."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

local function aullido(inst, c, e)
	if e.aullo then
		return
	end
	local t = objetivoJugador(inst, c)
	if not t then
		return
	end
	e.aullo = true
	local cfg = E.CFG.aullido
	local llamados = {}
	for id, o in pairs(elites) do
		local a = o.inst == inst and id ~= c:getId() and Creature(id)
		if a and vivo(a) and not a:getTarget() and a:getPosition().z == c:getPosition().z
			and a:getPosition():getDistance(c:getPosition()) <= cfg.radio then
			llamados[#llamados + 1] = { a, a:getPosition():getDistance(c:getPosition()), o }
		end
	end
	table.sort(llamados, function(x, y) return x[2] < y[2] end)
	c:getPosition():sendMagicEffect(CONST_ME_SOUND_RED)
	c:say("*a\250lla*", TALKTYPE_MONSTER_SAY)
	local n = 0
	for i = 1, math.min(cfg.max, #llamados) do
		local a, o = llamados[i][1], llamados[i][3]
		o.aullo = true -- el llamado no vuelve a aullar: sin cadenas
		Amenaza.sumar(a, t, 1)
		a:selectTarget(t)
		a:getPosition():sendMagicEffect(CONST_ME_SOUND_YELLOW)
		n = n + 1
	end
	Avisos.secundario({ encuentro = inst:encuentro(), texto = n > 0 and ("Aullido: acuden %d más"):format(n) or "Aullido", ms = 2500, jugadores = cercanos(inst, c, 10) })
end

local HAB = { cuerpo = furia, distancia = cargado, sanador = sanar, bestia = aullido }

--- Cada tick de la copia (dungeon.lua tickInst): marca en el cliente y habilidades.
function E.tick(inst)
	if inst.eliteVer then
		enviar(inst)
	end
	if inst.eliteMarcas and #inst.eliteMarcas > 0 then
		procesarMarcas(inst)
	end
	for id, e in pairs(elites) do
		if e.inst == inst then
			local c = Creature(id)
			if not vivo(c) then
				elites[id] = nil
			else
				local h = HAB[e.tipo]
				if h then
					local ok, err = pcall(h, inst, c, e)
					if not ok then
						logger.error("[Elite] {} ({}): {}", c:getName(), e.tipo, tostring(err))
						e.tipo = "ninguna"
					end
				end
			end
		end
	end
end

local muerte = CreatureEvent("DungeonEliteMuerte")
function muerte.onDeath(creature, corpse)
	local e = elites[creature:getId()]
	-- gema (equipo/gemas.lua): 5 %, en el cadáver con el resto del botín
	local gema = e and Gemas and Gemas.tirar("elite")
	if gema and corpse and corpse:isContainer() then
		local g = Gemas.crear(gema)
		if g and corpse:addItemEx(g, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= RETURNVALUE_NOERROR then g:remove() end
	end
	if e and e.canal then
		Avisos.cancelar(e.canal.aviso)
		Combate.quitarInterrumpible(creature)
	end
	elites[creature:getId()] = nil
	return true
end
muerte:register()

-- Al entrar al juego el cliente no recuerda nada: se le vuelve a mandar la lista de su copia.
local login = CreatureEvent("DungeonEliteLogin")
function login.onLogin(player)
	enviado[player:getGuid()] = nil
	return true
end
login:register()
