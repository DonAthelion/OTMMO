-- Bardo (vocación 12): sus hechizos son canciones que se tocan con Ctrl y flechas al pulso; golpea, hiere a distancia o cura según su rama (Biblia: clase del 27-oct).
-- Plan aprobado: «jack of all trades» con tres ramas musicales. Diseño: vault OT-MMO/clases/bardo.md y
-- OT-MMO/clases/bardo-y-gunslinger.md (plan aprobado). Viste cuero (como el Cazador) y lleva INSTRUMENTOS como arma:
-- percusión y laúdes de combate (cuerpo a cuerpo, Canción de Guerra), flautas y cuernos (magia de sonido a distancia,
-- como las varitas, Disonancia) y arpas y liras (maná y curación, Himno). scripts/generar-items.py, arte/bardo/.
--
-- Mecánica propia: CANCIONES POR ESTRATAGEMA. Se mantiene Ctrl y se marca una secuencia de 3-5 flechas; al soltar Ctrl
-- suena la canción de esa secuencia (client/otclient/modules/game_bardo). Mientras se marca, cada flecha saca una nota
-- de color sobre el bardo que ven todos. Hay un pulso de ritmo (una flecha por pulso, 500 ms): si todas caen a tiempo la
-- canción sale «Afinada» (+15 % de efecto y destello dorado). El servidor manda: valida que la canción existe y la sabes,
-- el nivel, el maná, la recarga y que el ritmo sea plausible (anti-trampas), y la lanza. Cada canción es también un
-- hechizo normal (libro, barra, maestro), pero desde el 27-oct NO se lanza por palabras ni desde la barra: solo así.
--
-- Opcode extendido 137:
--   cliente → servidor  «F|dir|ms»       flecha marcada (dir U/R/D/L; ms desde la primera flecha, reloj del cliente)
--                       «S|ms,ms,...»    suelta Ctrl: los tiempos de todas las flechas (los mismos que ya mandó)
--                       «X»              cancela (soltó Ctrl sin flechas, o se movió)
--                       «P»              pide el libro de canciones
--   servidor → cliente  «L|pulso|tolerancia|fila~fila...»  libro; fila = id^nombre^secuencia^nivel^maná^espera^rama^sabe^texto
--                       «R|1|nombre|afinada(1/0)»          sonó la canción
--                       «R|0|motivo»                       no sonó (motivo legible)
--                       «A|n|ok»                           acuse de la flecha n (ok 1/0 = cabe en una canción que sabes)
-- Canary no carga los scripts en orden: Talentos, Lanzamiento, Magia, Control, Abatido, Maestro, Cine y Hogar solo se
-- usan dentro de funciones.

Bardo = Bardo or {}

local OPCODE = 137
Bardo.VOCACION = 12
Bardo.PULSO = 500 -- ms entre flecha y flecha
Bardo.TOLERANCIA = 110 -- ms de margen a cada lado del pulso para que cuente «a tiempo»
Bardo.AFINADA = 1.15
local JITTER = 200 -- diferencia máxima entre el tiempo que dice el cliente y el que vio el servidor (red)
local MIN_INTERVALO = 180 -- ms: más rápido que esto entre dos flechas no lo marca una persona
local MAX_FLECHAS = 5

-- Arte propio (arte/bardo, scripts/anadir-criaturas.py): efectos 420-422 y misiles 120-121. Si un efecto no está en los
-- appearances del cliente, el cliente descarta el paquete entero: cliente y servidor se publican juntos.
Bardo.EF = { afinada = 420, onda = 421, himno = 422 }
Bardo.MIS = { nota = 120, dorada = 121 }
-- Notas de Tibia por flecha (CONST_ME_SOUND_*): todos ven qué flecha marcó.
local NOTA = { U = CONST_ME_SOUND_YELLOW, R = CONST_ME_SOUND_RED, D = CONST_ME_SOUND_BLUE, L = CONST_ME_SOUND_PURPLE }

local function esBardo(p)
	return p and p:isPlayer() and p:getVocation():getBaseId() == Bardo.VOCACION
end
Bardo.es = esBardo

-- Instrumentos: familia por id (los mismos ids que arte/bardo/instrumentos.json y scripts/generar-items.py).
Bardo.FAMILIA_ID = {}
for id = 60100, 60112 do Bardo.FAMILIA_ID[id] = "guerra" end
for id = 60113, 60125 do Bardo.FAMILIA_ID[id] = "disonancia" end
for id = 60126, 60138 do Bardo.FAMILIA_ID[id] = "himno" end

-- Escalera de instrumentos: 13 tramos por familia (nivel para equiparlo); el id es base + tramo - 1.
Bardo.TRAMOS = { 1, 8, 13, 17, 28, 38, 48, 58, 68, 78, 88, 98, 100 } -- 30-oct: los niveles de las piezas de dungeon (scripts/generar-items.py, botín por tramos)
Bardo.BASE = { guerra = 60100, disonancia = 60113, himno = 60126 }
Bardo.FAMILIAS = { "guerra", "disonancia", "himno" }
local RAMA_FAMILIA = { cancion_guerra = "guerra", disonancia = "disonancia", himno = "himno" }

-- Familia que le toca al bardo por su rama (sin rama: nil).
function Bardo.familiaRama(p)
	return RAMA_FAMILIA[Talentos and Talentos.espec and Talentos.espec(p) or ""]
end

-- Instrumento del tramo más alto que no pasa de «nivel» (botín de dungeons y misiones para el Bardo).
function Bardo.instrumento(nivel, familia)
	local i = 1
	for k, n in ipairs(Bardo.TRAMOS) do
		if n <= (nivel or 1) then
			i = k
		end
	end
	familia = familia or Bardo.FAMILIAS[math.random(3)]
	return Bardo.BASE[familia] + i - 1
end

function Bardo.familia(p)
	for _, slot in ipairs({ CONST_SLOT_LEFT, CONST_SLOT_RIGHT }) do
		local it = p:getSlotItem(slot)
		local f = it and Bardo.FAMILIA_ID[it:getId()]
		if f then
			return f
		end
	end
end

-- Aliados: tú y los de tu grupo a r casillas (vivos, mismo piso).
local function grupo(p, r)
	local party = p:getParty()
	local mios = { [p:getId()] = true }
	if party then
		for _, m in ipairs({ party:getLeader(), unpack(party:getMembers()) }) do
			mios[m:getId()] = true
		end
	end
	local l = {}
	for _, c in ipairs(Magia.aliados(p:getPosition(), r)) do
		if c:isPlayer() and mios[c:getId()] then
			l[#l + 1] = c
		end
	end
	return l
end
Bardo.grupo = grupo

local function nv(p)
	return p:getLevel()
end

local function ef(pos, efecto)
	pos:sendMagicEffect(efecto)
end

-- Defensa del grupo (Balada de Valor): el daño que recibe baja un f. [playerId] = { hasta, f }
local amparos = {}
local function amparar(c, ms, f)
	local a = amparos[c:getId()]
	if a and systemTime() < a.hasta and a.f <= f then
		a.hasta = math.max(a.hasta, systemTime() + ms)
		return
	end
	amparos[c:getId()] = { hasta = systemTime() + ms, f = f }
end

-- Regeneración por canción: n golpes de cura cada «cada» ms.
local function regenerar(p, t, n, cada, min, max)
	local pid, tid = p:getId(), t:getId()
	Magia.repetir(n, cada, function()
		local a, b = Player(pid), Player(tid)
		if not a or not b or b:getHealth() <= 0 then
			return false
		end
		Magia.curar(a, b, min, max, Bardo.EF.himno)
	end)
end

-- Buff de vida máxima (Tambor de Guerra) y de velocidad (Marcha Ligera) con subid propio.
local SUB_TAMBOR, SUB_MARCHA = 4990, 4991
local function vidaExtra(c, ms, pct)
	local k = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
	k:setParameter(CONDITION_PARAM_SUBID, SUB_TAMBOR)
	k:setParameter(CONDITION_PARAM_TICKS, math.floor(ms))
	k:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 100 + pct)
	c:addCondition(k)
end
local function prisa(c, ms, frac)
	local k = Condition(CONDITION_HASTE)
	k:setParameter(CONDITION_PARAM_SUBID, SUB_MARCHA)
	k:setParameter(CONDITION_PARAM_TICKS, math.floor(ms))
	k:setParameter(CONDITION_PARAM_SPEED, math.floor(c:getBaseSpeed() * frac))
	c:addCondition(k)
end

-- El objetivo de la canción: el del hechizo (palabras) o el que estás atacando (estratagema).
local function objetivo(p, ctx)
	local t = ctx.variant and Magia.objetivo(ctx.variant) or p:getTarget()
	if t and t:getHealth() > 0 then
		return t
	end
end

local function aTiro(p, t, r)
	local a, b = p:getPosition(), t:getPosition()
	return a.z == b.z and a:getDistance(b) <= r and a:isSightClear(b)
end

-- Canon (nv 50): la próxima canción en 8 s suena otra vez al 60 %.
local canon = {} -- [playerId] = hasta

-- Canciones ---------------------------------------------------------------------------------------------------------
-- id = id del hechizo (350-381; cliente: gamelib/spells.lua). seq = flechas. nivel, mana, espera (s), grupo de espera.
-- aprende = needLearn (maestro o talento; las de nivel 1 y las firmas no). alcance + objetivo = necesita objetivo.
-- familia: el instrumento de esa familia suma un 10 %. f(p, ctx, m) hace el efecto; m = multiplicador (Afinada,
-- instrumento, talentos); devuelve false (y motivo) si no pudo sonar: entonces no se cobra nada.
Bardo.CANCIONES = {}
local C = Bardo.CANCIONES

local function cancion(d)
	C[d.id] = d
	return d
end

-- Daño de sonido (energía) de p a t; pasa por amenaza y talentos como cualquier golpe. Resonancia (Disonancia, fila 3):
-- un 2-10 % de que la nota rebote a otro enemigo a 3 casillas (el rebote no vuelve a rebotar).
local function sonido(p, t, min, max, efecto, sinRebote)
	doTargetCombatHealth(p, t, COMBAT_ENERGYDAMAGE, -math.floor(min), -math.floor(max), efecto or Bardo.EF.onda)
	local r = not sinRebote and Talentos.rango(p, "resonancia_bardo") or 0
	if r > 0 and math.random(100) <= 2 * r then
		local otro = Control.enemigos(t:getPosition(), 3, { [t:getId()] = true })[1]
		if otro then
			t:getPosition():sendDistanceEffect(otro:getPosition(), Bardo.MIS.nota)
			doTargetCombatHealth(p, otro, COMBAT_ENERGYDAMAGE, -math.floor(min), -math.floor(max), efecto or Bardo.EF.onda)
		end
	end
end

-- Aturde y, con Eco Metálico (Canción de Guerra, fila 5), devuelve un 1-5 % del maná (una vez por canción: eco.hecho).
local function aturdir(p, c, ms, efecto, eco)
	local ok = Control.inmovil(c, ms, efecto)
	local r = Talentos.rango(p, "eco_metalico")
	if ok and r > 0 and not eco.hecho then
		eco.hecho = true
		p:addMana(math.floor(p:getMaxMana() * 0.01 * r))
		ef(p:getPosition(), CONST_ME_MAGIC_BLUE)
	end
	return ok
end

local function enemigosDe(p, centro, r)
	return Control.enemigos(centro or p:getPosition(), r)
end

-- Base (nivel 1) ----------------------------------------------------------------------------------------------------
cancion({ id = 350, nombre = "Acorde Hiriente", palabras = "acorde hiriente", seq = "URD", nivel = 1, mana = 12, espera = 2,
	grupo = "attack", alcance = 4, objetivo = true, familia = "disonancia", rama = "",
	texto = "Una nota afilada contra un enemigo a 4 casillas: daño de sonido.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		if ctx.variant and Maestro and Maestro.mejora(p, "Acorde Hiriente") then
			m = m * (22 + nv(p) * 3.6) / (10 + nv(p) * 2.2) -- ya sabe Gran Acorde Hiriente: la vieja suena como la Gran
			Control.cobrarMana(p, 6) -- la vieja cuesta 12; la Gran, 18
			Control.espera(p, 364, 2000)
		end
		m = m * Talentos.mult(p, "oido_fino", 0.03)
		p:getPosition():sendDistanceEffect(t:getPosition(), Bardo.MIS.nota)
		sonido(p, t, (10 + nv(p) * 2.2) * m, (18 + nv(p) * 3) * m)
		return true
	end })

cancion({ id = 351, nombre = "Tonada de \193nimo", palabras = "tonada de animo", seq = "DUU", nivel = 1, mana = 20, espera = 6,
	grupo = "healing", familia = "himno", rama = "",
	texto = "Cura un poco a tu grupo a 3 casillas, a ti incluido.",
	f = function(p, ctx, m)
		m = m * Talentos.mult(p, "voz_clara", 0.03)
		for _, c in ipairs(grupo(p, 3)) do
			Magia.curar(p, c, (6 + nv(p) * 1.2) * m, (10 + nv(p) * 1.6) * m, Bardo.EF.himno)
		end
		local ahorro = Talentos.rango(p, "pausa_respiro") * 0.04
		if ahorro > 0 then
			Talentos.devolverMana(p, 20 * ahorro)
		end
		return true
	end })

cancion({ id = 352, nombre = "Marcha Ligera", palabras = "marcha ligera", seq = "RRU", nivel = 1, mana = 25, espera = 15,
	grupo = "support", familia = "guerra", rama = "",
	texto = "Tú y tu grupo a 3 casillas se mueven un 25 % más rápido durante 6 s.",
	f = function(p, ctx, m)
		local frac = 0.25 * Talentos.mult(p, "marcha_firme", 0.05)
		for _, c in ipairs(grupo(p, 3)) do
			prisa(c, 6000 * m, frac)
			ef(c:getPosition(), CONST_ME_MAGIC_GREEN)
		end
		return true
	end })

cancion({ id = 353, nombre = "Canci\243n de Cuna", palabras = "cancion de cuna", seq = "DLD", nivel = 1, mana = 20, espera = 20,
	grupo = "support", alcance = 4, objetivo = true, familia = "himno", rama = "",
	texto = "Adormece a un monstruo 4 s: no se mueve ni ataca de lejos. No vale con jefes.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t or not t:isMonster() then return false, "Necesitas un monstruo como objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		if Control.esJefe(t) then return false, "No hay nana que duerma a algo así." end
		Control.inmovil(t, 4000 * m, CONST_ME_SLEEP)
		Magia.silenciar(t, 4000 * m)
		return true
	end })

-- Firmas de rama (nivel 10; talentos.lua las enseña al elegir rama) -------------------------------------------------
local function deRama(p, rama)
	if Talentos.espec(p) ~= rama then
		return false
	end
	return true
end

cancion({ id = 354, nombre = "Redoble", palabras = "redoble", seq = "RRD", nivel = 10, mana = 15, espera = 6, grupo = "attack",
	alcance = 1, objetivo = true, familia = "guerra", rama = "cancion_guerra", firma = true,
	texto = "Golpe con el instrumento al enemigo de al lado; tu grupo a 3 casillas hace un 10 % más de daño 6 s.",
	f = function(p, ctx, m)
		if not deRama(p, "cancion_guerra") then return false, "No conoces esa canción." end
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 1) then return false, "Tienes que estar al lado de tu objetivo." end
		m = m * Talentos.mult(p, "redoble_firme", 0.04)
		Talentos.conCritico(p, 2 * Talentos.rango(p, "estribillo"), function() -- Estribillo (fila 3): crítico de Redoble
			doTargetCombatHealth(p, t, COMBAT_PHYSICALDAMAGE, -math.floor((15 + nv(p) * 2.6) * m), -math.floor((24 + nv(p) * 3.4) * m),
				CONST_ME_GROUNDSHAKER)
		end)
		local bono = 1.10 + 0.02 * Talentos.rango(p, "compas_vivo")
		for _, c in ipairs(grupo(p, 3)) do
			Magia.bono(c, "redoble", 6000, bono)
		end
		return true
	end })

cancion({ id = 355, nombre = "Nota Quebrada", palabras = "nota quebrada", seq = "LRU", nivel = 10, mana = 20, espera = 6,
	grupo = "attack", alcance = 5, objetivo = true, familia = "disonancia", rama = "disonancia", firma = true,
	texto = "Una nota que estalla al llegar: daño de sonido al objetivo y un 60 % a los que tiene al lado.",
	f = function(p, ctx, m)
		if not deRama(p, "disonancia") then return false, "No conoces esa canción." end
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 5) then return false, "Tu objetivo está demasiado lejos." end
		m = m * Talentos.mult(p, "eco_largo", 0.05)
		local min, max = (14 + nv(p) * 2.4) * m, (22 + nv(p) * 3.2) * m
		local resto = 0.6 + 0.04 * Talentos.rango(p, "disonante")
		local pos, tid = t:getPosition(), t:getId()
		p:getPosition():sendDistanceEffect(pos, Bardo.MIS.nota)
		sonido(p, t, min, max)
		for _, c in ipairs(enemigosDe(p, pos, 1)) do
			if c:getId() ~= tid then
				sonido(p, c, min * resto, max * resto)
			end
		end
		return true
	end })

cancion({ id = 356, nombre = "Himno de Alivio", palabras = "himno de alivio", seq = "DUR", nivel = 10, mana = 25, espera = 6,
	grupo = "healing", familia = "himno", rama = "himno", firma = true,
	texto = "Cura a tu grupo a 3 casillas y le deja una regeneración de 6 s.",
	f = function(p, ctx, m)
		if not deRama(p, "himno") then return false, "No conoces esa canción." end
		m = m * Talentos.mult(p, "voz_clara", 0.03)
		local golpes = 3 + Talentos.rango(p, "estrofa_larga")
		for _, c in ipairs(grupo(p, 3)) do
			Magia.curar(p, c, (10 + nv(p) * 2) * m, (16 + nv(p) * 2.6) * m, Bardo.EF.himno)
			regenerar(p, c, golpes, 2000, (2 + nv(p) * 0.4) * m, (3 + nv(p) * 0.5) * m)
		end
		return true
	end })

-- De clase (nivel 5-100, maestro: maestro_precios.lua) -------------------------------------------------------------
cancion({ id = 357, nombre = "Nota de Luz", palabras = "nota de luz", seq = "UDU", nivel = 5, mana = 10, espera = 2,
	grupo = "support", aprende = true, rama = "", texto = "Una nota que queda brillando a tu alrededor 10 min.",
	f = function(p, ctx, m)
		local c = Condition(CONDITION_LIGHT)
		c:setParameter(CONDITION_PARAM_LIGHT_LEVEL, 7)
		c:setParameter(CONDITION_PARAM_LIGHT_COLOR, 210)
		c:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
		p:addCondition(c)
		ef(p:getPosition(), CONST_ME_SOUND_WHITE)
		return true
	end })

cancion({ id = 358, nombre = "Pulla", palabras = "pulla", seq = "LRL", nivel = 8, mana = 10, espera = 10, grupo = "attack",
	alcance = 4, objetivo = true, aprende = true, rama = "",
	texto = "Una copla burlona: daño pequeño y el objetivo recibe un 10 % más de daño de todos durante 8 s.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		sonido(p, t, (4 + nv(p)) * m, (6 + nv(p) * 1.4) * m, CONST_ME_SOUND_RED)
		Control.marcar(t, "pulla", 8000 * m, 1.10)
		return true
	end })

cancion({ id = 359, nombre = "Coro de Guerra", palabras = "coro de guerra", seq = "URUR", nivel = 12, mana = 30, espera = 30,
	grupo = "support", aprende = true, familia = "guerra", rama = "",
	texto = "Tu grupo a 4 casillas hace un 10 % más de daño durante 10 s.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 4)) do
			Magia.bono(c, "coro", 10000 * m, 1.10)
			ef(c:getPosition(), CONST_ME_SOUND_RED)
		end
		return true
	end })

cancion({ id = 360, nombre = "Grito Agudo", palabras = "grito agudo", seq = "DDUU", nivel = 15, mana = 25, espera = 18,
	grupo = "support", alcance = 4, objetivo = true, aprende = true, familia = "disonancia", rama = "",
	texto = "Aturde a un monstruo 2 s (ni anda ni lanza hechizos). En los jefes solo los frena.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t or not t:isMonster() then return false, "Necesitas un monstruo como objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		if Control.esJefe(t) then
			Control.lento(t, 2000 * m, 0.3)
		else
			aturdir(p, t, 2000 * m, CONST_ME_STUN, {})
			Magia.silenciar(t, 2000 * m)
		end
		return true
	end })

cancion({ id = 361, nombre = "Balada de Valor", palabras = "balada de valor", seq = "ULURU", nivel = 20, mana = 40, espera = 40,
	grupo = "support", aprende = true, familia = "himno", rama = "",
	texto = "Tu grupo a 4 casillas recibe un 10 % menos de daño durante 12 s.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 4)) do
			amparar(c, (12000 + 1000 * Talentos.rango(p, "canto_sostenido")) * m, 0.9) -- Canto Sostenido (Himno, fila 5)
			ef(c:getPosition(), CONST_ME_BLOCKHIT)
		end
		return true
	end })

cancion({ id = 363, nombre = "Estruendo", palabras = "estruendo", seq = "LDR", nivel = 25, mana = 35, espera = 10, grupo = "attack",
	aprende = true, familia = "disonancia", rama = "",
	texto = "Golpe de sonido a los enemigos de alrededor; los frena un 30 % 2 s.",
	f = function(p, ctx, m)
		local l = enemigosDe(p, nil, 1)
		if #l == 0 then return false, "No hay enemigos a tu lado." end
		Magia.pintar(p:getPosition(), 1, Bardo.EF.onda)
		for _, c in ipairs(l) do
			sonido(p, c, (12 + nv(p) * 1.8) * m, (18 + nv(p) * 2.4) * m, CONST_ME_NONE)
			Control.lento(c, 2000, 0.3)
		end
		return true
	end })

cancion({ id = 364, nombre = "Gran Acorde Hiriente", palabras = "gran acorde hiriente", seq = "URD", nivel = 30, mana = 18, espera = 2,
	grupo = "attack", alcance = 4, objetivo = true, aprende = true, familia = "disonancia", rama = "", reemplaza = 350,
	texto = "Sustituye a Acorde Hiriente (misma secuencia): bastante más daño.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		m = m * Talentos.mult(p, "oido_fino", 0.03)
		p:getPosition():sendDistanceEffect(t:getPosition(), Bardo.MIS.nota)
		sonido(p, t, (22 + nv(p) * 3.6) * m, (34 + nv(p) * 4.8) * m)
		Control.espera(p, 350, 2000)
		return true
	end })

cancion({ id = 365, nombre = "Contrapunto", palabras = "contrapunto", seq = "RLRL", nivel = 35, mana = 30, espera = 25,
	grupo = "support", alcance = 5, objetivo = true, aprende = true, familia = "disonancia", rama = "",
	texto = "Una melodía que tapa la del enemigo: el monstruo no lanza hechizos durante 4 s.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t or not t:isMonster() then return false, "Necesitas un monstruo como objetivo." end
		if not aTiro(p, t, 5) then return false, "Tu objetivo está demasiado lejos." end
		Magia.silenciar(t, 4000 * m)
		ef(t:getPosition(), CONST_ME_SOUND_PURPLE)
		return true
	end })

cancion({ id = 366, nombre = "R\233quiem", palabras = "requiem", seq = "DLDLD", nivel = 40, mana = 60, espera = 25, grupo = "attack",
	aprende = true, familia = "disonancia", rama = "",
	texto = "Los enemigos a 3 casillas reciben daño de sonido cada 2 s durante 10 s.",
	f = function(p, ctx, m)
		local l = enemigosDe(p, nil, 3)
		if #l == 0 then return false, "No hay enemigos cerca." end
		local pid, ids = p:getId(), {}
		for _, c in ipairs(l) do ids[#ids + 1] = c:getId() end
		local v = (4 + nv(p) * 0.8) * m
		Magia.repetir(5, 2000, function()
			local a = Player(pid)
			if not a then return false end
			for _, id in ipairs(ids) do
				local c = Creature(id)
				if c and c:getHealth() > 0 then
					sonido(a, c, v, v * 1.2, CONST_ME_SOUND_BLUE)
				end
			end
		end, true)
		return true
	end })

cancion({ id = 367, nombre = "Canon", palabras = "canon", seq = "URDLU", nivel = 50, mana = 50, espera = 60, grupo = "support",
	aprende = true, rama = "",
	texto = "La próxima canción que toques en 8 s vuelve a sonar sola al 60 %, sin coste.",
	f = function(p, ctx, m)
		canon[p:getId()] = systemTime() + 8000
		ef(p:getPosition(), CONST_ME_SOUND_WHITE)
		return true
	end })

cancion({ id = 368, nombre = "Oda a los Ca\237dos", palabras = "oda a los caidos", seq = "DUDUD", nivel = 60, mana = 60, espera = 600,
	grupo = "healing", aprende = true, familia = "himno", rama = "",
	texto = "Levanta al compañero abatido más cercano a 4 casillas, con el 40 % de vida.",
	f = function(p, ctx, m)
		if not Abatido then return false, "No hay nadie a quien levantar." end
		local pos = p:getPosition()
		local cerca, d = nil, 99
		for _, c in ipairs(Magia.aliados(pos, 4)) do
			if c:isPlayer() and c:getId() ~= p:getId() and Abatido.es(c) and pos:getDistance(c:getPosition()) < d then
				cerca, d = c, pos:getDistance(c:getPosition())
			end
		end
		if not cerca then return false, "No hay nadie abatido a 4 casillas." end
		if not Abatido.levantarConHechizo(p, cerca) then return false, "No has podido levantarlo." end
		return true
	end })

cancion({ id = 369, nombre = "Fermata", palabras = "fermata", seq = "LLRR", nivel = 70, mana = 60, espera = 45, grupo = "support",
	aprende = true, rama = "",
	texto = "Una nota sostenida: los monstruos a 3 casillas se quedan quietos 3 s (los jefes, frenados).",
	f = function(p, ctx, m)
		local l = enemigosDe(p, nil, 3)
		if #l == 0 then return false, "No hay enemigos cerca." end
		local eco = {}
		for _, c in ipairs(l) do
			if Control.esJefe(c) then
				Control.lento(c, 3000 * m, 0.4)
			else
				aturdir(p, c, 3000 * m, CONST_ME_SOUND_WHITE, eco)
			end
		end
		return true
	end })

cancion({ id = 370, nombre = "Sinfon\237a de Batalla", palabras = "sinfonia de batalla", seq = "UURDD", nivel = 80, mana = 90, espera = 90,
	grupo = "support", aprende = true, familia = "guerra", rama = "",
	texto = "Tu grupo a 4 casillas hace un 20 % más de daño y regenera el 2 % de su vida cada 2 s durante 10 s.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 4)) do
			Magia.bono(c, "sinfonia", 10000 * m, 1.20)
			local v = c:getMaxHealth() * 0.02 * m
			regenerar(p, c, 5, 2000, v, v)
			ef(c:getPosition(), CONST_ME_SOUND_YELLOW)
		end
		return true
	end })

cancion({ id = 371, nombre = "Lamento", palabras = "lamento", seq = "LDDR", nivel = 90, mana = 70, espera = 30, grupo = "attack",
	aprende = true, familia = "disonancia", rama = "",
	texto = "Daño de sonido a los enemigos a 3 casillas; un 30 % de lo hecho vuelve como maná a tu grupo.",
	f = function(p, ctx, m)
		local l = enemigosDe(p, nil, 3)
		if #l == 0 then return false, "No hay enemigos cerca." end
		local hecho = 0
		for _, c in ipairs(l) do
			local antes = c:getHealth()
			sonido(p, c, (20 + nv(p) * 2) * m, (30 + nv(p) * 2.6) * m, CONST_ME_SOUND_BLUE)
			hecho = hecho + math.max(0, antes - c:getHealth())
		end
		local g = grupo(p, 4)
		local parte = math.floor(hecho * 0.3 / #g)
		for _, c in ipairs(g) do
			if parte > 0 then c:addMana(parte) end
			ef(c:getPosition(), CONST_ME_MAGIC_BLUE)
		end
		return true
	end })

cancion({ id = 372, nombre = "Gran Final", palabras = "gran final", seq = "UDLRU", nivel = 100, mana = 100, espera = 180, grupo = "attack",
	aprende = true, rama = "", todoMana = true,
	texto = "La última nota: gran daño a los enemigos a 4 casillas y cura el 30 % de la vida a tu grupo. Gasta todo tu maná.",
	f = function(p, ctx, m)
		Magia.pintar(p:getPosition(), 2, Bardo.EF.afinada)
		for _, c in ipairs(enemigosDe(p, nil, 4)) do
			sonido(p, c, (60 + nv(p) * 6) * m, (90 + nv(p) * 8) * m, Bardo.EF.onda)
		end
		for _, c in ipairs(grupo(p, 4)) do
			local v = c:getMaxHealth() * 0.3 * m
			Magia.curar(p, c, v, v, Bardo.EF.himno)
		end
		return true
	end })

-- Activas de rama (filas 4/5/7 del árbol = los «30/50/70»; ramas_nuevas.lua las aprende al poner el punto) ----------
cancion({ id = 373, nombre = "Tambor de Guerra", palabras = "tambor de guerra", seq = "DDRR", nivel = 10, mana = 40, espera = 45,
	grupo = "support", aprende = true, familia = "guerra", rama = "cancion_guerra", talento = "tambor_guerra",
	texto = "Tu grupo a 4 casillas gana un 8 % de vida máxima y anda un 15 % más deprisa durante 15 s.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 4)) do
			vidaExtra(c, 15000 * m, 8)
			prisa(c, 15000 * m, 0.15)
			ef(c:getPosition(), CONST_ME_GROUNDSHAKER)
		end
		return true
	end })

cancion({ id = 374, nombre = "Golpe de Platillo", palabras = "golpe de platillo", seq = "RDR", nivel = 10, mana = 35, espera = 15,
	grupo = "attack", alcance = 1, objetivo = true, aprende = true, familia = "guerra", rama = "cancion_guerra",
	talento = "golpe_platillo",
	texto = "Un golpe de platillo: daño al objetivo y aturde 2 s a los enemigos que tienes al lado.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 1) then return false, "Tienes que estar al lado de tu objetivo." end
		doTargetCombatHealth(p, t, COMBAT_PHYSICALDAMAGE, -math.floor((18 + nv(p) * 3.1) * m), -math.floor((29 + nv(p) * 4.1) * m),
			CONST_ME_EXPLOSIONHIT)
		local eco = {}
		for _, c in ipairs(enemigosDe(p, nil, 1)) do
			if not Control.esJefe(c) then
				aturdir(p, c, 2000, CONST_ME_STUN, eco)
			end
		end
		return true
	end })

cancion({ id = 375, nombre = "Carga \201pica", palabras = "carga epica", seq = "RRRU", nivel = 10, mana = 60, espera = 60,
	grupo = "attack", alcance = 5, objetivo = true, aprende = true, familia = "guerra", rama = "cancion_guerra",
	talento = "carga_epica",
	texto = "Saltas junto al objetivo con un acorde de guerra: tu grupo hace un 25 % más de daño durante 8 s.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 5) then return false, "Tu objetivo está demasiado lejos." end
		local dest = Control.casillaJunto(p, t:getPosition(), p:getPosition())
		if dest and p:getPosition():getDistance(t:getPosition()) > 1 then
			p:getPosition():sendDistanceEffect(dest, Bardo.MIS.dorada)
			p:teleportTo(dest, true)
		end
		for _, c in ipairs(grupo(p, 4)) do
			Magia.bono(c, "carga", 8000 * m, 1.25)
			ef(c:getPosition(), CONST_ME_SOUND_RED)
		end
		return true
	end })

cancion({ id = 376, nombre = "Chirrido", palabras = "chirrido", seq = "UUL", nivel = 10, mana = 35, espera = 12, grupo = "attack",
	alcance = 4, objetivo = true, aprende = true, familia = "disonancia", rama = "disonancia", talento = "chirrido",
	texto = "Onda en línea de 4 casillas hacia el objetivo: daño de sonido y frena un 40 % 4 s.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 4) then return false, "Tu objetivo está demasiado lejos." end
		local casillas = {}
		for _, c in ipairs(Control.linea(p:getPosition(), t:getPosition(), 4)) do
			casillas[c.x .. ":" .. c.y] = true
			c:sendMagicEffect(Bardo.EF.onda)
		end
		for _, c in ipairs(enemigosDe(p, nil, 4)) do
			local q = c:getPosition()
			if casillas[q.x .. ":" .. q.y] then
				sonido(p, c, (16 + nv(p) * 2.2) * m, (24 + nv(p) * 3) * m, CONST_ME_NONE)
				Control.lento(c, 4000, 0.4)
			end
		end
		return true
	end })

cancion({ id = 377, nombre = "Grito Aturdidor", palabras = "grito aturdidor", seq = "DUD", nivel = 10, mana = 45, espera = 30,
	grupo = "support", aprende = true, familia = "disonancia", rama = "disonancia", talento = "grito_aturdidor",
	texto = "Los monstruos a 2 casillas quedan aturdidos 3 s (los jefes, frenados).",
	f = function(p, ctx, m)
		local l = enemigosDe(p, nil, 2)
		if #l == 0 then return false, "No hay enemigos cerca." end
		local eco = {}
		for _, c in ipairs(l) do
			if Control.esJefe(c) then
				Control.lento(c, 3000 * m, 0.3)
			else
				aturdir(p, c, 3000 * m, CONST_ME_STUN, eco)
				Magia.silenciar(c, 3000 * m)
			end
		end
		return true
	end })

cancion({ id = 378, nombre = "Crescendo", palabras = "crescendo", seq = "LURD", nivel = 10, mana = 70, espera = 45, grupo = "attack",
	alcance = 5, objetivo = true, aprende = true, familia = "disonancia", rama = "disonancia", talento = "crescendo",
	texto = "Cinco notas al objetivo, una cada 0,6 s, cada una un cuarto más fuerte que la anterior.",
	f = function(p, ctx, m)
		local t = objetivo(p, ctx)
		if not t then return false, "Necesitas un objetivo." end
		if not aTiro(p, t, 5) then return false, "Tu objetivo está demasiado lejos." end
		local pid, tid, v = p:getId(), t:getId(), (10 + nv(p) * 1.5) * m
		Magia.repetir(5, 600, function(i)
			local a, b = Player(pid), Creature(tid)
			if not a or not b or b:getHealth() <= 0 then return false end
			a:getPosition():sendDistanceEffect(b:getPosition(), Bardo.MIS.nota)
			local x = v * (1.25 ^ (i - 1))
			sonido(a, b, x, x * 1.2)
		end, true)
		return true
	end })

-- El aliado con menos vida (en %) a r casillas de tu grupo, tú incluido.
local function masHerido(p, r)
	local mejor, pct = p, p:getHealth() / p:getMaxHealth()
	for _, c in ipairs(grupo(p, r)) do
		local x = c:getHealth() / c:getMaxHealth()
		if x < pct then
			mejor, pct = c, x
		end
	end
	return mejor
end

cancion({ id = 379, nombre = "Nana Sanadora", palabras = "nana sanadora", seq = "DLDR", nivel = 10, mana = 35, espera = 10,
	grupo = "healing", aprende = true, familia = "himno", rama = "himno", talento = "nana_sanadora",
	texto = "Al compañero con menos vida a 5 casillas (o a ti): cura cada 2 s durante 12 s.",
	f = function(p, ctx, m)
		local t = masHerido(p, 5 + Talentos.rango(p, "oido_atento")) -- Oído Atento (fila 3): 1-3 casillas más
		p:getPosition():sendDistanceEffect(t:getPosition(), Bardo.MIS.dorada)
		regenerar(p, t, 6, 2000, (6 + nv(p) * 1.2) * m, (8 + nv(p) * 1.5) * m)
		ef(t:getPosition(), Bardo.EF.himno)
		return true
	end })

cancion({ id = 380, nombre = "Coral", palabras = "coral", seq = "UDUD", nivel = 10, mana = 50, espera = 30, grupo = "healing",
	aprende = true, familia = "himno", rama = "himno", talento = "coral",
	texto = "Tu grupo a 4 casillas recibe un escudo que absorbe 20 + 3 por nivel de daño durante 10 s.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 4)) do
			Talentos.escudo(c, (20 + nv(p) * 3) * m, 10000 + 1000 * Talentos.rango(p, "canto_sostenido"), "coral")
			ef(c:getPosition(), CONST_ME_MAGIC_BLUE)
		end
		return true
	end })

cancion({ id = 381, nombre = "Aria de Renacer", palabras = "aria de renacer", seq = "UUDRU", nivel = 10, mana = 100, espera = 180,
	grupo = "healing", aprende = true, familia = "himno", rama = "himno", talento = "aria_renacer",
	texto = "Cura el 40 % de la vida a tu grupo a 5 casillas y levanta a los abatidos a 4.",
	f = function(p, ctx, m)
		for _, c in ipairs(grupo(p, 5)) do
			if Abatido and Abatido.es(c) and c:getId() ~= p:getId() then
				Abatido.levantarConHechizo(p, c)
			else
				local v = c:getMaxHealth() * 0.4 * m
				Magia.curar(p, c, v, v, Bardo.EF.himno)
			end
		end
		Magia.pintar(p:getPosition(), 1, Bardo.EF.himno)
		return true
	end })

-- Por secuencia (la «Gran» no entra: suena por la vieja si la sabes) y nombres de las activas para el árbol.
local POR_SEQ = {}
for id, d in pairs(C) do
	if not d.reemplaza then
		POR_SEQ[d.seq] = d
	end
	d.grupoId = ({ attack = 1, healing = 2, support = 3 })[d.grupo]
end
Bardo.POR_SEQ = POR_SEQ

Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for _, d in pairs(C) do
	if d.talento then
		Talentos.ACTIVAS[d.talento] = d.nombre
	end
end

-- La canción que suena con esa secuencia para este bardo (la «Gran» si ya la sabe).
local function resolver(p, seq)
	local d = POR_SEQ[seq]
	if not d then
		return nil
	end
	for _, g in pairs(C) do
		if g.reemplaza == d.id and p:hasLearnedSpell(g.nombre) then
			return g
		end
	end
	return d
end

local function sabe(p, d)
	if d.firma then
		return Talentos.espec(p) == d.rama
	end
	if d.aprende then
		return p:hasLearnedSpell(d.nombre)
	end
	return true
end
Bardo.sabe = sabe

-- Multiplicador: Afinada, instrumento de la familia de la canción y Canon (eco).
local function multiplicador(p, d, ctx)
	local m = ctx.afinada and Bardo.AFINADA or 1
	if d.familia and Bardo.familia(p) == d.familia then
		m = m * 1.10
	end
	if d.grupo == "healing" then
		m = m * Talentos.mult(p, "himno_eterno", 0.02) -- Himno Eterno (Himno, fila 6): curas por canción
	elseif d.grupo == "attack" and d.familia ~= "guerra" then
		m = m * Talentos.mult(p, "maestro_disonancia", 0.02) -- Maestro de la Disonancia (fila 6): canciones de sonido
	end
	if d.id == 366 or d.id == 371 then
		m = m * Talentos.mult(p, "armonico", 0.04) -- Armónico (Disonancia, fila 5): Réquiem y Lamento
	end
	return m * (ctx.eco or 1)
end

-- Toca la canción d: efecto + Afinada + Canon. Lo llaman el hechizo (palabras) y la estratagema (ya cobrada).
local function sonar(p, d, ctx)
	local ok, motivo = d.f(p, ctx, multiplicador(p, d, ctx))
	if not ok then
		return false, motivo
	end
	if ctx.afinada then
		ef(p:getPosition(), Bardo.EF.afinada)
	end
	local h = canon[p:getId()]
	if h and d.id ~= 367 and not ctx.eco then
		canon[p:getId()] = nil
		if systemTime() <= h then
			local pid, did = p:getId(), d.id
			addEvent(function()
				local a = Player(pid)
				if a then
					ef(a:getPosition(), CONST_ME_SOUND_WHITE)
					C[did].f(a, { eco = 0.6 }, multiplicador(a, C[did], { eco = 0.6 }))
				end
			end, 700)
		end
	end
	return true
end

-- Estratagema: comprueba todo lo que el motor comprueba al lanzar un hechizo y cobra a mano.
local function enEspera(p, d)
	return p:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, d.id) ~= nil
		or p:getCondition(CONDITION_SPELLGROUPCOOLDOWN, CONDITIONID_DEFAULT, d.grupoId) ~= nil
end

local function ponerEspera(p, d)
	local c = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, d.id)
	c:setParameter(CONDITION_PARAM_TICKS, d.espera * 1000)
	p:addCondition(c)
	local g = Condition(CONDITION_SPELLGROUPCOOLDOWN, CONDITIONID_DEFAULT, d.grupoId)
	g:setParameter(CONDITION_PARAM_TICKS, 1000)
	p:addCondition(g)
	if d.reemplaza then -- la Gran y la vieja comparten espera
		local v = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, d.reemplaza)
		v:setParameter(CONDITION_PARAM_TICKS, d.espera * 1000)
		p:addCondition(v)
	end
end

local function coste(p, d)
	return d.todoMana and math.max(d.mana, p:getMana()) or d.mana
end

function Bardo.porEstratagema(p, seq, afinada)
	local d = resolver(p, seq)
	if not d then
		return false, "Esa secuencia no es ninguna canción."
	end
	if not sabe(p, d) then
		return false, ("Aún no sabes %s."):format(d.nombre)
	end
	if p:getLevel() < d.nivel then
		return false, ("%s pide nivel %d."):format(d.nombre, d.nivel)
	end
	if not Lanzamiento.permitir(p) then
		return false, nil -- permitir ya avisa
	end
	if enEspera(p, d) then
		return false, ("%s aún no está lista."):format(d.nombre)
	end
	local m = coste(p, d)
	if p:getMana() < m then
		return false, "No tienes maná suficiente."
	end
	local ok, motivo = sonar(p, d, { afinada = afinada })
	if not ok then
		return false, motivo
	end
	p:addMana(-m)
	p:addManaSpent(m)
	ponerEspera(p, d)
	return true, d
end

-- Hechizos: cada canción está registrada con sus palabras para que exista en el libro de hechizos, el maestro, la barra
-- (que enseña la secuencia y la recarga) y player_spells. DECISIÓN del 27-oct: las canciones se tocan SOLO por
-- estratagema; por palabras o desde la barra se rechazan sin cobrar nada (Bardo.porEstratagema es la única vía).
Bardo.SOLO_ESTRATAGEMA = true
for _, d in pairs(C) do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		local p = creature:getPlayer()
		if not p then
			return false
		end
		if Bardo.SOLO_ESTRATAGEMA then
			p:sendCancelMessage("Las canciones se tocan con Ctrl + flechas.")
			return false
		end
		if not Lanzamiento.permitir(creature) then return false end
		if d.todoMana and p:getMana() > d.mana then
			Control.cobrarMana(p, p:getMana() - d.mana) -- el motor cobra d.mana; Gran Final se lleva el resto
		end
		local ok, motivo = sonar(p, d, { variant = variant })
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
	spell:vocation("bardo;true")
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
		spell:isAggressive(false)
	end
	spell:register()
end

-- Estratagema: estado y validación del ritmo ------------------------------------------------------------------------
local marcando = {} -- [playerId] = { flechas = "URD", servidor = { ms }, cliente = { ms }, inicio }
local perfectos = {} -- [playerId] = racha de secuencias con error 0 exacto (nadie toca así: trampa)

local function enviar(p, s)
	p:sendExtendedOpcode(OPCODE, s)
end

-- ¿Cabe la secuencia (prefijo) en alguna canción que sabe? Para el acuse de cada flecha.
local function cabe(p, prefijo)
	for seq, d in pairs(POR_SEQ) do
		if seq:sub(1, #prefijo) == prefijo and sabe(p, resolver(p, seq)) then
			return true
		end
	end
	return false
end

-- Ritmo: plausible (no lo inventa el cliente) y afinado (cada flecha a tiempo). Parte pura (sin estado ni motor).
-- cliente, servidor = ms de cada flecha desde la primera (el reloj del cliente y el del servidor); total = ms del
-- servidor desde la primera flecha hasta soltar.
function Bardo.ritmo(cliente, servidor, total, tolerancia)
	tolerancia = tolerancia or Bardo.TOLERANCIA
	local n = #cliente
	if n == 0 or n ~= #servidor then
		return false, false, "faltan flechas"
	end
	for i = 1, n do
		if math.abs(cliente[i] - servidor[i]) > JITTER then
			return false, false, "tiempos que no cuadran con la red"
		end
		if i > 1 and cliente[i] - cliente[i - 1] < MIN_INTERVALO then
			return false, false, "flechas demasiado seguidas"
		end
	end
	if cliente[n] > total + JITTER then
		return false, false, "tiempos del futuro"
	end
	local afinada, exacto = true, true
	for i = 1, n do
		local e = math.abs(cliente[i] - Bardo.PULSO * (i - 1))
		if e > tolerancia then
			afinada = false
		end
		if e ~= 0 then
			exacto = false
		end
	end
	return true, afinada, nil, exacto and n > 1
end

-- Margen del pulso de este bardo (Afinación Fría, Disonancia fila 4: +10 ms por rango).
function Bardo.tolerancia(p)
	return Bardo.TOLERANCIA + 10 * Talentos.rango(p, "afinacion_fria")
end

local function soltar(p, tiempos)
	local e = marcando[p:getId()]
	marcando[p:getId()] = nil
	if not e or #e.flechas == 0 then
		return
	end
	local fin = function(ok, texto, afinada)
		if ok then
			enviar(p, ("R|1|%s|%d"):format(texto, afinada and 1 or 0))
		else
			logger.info("[Bardo] {}: no suena {} ({})", p:getName(), e.flechas, texto or "Lanzamiento") -- 27-oct: diagnóstico
			enviar(p, "R|0|" .. Cine.limpio(texto or ""))
		end
	end
	if #e.flechas < 3 then
		return fin(false, "Una canción pide al menos 3 notas.")
	end
	if e.exceso then
		return fin(false, "Demasiadas notas: ninguna canción pasa de 5.")
	end
	local cliente = {}
	for x in (tiempos or ""):gmatch("%-?%d+") do
		cliente[#cliente + 1] = tonumber(x)
	end
	local plausible, afinada, porque, exacto = Bardo.ritmo(cliente, e.servidor, systemTime() - e.inicio, Bardo.tolerancia(p))
	if not plausible then
		logger.info("[Bardo] {}: ritmo no plausible ({}) cliente {} servidor {}", p:getName(), porque, table.concat(cliente, ","),
			table.concat(e.servidor, ","))
		afinada = false
	end
	if afinada and exacto then
		perfectos[p:getId()] = (perfectos[p:getId()] or 0) + 1
		if perfectos[p:getId()] >= 3 then
			logger.info("[Bardo] {}: {} secuencias con error 0 exacto seguidas: no se afina", p:getName(), perfectos[p:getId()])
			afinada = false
		end
	else
		perfectos[p:getId()] = 0
	end
	local ok, d = Bardo.porEstratagema(p, e.flechas, afinada)
	if not ok then
		if d then
			fin(false, d)
		else
			logger.info("[Bardo] {}: no suena {} (Lanzamiento.permitir)", p:getName(), e.flechas)
		end
		return
	end
	fin(true, d.nombre, afinada)
	-- 27-oct: el nombre de la canción sobre el bardo, para que se note que sonó (antes solo «¡Afinada!»).
	p:say(afinada and (d.nombre .. " \161Afinada!") or d.nombre, TALKTYPE_MONSTER_SAY)
end

local function flecha(p, dir, ms)
	if not NOTA[dir] then
		return
	end
	local e = marcando[p:getId()]
	local ahora = systemTime()
	if not e then
		e = { flechas = "", servidor = {}, inicio = ahora }
		marcando[p:getId()] = e
	end
	if #e.flechas >= MAX_FLECHAS then
		e.exceso = true
		return
	end
	e.flechas = e.flechas .. dir
	e.servidor[#e.servidor + 1] = ahora - e.inicio
	ef(p:getPosition(), NOTA[dir])
	enviar(p, ("A|%d|%d"):format(#e.flechas, cabe(p, e.flechas) and 1 or 0))
end

-- Libro de canciones (las de su clase, sepa o no): el cliente lo pinta y lo usa para la tira de flechas.
function Bardo.libro(p)
	local filas = {}
	local ids = {}
	for id in pairs(C) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b)
		if C[a].nivel ~= C[b].nivel then return C[a].nivel < C[b].nivel end
		return a < b
	end)
	for _, id in ipairs(ids) do
		local d = C[id]
		filas[#filas + 1] = table.concat({ id, Cine.limpio(d.nombre), d.seq, d.nivel, d.todoMana and 0 or d.mana, d.espera, d.rama or "",
			sabe(p, d) and 1 or 0, Cine.limpio(d.texto or "") }, "^")
	end
	enviar(p, ("L|%d|%d|%s"):format(Bardo.PULSO, Bardo.tolerancia(p), table.concat(filas, "~")))
end

local op = CreatureEvent("BardoOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE or not esBardo(player) then
		return
	end
	local c, a, b = buffer:match("^(%a)|?([^|]*)|?(.*)$")
	if c == "F" then
		flecha(player, a, tonumber(b))
	elseif c == "S" then
		soltar(player, a)
	elseif c == "X" then
		marcando[player:getId()] = nil
	elseif c == "P" then
		Bardo.libro(player)
	end
end
op:register()

-- Golpe Sonoro (Canción de Guerra, fila 2): tus golpes cuerpo a cuerpo pueden soltar una onda de sonido.
local ondas = {} -- [playerId] = ms de la última (una cada 1 s como mucho: la onda también pasa por aquí)
function Bardo.alGolpear(p, t, ptipo, origin)
	if origin ~= ORIGIN_MELEE or ptipo ~= COMBAT_PHYSICALDAMAGE or not esBardo(p) then
		return
	end
	local r = Talentos.rango(p, "golpe_sonoro")
	if r == 0 or math.random(100) > 2 * r or systemTime() - (ondas[p:getId()] or 0) < 1000 then
		return
	end
	ondas[p:getId()] = systemTime()
	local pid, tid = p:getId(), t:getId()
	addEvent(function()
		local a, b = Player(pid), Creature(tid)
		if a and b and b:getHealth() > 0 then
			local v = 4 + a:getLevel() / 3
			sonido(a, b, v, v * 1.3, Bardo.EF.onda)
		end
	end, 0)
end

-- Lo que recibe un jugador amparado por la Balada de Valor.
local defensa = CreatureEvent("BardoDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	local a = amparos[creature:getId()]
	if a and ptipo ~= COMBAT_HEALING then
		if systemTime() > a.hasta then
			amparos[creature:getId()] = nil
		else
			primary, secondary = math.floor(primary * a.f), math.floor(secondary * a.f)
		end
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

-- Kit inicial (como send_first_items.lua de Canary, que no conoce la vocación 12): cuero de nivel 1, la flauta en la
-- mano y el tambor y la lira de nivel 1 en la mochila para probar las tres familias.
local KIT = { { 3361, 1 }, { 3355, 1 }, { 3559, 1 }, { 3552, 1 }, { 60113, 1 } } -- armadura, gorro, pantalones, botas de cuero; flauta
local MOCHILA = { { 3003, 1 }, { 7876, 5 }, { 3600, 5 }, { 268, 3 }, { 60100, 1 }, { 60126, 1 } } -- cuerda, vida, pan, maná, tambor, lira
EquipoFuentes = EquipoFuentes or {}
table.insert(EquipoFuentes, { "Kit inicial", { 60100, 60113, 60126 } })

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

local entrar = CreatureEvent("BardoLogin")
function entrar.onLogin(player)
	if esBardo(player) and player:getLastLoginSaved() == 0 then
		darKit(player)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Eres Bardo: tus hechizos son canciones. Mant\233n Ctrl y marca las flechas; J abre tu libro de canciones.")
	end
	player:registerEvent("BardoDefensa")
	if esBardo(player) then
		player:registerEvent("BardoOpcode")
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				Bardo.libro(p)
			end
		end, 1500, player:getId())
	end
	return true
end
entrar:register()

local salir = CreatureEvent("BardoLogout")
function salir.onLogout(player)
	marcando[player:getId()] = nil
	perfectos[player:getId()] = nil
	amparos[player:getId()] = nil
	canon[player:getId()] = nil
	return true
end
salir:register()

-- El libro cambia al aprender (maestro, talentos): lo vuelve a mandar quien enseña (maestro.lua, ramas_nuevas.lua) y,
-- por si acaso, cada vez que sube de nivel.
local subir = CreatureEvent("BardoAvance")
function subir.onAdvance(player, skill, antes, despues)
	if skill == SKILL_LEVEL and esBardo(player) then
		Bardo.libro(player)
	end
	return true
end
subir:register()
local entrarAvance = CreatureEvent("BardoAvanceLogin")
function entrarAvance.onLogin(player)
	if esBardo(player) then
		player:registerEvent("BardoAvance")
	end
	return true
end
entrarAvance:register()

-- Golpe normal con notas (27-oct): cada golpe del Bardo deja una nota de color sobre el enemigo; con flauta o lira
-- (varitas sin shootType en items.xml) la nota además vuela hasta él. Solo visual: el daño lo pone el motor.
local NOTAS_GOLPE = { NOTA.U, NOTA.R, NOTA.D, NOTA.L, CONST_ME_SOUND_WHITE }
local golpeNotas = EventCallback("BardoGolpeNotas")
function golpeNotas.creatureOnCombat(caster, target, damage)
	if not (caster and target and damage) or damage.origin ~= ORIGIN_MELEE or not esBardo(caster) then
		return
	end
	local arma = caster:getSlotItem(CONST_SLOT_LEFT) or caster:getSlotItem(CONST_SLOT_RIGHT)
	local fam = arma and Bardo.FAMILIA_ID[arma:getId()]
	if not fam then
		return
	end
	local b = target:getPosition()
	if fam ~= "guerra" then
		caster:getPosition():sendDistanceEffect(b, fam == "himno" and Bardo.MIS.dorada or Bardo.MIS.nota)
	end
	b:sendMagicEffect(NOTAS_GOLPE[math.random(#NOTAS_GOLPE)])
end
golpeNotas:register()
