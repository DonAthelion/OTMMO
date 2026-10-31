-- DUELO de las clases a distancia (31-oct) para el Canary AISLADO (tools/map-editor/balance.sh duelo). NUNCA va al
-- servidor real. Cazador y Gunslinger del mismo nivel, con el mejor equipo de su tramo (equipo/semilla.lua), talentos de
-- daño de su rama y todas las habilidades de su nivel, disparan a un muñeco de mucha vida en arenas separadas (suelo
-- creado al vuelo, lejos del mapa, sin zona protegida ni otros monstruos). Mide por personaje:
--   * daño sostenido (total / segundos), daño de los 10 primeros segundos y la mejor ventana de 10 s (ráfaga);
--   * constancia: coeficiente de variación del daño por tramos de 5 s (bajo = constante);
--   * maná, pociones, flechas gastadas, recargas (doradas / blancas / encasquilladas) y lo que lanzó.
-- «!duelo grupo»: los dos (y un Gunslinger con Cuero de Forajido, que quita amenaza) contra UN muñeco que dispara al que tiene más amenaza:
-- amenaza por daño, daño recibido y % del tiempo que el muñeco los apunta.
--   !duelo solo NIVEL SEGUNDOS      !duelo grupo NIVEL SEGUNDOS
-- Los hechizos se lanzan con su onCastSpell (sonda/bot_cabecera.lua), como sonda/bot_balance.lua.

Duelo = Duelo or {}
local D = Duelo

local function log(fmt, ...)
	logger.info("[BOT] " .. fmt, ...)
end
local function ahora()
	return systemTime()
end

local TICK, GCD = 200, 1000
D.depurar = false
local SIGMA = 60 -- ms de error (desviación típica) de un buen jugador al pulsar R apuntando al centro de la dorada
local ORIGEN = Position(300, 300, 7) -- arenas en (300 + 40·i, 300): fuera del mapa
local ARMADURA = { { 20, 12 }, { 50, 25 }, { 90, 38 } } -- armadura típica de los monstruos del tramo (dungeons)

-- Quién es quién: rama, distancia al muñeco y orden de talentos (como haría un jugador que juega a daño).
local CONFIG = {
	["Qa Cuatro"] = { rama = "punteria", dist = 5, plan = { "flechas_templadas:5", "puntas_afiladas:5", "ojo_del_depredador:5", "golpe_letal:5",
		"disparo_perforante:1", "punta_de_acero:5", "ojo_implacable:5", "salva_implacable:1", "sangre_fria:3", "respiracion_contenida:3", "tiro_a_la_rodilla:3" } },
	["Qa Ocho"] = { rama = "bestias", dist = 5, plan = { "colmillos_afilados:5", "ojo_del_rastreador:5", "fauces_hambrientas:5", "presa_marcada:3",
		"ojo_compartido:5", "llamada_del_oso:1", "zarpazo_del_oso:5", "senor_de_la_manada:1", "estampida:1", "pelaje_grueso:5", "mordida_desgarradora:5" } },
	["Qa Siete"] = { rama = "pistolero", dist = 4, plan = { "mano_firme:5", "doble_filo:5", "desenfundar:5", "ojo_gatillo:5", "danza_balas:1",
		"manos_rapidas:5", "gatillo_rapido:1", "plomo_caliente:5", "pistolero_nato:5", "duelo_sol:1", "cargador_ampliado:3" } },
	["Qa Nueve"] = { rama = "tirador", dist = 7, plan = { "ojo_entrenado:5", "calibre_pesado:5", "paciencia:5", "punto_debil:5", "tiro_rodilla:1",
		"zona_dorada:5", "posicion_tirador:1", "bala_expansiva:5", "francotirador:5", "bala_faro:1", "mira_larga:3" } },
	["Qa Diez"] = { rama = "rafaga", dist = 3, plan = { "brazo_retroceso:5", "barrido_ancho:5", "gatillo_largo:5", "lluvia_caliente:5",
		"granada_fragmentacion:1", "recarga_caliente:5", "cortina_plomo:1", "metralla:5", "plomo_sin_fin:5", "tormenta_plomo:1", "tambor_grande:3" } },
}
local ORDEN = { "Qa Cuatro", "Qa Ocho", "Qa Siete", "Qa Nueve", "Qa Diez" }
-- en grupo, Qa Nueve es un Pistolero con Cuero de Forajido al máximo (menos amenaza)
local CONFIG_GRUPO = { ["Qa Nueve"] = { rama = "pistolero", dist = 5, plan = { "mano_firme:5", "cuero_forajido:3", "doble_filo:2", "desenfundar:5",
	"ojo_gatillo:5", "danza_balas:1", "manos_rapidas:5", "gatillo_rapido:1", "plomo_caliente:5", "pistolero_nato:5", "duelo_sol:1", "cargador_ampliado:3" } } }
local run = { activo = false }
local function cfgDe(n)
	return run.grupo and CONFIG_GRUPO[n] or CONFIG[n]
end

-- Prioridad de cada rama (la primera que esté lista sale; la espera global la lleva el bot).
local COLA_CAZ = { "marca del cazador", "andanada", "flecha envenenada", "disparo multiple", "disparo conmocionante",
	"lluvia de flechas", "gran disparo certero", "disparo certero" }
local COLA = {
	punteria = { "tiro tensado", "salva implacable", "disparo perforante" },
	bestias = { "llamar lobo", "estampida", "llamada del oso", "orden de caza" },
	pistolero = { "ojo de la fundicion", "duelo al sol", "gatillo rapido", "doble tiro", "danza de balas" },
	tirador = { "ojo de la fundicion", "posicion de tirador", "bala del faro", "disparo de precision", "tiro a la rodilla" },
	rafaga = { "ojo de la fundicion", "tormenta de plomo", "cortina de plomo", "granada de fragmentacion", "barrido" },
}
local COLA_GS = { "vaciar el cargador", "lluvia de plomo", "dinamita", "bala de ceniza", "abanico", "cartucho incendiario",
	"gran disparo rapido", "disparo rapido", "granada de ceniza", "tiro al pie" }
-- activas del árbol: solo si el plan les puso el punto
local TALENTO = { ["salva implacable"] = "salva_implacable", ["disparo perforante"] = "disparo_perforante",
	["llamada del oso"] = "llamada_del_oso", estampida = "estampida", ["danza de balas"] = "danza_balas",
	["gatillo rapido"] = "gatillo_rapido", ["duelo al sol"] = "duelo_sol", ["tiro a la rodilla"] = "tiro_rodilla",
	["posicion de tirador"] = "posicion_tirador", ["bala del faro"] = "bala_faro", ["granada de fragmentacion"] = "granada_fragmentacion",
	["cortina de plomo"] = "cortina_plomo", ["tormenta de plomo"] = "tormenta_plomo" }

-- ── Muñeco ───────────────────────────────────────────────────────────────────────────────────────────────────────
local MUNECO = "Muneco de Duelo"
local tipoMuneco = Game.createMonsterType(MUNECO)
tipoMuneco:register({
	description = "un muneco de duelo", experience = 0, outfit = { lookType = 130 }, health = 20000000, maxHealth = 20000000,
	race = "blood", corpse = 0, speed = 0, manaCost = 0, changeTarget = { interval = 60000, chance = 0 },
	strategiesTarget = { nearest = 100 },
	flags = { summonable = false, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
		illusionable = false, canPushItems = false, canPushCreatures = false, staticAttackChance = 100, targetDistance = 1,
		runHealth = 0, healthHidden = false, isBlockable = false, canWalkOnEnergy = true, canWalkOnFire = true, canWalkOnPoison = true },
	light = { level = 0, color = 0 }, voices = { interval = 60000, chance = 0 }, loot = {}, attacks = {},
	defenses = { defense = 0, armor = 10 }, elements = {}, immunities = {}, events = { "Amenaza", "AmenazaMuerte", "DueloMedida" },
})

D.reg = {} -- [pid] = registro de la medida

local med = CreatureEvent("DueloMedida")
function med.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo ~= COMBAT_HEALING and attacker and run.activo then
		local quien = attacker
		if quien:isMonster() and quien:getMaster() then
			quien = quien:getMaster()
		end
		local r = quien:isPlayer() and D.reg[quien:getId()]
		if r then
			local d = math.abs(primary) + math.abs(secondary)
			local s = math.floor((ahora() - run.t0) / 1000)
			if s >= 0 and s < run.seg then
				r.total = r.total + d
				r.porSeg[s] = (r.porSeg[s] or 0) + d
				if attacker:isMonster() then r.mascota = r.mascota + d end
				if ptipo == COMBAT_PHYSICALDAMAGE then r.fisico = r.fisico + d end
			end
		end
	end
	return primary, ptipo, secondary, stipo
end
med:register()

-- ── Arenas ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function suelo(x0, y0, w, h)
	for x = x0, x0 + w do
		for y = y0, y0 + h do
			local pos = Position(x, y, 7)
			if not Tile(pos) then
				Game.createTile(pos)
			end
			local t = Tile(pos)
			if t and not t:getGround() then
				Game.createItem(106, 1, pos) -- hierba
			end
		end
	end
end

-- ── Equipo ───────────────────────────────────────────────────────────────────────────────────────────────────────
local SLOTP = { { 1, CONST_SLOT_HEAD }, { 2, CONST_SLOT_NECKLACE }, { 8, CONST_SLOT_ARMOR }, { 64, CONST_SLOT_LEGS },
	{ 128, CONST_SLOT_FEET }, { 256, CONST_SLOT_RING } }
local FLECHA = 3447

local function kit(voc, nivel)
	local mejor = {}
	local arco = ItemType(3350):getAmmoType()
	for _, f in ipairs(EquipoSemilla or {}) do
		local ranura, tipo, nv, cl = f[3], f[4], f[6], f[5]
		local puede = cl == "" or (("," .. cl .. ","):find("," .. voc .. ",", 1, true) ~= nil)
		local clave = ranura
		if ranura == "mano" then
			clave = (tipo == "arma" and voc == 3 and ItemType(f[1]):getAmmoType() == arco) and "arma" or nil
		elseif ranura == "municion" then
			clave = nil
		elseif tipo ~= "accesorio" and tipo ~= "" and tipo ~= "cuero" then
			clave = nil
		end
		if clave and puede and nv <= nivel then
			local valor = nv * 1000 + f[17] + f[18] + f[19] + f[11] + f[8] * 20
			if not mejor[clave] or valor > mejor[clave][2] then
				mejor[clave] = { f[1], valor }
			end
		end
	end
	local l = {}
	for _, v in pairs(mejor) do l[#l + 1] = v[1] end
	return l
end

local function equipar(p, nivel, rama)
	local voc = p:getVocation():getBaseId()
	for _, s in ipairs({ CONST_SLOT_HEAD, CONST_SLOT_NECKLACE, CONST_SLOT_ARMOR, CONST_SLOT_LEGS, CONST_SLOT_FEET, CONST_SLOT_RING,
		CONST_SLOT_LEFT, CONST_SLOT_RIGHT, CONST_SLOT_AMMO }) do
		local it = p:getSlotItem(s)
		if it then it:remove() end
	end
	local ids = kit(voc, nivel)
	if voc == 13 then
		local fam = ({ pistolero = "pistolas", tirador = "rifle", rafaga = "metralleta" })[rama]
		ids[#ids + 1] = Gunslinger.arma(nivel, fam)
	end
	local puestos = {}
	for _, id in ipairs(ids) do
		local t = ItemType(id)
		local slot
		if t:getWeaponType() ~= WEAPON_NONE and t:getWeaponType() ~= WEAPON_AMMO and t:getWeaponType() ~= WEAPON_SHIELD then
			slot = CONST_SLOT_LEFT
		else
			for _, s in ipairs(SLOTP) do
				if bit.band(t:getSlotPosition(), s[1]) ~= 0 then slot = s[2] end
			end
		end
		if slot then
			local it = p:addItem(id, 1, false, 1, slot)
			if it and Equipo and Equipo.ajustarPieza then
				Equipo.ajustarPieza(it)
			end
			puestos[#puestos + 1] = ("%d %s"):format(id, t:getName())
		end
	end
	if voc == 3 then -- las flechas van en el carcaj de la mano derecha (el motor solo las busca ahí)
		local carcaj = p:addItem(35562, 1, false, 1, CONST_SLOT_RIGHT)
		carcaj = p:getSlotItem(CONST_SLOT_RIGHT)
		if carcaj and carcaj:isContainer() then
			carcaj:addItem(FLECHA, 100)
			carcaj:addItem(FLECHA, 100)
			carcaj:addItem(FLECHA, 100)
		end
	end
	p:addItem(268, 20) -- maná (la espera compartida la lleva el bot)
	puestos[#puestos + 1] = "flechas " .. p:getItemCount(FLECHA)
	return table.concat(puestos, ", ")
end

local function talentos(p, rama, plan)
	local pts, r = Talentos.puntos(p), {}
	for _, x in ipairs(plan) do
		local id, n = x:match("([%w_]+):(%d+)")
		n = math.min(tonumber(n), pts)
		if n > 0 then
			r[id] = n
			pts = pts - n
		end
	end
	Talentos.fijarPrueba(p, rama, r)
	local t = {}
	for id, n in pairs(r) do t[#t + 1] = id .. ":" .. n end
	return table.concat(t, " ")
end

-- ── Lanzar ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function lanzar(p, r, w, obj)
	local s = BOT_HECHIZOS and BOT_HECHIZOS[w]
	if not s or p:getLevel() < s.nivel or p:getMana() < s.mana or (r.gcd or 0) > ahora() then
		return false
	end
	if TALENTO[w] and Talentos.rango(p, TALENTO[w]) == 0 then
		return false
	end
	if s.id > 0 and p:hasCondition(CONDITION_SPELLCOOLDOWN, s.id) then
		return false
	end
	if Lanzamiento and Lanzamiento.cargando(p) then
		return false
	end
	local v = s.objetivo and Variant(obj:getId()) or Variant(p:getPosition())
	local ok, res = pcall(s.fn, p, v)
	if not ok then
		log("{} error en {}: {}", p:getName(), w, tostring(res))
		return false
	end
	if res == false then
		r.fallidos[w] = (r.fallidos[w] or 0) + 1
		return false
	end
	p:addMana(-s.mana)
	r.mana = r.mana + s.mana
	r.gcd = ahora() + GCD
	if s.id > 0 and s.espera > 0 and not p:hasCondition(CONDITION_SPELLCOOLDOWN, s.id) then
		local c = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, s.id)
		c:setParameter(CONDITION_PARAM_SUBID, s.id)
		c:setParameter(CONDITION_PARAM_TICKS, s.espera)
		p:addCondition(c)
	end
	r.lanzados[w] = (r.lanzados[w] or 0) + 1
	return true
end

local function gauss()
	local u1, u2 = math.max(1e-9, math.random()), math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

-- Gunslinger: recarga al vaciar la recámara; la segunda R, apuntando a la dorada con el error de un buen jugador.
local function recargar(p, r)
	local G = Gunslinger
	local e = G.estado(p)
	local _, fam = G.empunada(p)
	if not fam then
		return false
	end
	if e.recarga or (e.atasco and ahora() < e.atasco) then
		return true
	end
	if G.balas(p, fam) > 0 then
		return false
	end
	if not G.empezarRecarga(p) then
		return false
	end
	local z = e.recarga
	local t = math.floor((z.da + z.db) / 2 + gauss() * SIGMA)
	t = math.max(50, math.min(z.dur - 10, t))
	local pid, tk = p:getId(), z.token
	addEvent(function()
		local a = Player(pid)
		if not a then return end
		local x = G.estado(a)
		if not x.recarga or x.recarga.token ~= tk then return end
		local srv = ahora() - x.recarga.inicio
		G.pulsar(a, t)
		local _, f = G.empunada(a)
		if D.depurar then
			log("RECARGA {} t {} srv {} blanca {}-{} dorada {}-{} -> {}", a:getName(), t, srv, z.ba, z.bb, z.da, z.db,
				(x.atasco and ahora() < x.atasco) and "F" or (f and x.dorada[f]) and "D" or "B")
		end
		if x.atasco and ahora() < x.atasco then
			r.fallos = r.fallos + 1
		elseif f and x.dorada[f] then
			r.doradas = r.doradas + 1
		else
			r.blancas = r.blancas + 1
		end
	end, t)
	return true
end

local function trago(p, r)
	if p:getMana() < p:getMaxMana() * 0.35 and (r.trago or 0) <= ahora() then
		p:addMana(math.floor(p:getMaxMana() * 0.20 * 0.95))
		r.trago = ahora() + 60000
		r.pociones = r.pociones + 1
	end
end

local function turno(p, r, obj)
	trago(p, r)
	if p:getTarget() ~= obj then
		p:setTarget(obj)
	end
	local voc = p:getVocation():getBaseId()
	if voc == 13 and recargar(p, r) then
		return
	end
	if r.rama == "bestias" and #p:getSummons() > 0 then
		-- el lobo ya está: no se vuelve a llamar (curarlo no hace falta contra el muñeco)
	end
	for _, w in ipairs(COLA[r.rama]) do
		if not (w == "llamar lobo" and #p:getSummons() > 0) and lanzar(p, r, w, obj) then
			return
		end
	end
	for _, w in ipairs(voc == 3 and COLA_CAZ or COLA_GS) do
		if lanzar(p, r, w, obj) then
			return
		end
	end
end

-- ── Medida ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function informe(nombre, r, seg)
	local mejor = 0
	for s0 = 0, seg - 10 do
		local x = 0
		for s = s0, s0 + 9 do x = x + (r.porSeg[s] or 0) end
		mejor = math.max(mejor, x)
	end
	local primeros = 0
	for s = 0, 9 do primeros = primeros + (r.porSeg[s] or 0) end
	-- constancia: tramos de 5 s desde el segundo 10 (sin la apertura)
	local tr = {}
	for s0 = 10, seg - 5, 5 do
		local x = 0
		for s = s0, s0 + 4 do x = x + (r.porSeg[s] or 0) end
		tr[#tr + 1] = x
	end
	local media, var = 0, 0
	for _, x in ipairs(tr) do media = media + x / #tr end
	for _, x in ipairs(tr) do var = var + (x - media) ^ 2 / #tr end
	local cv = media > 0 and math.sqrt(var) / media or 0
	local serie = {}
	for s0 = 0, seg - 5, 5 do
		local x = 0
		for s = s0, s0 + 4 do x = x + (r.porSeg[s] or 0) end
		serie[#serie + 1] = math.floor(x / 5)
	end
	local l = { "serie5 " .. table.concat(serie, " ") }
	for w, n in pairs(r.lanzados) do l[#l + 1] = w .. " " .. n end
	table.sort(l)
	for w, n in pairs(r.fallidos) do
		if n > 20 then l[#l + 1] = "(falla " .. w .. " " .. n .. ")" end
	end
	log("DUELO L{} {} ({}): {} s | total {} | DPS {} | 0-10 s {} | mejor 10 s {} | CV5 {} | mascota {}% | físico {}% | maná {} (+{} pociones) | flechas {} | recargas D{} B{} F{} | {}",
		run.nivel, nombre, r.rama, seg, r.total, math.floor(r.total / seg), primeros, mejor, ("%.2f"):format(cv),
		r.total > 0 and math.floor(r.mascota * 100 / r.total) or 0, r.total > 0 and math.floor(r.fisico * 100 / r.total) or 0,
		r.mana, r.pociones, r.flechas, r.doradas, r.blancas, r.fallos, table.concat(l, ", "))
end

local function limpiarPersonaje(p)
	p:addHealth(p:getMaxHealth())
	p:addMana(p:getMaxMana())
	for _, s in ipairs(p:getSummons()) do s:remove() end
	for _, s in pairs(BOT_HECHIZOS or {}) do
		if s.id > 0 then p:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, s.id) end
	end
	if Gunslinger and Gunslinger.es(p) then
		local e = Gunslinger.estado(p)
		e.balas, e.dorada, e.primero, e.recarga, e.atasco, e.ojo, e.duelo, e.gatillo, e.posicion = {}, {}, {}, nil, nil, nil, nil, nil, nil
	end
end

local function nuevoReg(p, rama)
	return { rama = rama, total = 0, porSeg = {}, mascota = 0, fisico = 0, mana = 0, pociones = 0, lanzados = {}, fallidos = {}, doradas = 0,
		blancas = 0, fallos = 0, flechas = p:getItemCount(FLECHA), recibido = 0, apuntado = 0 }
end

local function preparar(nivel, nombres)
	local armadura = 10
	for _, a in ipairs(ARMADURA) do
		if nivel >= a[1] then armadura = a[2] end
	end
	tipoMuneco:armor(armadura)
	local hay = {}
	for _, n in ipairs(nombres) do
		local p = Player(n)
		if p then
			local c = cfgDe(n)
			local eq = equipar(p, nivel, c.rama)
			local ta = talentos(p, c.rama, c.plan)
			limpiarPersonaje(p)
			log("DUELO L{} {} {} | distancia {} | vida {} maná {} | equipo: {} | talentos: {}", nivel, n, c.rama,
				p:getEffectiveSkillLevel(SKILL_DISTANCE), p:getMaxHealth(), p:getMaxMana(), eq, ta)
			hay[#hay + 1] = p
		else
			log("DUELO falta {}", n)
		end
	end
	return hay, armadura
end

local function fin()
	run.activo = false
	for pid, r in pairs(D.reg) do
		local p = Player(pid)
		if p then
			r.flechas = r.flechas - p:getItemCount(FLECHA)
			informe(p:getName(), r, run.seg)
			if run.grupo then
				local fila = 0
				for _, f in ipairs(run.amenaza or {}) do
					if f.nombre == p:getName() then fila = f.valor end
				end
				log("GRUPO L{} {} ({}): amenaza {} | amenaza/daño {} | recibe {} | apuntado {}% del tiempo", run.nivel, p:getName(), r.rama,
					fila, r.total > 0 and ("%.2f"):format(fila / r.total) or "-", r.recibido,
					math.floor(r.apuntado * 100 / math.max(1, run.muestras)))
			end
			p:setTarget(nil)
			limpiarPersonaje(p)
		end
	end
	for _, m in ipairs(run.munecos or {}) do
		local c = Creature(m)
		if c then c:remove() end
	end
	log("DUELO fin L{}", run.nivel)
end

local function tick()
	if not run.activo then return end
	if ahora() >= run.t0 + run.seg * 1000 then
		if run.grupo then
			local m = Creature(run.munecos[1])
			run.amenaza = m and Amenaza.tabla(m) or {}
		end
		fin()
		return
	end
	for pid, r in pairs(D.reg) do
		local p, m = Player(pid), Creature(r.muneco)
		if p and m and not r.visto and ahora() > run.t0 + 5000 then
			r.visto = true
			local t = p:getTarget()
			local ls = {}
			for _, s in ipairs(p:getSummons()) do
				local st = s:getTarget()
				ls[#ls + 1] = s:getName() .. "@" .. s:getPosition():toString() .. " ->" .. (st and st:getName() or "nadie")
			end
			log("DUELO ver {}: objetivo {} | atacar {} | {}", p:getName(), t and t:getName() or "nadie", r.atacar or 0, table.concat(ls, " "))
		end
		if p and m then
			if p:getHealth() < p:getMaxHealth() then p:addHealth(p:getMaxHealth()) end
			turno(p, r, m)
		end
	end
	for _, mid in ipairs(run.munecos) do
		local m = Creature(mid)
		if m and m:getHealth() < m:getMaxHealth() * 0.5 then
			m:addHealth(m:getMaxHealth())
		end
	end
	addEvent(tick, TICK)
end

-- Grupo: el muñeco dispara cada 2 s al que lleva (el de más amenaza, amenaza.lua) un 5 % de su vida.
local function disparoMuneco()
	if not run.activo or not run.grupo then return end
	local m = Creature(run.munecos[1])
	if m then
		run.muestras = run.muestras + 1
		local t = m:getTarget()
		if not t then
			local tabla = Amenaza.tabla(m)
			t = tabla[1] and Player(tabla[1].nombre)
		end
		local r = t and t:isPlayer() and D.reg[t:getId()]
		if r then
			r.apuntado = r.apuntado + 1
			local d = math.floor(t:getMaxHealth() * 0.05)
			r.recibido = r.recibido + d
			m:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_ARROW)
			t:addHealth(-d)
		end
	end
	addEvent(disparoMuneco, 2000)
end

-- cuenta los ataques del arma del Gunslinger (para ver que el motor dispara solo); se envuelve al empezar (Canary no
-- carga los scripts en orden)
local function envolver()
	if Gunslinger and Gunslinger.atacar and not Duelo.envuelto then
		Duelo.envuelto = true
		local orig = Gunslinger.atacar
		Gunslinger.atacar = function(p, v)
			local r = D.reg[p:getId()]
			if r then r.atacar = (r.atacar or 0) + 1 end
			return orig(p, v)
		end
	end
end

function D.iniciar(modo, nivel, seg)
	envolver()
	if run.activo then
		log("DUELO ya en marcha")
		return
	end
	D.reg = {}
	run = { activo = false, nivel = nivel, seg = seg, grupo = modo == "grupo", munecos = {}, muestras = 0 }
	local nombres = run.grupo and { "Qa Cuatro", "Qa Siete", "Qa Nueve" } or ORDEN
	local hay, armadura = preparar(nivel, nombres)
	for i, p in ipairs(hay) do
		local c = cfgDe(p:getName())
		local x0 = run.grupo and ORIGEN.x or (ORIGEN.x + 40 * (i - 1))
		suelo(x0 - 2, ORIGEN.y - 6, 14, 12)
		local mpos = Position(x0, ORIGEN.y, 7)
		local m = run.grupo and run.munecos[1] and Creature(run.munecos[1])
		if not m then
			m = Game.createMonster(MUNECO, mpos, false, true)
			if not m then
				log("DUELO no se pudo crear el muñeco en {}", mpos:toString())
				return
			end
			run.munecos[#run.munecos + 1] = m:getId()
		end
		local dy = run.grupo and (i - 2) * 2 or 0
		p:teleportTo(Position(x0 + c.dist, ORIGEN.y + dy, 7), false)
		D.reg[p:getId()] = nuevoReg(p, c.rama)
		D.reg[p:getId()].muneco = m:getId()
	end
	log("DUELO {} L{} {} s | armadura del muñeco {} | {} personajes", modo, nivel, seg, armadura, #hay)
	addEvent(function()
		run.t0 = ahora()
		run.activo = true
		tick()
		if run.grupo then addEvent(disparoMuneco, 2000) end
	end, 3000)
end

local ta = TalkAction("!duelo")
function ta.onSay(player, words, param)
	if not player:getName():find("^Qa ") then
		return true
	end
	local a = {}
	for w in param:gmatch("%S+") do a[#a + 1] = w end
	if a[1] == "solo" or a[1] == "grupo" then
		D.iniciar(a[1], tonumber(a[2]) or player:getLevel(), tonumber(a[3]) or 60)
	end
	return false
end
ta:separator(" ")
ta:groupType("normal")
ta:register()
