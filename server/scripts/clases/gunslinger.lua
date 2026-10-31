-- Gunslinger (vocación 13): daño a distancia con armas de pólvora de ceniza; pistolas dobles, rifle o metralleta según su rama (Biblia: clase del 27-oct).
-- Plan aprobado: vault OT-MMO/clases/bardo-y-gunslinger.md; diseño y paridad: OT-MMO/clases/gunslinger.md.
-- Lore: la pólvora de ceniza es un invento reciente de la Fundición con la ceniza del Umbral: rara, cara y algo
-- peligrosa. Hay pocos Gunslinger y la Vigilia los mira mal. Viste cuero (como el Cazador y el Bardo).
--
-- Armas (arte/gunslinger/armas.json, scripts/generar-items.py; ids 60140-60178, 13 tramos por familia):
--   pistolas dobles  2 disparos por ataque al 55 %, alcance 5, recámara 12
--   rifle            1 disparo cada 2 ataques al 220 %, alcance 8-9, crítico seguro a 7+ casillas, recámara 5
--   metralleta       ráfaga de 4-5 disparos al 27 %, alcance 4, recámara 30
-- Un disparo entero = como el arco y la flecha de Tibia: 0,09 × distancia × ataque del arma + nivel/5 (sube la
-- habilidad de distancia). Las armas son «varitas» con script (Weapon(WEAPON_WAND)): el motor comprueba alcance y
-- clase y llama a Gunslinger.atacar; nada lo hace items.xml.
--
-- RECÁMARA Y RECARGA ACTIVA (Gears of War). El servidor lleva las balas, la recarga y el tiempo:
--   * cada disparo (ataque o hechizo de disparo) gasta una bala; con la recámara vacía el arma no dispara;
--   * R (cliente: modules/game_gunslinger) empieza la recarga: el servidor elige al azar dónde caen la zona blanca y,
--     dentro, la dorada, y se las manda; la recarga completa sola al final de la barra;
--   * un segundo R manda el tiempo que vio el cliente: en la dorada, recarga al instante y la recámara hace un 20 % más
--     de daño hasta la siguiente recarga; en la blanca, recarga al instante; fuera, el arma se encasquilla 2 s;
--   * anti-trampas: el tiempo del cliente tiene que caer a ≤ 250 ms del que ve el servidor y no venir «del futuro»
--     (+80 ms); si no, se juzga con el reloj del servidor y nunca sale dorada (y queda en el log). Cuatro doradas
--     seguidas clavadas al centro (≤ 4 ms) tampoco cuentan como dorada.
-- Opcode extendido 138:
--   cliente → servidor «R» empieza a recargar (o «R» otra vez = «C»)  «C|ms» segunda pulsación  «P» pide el estado
--   servidor → cliente «S|familia|balas|capacidad|dorada|estado»      estado L listo · R recargando · E encasquillada · - sin arma
--                      «Z|familia|dur|blancaIni|blancaFin|doradaIni|doradaFin»  (ms desde el inicio de la barra)
--                      «E|D|ms» dorada · «E|B|ms» blanca · «E|F|ms» fallo · «E|N|0» acabó sola · «E|X|0» cancelada
--                      «N|motivo» no se puede
-- Canary no carga los scripts en orden: Talentos, Lanzamiento, Magia, Control, Abatido, Maestro y Cine solo se usan
-- dentro de funciones.
--
-- Identidad frente al Cazador (31-oct, vault OT-MMO/clases/gunslinger.md): RÁFAGA Y RIESGO. Pega en ventanas (recámara
-- llena, dorada, Duelo, Posición), genera un 25 % más de amenaza (amenaza.lua; el talento de vida de la fila 1 de cada rama
-- lo quita) y queda expuesto al recargar. NO GASTA MUNICIÓN: su coste es el tiempo de recarga y el encasquillado (nada de aquí quita objetos).
-- Su aporte al grupo son las BALAS PERFORANTES de sus firmas (Control.perforar: armadura rota, más daño físico para todos).

Gunslinger = Gunslinger or {}
local G = Gunslinger

local OPCODE = 138
G.VOCACION = 13
G.CAPACIDAD = { pistolas = 12, rifle = 5, metralleta = 30 }
G.RECARGA = { pistolas = 1600, rifle = 2400, metralleta = 2200 } -- ms de la barra entera
G.ATASCO = 2000
G.DORADA = 1.20
G.CRIT_RIFLE = 7 -- casillas desde las que el rifle siempre es crítico
local JITTER = 250 -- diferencia máxima entre el reloj del cliente y el del servidor
local FUTURO = 80 -- el cliente no puede ver más tiempo que el servidor (más este margen)
local EXACTO, RACHA = 4, 4 -- anti-bot: doradas a ≤ 4 ms del centro, 4 seguidas

-- Arte propio (arte/gunslinger, scripts/arte_propio.py): efectos 423-426 y misiles 122-123. Si el servidor los manda a
-- un cliente que no los tiene, el cliente descarta el paquete entero: cliente y servidor se publican juntos.
G.EF = { fogonazo = 423, impacto = 424, dorada = 425, atasco = 426 }
G.MIS = { bala = 122, dorada = 123 }

local function esG(p)
	return p and p:isPlayer() and p:getVocation():getBaseId() == G.VOCACION
end
G.es = esG

-- Armas: familia por id (los mismos que arte/gunslinger/armas.json).
G.FAMILIA_ID = {}
for id = 60140, 60152 do G.FAMILIA_ID[id] = "pistolas" end
for id = 60153, 60165 do G.FAMILIA_ID[id] = "rifle" end
for id = 60166, 60178 do G.FAMILIA_ID[id] = "metralleta" end
G.TRAMOS = { 1, 8, 13, 17, 28, 38, 48, 58, 68, 78, 88, 98, 100 } -- 30-oct: los niveles de las piezas de dungeon (scripts/generar-items.py, botín por tramos)
G.BASE = { pistolas = 60140, rifle = 60153, metralleta = 60166 }
G.FAMILIAS = { "pistolas", "rifle", "metralleta" }
local ATAQUE = { 24, 27, 30, 33, 36, 40, 44, 48, 52, 56, 60, 64, 70 } -- por tramo, si el objeto no trae ataque
local RAMA_FAMILIA = { pistolero = "pistolas", tirador = "rifle", rafaga = "metralleta" }

function G.familiaRama(p)
	return RAMA_FAMILIA[Talentos and Talentos.espec and Talentos.espec(p) or ""]
end

-- Arma del tramo más alto que no pasa de «nivel» (botín de dungeons y misiones).
function G.arma(nivel, familia)
	local i = 1
	for k, n in ipairs(G.TRAMOS) do
		if n <= (nivel or 1) then
			i = k
		end
	end
	familia = familia or G.FAMILIAS[math.random(3)]
	return G.BASE[familia] + i - 1
end

-- El arma de fuego que lleva en las manos y su familia (o nil).
function G.empunada(p)
	for _, slot in ipairs({ CONST_SLOT_LEFT, CONST_SLOT_RIGHT }) do
		local it = p:getSlotItem(slot)
		local f = it and G.FAMILIA_ID[it:getId()]
		if f then
			return it, f
		end
	end
end

function G.familia(p)
	local _, f = G.empunada(p)
	return f
end

-- Estado por jugador ------------------------------------------------------------------------------------------------
local est = {} -- [pid] = { balas = {fam=n}, dorada = {fam=true}, primero = {fam=true}, recarga, atasco, token, ... }
local function estado(p)
	local e = est[p:getId()]
	if not e then
		e = { balas = {}, dorada = {}, primero = {}, token = 0, exactos = 0, turno = false }
		est[p:getId()] = e
	end
	return e
end
G.estado = estado

function G.capacidad(p, fam)
	local extra = fam == "pistolas" and 2 * Talentos.rango(p, "cargador_ampliado")
		or fam == "rifle" and Talentos.rango(p, "cerrojo_engrasado")
		or fam == "metralleta" and 4 * Talentos.rango(p, "tambor_grande") or 0
	return G.CAPACIDAD[fam] + extra
end

function G.balas(p, fam)
	local e = estado(p)
	if e.balas[fam] == nil then
		e.balas[fam] = G.capacidad(p, fam) -- la primera vez que empuña esa familia, llena
	end
	return e.balas[fam]
end

function G.duracionRecarga(p, fam)
	return math.floor(G.RECARGA[fam] * Talentos.mult(p, "manos_rapidas", -0.06))
end

local function enviar(p, s)
	p:sendExtendedOpcode(OPCODE, s)
end

function G.enviarEstado(p)
	local _, fam = G.empunada(p)
	if not fam then
		enviar(p, "S|-|0|0|0|-")
		return
	end
	local e = estado(p)
	local st = e.recarga and "R" or (e.atasco and systemTime() < e.atasco) and "E" or "L"
	enviar(p, ("S|%s|%d|%d|%d|%s"):format(fam, G.balas(p, fam), G.capacidad(p, fam), e.dorada[fam] and 1 or 0, st))
end

local function no(p, motivo)
	enviar(p, "N|" .. Cine.limpio(motivo))
	return false
end

-- Recarga ------------------------------------------------------------------------------------------------------------
local function llenar(p, fam, dorada)
	local e = estado(p)
	e.balas[fam] = G.capacidad(p, fam)
	e.dorada[fam] = dorada or nil
	e.primero[fam] = true -- Desenfundar
end

function G.cancelarRecarga(p)
	local e = estado(p)
	if e.recarga then
		e.recarga = nil
		e.token = e.token + 1
		enviar(p, "E|X|0")
	end
end

local function terminar(p, res, ms)
	local e = estado(p)
	local r = e.recarga
	if not r then
		return
	end
	e.recarga = nil
	e.token = e.token + 1
	local pos = p:getPosition()
	if res == "F" then
		e.atasco = systemTime() + G.ATASCO
		pos:sendMagicEffect(G.EF.atasco)
		enviar(p, ("E|F|%d"):format(ms or 0))
		local pid, fam, tk = p:getId(), r.fam, e.token
		addEvent(function()
			local a = Player(pid)
			local x = a and est[pid]
			if x and x.token == tk then
				x.atasco = nil
				llenar(a, fam, false)
				enviar(a, "E|N|0")
				G.enviarEstado(a)
			end
		end, G.ATASCO)
	else
		llenar(p, r.fam, res == "D")
		if res == "D" then
			pos:sendMagicEffect(G.EF.dorada)
			if p:hasLearnedSpell("Carrera del Forajido") then
				G.carrera(p) -- Carrera del Forajido: la dorada te deja salir corriendo
			end
		end
		enviar(p, ("E|%s|%d"):format(res, ms or 0))
	end
	G.enviarEstado(p)
end

function G.empezarRecarga(p)
	if not esG(p) then
		return false
	end
	local _, fam = G.empunada(p)
	if not fam then
		return no(p, "Necesitas un arma de fuego en las manos.")
	end
	local e = estado(p)
	if e.recarga then
		return false
	end
	if e.atasco and systemTime() < e.atasco then
		return no(p, "El arma está encasquillada.")
	end
	if G.balas(p, fam) >= G.capacidad(p, fam) then
		return no(p, "La recámara está llena.")
	end
	local dur = G.duracionRecarga(p, fam)
	local ba = math.floor(dur * (0.38 + math.random() * 0.20))
	local ancho = math.floor(dur * 0.22)
	local bb = math.min(dur - 60, ba + ancho)
	local doro = math.min(bb - ba, math.floor(dur * 0.06 * Talentos.mult(p, "zona_dorada", 0.10)))
	local da = ba + math.floor((bb - ba - doro) * (0.2 + math.random() * 0.6))
	e.token = e.token + 1
	e.recarga = { fam = fam, inicio = systemTime(), dur = dur, ba = ba, bb = bb, da = da, db = da + doro, token = e.token }
	enviar(p, ("Z|%s|%d|%d|%d|%d|%d"):format(fam, dur, ba, bb, da, da + doro))
	local pid, tk = p:getId(), e.token
	addEvent(function()
		local a = Player(pid)
		local x = a and est[pid]
		if x and x.recarga and x.recarga.token == tk then
			terminar(a, "N", dur)
		end
	end, dur)
	G.enviarEstado(p)
	return true
end

-- Juicio de la segunda pulsación. Parte pura (sin motor): r = zonas, cliente = ms que dice el cliente (o nil),
-- servidor = ms que vio el servidor. Devuelve resultado (D/B/F), ms usados y si el tiempo del cliente era plausible.
function G.juzgar(r, cliente, servidor)
	local plausible = cliente ~= nil and cliente >= 0 and cliente <= servidor + FUTURO and cliente >= servidor - JITTER
	local t = plausible and cliente or servidor
	if plausible and t >= r.da and t <= r.db then
		return "D", t, true
	elseif t >= r.ba and t <= r.bb then
		return "B", t, plausible
	end
	return "F", t, plausible
end

function G.pulsar(p, ms)
	local e = estado(p)
	local r = e.recarga
	if not r then
		return
	end
	local servidor = systemTime() - r.inicio
	local res, t, plausible = G.juzgar(r, tonumber(ms), servidor)
	if not plausible then
		logger.warn("[Gunslinger] {}: recarga con tiempo no plausible (cliente {} ms, servidor {} ms)", p:getName(), tostring(ms), servidor)
	end
	if res == "D" then
		if math.abs(t - (r.da + r.db) / 2) <= EXACTO then
			e.exactos = e.exactos + 1
		else
			e.exactos = 0
		end
		if e.exactos >= RACHA then
			logger.warn("[Gunslinger] {}: {} doradas seguidas clavadas al centro: no cuentan", p:getName(), e.exactos)
			res = "B"
		end
	end
	terminar(p, res, t)
end

-- Disparos -----------------------------------------------------------------------------------------------------------
local function arde(p, t)
	local c = Condition(CONDITION_FIRE, CONDITIONID_COMBAT)
	c:setParameter(CONDITION_PARAM_SUBID, 4996)
	c:setParameter(CONDITION_PARAM_OWNER, p:getId())
	c:setParameter(CONDITION_PARAM_DELAYED, true)
	c:addDamage(3, 2000, -math.floor(4 + p:getLevel() / 2))
	t:addCondition(c)
end

local function sangra(p, t, golpes, v)
	local c = Condition(CONDITION_BLEEDING, CONDITIONID_COMBAT)
	c:setParameter(CONDITION_PARAM_SUBID, 4997)
	c:setParameter(CONDITION_PARAM_OWNER, p:getId())
	c:setParameter(CONDITION_PARAM_DELAYED, true)
	c:addDamage(golpes, 2000, -math.max(1, math.floor(v)))
	t:addCondition(c)
	t:getPosition():sendMagicEffect(CONST_ME_DRAWBLOOD)
end

-- Pólvora por nivel y por familia (31-oct, medido con el duelo de tools/map-editor/balance.sh contra el Cazador del mismo
-- nivel y tramo; tabla en el vault OT-MMO/clases/gunslinger.md). El disparo de Tibia (0,09 × distancia × ataque) crece
-- con el cuadrado del nivel, porque la habilidad y el ataque del arma suben a la vez, y los hechizos del Cazador con el
-- nivel: sin esto, a nivel 90 el Gunslinger hacía 2,1-4,4 veces su daño sostenido. Entre los puntos se interpola. El
-- rifle, con crítico seguro a 7 casillas, va aparte. Toca a TODOS los disparos (ataque y habilidades «% de un disparo»).
G.POLVORA = { { 1, 1.0 }, { 20, 0.90 }, { 50, 0.72 }, { 90, 0.42 }, { 100, 0.40 } }
G.POLVORA_FAMILIA = { pistolas = 1.0, rifle = 0.58, metralleta = 1.0 }

function G.factorPolvora(nivel, fam)
	local t, f = G.POLVORA, G.POLVORA[#G.POLVORA][2]
	for i = 1, #t - 1 do
		if nivel <= t[i + 1][1] then
			local a, b = t[i], t[i + 1]
			f = a[2] + (b[2] - a[2]) * math.max(0, nivel - a[1]) / (b[1] - a[1])
			break
		end
	end
	return f * (G.POLVORA_FAMILIA[fam] or 1)
end

-- Un disparo entero (min, max) con el arma que empuña: como el arco y la flecha de Tibia, por la pólvora de su nivel.
function G.danio(p)
	local it = G.empunada(p)
	local atk = it and ItemType(it:getId()):getAttack() or 0
	if atk <= 0 then
		local fam = it and G.FAMILIA_ID[it:getId()]
		atk = it and ATAQUE[it:getId() - G.BASE[fam] + 1] or ATAQUE[1]
	end
	local skill = p:getEffectiveSkillLevel(SKILL_DISTANCE)
	local f = G.factorPolvora(p:getLevel(), it and G.FAMILIA_ID[it:getId()])
	local min = math.floor(p:getLevel() / 5 * f)
	return min, math.max(min + 1, math.floor((0.09 * skill * atk + p:getLevel() / 5) * f))
end

local function quieto(p, e)
	local pos = p:getPosition()
	if not e.pos or e.pos.x ~= pos.x or e.pos.y ~= pos.y or e.pos.z ~= pos.z then
		e.pos, e.quietoDesde = Position(pos.x, pos.y, pos.z), systemTime()
		if e.posicion then
			e.posicion = nil -- Posición de Tirador: moverse la rompe
			p:sendTextMessage(MESSAGE_STATUS, Cine.limpio("Te has movido: pierdes la Posición de Tirador."))
		end
	end
	return systemTime() - (e.quietoDesde or systemTime())
end

-- Distancia desde la que el rifle es crítico seguro (Mira Larga y Posición de Tirador la acercan).
function G.distCritico(p)
	local e = estado(p)
	local d = G.CRIT_RIFLE - ({ 0, 1, 1, 2, 2, 3 })[Talentos.rango(p, "mira_larga") + 1]
	if e.posicion and systemTime() < e.posicion then
		d = d - 2
	end
	return d
end

-- Multiplicador de un disparo de p a t con la familia fam (talentos, recámara dorada, buffs propios).
local function multDisparo(p, e, fam, t)
	local m = 1
	if e.dorada[fam] then
		m = m * (G.DORADA + 0.04 * Talentos.rango(p, "recarga_caliente"))
	end
	if e.primero[fam] then
		e.primero[fam] = nil
		m = m * Talentos.mult(p, "desenfundar", 0.10)
	end
	if fam == "pistolas" then
		m = m * Talentos.mult(p, "pistolero_nato", 0.02)
	elseif fam == "rifle" then
		m = m * Talentos.mult(p, "francotirador", 0.02)
		if e.posicion and systemTime() < e.posicion then
			m = m * 1.25
		end
	else
		m = m * Talentos.mult(p, "plomo_sin_fin", 0.02)
	end
	if Talentos.rango(p, "paciencia") > 0 and quieto(p, e) >= 2000 then
		m = m * Talentos.mult(p, "paciencia", 0.03)
	end
	if e.ojo and systemTime() < e.ojo then
		m = m * 1.15 -- Ojo de la Fundición
	end
	local d = e.duelo
	if d and d.tid == t:getId() and systemTime() < d.hasta then
		m = m * 1.40 -- Duelo al Sol
	end
	return m
end

-- Disparo de p a t al «frac» de un disparo entero. o.gratis: no gasta bala; o.mult: multiplicador del hechizo;
-- o.tipo: tipo de daño (físico por defecto); o.critico: probabilidad extra; o.sinRebote. Devuelve false sin bala.
function G.disparo(p, t, frac, o)
	o = o or {}
	if not t or t:getHealth() <= 0 or not p or p:getHealth() <= 0 then
		return false
	end
	local it, fam = G.empunada(p)
	if not fam then
		return false
	end
	local e = estado(p)
	if not o.gratis then
		if G.balas(p, fam) <= 0 then
			return false
		end
		e.balas[fam] = e.balas[fam] - 1
	end
	local m = frac * (o.mult or 1) * multDisparo(p, e, fam, t)
	local min, max = G.danio(p)
	local pos, tp = p:getPosition(), t:getPosition()
	pos:sendMagicEffect(G.EF.fogonazo)
	pos:sendDistanceEffect(tp, e.dorada[fam] and G.MIS.dorada or G.MIS.bala)
	local prob = (o.critico or 0) + Talentos.rango(p, "ojo_gatillo") + Talentos.rango(p, "lluvia_caliente")
	if fam == "rifle" then
		prob = prob + 2 * Talentos.rango(p, "punto_debil")
		if pos:getDistance(tp) >= G.distCritico(p) then
			prob = 100 -- el rifle a máxima distancia
		end
	end
	if e.ojo and systemTime() < e.ojo then
		prob = prob + 15
	end
	Talentos.conCritico(p, prob, function()
		doTargetCombatHealth(p, t, o.tipo or COMBAT_PHYSICALDAMAGE, -math.floor(min * m), -math.floor(max * m), G.EF.impacto, ORIGIN_RANGED)
	end)
	if t:getHealth() > 0 then
		-- disparadores
		if fam == "pistolas" and not o.sinRebote and math.random(100) <= 2 * Talentos.rango(p, "rebote") then
			local otro = Control.enemigos(tp, 3, { [t:getId()] = true })[1]
			if otro then
				tp:sendDistanceEffect(otro:getPosition(), G.MIS.bala)
				doTargetCombatHealth(p, otro, COMBAT_PHYSICALDAMAGE, -math.floor(min * m), -math.floor(max * m), G.EF.impacto, ORIGIN_RANGED)
			end
		end
		if math.random(100) <= 2 * Talentos.rango(p, "plomo_caliente") or (e.incendiario or 0) > 0 then
			arde(p, t)
		end
		if fam == "metralleta" and math.random(100) <= 2 * Talentos.rango(p, "esquirlas") then
			sangra(p, t, 2, max * m / 4)
		end
	end
	if (e.incendiario or 0) > 0 then
		e.incendiario = e.incendiario - 1 -- Cartucho Incendiario
	end
	local d = e.duelo
	if d and d.tid == t:getId() and systemTime() < d.hasta and not o.gratis then
		e.balas[fam] = math.min(G.capacidad(p, fam), e.balas[fam] + 1) -- Duelo al Sol: la bala vuelve
	end
	if not o.callado then
		G.enviarEstado(p)
	end
	return true
end

local avisado = {} -- [pid] = ms del último aviso de recámara vacía
local function avisarVacia(p)
	if systemTime() - (avisado[p:getId()] or 0) > 3000 then
		avisado[p:getId()] = systemTime()
		p:sendTextMessage(MESSAGE_STATUS, Cine.limpio("Recámara vacía: pulsa R para recargar."))
		p:getPosition():sendMagicEffect(CONST_ME_POFF)
		G.enviarEstado(p)
	end
end

-- n disparos de p a t, uno cada «cada» ms (el primero ya). Para si se acaban las balas, muere el objetivo o cambia de
-- arma a media ráfaga (28-oct: antes la ráfaga de la metralleta seguía disparando con el rifle recién empuñado).
local function seguidos(p, t, n, cada, frac, o)
	local pid, tid, fam = p:getId(), t:getId(), G.familia(p)
	Magia.repetir(n, cada, function()
		local a, b = Player(pid), Creature(tid)
		if not a or not b or G.familia(a) ~= fam then
			return false
		end
		local e = est[pid]
		if e and (e.recarga or (e.atasco and systemTime() < e.atasco)) then
			return false
		end
		return G.disparo(a, b, frac, o)
	end, true)
end

-- Ataque normal (Weapon:onUseWeapon). El motor ya comprobó el alcance del arma y la clase.
function G.atacar(p, variant)
	local t = Creature(variant:getNumber())
	local it, fam = G.empunada(p)
	if not t or not fam then
		return false
	end
	local e = estado(p)
	if e.recarga or (e.atasco and systemTime() < e.atasco) then
		return false
	end
	if G.balas(p, fam) <= 0 then
		avisarVacia(p)
		return false
	end
	quieto(p, e)
	p:addSkillTries(SKILL_DISTANCE, 1)
	if fam == "pistolas" then
		local n = (e.gatillo and systemTime() < e.gatillo) and 3 or 2 -- Gatillo Rápido
		seguidos(p, t, n, 180, 0.55)
	elseif fam == "rifle" then
		e.turno = not e.turno
		if e.turno then
			return true -- apunta: el rifle dispara un ataque sí y otro no
		end
		G.disparo(p, t, 2.2)
	else
		local n = math.random(4, 5)
		if math.random(100) <= 10 * Talentos.rango(p, "gatillo_largo") then
			n = n + 1 -- Gatillo Largo
		end
		seguidos(p, t, n, 110, 0.27)
	end
	return true
end

for id, fam in pairs(G.FAMILIA_ID) do
	local w = Weapon(WEAPON_WAND)
	function w.onUseWeapon(player, variant)
		return G.atacar(player, variant)
	end
	w:id(id)
	w:vocation("gunslinger", true, true)
	w:register()
end

-- Habilidades --------------------------------------------------------------------------------------------------------
-- id = id del hechizo (382-413; cliente: gamelib/spells.lua). nivel, mana, espera (s), grupo de espera. aprende =
-- needLearn (maestro o talento). alcance + objetivo = necesita objetivo. arma = necesita un arma de fuego; balas = y al
-- menos una bala. carga = ms de canalización (Lanzamiento). f(p, t) hace el efecto; devuelve false (y motivo) si no
-- pudo: entonces no se cobra nada.
G.HABILIDADES = {}
local H = G.HABILIDADES
local function habilidad(d)
	H[d.id] = d
	return d
end

local function nv(p)
	return p:getLevel()
end

local function enemigos(centro, r, n)
	local l = Control.enemigos(centro, r)
	if n then
		while #l > n do
			table.remove(l)
		end
	end
	return l
end

-- n disparos repartidos entre una lista de enemigos (uno a cada uno, en orden). Devuelve cuántos salieron.
local function aCada(p, lista, frac, o)
	local n = 0
	for _, c in ipairs(lista) do
		if G.disparo(p, c, frac, o) then
			n = n + 1
		elseif not (o and o.gratis) then
			break -- sin balas
		end
	end
	return n
end

-- Base (nivel 1) ----------------------------------------------------------------------------------------------------
habilidad({ id = 382, nombre = "Disparo R\225pido", palabras = "disparo rapido", nivel = 1, mana = 10, espera = 2, grupo = "attack",
	alcance = 6, objetivo = true, balas = true, rama = "",
	texto = "Un disparo rápido y fuerte al objetivo: 140 % de un disparo entero. Gasta 1 bala.",
	f = function(p, t)
		local frac = 1.4
		if Maestro and Maestro.mejora(p, "Disparo R\225pido") then
			frac = 2.2 -- ya sabe Gran Disparo Rápido: la vieja suena como la Gran
			Control.cobrarMana(p, 5)
			Control.espera(p, 396, 2000)
		end
		return G.disparo(p, t, frac)
	end })

habilidad({ id = 383, nombre = "Granada de Ceniza", palabras = "granada de ceniza", nivel = 1, mana = 30, espera = 10, grupo = "attack",
	alcance = 5, objetivo = true, rama = "",
	texto = "Lanzas una granada de pólvora de ceniza: fuego en 3×3 sobre el objetivo.",
	f = function(p, t)
		local m = Talentos.mult(p, "metralla", 0.05)
		local pos = t:getPosition()
		p:getPosition():sendDistanceEffect(pos, CONST_ANI_FIRE)
		Magia.pintar(pos, 1, CONST_ME_FIREAREA)
		Magia.area(p, pos, 1, COMBAT_FIREDAMAGE, (8 + nv(p) * 2) * m, (15 + nv(p) * 3) * m)
		return true
	end })

habilidad({ id = 384, nombre = "Culatazo", palabras = "culatazo", nivel = 1, mana = 15, espera = 12, grupo = "attack",
	alcance = 1, objetivo = true, arma = true, rama = "",
	texto = "Un golpe con la culata al enemigo de al lado: daño físico y lo aturde 1,5 s (a los jefes, los frena).",
	f = function(p, t)
		doTargetCombatHealth(p, t, COMBAT_PHYSICALDAMAGE, -math.floor(6 + nv(p) * 1.2), -math.floor(12 + nv(p) * 1.8), CONST_ME_HITAREA, ORIGIN_RANGED)
		if Control.esJefe(t) then
			Control.lento(t, 1500, 0.5)
		else
			Control.inmovil(t, 1500, CONST_ME_STUN)
		end
		return true
	end })

habilidad({ id = 385, nombre = "Recargar", palabras = "recargar", nivel = 1, mana = 0, espera = 0, grupo = "support", rama = "",
	arma = true, texto = "Empieza a recargar el arma (como la tecla R). Pulsa R en la zona blanca o en la dorada para acabar antes.",
	f = function(p)
		if estado(p).recarga then
			G.pulsar(p, nil) -- segunda vez desde la barra: se juzga con el reloj del servidor
			return true
		end
		return G.empezarRecarga(p) or false, nil
	end })

-- Firmas de rama (nivel 10; talentos.lua las enseña al elegir rama) -------------------------------------------------
local function deRama(p, rama)
	return Talentos.espec(p) == rama
end

habilidad({ id = 386, nombre = "Doble Tiro", palabras = "doble tiro", nivel = 10, mana = 15, espera = 6, grupo = "attack",
	alcance = 5, objetivo = true, balas = true, rama = "pistolero", firma = true,
	texto = "Dos disparos al objetivo y uno a otro enemigo a 3 casillas de él. Balas Perforantes: cada bala que entra le rompe la armadura (1 carga). Gasta 3 balas.",
	f = function(p, t)
		if not deRama(p, "pistolero") then return false, "No conoces esa habilidad." end
		local o = { mult = Talentos.mult(p, "doble_filo", 0.04) }
		G.disparo(p, t, 0.8, o)
		G.disparo(p, t, 0.8, o)
		local otro = Control.enemigos(t:getPosition(), 3, { [t:getId()] = true })[1]
		if otro then
			G.disparo(p, otro, 0.8, o)
		end
		return true
	end })

habilidad({ id = 387, nombre = "Disparo de Precisi\243n", palabras = "disparo de precision", nivel = 10, mana = 20, espera = 8,
	grupo = "attack", alcance = 9, objetivo = true, balas = true, rama = "tirador", firma = true, carga = 1000,
	texto = "Apuntas 1 s y disparas: 300 % de un disparo entero, crítico seguro a 7 casillas o más. Gasta 1 bala.",
	f = function(p, t)
		if not deRama(p, "tirador") then return false, "No conoces esa habilidad." end
		local crit = p:getPosition():getDistance(t:getPosition()) >= G.CRIT_RIFLE and 100 or 0
		return G.disparo(p, t, 3.0, { mult = Talentos.mult(p, "calibre_pesado", 0.04), critico = crit })
	end })

habilidad({ id = 388, nombre = "Barrido", palabras = "barrido", nivel = 10, mana = 25, espera = 8, grupo = "attack",
	balas = true, rama = "rafaga", firma = true,
	texto = "Barres con el arma a los enemigos a 3 casillas: un disparo (90 %) a cada uno, hasta 6. Una bala por enemigo.",
	f = function(p)
		if not deRama(p, "rafaga") then return false, "No conoces esa habilidad." end
		local l = enemigos(p:getPosition(), 3, 6)
		if #l == 0 then return false, "No hay enemigos cerca." end
		aCada(p, l, 0.9, { mult = Talentos.mult(p, "barrido_ancho", 0.04) })
		return true
	end })

-- De clase (nivel 5-100, maestro: maestro_precios.lua) -------------------------------------------------------------
habilidad({ id = 389, nombre = "Bengala", palabras = "bengala", nivel = 5, mana = 10, espera = 2, grupo = "support", aprende = true, rama = "",
	texto = "Enciendes una bengala de ceniza que te alumbra 10 min.",
	f = function(p)
		local c = Condition(CONDITION_LIGHT)
		c:setParameter(CONDITION_PARAM_LIGHT_LEVEL, 7)
		c:setParameter(CONDITION_PARAM_LIGHT_COLOR, 199)
		c:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
		p:addCondition(c)
		p:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
		return true
	end })

habilidad({ id = 390, nombre = "Tiro al Pie", palabras = "tiro al pie", nivel = 8, mana = 15, espera = 10, grupo = "attack",
	alcance = 6, objetivo = true, balas = true, aprende = true, rama = "",
	texto = "Un disparo (80 %) a los pies: el objetivo anda un 50 % más despacio 4 s. Gasta 1 bala.",
	f = function(p, t)
		if not G.disparo(p, t, 0.8) then return false end
		Control.lento(t, 4000, 0.5)
		return true
	end })

habilidad({ id = 391, nombre = "Recarga Veloz", palabras = "recarga veloz", nivel = 12, mana = 20, espera = 30, grupo = "support",
	arma = true, aprende = true, rama = "",
	texto = "Un cargador ya preparado: llenas la recámara al instante, sin barra.",
	f = function(p)
		local _, fam = G.empunada(p)
		local e = estado(p)
		if e.atasco and systemTime() < e.atasco then return false, "El arma está encasquillada." end
		if G.balas(p, fam) >= G.capacidad(p, fam) then return false, "La recámara está llena." end
		if e.recarga then
			terminar(p, "B", systemTime() - e.recarga.inicio)
		else
			llenar(p, fam, false)
			enviar(p, "E|B|0")
			G.enviarEstado(p)
		end
		return true
	end })

habilidad({ id = 392, nombre = "Voltereta", palabras = "voltereta", nivel = 15, mana = 15, espera = 12, grupo = "support",
	aprende = true, rama = "",
	texto = "Ruedas hasta 3 casillas lejos de tu objetivo (o hacia atrás).",
	f = function(p)
		local pos, t = p:getPosition(), p:getTarget()
		local sx, sy
		if t and t:getPosition().z == pos.z and t:getPosition():getDistance(pos) > 0 then
			local tp = t:getPosition()
			sx, sy = (pos.x > tp.x and 1) or (pos.x < tp.x and -1) or 0, (pos.y > tp.y and 1) or (pos.y < tp.y and -1) or 0
		else
			local frente = Position(pos.x, pos.y, pos.z)
			frente:getNextPosition(p:getDirection())
			sx, sy = pos.x - frente.x, pos.y - frente.y
		end
		local destino
		for i = 1, 3 do
			local c = Position(pos.x + sx * i, pos.y + sy * i, pos.z)
			if not Control.libre(p, c) then
				break
			end
			destino = c
		end
		if not destino then return false, "No tienes sitio detrás." end
		pos:sendMagicEffect(CONST_ME_POFF)
		p:teleportTo(destino, false)
		destino:sendMagicEffect(CONST_ME_GROUNDSHAKER)
		return true
	end })

habilidad({ id = 393, nombre = "Cartucho Incendiario", palabras = "cartucho incendiario", nivel = 20, mana = 25, espera = 30,
	grupo = "support", arma = true, aprende = true, rama = "",
	texto = "Tus 6 próximos disparos llevan pólvora viva: queman al objetivo.",
	f = function(p)
		estado(p).incendiario = 6
		p:getPosition():sendMagicEffect(CONST_ME_FIREATTACK)
		return true
	end })

-- 394 Carrera del Forajido (31-oct, rediseñada: antes era la Prisa del Cazador con otro nombre): un arranque corto, para
-- salir de la línea de fuego mientras el arma está lista. Al recargar en la franja dorada sale sola (G.carrera), gratis.
local SUB_CARRERA = 4979
function G.carrera(p)
	local c = Condition(CONDITION_HASTE)
	c:setParameter(CONDITION_PARAM_SUBID, SUB_CARRERA)
	c:setParameter(CONDITION_PARAM_TICKS, 3000)
	c:setParameter(CONDITION_PARAM_SPEED, math.floor(p:getBaseSpeed() * 0.45))
	p:addCondition(c)
	p:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
end

habilidad({ id = 394, nombre = "Carrera del Forajido", palabras = "carrera del forajido", nivel = 20, mana = 20, espera = 15,
	grupo = "support", aprende = true, rama = "",
	texto = "Corres un 45 % más rápido 3 s. Si la sabes, cada recarga en la franja dorada te la da sola, sin maná ni espera.",
	f = function(p)
		G.carrera(p)
		return true
	end })

habilidad({ id = 395, nombre = "Abanico", palabras = "abanico", nivel = 25, mana = 30, espera = 8, grupo = "attack",
	alcance = 5, objetivo = true, balas = true, aprende = true, rama = "",
	texto = "Un disparo entero a tu objetivo y a los 2 enemigos más cercanos a 5 casillas. Una bala por enemigo.",
	f = function(p, t)
		local l = { t }
		for _, c in ipairs(Control.enemigos(p:getPosition(), 5, { [t:getId()] = true })) do
			if #l >= 3 then break end
			l[#l + 1] = c
		end
		aCada(p, l, 1.0)
		return true
	end })

habilidad({ id = 396, nombre = "Gran Disparo R\225pido", palabras = "gran disparo rapido", nivel = 30, mana = 15, espera = 2,
	grupo = "attack", alcance = 6, objetivo = true, balas = true, aprende = true, rama = "", reemplaza = 382,
	texto = "Sustituye a Disparo Rápido: 220 % de un disparo entero. Gasta 1 bala.",
	f = function(p, t)
		return G.disparo(p, t, 2.2)
	end })

habilidad({ id = 397, nombre = "Fuego de Supresi\243n", palabras = "fuego de supresion", nivel = 35, mana = 30, espera = 20,
	grupo = "attack", balas = true, aprende = true, rama = "",
	texto = "Disparos a los enemigos a 3 casillas (50 %, hasta 5): andan un 30 % más despacio 4 s. Una bala por enemigo.",
	f = function(p)
		local l = enemigos(p:getPosition(), 3, 5)
		if #l == 0 then return false, "No hay enemigos cerca." end
		for _, c in ipairs(l) do
			if not G.disparo(p, c, 0.5) then break end
			Control.lento(c, 4000, 0.3)
		end
		return true
	end })

habilidad({ id = 398, nombre = "Bomba de Humo", palabras = "bomba de humo", nivel = 40, mana = 40, espera = 30, grupo = "support",
	aprende = true, rama = "",
	texto = "Humo de ceniza a 2 casillas: los monstruos no lanzan hechizos y andan un 40 % más despacio durante 4 s.",
	f = function(p)
		local pos = p:getPosition()
		Magia.pintar(pos, 2, CONST_ME_POFF)
		for _, c in ipairs(Control.enemigos(pos, 2)) do
			Magia.silenciar(c, 4000)
			Control.lento(c, 4000, 0.4)
		end
		return true
	end })

habilidad({ id = 399, nombre = "Bala de Ceniza", palabras = "bala de ceniza", nivel = 50, mana = 35, espera = 12, grupo = "attack",
	alcance = 6, objetivo = true, balas = true, aprende = true, rama = "",
	texto = "Una bala de ceniza que arde en línea 6 casillas: 160 % de un disparo como fuego a cada enemigo. Gasta 1 bala.",
	f = function(p, t)
		local _, fam = G.empunada(p)
		if G.balas(p, fam) <= 0 then return false end
		local e = estado(p)
		e.balas[fam] = e.balas[fam] - 1
		local vistos = {}
		for _, c in ipairs(Control.linea(p:getPosition(), t:getPosition(), 6)) do
			c:sendMagicEffect(CONST_ME_FIREATTACK)
			for _, m in ipairs(Control.enemigos(c, 0)) do
				if not vistos[m:getId()] then
					vistos[m:getId()] = true
					G.disparo(p, m, 1.6, { gratis = true, tipo = COMBAT_FIREDAMAGE, callado = true, sinRebote = true })
				end
			end
		end
		G.enviarEstado(p)
		return true
	end })

local function dinamita(p, pos, m)
	Magia.pintar(pos, 1, CONST_ME_FIREAREA)
	pos:sendMagicEffect(CONST_ME_EXPLOSIONHIT)
	Magia.area(p, pos, 1, COMBAT_FIREDAMAGE, (30 + nv(p) * 4) * m, (50 + nv(p) * 5) * m, CONST_ME_NONE, function(c)
		if not Control.esJefe(c) then
			Control.inmovil(c, 1000, CONST_ME_STUN)
		end
	end)
end

habilidad({ id = 400, nombre = "Dinamita", palabras = "dinamita", nivel = 60, mana = 60, espera = 30, grupo = "attack",
	alcance = 5, objetivo = true, aprende = true, rama = "", carga = 1500, cargaFija = true,
	texto = "Enciendes la mecha 1,5 s y la lanzas: gran daño de fuego en 3×3 y aturde 1 s (a los jefes no).",
	f = function(p, t)
		dinamita(p, t:getPosition(), Talentos.mult(p, "metralla", 0.05))
		return true
	end })

habilidad({ id = 401, nombre = "Lluvia de Plomo", palabras = "lluvia de plomo", nivel = 70, mana = 60, espera = 30, grupo = "attack",
	alcance = 6, objetivo = true, balas = true, aprende = true, rama = "",
	texto = "Tres oleadas de plomo sobre el objetivo: 60 % de un disparo a cada enemigo a 2 casillas de él. Gasta 3 balas.",
	f = function(p, t)
		local pid, pos = p:getId(), t:getPosition()
		Magia.repetir(3, 700, function()
			local a = Player(pid)
			if not a then return false end
			local _, fam = G.empunada(a)
			if not fam or G.balas(a, fam) <= 0 then return false end
			local e = estado(a)
			e.balas[fam] = e.balas[fam] - 1
			Magia.pintar(pos, 2, G.EF.impacto)
			aCada(a, Control.enemigos(pos, 2), 0.6, { gratis = true, callado = true, sinRebote = true })
			G.enviarEstado(a)
		end, true)
		return true
	end })

habilidad({ id = 402, nombre = "Ojo de la Fundici\243n", palabras = "ojo de la fundicion", nivel = 80, mana = 50, espera = 60,
	grupo = "support", aprende = true, rama = "",
	texto = "15 s: tus disparos hacen un 15 % más de daño y tienen un 15 % más de crítico.",
	f = function(p)
		estado(p).ojo = systemTime() + 15000
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end })

habilidad({ id = 403, nombre = "Vaciar el Cargador", palabras = "vaciar el cargador", nivel = 90, mana = 40, espera = 25,
	grupo = "attack", alcance = 6, objetivo = true, balas = true, aprende = true, rama = "",
	texto = "Disparas todas las balas que te quedan al objetivo, una tras otra: 70 % de un disparo cada una.",
	f = function(p, t)
		local _, fam = G.empunada(p)
		seguidos(p, t, G.balas(p, fam), 120, 0.7)
		return true
	end })

local function enLinea(p, desde, hasta, n, frac, o)
	local vistos = {}
	for _, c in ipairs(Control.linea(desde, hasta, n)) do
		c:sendMagicEffect(G.EF.impacto)
		for _, m in ipairs(Control.enemigos(c, 0)) do
			if not vistos[m:getId()] then
				vistos[m:getId()] = true
				G.disparo(p, m, frac, o)
			end
		end
	end
end

habilidad({ id = 404, nombre = "\218ltimo Cartucho", palabras = "ultimo cartucho", nivel = 100, mana = 100, espera = 180,
	grupo = "attack", alcance = 9, objetivo = true, balas = true, aprende = true, rama = "", carga = 2000,
	texto = "Cargas 2 s el último cartucho de la Fundición: atraviesa 9 casillas en línea, 600 % de un disparo y fuego a cada enemigo.",
	f = function(p, t)
		local _, fam = G.empunada(p)
		if G.balas(p, fam) <= 0 then return false end
		local e = estado(p)
		e.balas[fam] = e.balas[fam] - 1
		e.incendiario = math.max(e.incendiario or 0, 1)
		enLinea(p, p:getPosition(), t:getPosition(), 9, 6.0, { gratis = true, callado = true, sinRebote = true })
		e.incendiario = 0
		G.enviarEstado(p)
		return true
	end })

-- Activas de rama (filas 4/5/7 del árbol; Talentos.sincronizarActivas las aprende al poner el punto) ----------------
habilidad({ id = 405, nombre = "Danza de Balas", palabras = "danza de balas", nivel = 10, mana = 35, espera = 15, grupo = "attack",
	balas = true, aprende = true, rama = "pistolero", talento = "danza_balas",
	texto = "Giras con las dos pistolas: un disparo (80 %) a cada enemigo a 4 casillas. Una bala por enemigo.",
	f = function(p)
		if not deRama(p, "pistolero") then return false, "No conoces esa habilidad." end
		local l = enemigos(p:getPosition(), 4)
		if #l == 0 then return false, "No hay enemigos cerca." end
		aCada(p, l, 0.8)
		return true
	end })

habilidad({ id = 406, nombre = "Gatillo R\225pido", palabras = "gatillo rapido", nivel = 10, mana = 40, espera = 40, grupo = "support",
	arma = true, aprende = true, rama = "pistolero", talento = "gatillo_rapido",
	texto = "8 s: cada ataque con las pistolas suelta 3 disparos en lugar de 2.",
	f = function(p)
		if not deRama(p, "pistolero") then return false, "No conoces esa habilidad." end
		estado(p).gatillo = systemTime() + 8000
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		return true
	end })

habilidad({ id = 407, nombre = "Duelo al Sol", palabras = "duelo al sol", nivel = 10, mana = 60, espera = 90, grupo = "attack",
	alcance = 5, objetivo = true, arma = true, aprende = true, rama = "pistolero", talento = "duelo_sol",
	texto = "Retas al objetivo 10 s: tus disparos a él hacen un 40 % más de daño y cada uno te devuelve la bala.",
	f = function(p, t)
		if not deRama(p, "pistolero") then return false, "No conoces esa habilidad." end
		estado(p).duelo = { tid = t:getId(), hasta = systemTime() + 10000 }
		t:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS)
		p:say("\161Desenfunda!", TALKTYPE_MONSTER_SAY)
		return true
	end })

habilidad({ id = 408, nombre = "Tiro a la Rodilla", palabras = "tiro a la rodilla", nivel = 10, mana = 30, espera = 20,
	grupo = "attack", alcance = 8, objetivo = true, balas = true, aprende = true, rama = "tirador", talento = "tiro_rodilla",
	texto = "Un disparo entero que deja al objetivo clavado 3 s (a los jefes, los frena). Gasta 1 bala.",
	f = function(p, t)
		if not deRama(p, "tirador") then return false, "No conoces esa habilidad." end
		if not G.disparo(p, t, 1.0) then return false end
		if Control.esJefe(t) then
			Control.lento(t, 3000, 0.5)
		else
			Control.inmovil(t, 3000, CONST_ME_STUN)
		end
		return true
	end })

habilidad({ id = 409, nombre = "Posici\243n de Tirador", palabras = "posicion de tirador", nivel = 10, mana = 40, espera = 45,
	grupo = "support", arma = true, aprende = true, rama = "tirador", talento = "posicion_tirador",
	texto = "12 s: +25 % de daño con el rifle y su crítico a distancia empieza 2 casillas antes; se rompe si te mueves.",
	f = function(p)
		if not deRama(p, "tirador") then return false, "No conoces esa habilidad." end
		local e = estado(p)
		quieto(p, e)
		e.posicion = systemTime() + 12000
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return true
	end })

habilidad({ id = 410, nombre = "Bala del Faro", palabras = "bala del faro", nivel = 10, mana = 70, espera = 120, grupo = "attack",
	alcance = 9, objetivo = true, balas = true, aprende = true, rama = "tirador", talento = "bala_faro", carga = 2000,
	texto = "Tras 2 s, una bala que atraviesa 9 casillas en línea: 400 % de un disparo a cada enemigo. Gasta 1 bala.",
	f = function(p, t)
		if not deRama(p, "tirador") then return false, "No conoces esa habilidad." end
		local _, fam = G.empunada(p)
		if G.balas(p, fam) <= 0 then return false end
		local e = estado(p)
		e.balas[fam] = e.balas[fam] - 1
		p:getPosition():sendDistanceEffect(t:getPosition(), G.MIS.dorada)
		enLinea(p, p:getPosition(), t:getPosition(), 9, 4.0, { gratis = true, callado = true, sinRebote = true })
		G.enviarEstado(p)
		return true
	end })

habilidad({ id = 411, nombre = "Granada de Fragmentaci\243n", palabras = "granada de fragmentacion", nivel = 10, mana = 40, espera = 18,
	grupo = "attack", alcance = 5, objetivo = true, aprende = true, rama = "rafaga", talento = "granada_fragmentacion",
	texto = "3×3 sobre el objetivo: daño físico de metralla y sangrado 6 s.",
	f = function(p, t)
		if not deRama(p, "rafaga") then return false, "No conoces esa habilidad." end
		local m = Talentos.mult(p, "metralla", 0.05)
		local pos = t:getPosition()
		p:getPosition():sendDistanceEffect(pos, CONST_ANI_EXPLOSION)
		Magia.pintar(pos, 1, CONST_ME_EXPLOSIONAREA)
		local min, max = (18 + nv(p) * 2.6) * m, (28 + nv(p) * 3.4) * m
		Magia.area(p, pos, 1, COMBAT_PHYSICALDAMAGE, min, max, CONST_ME_NONE, function(c)
			sangra(p, c, 3, min / 4)
		end)
		return true
	end })

habilidad({ id = 412, nombre = "Cortina de Plomo", palabras = "cortina de plomo", nivel = 10, mana = 50, espera = 40, grupo = "attack",
	balas = true, aprende = true, rama = "rafaga", talento = "cortina_plomo",
	texto = "6 s: cada segundo, un disparo (60 %) a cada enemigo a 3 casillas, una bala por disparo.",
	f = function(p)
		if not deRama(p, "rafaga") then return false, "No conoces esa habilidad." end
		local pid = p:getId()
		Magia.repetir(6, 1000, function()
			local a = Player(pid)
			if not a or a:getHealth() <= 0 then return false end
			local l = Control.enemigos(a:getPosition(), 3)
			if #l > 0 and aCada(a, l, 0.6) == 0 then
				return false -- sin balas
			end
		end, true)
		return true
	end })

habilidad({ id = 413, nombre = "Tormenta de Plomo", palabras = "tormenta de plomo", nivel = 10, mana = 70, espera = 90, grupo = "attack",
	arma = true, aprende = true, rama = "rafaga", talento = "tormenta_plomo",
	texto = "3 s: 20 disparos (50 %) repartidos entre los enemigos a 4 casillas, sin gastar balas.",
	f = function(p)
		if not deRama(p, "rafaga") then return false, "No conoces esa habilidad." end
		if #Control.enemigos(p:getPosition(), 4) == 0 then return false, "No hay enemigos cerca." end
		local pid = p:getId()
		Magia.repetir(20, 150, function()
			local a = Player(pid)
			if not a or a:getHealth() <= 0 then return false end
			local l = Control.enemigos(a:getPosition(), 4)
			if #l > 0 then
				G.disparo(a, l[math.random(#l)], 0.5, { gratis = true, callado = true })
			end
		end, true)
		return true
	end })

Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for _, d in pairs(H) do
	if d.talento then
		Talentos.ACTIVAS[d.talento] = d.nombre
	end
end

-- Registro de los hechizos: comprueba arma y balas, y canaliza los que tienen carga.
local function comprobar(p, d, t)
	if d.arma or d.balas then
		local _, fam = G.empunada(p)
		if not fam then
			return false, "Necesitas un arma de fuego en las manos."
		end
		local e = estado(p)
		if d.balas and (e.recarga or (e.atasco and systemTime() < e.atasco)) then
			return false, "Estás recargando."
		end
		if d.balas and G.balas(p, fam) <= 0 then
			return false, "Recámara vacía: pulsa R para recargar."
		end
	end
	if d.objetivo and not t then
		return false, "Necesitas un objetivo."
	end
	return true
end

for _, d in pairs(H) do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		local t = d.objetivo and Creature(variant:getNumber()) or nil
		local ok, motivo = comprobar(p, d, t)
		if ok and d.carga then
			local pid, tid = p:getId(), t and t:getId()
			return Lanzamiento.iniciar(p, d.id, d.mana, Cine.limpio(d.nombre), d.carga, function(a)
				local b = tid and Creature(tid)
				if tid and not b then
					return
				end
				local ok2, m2 = comprobar(a, d, b)
				if ok2 then
					ok2, m2 = d.f(a, b)
				end
				if not ok2 and m2 then
					a:sendCancelMessage(Cine.limpio(m2))
				end
			end)
		end
		if ok then
			ok, motivo = d.f(p, t)
		end
		if not ok then
			if motivo then
				p:sendCancelMessage(Cine.limpio(motivo))
			end
			p:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		if d.reemplaza then
			Control.espera(p, d.reemplaza, d.espera * 1000)
		end
		return true
	end
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo)
	spell:vocation("gunslinger;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel)
	spell:mana(d.mana)
	if d.aprende then
		spell:needLearn(true)
	end
	if d.objetivo then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
	else
		spell:isSelfTarget(true)
		spell:isAggressive(d.grupo == "attack")
	end
	spell:register()
end

-- Opcode 138 ---------------------------------------------------------------------------------------------------------
local op = CreatureEvent("GunslingerOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE or not esG(player) then
		return
	end
	local c, a = buffer:match("^(%a)|?(.*)$")
	if c == "R" then
		local e = estado(player)
		if e.recarga then
			G.pulsar(player, nil) -- un cliente viejo que no manda el tiempo: se juzga con el reloj del servidor
		else
			G.empezarRecarga(player)
		end
	elseif c == "C" then
		G.pulsar(player, a)
	elseif c == "P" then
		G.enviarEstado(player)
	end
end
op:register()

-- Al cambiar de arma: la recarga en curso se pierde y el HUD cambia de recámara.
local cambio = EventCallback("GunslingerInventario")
function cambio.playerOnInventoryUpdate(player, item, slot, equip)
	if not esG(player) or (slot ~= CONST_SLOT_LEFT and slot ~= CONST_SLOT_RIGHT) then
		return
	end
	local e = est[player:getId()]
	if e and e.recarga and e.recarga.fam ~= G.familia(player) then
		G.cancelarRecarga(player)
	end
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if p then
			G.enviarEstado(p)
		end
	end, 50)
end
cambio:register()

-- Defensa: Reflejos de Duelo (escudo bajo el 30 %) y Repliegue (Voltereta lista bajo el 30 %).
local reflejos = {} -- [pid] = ms
local function cada(t, pid, s)
	if systemTime() - (t[pid] or 0) < s * 1000 then
		return false
	end
	t[pid] = systemTime()
	return true
end
local repliegues = {}
local defensa = CreatureEvent("GunslingerDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo == COMBAT_HEALING or primary + secondary >= 0 or not esG(creature) then
		return primary, ptipo, secondary, stipo
	end
	local vida, max = creature:getHealth(), creature:getMaxHealth()
	local queda = vida + primary + secondary
	if vida >= max * 0.3 and queda < max * 0.3 and queda > 0 then
		local pid = creature:getId()
		local rd = Talentos.rango(creature, "reflejos_duelo")
		if rd > 0 and cada(reflejos, pid, 60) then
			Talentos.escudo(creature, max * 0.10 * rd, 8000, "reflejos_duelo")
		end
		local rp = Talentos.rango(creature, "repliegue")
		if rp > 0 and cada(repliegues, pid, ({ 90, 60, 30 })[rp]) then
			creature:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 392)
			creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			creature:sendTextMessage(MESSAGE_STATUS, "Repliegue: Voltereta est\225 lista.")
		end
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

-- Furia de la Fundición (Ráfaga, fila 6): al matar, 2/4/6 balas de vuelta.
local matar = EventCallback("GunslingerAlMatar")
function matar.playerOnKill(player, target)
	if not player or not esG(player) or not target or not target:isMonster() then
		return true
	end
	local r = Talentos.rango(player, "furia_fundicion")
	local _, fam = G.empunada(player)
	if r > 0 and fam then
		local e = estado(player)
		e.balas[fam] = math.min(G.capacidad(player, fam), G.balas(player, fam) + 2 * r)
		G.enviarEstado(player)
	end
	return true
end
matar:register()

-- Kit inicial (send_first_items.lua de Canary no conoce la vocación 13): cuero de nivel 1, las pistolas de chispa en
-- la mano y el mosquete y la metralleta de nivel 1 en la mochila para probar las tres familias.
local KIT = { { 3361, 1 }, { 3355, 1 }, { 3559, 1 }, { 3552, 1 }, { 60140, 1 } } -- armadura, gorro, pantalones, botas de cuero; pistolas
local MOCHILA = { { 3003, 1 }, { 7876, 5 }, { 3600, 5 }, { 268, 3 }, { 60153, 1 }, { 60166, 1 } } -- cuerda, vida, pan, maná, mosquete, metralleta
EquipoFuentes = EquipoFuentes or {}
table.insert(EquipoFuentes, { "Kit inicial", { 60140, 60153, 60166 } })

local function darKit(player)
	for _, i in ipairs(KIT) do
		player:addItem(i[1], i[2])
	end
	local mochila = player:addItem(2854)
	if mochila then
		for _, i in ipairs(MOCHILA) do
			mochila:addItem(i[1], i[2])
		end
	end
end

local entrar = CreatureEvent("GunslingerLogin")
function entrar.onLogin(player)
	if esG(player) then
		if player:getLastLoginSaved() == 0 then
			darKit(player)
		end
		player:registerEvent("GunslingerOpcode")
		player:registerEvent("GunslingerDefensa")
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				G.enviarEstado(p)
			end
		end, 1500, player:getId())
	end
	return true
end
entrar:register()

local salir = CreatureEvent("GunslingerLogout")
function salir.onLogout(player)
	local pid = player:getId()
	est[pid], avisado[pid], reflejos[pid], repliegues[pid] = nil, nil, nil, nil
	return true
end
salir:register()
