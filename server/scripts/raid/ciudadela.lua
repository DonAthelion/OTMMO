-- LA CIUDADELA DEL FARO MUERTO: raid final de la expansión (20 jugadores, nivel 100, 12 jefes en 4 alas). Diseño: vault
-- OT-MMO/raids/ciudadela.md. Cada ala es su propia plantilla de 64 × 64 (server/world/instancias/ciudadela_<ala>.otbm,
-- tools/map-editor/scripts/construir_ciudadela_alas.mts, que escribe los puntos en raid/ciudadela_<ala>_plano.lua) y se
-- pasa a la siguiente por un portal. Enemigos: raid/ciudadela_monstruos.lua. Lo común de raid (progreso de la semana,
-- emblemas, opcode 127): raid/raid.lua. La copia la administra dungeon.lua y los trozos de encuentro, dungeon_kit.lua.
--
-- ⚠ Doble interruptor: solo existe si Raid.ACTIVA (raid/raid.lua) Y Ciudadela.ACTIVA (aquí). Los dos APAGADOS hasta que
-- el usuario lo apruebe. El Canary aislado de pruebas enciende los dos en SU copia de los scripts.
--
-- Hecho: Ala 1 · LA ESCOLLERA (jefes 1-3 del progreso de la semana). Las alas 2-4 tienen plantilla, sin script todavía:
-- el portal del final de la Escollera devuelve al Umbral hasta que exista el Claustro.
--   z7  muelle: P1 → P2 → J1 CONTRAMAESTRE HOLLÍN en la Cubierta. Cuatro cañones en las esquinas: cada 16 s disparan
--       una franja de 3 casillas de ancho a lo largo de la fila de dos jugadores (zona roja 2,5 s). Barriles en cubierta:
--       empujar uno junto a la boca de un cañón lo TAPA; en la siguiente andanada todo cañón tapado revienta y le da al
--       Contramaestre 8 s con +50 % de daño recibido. Garfio cada 14 s: arrastra 3 casillas hacia él al más alejado que no tanquea.
--   z6  rompeolas: P3 → J2 LA MAREA GRIS (no se mueve). Cada 40 s, marea alta 10 s: quien no esté en una de las tres
--       plataformas recibe ceniza cada 2 s; una plataforma que se queda vacía en marea alta se hunde para el resto del
--       combate. Elementales de ceniza cada 30 s: si llegan a una plataforma, estallan sobre quien esté encima.
--   z5  la punta: P4 → J3 EL ANCLA ROTA. Cuatro cadenas en los postes: cada 45 s se tensan 6 s; si las cuatro reciben un
--       golpe en esa ventana (un subgrupo por cadena), el Ancla cae de rodillas 8 s (+50 % de daño); si no, Golpe de Ancla
--       a toda la arena. Pisotón al tanque cada 10 s: cada pila +15 % de daño recibido 20 s (cambio de tanque a 3).
-- Rabia: J1 8 min, J2 9 min (marea permanente), J3 9 min.
-- Botín (provisional): el de índice 120 del Primer Farero hasta que exista el equipo de 130; 4 piezas por jefe (5 el final
-- de ala), 1 gema por jefe (raid), emblemas del Umbral.

Ciudadela = Ciudadela or {}
local E = Ciudadela

E.ACTIVA = false -- ⚠ APAGADA hasta que el usuario lo apruebe

local RAID = "raid_ciudadela"
local ESCOLLERA = "ciudadela_escollera"
local NOMBRE = "La Ciudadela del Faro Muerto"
local CFG = {
	PORTAL = Position(2226, 472, 6), -- junto al Faro del Umbral (umbral/plano.lua: portal_camara 2230, 472, 6); se comprueba al arrancar
	AID_PORTAL = 45480, AID_SALIDA = 45481, AID_FIN_ALA = 45482,
	ITEM_PORTAL = 1949, CANON = 9132, BARRIL = 2519,
	RADIO_GRUPO = 6, JUGADORES = { 16, 20 }, NIVEL = 100,
	DURACION = 4 * 3600 * 1000, VACIA_MAX = 15 * 60 * 1000, ESPERA_FIN = 120 * 1000, REINICIO_MS = 4000, RES_POR_COMBATE = 3,
	CALAFATE = { nombre = "Calafateo", cada = 15000, ms = 3000, pct = 18, frase = "*tapa las heridas con brea*", grito = "\161Que no entre agua!" },
	EMBESTIDA = { cada = 13000, ms = 1500, largo = 3, pct = { 15, 21 }, frase = "*baja la cabeza*" },
	-- J1
	CANON_CADA = 16000, CANON_MS = 2500, CANON_PCT = { 35, 40 }, TAPON_MS = 30000, BARRIL_VUELVE = 20000, REVIENTA_MS = 8000, VULN = 1.5,
	GARFIO_CADA = 14000, GARFIO_PCT = { 10, 12 }, RABIA_J1 = 8 * 60000,
	-- J2
	MAREA_CADA = 40000, MAREA_AVISO = 4000, MAREA_DURA = 10000, MAREA_PULSO = 2000, MAREA_PCT = { 12, 14 },
	ELEM_CADA = 30000, ELEM_N = 4, ELEM_PCT = { 20, 24 }, RABIA_J2 = 9 * 60000,
	-- J3
	TIRON_CADA = 45000, TIRON_MS = 6000, RODILLAS_MS = 8000, ANCLA_PCT = { 25, 30 }, PISOTON_CADA = 10000, PISOTON_PCT = { 28, 32 },
	PILA_EXTRA = 0.15, PILA_DURA = 20000, PILA_CAMBIO = 3, RABIA_J3 = 9 * 60000,
}
E.CFG = CFG
local LOOK = { contramaestre = 151, marea = 246, ancla = 55 }

local function PL()
	return CiudadelaEscolleraPlano -- raid/ciudadela_escollera_plano.lua (generado)
end

local function ahora()
	return systemTime()
end

local function aviso(p, texto)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end

local function log(fmt, ...)
	logger.info("[Ciudadela] " .. fmt, ...)
end

local function activa()
	return Raid and Raid.ACTIVA and E.ACTIVA
end

local porJefe = {} -- [id de criatura] = inst
E.porJefe = porJefe
-- Multiplicador de daño de los jefes (tamaño, rabia, pilas) y daño extra que reciben (vulnerable hasta t)
E.mult, E.pilas, E.vuln = E.mult or {}, E.pilas or {}, E.vuln or {}
local sinMult = false

local function golpe(origen, p, pct, tipo, efecto)
	sinMult = true
	local ok, r = pcall(Combate.golpe, origen, p, pct, tipo, efecto or CONST_ME_NONE, {})
	sinMult = false
	return ok and r
end

local danioJefe = EventCallback("CiudadelaDanioJefe")
function danioJefe.creatureOnCombat(caster, target, damage)
	if sinMult or not (caster and target and damage) or not caster:isMonster() then
		return
	end
	local f = E.mult[caster:getId()]
	if not f then
		return
	end
	local pila = E.pilas[caster:getId()]
	local e = pila and target:isPlayer() and pila[target:getGuid()]
	if e and ahora() < e.fin then
		f = f * (1 + CFG.PILA_EXTRA * e.n)
	end
	if f == 1 then
		return
	end
	for _, d in ipairs({ damage.primary, damage.secondary }) do
		if d and d.type ~= COMBAT_HEALING and tonumber(d.value) and d.value < 0 then
			d.value = math.floor(d.value * f + 0.5)
		end
	end
end
danioJefe:register()

local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() ~= nil and not t:hasFlag(TILESTATE_BLOCKSOLID)
end

local function barajar(l)
	for i = #l, 2, -1 do
		local j = math.random(i)
		l[i], l[j] = l[j], l[i]
	end
	return l
end

local function noTanques(lista)
	local l = {}
	for _, p in ipairs(lista) do
		if Combate.rol(p) ~= "tanque" then
			l[#l + 1] = p
		end
	end
	return #l > 0 and l or lista
end

local function enArena(inst, clave)
	return inst:en(PL().arenas[clave])
end

local EMPUJE = { cubierta = { 0, 1 }, relevo7 = { -1, 0 }, marea = { 1, 0 }, relevo6 = { 0, -1 }, ancla = { 0, 1 }, salida = { -1, 0 } }
local function barrera(inst, nombre, si)
	inst:barrera(nombre, PL().barreras[nombre], si, EMPUJE[nombre])
end

local function rel(r)
	return { x = r.x, y = r.y, z = r.z }
end

local function jefeMuertoPlano(inst, clave)
	if Dungeon.jefeMuerto then
		pcall(Dungeon.jefeMuerto, inst, clave)
	end
end

-- luces de un piso: las antorchas apagadas de los grupos cuyas casillas están en ese z
local function encenderPiso(inst, z)
	for _, l in pairs(PL().luces) do
		if l[1] and l[1].z == z then
			inst:encender(l)
		end
	end
end

-- Subgrupos de 5 por orden de entrada (4 con 20; el marco de banda los enseña)
local function subgrupo(inst, p)
	return inst.datos.sub and inst.datos.sub[p:getGuid()] or 1
end

-- plan de raids §2: vida × (N/20)^0,85 con menos de 20; el daño al tanque no cambia
local function escalarJefe(inst, m)
	local n = math.max(1, inst.tamano or 20)
	if n < 20 then
		local max = math.max(1, math.floor(m:getMaxHealth() * (n / 20) ^ 0.85))
		m:setMaxHealth(max)
		m:addHealth(max - m:getHealth())
	end
	E.mult[m:getId()] = 1
end

local function crearJefe(inst, nombre, r)
	local m = inst:crear(nombre, r)
	if not m then
		return nil
	end
	escalarJefe(inst, m)
	porJefe[m:getId()] = inst
	return m
end

-- ── Botín y progreso ────────────────────────────────────────────────────────────────────────────────────────────
local function recompensar(inst, n, nombreJefe, piezas)
	inst.raidId = inst.raidId or Raid.crearId(RAID)
	if inst.raidId then
		Raid.marcarJefe(inst.raidId, n)
	end
	local dentro, vivos = inst:dentro(), inst:vivos()
	for _, p in ipairs(dentro) do
		if inst.raidId then
			Raid.ligar(p, inst.raidId)
		end
		Raid.darEmblemas(p, Raid.EMBLEMAS.jefe)
		DungeonKit.entregar(p, 3031, math.random(200, 350), inst, nombreJefe)
		p:save()
	end
	if #vivos > 0 and Farero and Farero.POOL then -- ponytail: equipo de 120 hasta que exista el de 130 (generar-items.py)
		BotinDados.repartir({ jefe = nombreJefe, inst = inst.id, origen = ("Botín de raid de %s"):format(nombreJefe),
			jugadores = vivos, pool = Farero.POOL, piezas = piezas, gema = "raid" })
	end
	for _, p in ipairs(dentro) do
		Raid.ventana(p, RAID, nil, true)
	end
end

-- ── Estado común de un jefe ─────────────────────────────────────────────────────────────────────────────────────
local function nuevoJefe(inst, clave, m, sitio, extra)
	local j = { id = m and m:getId(), estado = "ESPERA", sitio = sitio, arena = PL().arenas[clave], adds = {}, clave = clave }
	for k, v in pairs(extra or {}) do
		j[k] = v
	end
	inst.datos.jefes[clave] = j
	return j
end

local function limpiarAvisos(inst, j)
	DungeonKit.limpiarMarcas(inst)
	Avisos.limpiarEncuentro(inst:encuentro())
	for _, id in ipairs(j and j.avisos or {}) do
		Avisos.cancelar(id)
	end
	if j then
		j.avisos = {}
	end
end

local function rabia(inst, j, ms, criatura)
	if not (j.inicio and ahora() - j.inicio > ms and criatura) then
		return false
	end
	if not j.rabia then
		j.rabia = true
		criatura:say("\161Basta!", TALKTYPE_MONSTER_YELL)
		inst:avisar("Rabia: el jefe ya no espera. Cada golpe arrasa.")
		E.mult[criatura:getId()] = (E.mult[criatura:getId()] or 1) * 3
	end
	if ahora() >= (j.rabiaGolpe or 0) then
		j.rabiaGolpe = ahora() + 3000
		for _, p in ipairs(enArena(inst, j.clave)) do
			golpe(criatura, p, { 30, 35 }, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
		end
	end
	return true
end

local function vulnerable(cid, ms)
	E.vuln[cid] = ahora() + ms
end

-- ══ J1 · CONTRAMAESTRE HOLLÍN ══════════════════════════════════════════════════════════════════════════════════════
local function ponerBarril(inst, r)
	local p = inst:pos(r)
	local t = Tile(p)
	if t and not t:getItemById(CFG.BARRIL) and not t:getTopCreature() then
		Game.createItem(CFG.BARRIL, 1, p)
	end
end

local function iniciarContramaestre(inst, j)
	barrera(inst, "cubierta", true)
	j.proxCanon, j.proxGarfio, j.tapado = ahora() + 8000, ahora() + 12000, {}
	j.avisos = {
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Andanada", tipo = "MUEVETE", ms = 8000, jugadores = inst:vivos() }),
	}
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "Empujen barriles a la boca de los cañones: si dispara tapado, le revienta al Contramaestre", ms = 7000, jugadores = inst:vivos() })
	inst:avisar("La pasarela se cierra a sus espaldas.")
end

local function reiniciarContramaestre(inst, j)
	limpiarAvisos(inst, j)
	j.tapado = {}
	for _, r in ipairs(PL().mecanicas.barriles) do
		ponerBarril(inst, r)
	end
	barrera(inst, "cubierta", false)
	inst:avisar("El Contramaestre vuelve a su puente. La pasarela se abre.", true)
end

-- franja de 3 de alto a lo largo de la fila y, desde el lado del cañón
local function franja(inst, y, z)
	local a = PL().arenas.contramaestre
	local l = {}
	for dy = -1, 1 do
		for x = a.x0, a.x1 do
			local p = inst:pos({ x = x, y = y + dy, z = z })
			if pisable(p) then
				l[#l + 1] = p
			end
		end
	end
	return l
end

local function tickContramaestre(inst)
	local K = DungeonKit
	local j, c = K.jefe(inst, "contramaestre")
	if j.estado ~= "COMBATE" then
		K.presentar(inst, "contramaestre", "Contramaestre Hollín", LOOK.contramaestre, "\194\191Subir a mi cubierta? El Cónclave paga bien por cada uno de ustedes.")
		return
	end
	if K.vigilarArena(inst, "contramaestre", CFG.REINICIO_MS, reiniciarContramaestre) or not c then
		return
	end
	rabia(inst, j, CFG.RABIA_J1, c)
	local vivos = enArena(inst, "contramaestre")
	local canones = PL().mecanicas.canones
	-- barriles junto a la boca de un cañón: lo tapan (el barril se gasta y vuelve a su sitio a los 20 s)
	for k, r in ipairs(canones) do
		local cp = inst:pos(r)
		if j.tapado[k] and ahora() >= j.tapado[k] then
			j.tapado[k] = nil
		end
		if not j.tapado[k] then
			for dy = -1, 1 do
				for dx = -1, 1 do
					local t = Tile(Position(cp.x + dx, cp.y + dy, cp.z))
					local b = t and t:getItemById(CFG.BARRIL)
					if b and not j.tapado[k] then
						b:remove()
						j.tapado[k] = ahora() + CFG.TAPON_MS
						cp:sendMagicEffect(CONST_ME_BLOCKHIT)
						Avisos.secundario({ encuentro = inst:encuentro(), texto = "Cañón tapado: si dispara, revienta", ms = 3000, jugadores = vivos })
						addEvent(function()
							if inst.datos.jefes and inst.datos.jefes.contramaestre and not inst.hecho.contramaestre then
								for _, rb in ipairs(PL().mecanicas.barriles) do
									ponerBarril(inst, rb)
								end
							end
						end, CFG.BARRIL_VUELVE)
						break
					end
				end
				if j.tapado[k] then break end
			end
		end
	end
	-- Andanada: todo cañón tapado revienta (8 s de +50 % al Contramaestre); los libres disparan a la fila de dos jugadores
	if ahora() >= j.proxCanon and #vivos > 0 then
		j.proxCanon = ahora() + CFG.CANON_CADA
		local cid = c:getId()
		local libres = {}
		for k, r in ipairs(canones) do
			local cp = inst:pos(r)
			if j.tapado[k] then
				j.tapado[k] = nil
				cp:sendMagicEffect(CONST_ME_EXPLOSIONHIT)
				c:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
				vulnerable(cid, CFG.REVIENTA_MS)
				c:addHealth(-math.floor(c:getMaxHealth() * 0.03))
				c:say("\161Mi ca\241\243n!", TALKTYPE_MONSTER_YELL)
				Avisos.secundario({ encuentro = inst:encuentro(), texto = "¡Un cañón tapado revienta! El Contramaestre recibe +50 % de daño 8 s", ms = 4000, jugadores = vivos })
			else
				libres[#libres + 1] = k
			end
		end
		local blancos = barajar(noTanques(vivos))
		for i = 1, math.min(2, #blancos, #libres) do
			local q = blancos[i]:getPosition()
			local mejor, md = libres[1], math.huge
			for _, k in ipairs(libres) do
				local d = math.abs(inst:pos(canones[k]).y - q.y)
				if d < md then mejor, md = k, d end
			end
			inst:pos(canones[mejor]):sendMagicEffect(CONST_ME_FIREAREA)
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Andanada", ms = CFG.CANON_MS, jugadores = vivos, lanza = cid })
			DungeonKit.marcar(inst, franja(inst, q.y - inst:pos({ x = 0, y = 0, z = q.z }).y, q.z), CFG.CANON_MS, function(v)
				golpe(Creature(cid) or v, v, CFG.CANON_PCT, COMBAT_FIREDAMAGE, CONST_ME_EXPLOSIONHIT)
			end, CONST_ME_EXPLOSIONAREA)
		end
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Andanada", tipo = "MUEVETE", ms = CFG.CANON_CADA, jugadores = vivos })
	end
	-- Garfio: el más alejado que no tanquea, 3 casillas hacia el Contramaestre
	if ahora() >= j.proxGarfio and #vivos > 0 then
		j.proxGarfio = ahora() + CFG.GARFIO_CADA
		local o, lejos, ld = c:getPosition(), nil, -1
		for _, p in ipairs(noTanques(vivos)) do
			local d = p:getPosition():getDistance(o)
			if d > ld then lejos, ld = p, d end
		end
		if lejos and ld > 2 then
			local q = lejos:getPosition()
			local paso = { x = (o.x > q.x and 1) or (o.x < q.x and -1) or 0, y = (o.y > q.y and 1) or (o.y < q.y and -1) or 0 }
			local destino = q
			for _ = 1, 3 do
				local n = Position(destino.x + paso.x, destino.y + paso.y, destino.z)
				if not pisable(n) or (Tile(n) and Tile(n):getTopCreature()) then break end
				destino = n
			end
			q:sendDistanceEffect(o, CONST_ANI_WHIRLWINDSWORD)
			c:say("\161Al garfio!", TALKTYPE_MONSTER_YELL)
			lejos:teleportTo(destino, true)
			golpe(c, lejos, CFG.GARFIO_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD)
		end
	end
	DungeonKit.procesarMarcas(inst)
end

local function contramaestreMuere(inst)
	local j = inst.datos.jefes.contramaestre
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	inst.hecho.contramaestre = true
	barrera(inst, "cubierta", false)
	barrera(inst, "relevo7", false)
	inst:hoguera("relevo7")
	jefeMuertoPlano(inst, "contramaestre")
	inst:avisar("El Contramaestre Hollín cae sobre su propia cubierta. El relevo y la rampa al rompeolas se abren al este.")
	recompensar(inst, 1, "Contramaestre Hollín", 4)
	inst:objetivos()
end

-- ══ J2 · LA MAREA GRIS ═════════════════════════════════════════════════════════════════════════════════════════════
local function enPlataforma(inst, p, k)
	local c = inst:pos(PL().mecanicas.plataformas[k])
	local q = p:getPosition()
	return q.z == c.z and math.abs(q.x - c.x) <= 2 and math.abs(q.y - c.y) <= 2
end

local function iniciarMarea(inst, j)
	barrera(inst, "marea", true)
	j.proxMarea, j.proxElem, j.hundidas, j.elementales = ahora() + 10000, ahora() + 15000, {}, {}
	j.avisos = { Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Marea alta", tipo = "AGRUPENSE", ms = 10000, jugadores = inst:vivos() }) }
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "En marea alta, a las plataformas: un subgrupo en cada una. La que quede vacía se hunde", ms = 7000, jugadores = inst:vivos() })
	inst:avisar("La boca de la Marea se cierra. La ceniza empieza a subir.")
end

local function reiniciarMarea(inst, j)
	limpiarAvisos(inst, j)
	DungeonKit.quitar(inst, j.elementales or {})
	j.elementales, j.hundidas, j.alta, j.subeEn = {}, {}, nil, nil
	barrera(inst, "marea", false)
	inst:avisar("La ceniza baja. La boca de la Marea se abre.", true)
end

local function tickMarea(inst)
	local K = DungeonKit
	local j, c = K.jefe(inst, "marea")
	if j.estado ~= "COMBATE" then
		K.presentar(inst, "marea", "La Marea Gris", LOOK.marea, "*la ceniza susurra nombres que nadie recuerda*")
		return
	end
	if K.vigilarArena(inst, "marea", CFG.REINICIO_MS, reiniciarMarea) or not c then
		return
	end
	local vivos = enArena(inst, "marea")
	local permanente = rabia(inst, j, CFG.RABIA_J2, c)
	local plats = PL().mecanicas.plataformas
	-- aviso y subida
	if not j.subeEn and not j.alta and ahora() >= j.proxMarea then
		j.subeEn = ahora() + CFG.MAREA_AVISO
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "AGRUPENSE", habilidad = "Marea alta", ms = CFG.MAREA_AVISO, jugadores = vivos, lanza = c:getId() })
	end
	if j.subeEn and ahora() >= j.subeEn then
		j.subeEn, j.alta, j.pulso, j.primerPulso = nil, ahora() + CFG.MAREA_DURA, 0, true
		j.proxMarea = ahora() + CFG.MAREA_CADA
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Marea alta", tipo = "AGRUPENSE", ms = CFG.MAREA_CADA, jugadores = vivos })
	end
	if permanente and not j.alta then
		j.alta, j.pulso = ahora() + 600000, 0
	end
	if j.alta then
		if ahora() >= j.pulso then
			j.pulso = ahora() + CFG.MAREA_PULSO
			-- una plataforma vacía en el primer pulso se hunde para el resto del combate
			if j.primerPulso then
				j.primerPulso = nil
				for k = 1, #plats do
					if not j.hundidas[k] then
						local alguien = false
						for _, p in ipairs(vivos) do
							if enPlataforma(inst, p, k) then alguien = true break end
						end
						if not alguien then
							j.hundidas[k] = true
							for _, q in ipairs(DungeonKit.cuadro(inst:pos(plats[k]), 2)) do
								q:sendMagicEffect(CONST_ME_MORTAREA)
							end
							Avisos.secundario({ encuentro = inst:encuentro(), texto = "Una plataforma quedó vacía y se hunde en la ceniza", ms = 4000, jugadores = vivos })
						end
					end
				end
			end
			for _, p in ipairs(vivos) do
				local salvo = false
				for k = 1, #plats do
					if not j.hundidas[k] and enPlataforma(inst, p, k) then salvo = true break end
				end
				if not salvo then
					golpe(c, p, CFG.MAREA_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
				end
			end
		end
		if ahora() >= j.alta then
			j.alta = nil
		end
	end
	-- elementales que trepan a las plataformas
	if ahora() >= j.proxElem then
		j.proxElem = ahora() + CFG.ELEM_CADA
		local n = math.max(2, math.floor(CFG.ELEM_N * (inst.tamano or 20) / 20 + 0.5))
		local sitios = {}
		for _, r in ipairs(PL().adds.elementales) do
			sitios[#sitios + 1] = r
		end
		barajar(sitios)
		for i = 1, math.min(n, #sitios) do
			local m = inst:crear("Elemental de Ceniza", sitios[i], true)
			if m then
				j.elementales[#j.elementales + 1] = m:getId()
				j.adds[#j.adds + 1] = m:getId()
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Elementales de ceniza: mátenlos antes de que lleguen a una plataforma", ms = 4000, jugadores = vivos })
	end
	for i = #j.elementales, 1, -1 do
		local m = Creature(j.elementales[i])
		if not m then
			table.remove(j.elementales, i)
		else
			for k = 1, #plats do
				local cp = inst:pos(plats[k])
				local q = m:getPosition()
				if not j.hundidas[k] and math.abs(q.x - cp.x) <= 2 and math.abs(q.y - cp.y) <= 2 then
					for _, p in ipairs(vivos) do
						if enPlataforma(inst, p, k) then
							golpe(m, p, CFG.ELEM_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
						end
					end
					q:sendMagicEffect(CONST_ME_MORTAREA)
					m:remove()
					table.remove(j.elementales, i)
					break
				end
			end
		end
	end
	K.procesarMarcas(inst)
end

local function mareaMuere(inst)
	local j = inst.datos.jefes.marea
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	DungeonKit.quitar(inst, j.elementales or {})
	j.elementales = {}
	inst.hecho.marea = true
	barrera(inst, "marea", false)
	barrera(inst, "relevo6", false)
	inst:hoguera("relevo6")
	jefeMuertoPlano(inst, "marea")
	inst:avisar("La Marea Gris se deshace en polvo. El relevo y la rampa a la punta se abren al sur.")
	recompensar(inst, 2, "La Marea Gris", 4)
	inst:objetivos()
end

-- ══ J3 · EL ANCLA ROTA ═════════════════════════════════════════════════════════════════════════════════════════════
local porCadena = {} -- [id de cadena] = { inst, k }

local function crearCadenas(inst, j)
	j.cadenas = {}
	for k, r in ipairs(PL().mecanicas.postes) do
		local m = inst:crear("Cadena del Ancla", r, true)
		if m then
			j.cadenas[k] = m:getId()
			porCadena[m:getId()] = { inst = inst, k = k }
		end
	end
end

local function iniciarAncla(inst, j)
	barrera(inst, "ancla", true)
	j.proxTiron, j.proxPisoton = ahora() + 20000, ahora() + 8000
	j.avisos = { Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Las cadenas se tensan", tipo = "INTERRUMPE", ms = 20000, jugadores = inst:vivos() }) }
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "Cuando se tensen las cadenas, un subgrupo golpea cada cadena: las cuatro a la vez", ms = 7000, jugadores = inst:vivos() })
	inst:avisar("La subida al Ancla se cierra.")
end

local function reiniciarAncla(inst, j)
	limpiarAvisos(inst, j)
	j.ventana, j.golpeadas = nil, nil
	E.pilas[j.id or 0] = nil
	barrera(inst, "ancla", false)
	inst:avisar("El Ancla vuelve a su sitio. La subida se abre.", true)
end

local function tickAncla(inst)
	local K = DungeonKit
	local j, c = K.jefe(inst, "ancla")
	if j.estado ~= "COMBATE" then
		K.presentar(inst, "ancla", "El Ancla Rota", LOOK.ancla, "*tira de sus cuatro cadenas; los postes crujen*")
		return
	end
	if K.vigilarArena(inst, "ancla", CFG.REINICIO_MS, reiniciarAncla) or not c then
		return
	end
	rabia(inst, j, CFG.RABIA_J3, c)
	local vivos = enArena(inst, "ancla")
	if not j.ventana and ahora() >= j.proxTiron then
		j.proxTiron = ahora() + CFG.TIRON_CADA
		j.ventana, j.golpeadas = ahora() + CFG.TIRON_MS, {}
		c:say("*tensa las cadenas*", TALKTYPE_MONSTER_YELL)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "¡Las cadenas se tensan! Golpeen las cuatro", ms = CFG.TIRON_MS, jugadores = vivos, lanza = c:getId() })
		for _, id in ipairs(j.cadenas or {}) do
			local m = Creature(id)
			if m then m:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED) end
		end
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Las cadenas se tensan", tipo = "INTERRUMPE", ms = CFG.TIRON_CADA, jugadores = vivos })
	end
	if j.ventana and ahora() >= j.ventana then
		local n = 0
		for k = 1, #(j.cadenas or {}) do
			if j.golpeadas[k] then n = n + 1 end
		end
		j.ventana = nil
		if n >= #(j.cadenas or {}) and n > 0 then
			vulnerable(c:getId(), CFG.RODILLAS_MS)
			c:say("*cae de rodillas*", TALKTYPE_MONSTER_YELL)
			c:getPosition():sendMagicEffect(CONST_ME_GROUNDSHAKER)
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "¡El Ancla cae de rodillas! +50 % de daño 8 s", ms = 4000, jugadores = vivos })
		else
			c:say("*arranca las cadenas y golpea*", TALKTYPE_MONSTER_YELL)
			for _, p in ipairs(vivos) do
				golpe(c, p, CFG.ANCLA_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
			end
			Avisos.secundario({ encuentro = inst:encuentro(), texto = ("Golpe de Ancla: solo %d de 4 cadenas"):format(n), ms = 4000, jugadores = vivos })
		end
	end
	-- Pisotón al tanque: pilas de +15 % de daño recibido (20 s); a 3, cambio de tanque
	local t = c:getTarget()
	if t and t:isPlayer() and ahora() >= j.proxPisoton then
		j.proxPisoton = ahora() + CFG.PISOTON_CADA
		golpe(c, t, CFG.PISOTON_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
		local pl = E.pilas[c:getId()] or {}
		E.pilas[c:getId()] = pl
		local e = pl[t:getGuid()]
		if not e or ahora() >= e.fin then e = { n = 0 } end
		e.n, e.fin = e.n + 1, ahora() + CFG.PILA_DURA
		pl[t:getGuid()] = e
		if e.n >= CFG.PILA_CAMBIO then
			Avisos.secundario({ encuentro = inst:encuentro(), texto = ("%s tiene %d pilas de Aplastado: ¡cambio de tanque!"):format(t:getName(), e.n), ms = 4000, jugadores = vivos })
		end
	end
	K.procesarMarcas(inst)
end

local function anclaMuere(inst)
	local j = inst.datos.jefes.ancla
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	for _, id in ipairs(j.cadenas or {}) do
		porCadena[id] = nil
		local m = Creature(id)
		if m then m:remove() end
	end
	inst.hecho.ancla = true
	barrera(inst, "ancla", false)
	barrera(inst, "salida", false)
	inst:hoguera("salida")
	jefeMuertoPlano(inst, "ancla")
	-- portal al final del ala (el Claustro todavía no existe: devuelve al Umbral)
	local pp = inst:pos(PL().P.portal)
	local t = Tile(pp)
	if t and not t:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, pp)
		if it then it:setActionId(CFG.AID_FIN_ALA) end
	end
	inst:avisar("El Ancla Rota se hunde con sus cadenas. Al este, un portal lleva hacia el Claustro de Ceniza.")
	recompensar(inst, 3, "El Ancla Rota", 5)
	inst:objetivos()
end

-- ── Eventos de los jefes ────────────────────────────────────────────────────────────────────────────────────────
local INICIO = { contramaestre = iniciarContramaestre, marea = iniciarMarea, ancla = iniciarAncla }

local jefeDanio = CreatureEvent("CiudadelaJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local jugador = attacker and (attacker:isPlayer() and attacker or (attacker:getMaster() and attacker:getMaster():isPlayer() and attacker:getMaster()))
	if not jugador then
		for _, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() and j.estado == "ESPERA" then
				return 0, primaryType, 0, secondaryType
			end
		end
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			DungeonKit.empezar(inst, clave, INICIO[clave])
		end
	end
	if (E.vuln[creature:getId()] or 0) > ahora() then
		primaryDamage, secondaryDamage = math.floor(primaryDamage * CFG.VULN), math.floor(secondaryDamage * CFG.VULN)
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("CiudadelaJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	E.mult[creature:getId()], E.pilas[creature:getId()], E.vuln[creature:getId()] = nil, nil, nil
	if not inst then
		return true
	end
	local j = inst.datos.jefes
	local ok, err = true, nil
	if j.contramaestre and j.contramaestre.id == creature:getId() then
		ok, err = pcall(contramaestreMuere, inst)
	elseif j.marea and j.marea.id == creature:getId() then
		ok, err = pcall(mareaMuere, inst)
	elseif j.ancla and j.ancla.id == creature:getId() then
		ok, err = pcall(anclaMuere, inst)
	end
	if not ok then
		logger.error("[Ciudadela] muerte de jefe: {}", tostring(err))
	end
	return true
end
jefeMuerte:register()

local addMuerte = CreatureEvent("CiudadelaAddMuerte")
function addMuerte.onDeath(creature)
	E.mult[creature:getId()] = nil
	return true
end
addMuerte:register()

-- Cadenas del Ancla: no mueren; un golpe durante la ventana cuenta (y no les quita vida)
local cadenaDanio = CreatureEvent("CiudadelaCadenaDanio")
function cadenaDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local d = porCadena[creature:getId()]
	if d and attacker and primaryType ~= COMBAT_HEALING then
		local j = d.inst.datos.jefes.ancla
		if j and j.ventana and ahora() < j.ventana and j.golpeadas and not j.golpeadas[d.k] then
			j.golpeadas[d.k] = true
			creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		end
	end
	return 0, primaryType, 0, secondaryType
end
cadenaDanio:register()

-- ── Secciones ───────────────────────────────────────────────────────────────────────────────────────────────────
local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "cubierta", false)
		encenderPiso(inst, 7)
		inst:avisar("El muelle queda limpio: la pasarela a la cubierta del Contramaestre se abre al norte.")
		inst:objetivos()
	end
	if h.contramaestre and not h.s2 and inst:packMuerto("P3") then
		h.s2 = true
		barrera(inst, "marea", false)
		encenderPiso(inst, 6)
		inst:avisar("El espigón queda en silencio: la boca de la Marea se abre al oeste.")
		inst:objetivos()
	end
	if h.marea and not h.s3 and inst:packMuerto("P4") then
		h.s3 = true
		barrera(inst, "ancla", false)
		encenderPiso(inst, 5)
		inst:avisar("La punta queda libre: la subida al Ancla se abre.")
		inst:objetivos()
	end
end

local function tick(inst)
	local K = DungeonKit
	revisar(inst)
	K.vigilarEspera(inst)
	K.canalizadores(inst, inst.datos.calafates, CFG.CALAFATE)
	K.embestidas(inst, inst.datos.mastines, CFG.EMBESTIDA)
	if inst.hecho.s1 and not inst.hecho.contramaestre and inst.datos.jefes.contramaestre then
		tickContramaestre(inst)
	end
	if inst.hecho.s2 and not inst.hecho.marea and inst.datos.jefes.marea then
		tickMarea(inst)
	end
	if inst.hecho.s3 and not inst.hecho.ancla and inst.datos.jefes.ancla then
		tickAncla(inst)
	end
	K.procesarMarcas(inst)
end

local SECCION = {
	{ jefe = "contramaestre", packs = { "P1", "P2" }, s = "s1", hoguera = "relevo7", barreras = { "cubierta", "relevo7" }, piso = 7 },
	{ jefe = "marea", packs = { "P3" }, s = "s2", hoguera = "relevo6", barreras = { "marea", "relevo6" }, piso = 6 },
	{ jefe = "ancla", packs = { "P4" }, s = "s3", hoguera = "salida", barreras = { "ancla", "salida" }, piso = 5 },
}

local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.jefes = {}, {}
	inst.datos.calafates, inst.datos.mastines = {}, {}
	local miembros = inst:miembrosEnLinea()
	inst.raidId = Raid.idDeGrupo(RAID, miembros)
	local muertos = Raid.jefesMuertos(inst.raidId)
	inst.datos.sub = {}
	for i, p in ipairs(miembros) do
		inst.datos.sub[p:getGuid()] = math.min(4, math.floor((i - 1) / 5) + 1)
	end
	for nombre in pairs(pl.barreras) do
		barrera(inst, nombre, true)
	end
	local ultima
	for n, s in ipairs(SECCION) do
		if muertos[n] then
			inst.hecho[s.jefe], inst.hecho[s.s] = true, true
			for _, b in ipairs(s.barreras) do
				barrera(inst, b, false)
			end
			encenderPiso(inst, s.piso)
			jefeMuertoPlano(inst, s.jefe)
			ultima = s.hoguera
		else
			for _, k in ipairs(s.packs) do
				local ids = inst:pack(k, pl.packs[k])
				for _, id in ipairs(ids) do
					local c = Creature(id)
					local nm = c and c:getName()
					if nm == "Calafate del Conclave" then
						inst.datos.calafates[#inst.datos.calafates + 1] = { id = id, pack = ids }
					elseif nm == "Mastin de Brea" then
						inst.datos.mastines[#inst.datos.mastines + 1] = { id = id }
					end
				end
			end
		end
	end
	-- si el jefe anterior está muerto pero la sección siguiente no, su barrera de salida queda abierta y la de entrada
	-- al siguiente cerrada hasta limpiar los packs (revisar)
	if not muertos[1] then
		local m = crearJefe(inst, "Contramaestre Hollin", pl.P.contramaestre)
		nuevoJefe(inst, "contramaestre", m, rel(pl.P.contramaestre), { tapado = {} })
		for _, r in ipairs(pl.mecanicas.canones) do
			local t = Tile(inst:pos(r))
			if t and not t:getItemById(CFG.CANON) then Game.createItem(CFG.CANON, 1, inst:pos(r)) end
		end
		for _, r in ipairs(pl.mecanicas.barriles) do
			ponerBarril(inst, r)
		end
	end
	if not muertos[2] then
		local m = crearJefe(inst, "La Marea Gris", pl.P.marea)
		nuevoJefe(inst, "marea", m, rel(pl.P.marea), { hundidas = {}, elementales = {} })
	end
	if not muertos[3] then
		local m = crearJefe(inst, "El Ancla Rota", pl.P.ancla)
		local j = nuevoJefe(inst, "ancla", m, rel(pl.P.ancla), {})
		crearCadenas(inst, j)
	end
	local n = 0
	for _ in pairs(muertos) do
		n = n + 1
	end
	addEvent(function()
		for _, p in ipairs(inst:miembrosEnLinea()) do
			if inst.copia:contiene(p:getPosition()) then
				aviso(p, ("Subgrupo %d. Algunas mecánicas piden un subgrupo en cada sitio (plataformas, cadenas)."):format(subgrupo(inst, p)))
				if n > 0 then
					aviso(p, ("Progreso de esta semana: %d de 12 jefes muertos. Siguen muertos; vuelves a la última hoguera."):format(n))
				end
			end
		end
		if ultima then
			inst:hoguera(ultima, true)
			for _, p in ipairs(inst:miembrosEnLinea()) do
				if inst.copia:contiene(p:getPosition()) then
					p:teleportTo(inst:reaparicion())
				end
			end
		end
	end, 2500)
	log("Escollera copia {}: {} jugadores, raid ID {} ({} jefes muertos)", inst.id, #miembros, tostring(inst.raidId), n)
end

local function objetivos(inst)
	local h = inst.hecho
	return {
		{ "Limpia el muelle del Cónclave", h.s1 },
		{ "Derrota al Contramaestre Hollín", h.contramaestre },
		{ "Despeja el espigón", h.s2 },
		{ "Resiste a la Marea Gris", h.marea },
		{ "Cruza la punta del rompeolas", h.s3 },
		{ "Derrota al Ancla Rota", h.ancla },
	}
end

-- ── Entrada ─────────────────────────────────────────────────────────────────────────────────────────────────────
local FICHA = {
	nombre = NOMBRE, dificultad = "Raid", nivel = { CFG.NIVEL, CFG.NIVEL }, jugadores = CFG.JUGADORES,
	lema = "La raid final: el décimo faro del Cónclave, del rompeolas a la linterna. Raid de 20, doce jefes en cuatro alas. El progreso se guarda toda la semana.",
	radio = CFG.RADIO_GRUPO,
	enemigos = { { "Grumete del Hollin", { lookType = 96 } }, { "Arponero del Hollin", { lookType = 98 } },
		{ "Calafate del Conclave", { lookType = 152, lookHead = 114, lookBody = 114, lookLegs = 79, lookFeet = 79, lookAddons = 1 } }, { "Mastin de Brea", { lookType = 240 } } },
	jefe = { "El Faro Muerto", { lookType = LOOK.contramaestre }, "Doce jefes · cuatro alas · subgrupos" },
	encuentros = { "Contramaestre Hollín", "La Marea Gris", "El Ancla Rota" },
	botin = {},
}
E.FICHA = FICHA

function E.entrar(grupo)
	local id, porque = Raid.idDeGrupo(RAID, grupo)
	if porque then
		for _, m in ipairs(grupo) do
			aviso(m, porque)
		end
		return false
	end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Ciudadela del Faro Muerto por la Escollera. Escribe !salir para volver.")
	end
	Dungeon.entrar(ESCOLLERA, grupo)
	return true
end
FICHA.entrar = E.entrar

local function salidaMundo()
	for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 } }) do
		local p = Position(CFG.PORTAL.x + d[1], CFG.PORTAL.y + d[2], CFG.PORTAL.z)
		local t = Tile(p)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
			return p
		end
	end
end

local JEFES_VENTANA = {
	{ "Contramaestre Hollín", { "Barriles a los cañones", "Fuera de la franja de la andanada", "El garfio arrastra" } },
	{ "La Marea Gris", { "Marea alta: a las plataformas", "Un subgrupo en cada una", "Mata los elementales" } },
	{ "El Ancla Rota", { "Las cuatro cadenas a la vez", "Cambio de tanque a 3 pilas" } },
	{ "La Hermana Cenicienta", { "Ala del Claustro: próximamente" } }, { "El Tribunal de los Tres", { "Próximamente" } },
	{ "El Archivista Sin Rostro", { "Próximamente" } }, { "El Coro", { "Ala de la Torre: próximamente" } }, { "El Heraldo de Brasa", { "Próximamente" } },
	{ "La Bestia de la Torre", { "Próximamente" } }, { "El Custodio de Lentes", { "Ala de la Linterna: próximamente" } },
	{ "La Madre del Cónclave", { "Próximamente" } }, { "El Faro Muerto", { "Próximamente" } },
}

local arranque = GlobalEvent("CiudadelaArranque")
function arranque.onStartup()
	if not activa() then
		log("APAGADA (Raid.ACTIVA y Ciudadela.ACTIVA): no se registra")
		return true
	end
	if not PL() then
		logger.error("[Ciudadela] falta raid/ciudadela_escollera_plano.lua: la raid no se abre")
		return true
	end
	FICHA.portal = CFG.PORTAL
	local tile = Tile(CFG.PORTAL)
	if not (tile and tile:getGround()) or tile:hasFlag(TILESTATE_BLOCKSOLID) then
		logger.error("[Ciudadela] el portal {} no tiene suelo libre: la raid no se abre", CFG.PORTAL:toString())
		return true
	end
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	local P = PL().P
	Dungeon.definir(ESCOLLERA, {
		plantilla = "ciudadela_escollera.otbm", filas = { 21 }, cada = 2, desfase = 1,
		lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = salidaMundo(),
		duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN, resPorCombate = CFG.RES_POR_COMBATE,
		hogueras = { entrada = P.hoguera1, relevo7 = P.hoguera2, relevo6 = P.hoguera3, salida = P.hoguera4 }, hoguera = "entrada",
		ordenHogueras = { "entrada", "relevo7", "relevo6", "salida" }, salidaRel = P.salida, ordenJefes = { "contramaestre", "marea", "ancla" },
		jefes = { contramaestre = { x = P.contramaestre.x, y = P.contramaestre.y, z = 7, nombre = "Contramaestre Hollín" },
			marea = { x = P.marea.x, y = P.marea.y, z = 6, nombre = "La Marea Gris" },
			ancla = { x = P.ancla.x, y = P.ancla.y, z = 5, nombre = "El Ancla Rota" } },
		titulo = NOMBRE .. " · La Escollera", subtitulo = "Raid · 20 aventureros · nivel 100",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do
				if i == inst then
					porJefe[id] = nil
					E.mult[id], E.pilas[id], E.vuln[id] = nil, nil, nil
				end
			end
			for id, d in pairs(porCadena) do
				if d.inst == inst then porCadena[id] = nil end
			end
		end,
	})
	if DungeonAdmin and DungeonAdmin.registrar then
		DungeonAdmin.registrar(ESCOLLERA, NOMBRE .. " · La Escollera")
	end
	Raid.registrar(RAID, {
		nombre = NOMBRE, portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO, meta = "Raid · 20 aventureros (mínimo 16) · nivel 100 · cuatro alas",
		jefes = JEFES_VENTANA,
		pedir = function(player)
			Sala.pedir(player, FICHA)
		end,
	})
	log("registrada: portal {}, Escollera en la fila 21", CFG.PORTAL:toString())
	return true
end
arranque:register()

local portal = MoveEvent()
function portal.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and activa() and not Dungeon.volver(player, ESCOLLERA) then
		if player:getLevel() < CFG.NIVEL then
			aviso(player, ("La Ciudadela es una raid de nivel %d."):format(CFG.NIVEL))
		end
		Raid.abrir(player, RAID)
		aviso(player, "La Ciudadela del Faro Muerto: el líder del grupo pulsa «Entrar» en la ventana de la raid (o escribe !raid entrar).")
	end
	return true
end
portal:type("stepin")
portal:aid(CFG.AID_PORTAL)
portal:register()

-- Portal del final de la Escollera: hasta que exista el Claustro, devuelve al Umbral
local finAla = MoveEvent()
function finAla.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		aviso(player, "El Claustro de Ceniza aún no está abierto. El portal te devuelve al Umbral; tu progreso de la semana se guarda.")
		Dungeon.salir(player)
	end
	return true
end
finAla:type("stepin")
finAla:aid(CFG.AID_FIN_ALA)
finAla:register()

-- !ciudadela …: SOLO PRUEBAS (Canary aislado: MODO_PRUEBAS o PRUEBA_JUEGO, personajes «Qa …»)
--   !ciudadela jefe contramaestre|marea|ancla N   deja al jefe en N %
--   !ciudadela limpiar P1…P4 · ir NOMBRE · estado
local prueba = TalkAction("!ciudadela")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not player:getName():find("^Qa ") then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= ESCOLLERA then
		aviso(player, "Primero entra a la Escollera.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	local j = inst.datos.jefes[a or ""]
	if que == "jefe" and j and tonumber(b) then
		local c = Creature(j.id or 0)
		if c then
			c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth())
		end
	elseif que == "limpiar" and inst.packs[a] then
		DungeonKit.quitar(inst, inst.packs[a])
	elseif que == "ir" and PL().P[a] then
		player:teleportTo(inst:pos(PL().P[a]))
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do
			partes[#partes + 1] = k .. "=" .. tostring(v)
		end
		for k, jj in pairs(inst.datos.jefes) do
			partes[#partes + 1] = k .. ":" .. tostring(jj.estado)
		end
		table.sort(partes)
		aviso(player, ("copia %d raidId %s sub %d | %s"):format(inst.id, tostring(inst.raidId), subgrupo(inst, player), table.concat(partes, " ")))
		log("ESTADO copia {} | {}", inst.id, table.concat(partes, " "))
	else
		aviso(player, "Uso: !ciudadela jefe ancla 40 | limpiar P1 | ir ancla | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
