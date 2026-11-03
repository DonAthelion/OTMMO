-- R1 · EL PRIMER FARERO: la primera raid (10 jugadores, nivel 100, 4 jefes). Diseño: vault OT-MMO/raids/plan-raids.md §1.1 y
-- lo construido (con las decisiones del agente a revisar y las mediciones con bots) en OT-MMO/raids/r1-primer-farero.md.
-- Plantilla: server/world/instancias/raid_farero.otbm (tools/map-editor/scripts/construir_raid_farero.mts, que escribe los
-- puntos en raid/farero_plano.lua: FareroPlano). Enemigos: raid/farero_monstruos.lua. Lo común de raid (interruptor,
-- progreso de la semana, emblemas, opcode 127): raid/raid.lua. La administración de la copia es la de dungeon.lua y los
-- trozos de encuentro los de dungeon_kit.lua.
--
-- ⚠ Solo existe si Raid.ACTIVA (raid/raid.lua): APAGADA hasta que el usuario lo apruebe. Sin ella no hay portal, ni
-- instancia, ni precarga de la plantilla.
--
-- Recorrido (4 pisos, uno por jefe; bajo el Último Faro de Vigilia):
--   z8  La Escalera de la Guardia: P1 → P2 → J1 LOS GUARDIANES DE BRASA (dos objetivos): el Custodio Diestro y el Siniestro,
--       cada uno con su tanque. Una cadena de fuego los une: si están a 6 casillas o menos, pulsa sobre todos. Si uno cae y
--       el otro sigue vivo 15 s después, el superviviente se enfurece (cuentas parejas). Diestro: Tajo de Brasa (cono).
--       Siniestro: Lluvia de Ascuas (3 × 3 bajo tres jugadores).
--   z9  La Rueda de los Siete Braseros: P3 → P4 → J2 LOS SIETE BRASEROS (posiciones por casillas, sin cuerpo): empieza al
--       pisar una losa. Frío del Pozo cada 18 s: quien no esté en una losa de un brasero ENCENDIDO recibe el 40 %. Los
--       acólitos aparecen junto a los braseros y los apagan con un cántico de 7 s (INTERRUMPIR o matarlos). Cada 24 s un
--       brasero parpadea: si nadie pisa su losa en 6 s, se apaga. Los de losa de oro (4 de 7) se reavivan pisando su losa
--       3 s. Tres oleadas; la última trae al Celador de la Rueda: muerto él y sus acólitos, la Rueda se rinde.
--   z10 El Coro de Ceniza: P5 → P6 → J3 EL ACÓLITO DE CENIZA (interrumpir y cambio de tanque): Cántico de Ceniza (5 s) que
--       hay que interrumpir; Marca de Ceniza al tanque cada 5 s (más daño por marca: a las 4, cambio de tanque; a las 6,
--       Ceniza Final); Tizones que caminan hacia él: si llegan, lo curan y le dan Brasa.
--   z11 La Cámara del Primer Sacrificio: P7 → J4 EL PRIMER FARERO (3 fases). F1 100-70 %: Peso de la Luz (cambio de tanque a
--       las 3) y torres de luz, una por subgrupo, que hay que cubrir. F2 70-35 %: el faro se oscurece y el Vínculo ata a dos
--       jugadores: cada uno corre a su lado (zona verde) hasta romperlo. F3 < 35 %: defensa colectiva: los cuatro braseros
--       de las esquinas se apagan si nadie los cuida; frío constante que sube con cada brasero apagado.
-- Rabia: J1 7 min, J2 sin rabia (las oleadas mandan), J3 8 min, J4 10 min.
-- Caer: abatido (abatido.lua) con 3 resurrecciones por combate de jefe; todos abatidos = wipe. Sin límite de intentos.
-- Botín: 2 piezas por jefe (3 el Farero) a dados, equipo de índice 120 por clase (Bardo y Gunslinger incluidos), emblemas
-- del Umbral a todos los de dentro (1 por jefe, 2 el Farero), y la apariencia del Primer Farero (Sun Priest) con un 5 %
-- personal. Progreso de la semana: raid/raid.lua.

Farero = Farero or {}
local F = Farero

local CLAVE = "raid_farero"
local NOMBRE = "El Primer Farero"
local CFG = {
	PORTAL = Position(1605, 1469, 7), -- planta baja del Último Faro, esquina suroeste (Anselmo está en 1606, 1467, 7); se comprueba al arrancar
	AID_PORTAL = 45470, AID_SALIDA = 45471, -- 28-oct: antes 45401/45402, que ya eran de las Mesetas (portal de vuelta y pararrayos)
	ITEM_PORTAL = 1949, BRASERO = 2110, BRASERO_APAGADO = 2114,
	RADIO_GRUPO = 6, JUGADORES = { 8, 10 }, NIVEL = 100,
	DURACION = 3 * 3600 * 1000, VACIA_MAX = 15 * 60 * 1000, ESPERA_FIN = 120 * 1000,
	REINICIO_MS = 4000, RES_POR_COMBATE = 3,
	APARIENCIA = { 1023, 1024 }, APARIENCIA_PCT = 5,
	CAPELLAN = { nombre = "Plegaria del Capellán", cada = 15000, ms = 3000, pct = 18, frase = "*eleva el farol*", grito = "Que no se apague." },
	CORISTA = { nombre = "Canto de la Corista", cada = 17000, ms = 3000, pct = 15, frase = "*entona*", grito = "...uno paga..." },
	EMBESTIDA = { cada = 13000, ms = 1500, largo = 3, pct = { 14, 20 }, frase = "*baja la cabeza*" },
	-- J1
	CADENA = 6, CADENA_CADA = 2000, CADENA_PCT = { 7, 9 }, FURIA_MS = 15000, FURIA = 2.2, RABIA_J1 = 7 * 60000,
	TAJO_CADA = 10000, TAJO_MS = 1800, TAJO_PCT = { 30, 36 }, ASCUAS_CADA = 12000, ASCUAS_MS = 2000, ASCUAS_PCT = { 22, 28 },
	-- J2
	FRIO_CADA = 18000, FRIO_MS = 4000, FRIO_PCT = { 38, 42 }, APAGAR_MS = 7000, APAGAR_RETOMA = 5000, PARPADEO_CADA = 24000, PARPADEO_MS = 6000,
	REAVIVAR_MS = 3000, OLEADAS = { 3000, 60000, 120000 }, POR_OLEADA = 4,
	-- J3
	CANTICO_CADA = 20000, CANTICO_MS = 5000, CANTICO_PCT = { 33, 37 }, MARCA_CADA = 5000, MARCA_CAMBIO = 4, MARCA_FINAL = 6, MARCA_DURA = 15000,
	MARCA_EXTRA = 0.2, FINAL_PCT = { 65, 70 }, TIZONES_CADA = 30000, TIZONES = 4, TIZON_CURA = 6, BRASA = 0.1, RABIA_J3 = 8 * 60000,
	-- J4
	PESO_CADA = 6000, PESO_CAMBIO = 3, PESO_FINAL = 5, PESO_EXTRA = 0.25, TORRE_CADA = 40000, TORRE_MS = 6000, TORRE_PCT = { 28, 32 }, TORRE_CURA = 4,
	TORRE_CUBRE_PCT = { 12, 15 }, VINCULO_CADA = 25000, VINCULO_MS = 15000, VINCULO_PCT = { 3, 3 }, VINCULO_ROMPE = 8, LATIGO_PCT = { 10, 12 },
	APAGA11_CADA = 10000, APAGA11_MS = 6000, FRIO11_BASE = 2, FRIO11_POR = 3, RINDE_MS = 8000, RINDE_PCT = { 45, 50 }, RABIA_J4 = 10 * 60000,
	F2 = 70, F3 = 35,
}
F.CFG = CFG
local LOOK = { custodio = 1206, acolito = 665, farero = 1023 }

local function PL()
	return FareroPlano -- raid/farero_plano.lua (generado)
end

local function ahora()
	return systemTime()
end

local function aviso(p, texto)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end

local function log(fmt, ...)
	logger.info("[Farero] " .. fmt, ...)
end

local porJefe = {} -- [id de criatura] = inst
F.porJefe = porJefe

-- ── Botín: equipo de índice 120 (scripts/generar-items.py, AJUSTES_RAID; nivel para equipar 100) ────────────────────
local TELA, CUERO, PLACAS, TODAS = { 1, 2, 11 }, { 3, 12, 13 }, { 4 }, { 1, 2, 3, 4, 11, 12, 13 }
F.PIEZAS = {
	{ id = 28714, nombre = "diadema del Primer Farero", clases = TELA }, { id = 39165, nombre = "túnica del Primer Farero", clases = TELA },
	{ id = 39167, nombre = "calzas del Primer Farero", clases = TELA }, { id = 43884, nombre = "sandalias del Primer Farero", clases = TELA },
	{ id = 36670, nombre = "capucha del Primer Farero", clases = CUERO }, { id = 51263, nombre = "jubón del Primer Farero", clases = CUERO },
	{ id = 51265, nombre = "perneras del Primer Farero", clases = CUERO }, { id = 31617, nombre = "botas del Primer Farero", clases = CUERO },
	{ id = 40588, nombre = "yelmo del Primer Farero", clases = PLACAS }, { id = 28719, nombre = "coraza del Primer Farero", clases = PLACAS },
	{ id = 13999, nombre = "grebas del Primer Farero", clases = PLACAS }, { id = 39158, nombre = "escarpes del Primer Farero", clases = PLACAS },
	{ id = 36668, nombre = "varita del Primer Farero", clases = { 1, 11 } }, { id = 36669, nombre = "vara del Primer Farero", clases = { 2 } },
	{ id = 36664, nombre = "arco del Primer Farero", clases = { 3 } }, { id = 30398, nombre = "espada del Primer Farero", clases = { 4 } },
	{ id = 36656, nombre = "escudo del Primer Farero", clases = { 4 } },
	{ id = 32636, nombre = "anillo del Primer Farero", clases = TODAS }, { id = 34158, nombre = "amuleto del Primer Farero", clases = TODAS },
}
-- Bardo (12) y Gunslinger (13): cuero y accesorios de índice 120. Sus armas de 120 (instrumento y arma de fuego) necesitan
-- arte propio: hasta entonces su lista NO lleva arma (botin_dados.lua no le cambia el arco por el instrumento de 110).
F.POOL = {}
for _, voc in ipairs(TODAS) do
	F.POOL[voc] = {}
end
for _, p in ipairs(F.PIEZAS) do
	for _, voc in ipairs(p.clases) do
		table.insert(F.POOL[voc], { p.id, p.nombre })
	end
end
-- Con la raid apagada no se anuncia de dónde salen (otmmo_equipo.fuente la leen el panel y la web). Se mira al escribir
-- las fuentes (EquipoArranque), no ahora: Canary no carga los archivos en orden y raid.lua puede no estar aún.
EquipoFuentes = EquipoFuentes or {}
for _, p in ipairs(F.PIEZAS) do
	table.insert(EquipoFuentes, { "Raid: El Primer Farero (índice 120)", { p.id }, si = function() return Raid and Raid.ACTIVA end })
end
local ORO = 3031

-- ── Utilidades ──────────────────────────────────────────────────────────────────────────────────────────────────
-- Multiplicador de daño de los jefes (golpes normales; las mecánicas son % de vida y no pasan por aquí): tamaño, furia,
-- marcas y Brasa. F.mult[cid] = n; F.marcas[cid][guid del objetivo] = n de marcas.
F.mult, F.marcas = F.mult or {}, F.marcas or {}
local sinMult = false

local function golpe(origen, p, pct, tipo, efecto)
	sinMult = true
	local ok, r = pcall(Combate.golpe, origen, p, pct, tipo, efecto or CONST_ME_NONE, {})
	sinMult = false
	return ok and r
end

local danioJefe = EventCallback("FareroDanioJefe")
function danioJefe.creatureOnCombat(caster, target, damage)
	if sinMult or not (caster and target and damage) or not caster:isMonster() then
		return
	end
	local f = F.mult[caster:getId()]
	if not f then
		return
	end
	local m = F.marcas[caster:getId()]
	if m and target:isPlayer() and m[target:getGuid()] then
		f = f * (1 + (m.extra or 0) * m[target:getGuid()].n)
	end
	if f == 1 then
		return
	end
	for _, e in ipairs({ damage.primary, damage.secondary }) do
		if e and e.type ~= COMBAT_HEALING and tonumber(e.value) and e.value < 0 then
			e.value = math.floor(e.value * f + 0.5)
		end
	end
end
danioJefe:register()

local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() ~= nil and not t:hasFlag(TILESTATE_BLOCKSOLID)
end

local function cuadro(c, r)
	return DungeonKit.cuadro(c, r)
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

local function barajar(l)
	for i = #l, 2, -1 do
		local j = math.random(i)
		l[i], l[j] = l[j], l[i]
	end
	return l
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

local function enArena(inst, clave)
	return inst:en(PL().arenas[clave])
end

local function barrera(inst, nombre, si)
	local EMPUJE = { puestos = { -1, 0 }, relevo8 = { -1, 0 }, rueda = { 0, 1 }, salidaRueda = { 0, 1 }, coro = { 0, -1 }, relevo10 = { 1, 0 }, camara = { 0, 1 } }
	inst:barrera(nombre, PL().barreras[nombre], si, EMPUJE[nombre])
end

local function jefeMuertoPlano(inst, clave)
	if Dungeon.jefeMuerto then
		pcall(Dungeon.jefeMuerto, inst, clave)
	end
end

local function rel(r)
	return { x = r.x, y = r.y, z = r.z }
end

local function brasero(inst, r, encendido)
	local t = Tile(inst:pos(r))
	if not t then
		return
	end
	local it = t:getItemById(encendido and CFG.BRASERO_APAGADO or CFG.BRASERO)
	if it then
		it:transform(encendido and CFG.BRASERO or CFG.BRASERO_APAGADO)
	end
	inst:pos(r):sendMagicEffect(encendido and CONST_ME_FIREAREA or CONST_ME_POFF)
end

local function enLosa(inst, losas, p)
	local q = p:getPosition()
	for _, l in ipairs(losas) do
		local a = inst:pos(l)
		if a.x == q.x and a.y == q.y and a.z == q.z then
			return true
		end
	end
	return false
end

local function casillasDe(inst, lista)
	local l = {}
	for _, r in ipairs(lista) do
		l[#l + 1] = inst:pos(r)
	end
	return l
end

-- Subgrupo (1 o 2) de cada miembro: por orden de entrada, 5 y 5 (plan §5: «una torre por subgrupo»). Se anuncia al entrar.
local function subgrupo(inst, p)
	return inst.datos.sub and inst.datos.sub[p:getGuid()] or 1
end

local function deSubgrupo(inst, lista, n)
	local l = {}
	for _, p in ipairs(lista) do
		if subgrupo(inst, p) == n then
			l[#l + 1] = p
		end
	end
	return l
end

-- Escala del jefe al tamaño de la copia (plan §2: vida × (N/10)^0,85 para 8-9; el daño al tanque no cambia).
local function escalarJefe(inst, m)
	local n = math.max(1, inst.tamano or 10)
	if n < 10 then
		local max = math.max(1, math.floor(m:getMaxHealth() * (n / 10) ^ 0.85))
		m:setMaxHealth(max)
		m:addHealth(max - m:getHealth())
	end
	F.mult[m:getId()] = 1
end

local function crearJefe(inst, nombre, r, clave)
	local m = inst:crear(nombre, r)
	if not m then
		return nil
	end
	escalarJefe(inst, m)
	porJefe[m:getId()] = inst
	return m
end

-- ── Botín y progreso ────────────────────────────────────────────────────────────────────────────────────────────
-- Al morir un jefe: progreso de la semana (raid ID) para todos los de dentro, emblemas, oro y el reparto a dados.
local function recompensar(inst, n, nombreJefe, piezas, final)
	inst.raidId = inst.raidId or Raid.crearId(CLAVE)
	if inst.raidId then
		Raid.marcarJefe(inst.raidId, n)
	end
	local dentro, vivos = inst:dentro(), inst:vivos()
	for _, p in ipairs(dentro) do
		if inst.raidId then
			Raid.ligar(p, inst.raidId)
		end
		Raid.darEmblemas(p, final and Raid.EMBLEMAS.final or Raid.EMBLEMAS.jefe)
		DungeonKit.entregar(p, ORO, math.random(150, 300), inst, nombreJefe)
		p:save()
	end
	if #vivos > 0 then
		BotinDados.repartir({ jefe = nombreJefe, inst = inst.id, origen = ("Botín de raid de %s · índice de objeto %d"):format(nombreJefe, Raid.INDICE),
			jugadores = vivos, pool = F.POOL, piezas = piezas, gema = "raid" })
	end
	if final then
		for _, p in ipairs(vivos) do
			if Apariencias and math.random(100) <= CFG.APARIENCIA_PCT then
				local a = Apariencias.desbloquear(p, CFG.APARIENCIA[1])
				Apariencias.desbloquear(p, CFG.APARIENCIA[2])
				if a then
					inst:avisar(p:getName() .. " obtiene la apariencia del Primer Farero.", true)
				end
			end
		end
	end
	for _, p in ipairs(dentro) do
		Raid.ventana(p, CLAVE, nil, true) -- solo actualiza la ventana si la tiene abierta
	end
end

-- ── Estado común de un jefe ─────────────────────────────────────────────────────────────────────────────────────
local function nuevoJefe(inst, clave, m, sitio, extra)
	local j = { id = m and m:getId(), estado = "ESPERA", sitio = sitio, arena = PL().arenas[clave], adds = {} }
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
	if j.inicio and ahora() - j.inicio > ms then
		if not j.rabia then
			j.rabia = true
			criatura:say("\161Basta!", TALKTYPE_MONSTER_YELL)
			inst:avisar("Rabia: el jefe ya no espera. Cada golpe arrasa.")
			F.mult[criatura:getId()] = (F.mult[criatura:getId()] or 1) * 3
		end
		if ahora() >= (j.rabiaGolpe or 0) then
			j.rabiaGolpe = ahora() + 3000
			for _, p in ipairs(enArena(inst, j.clave)) do
				golpe(criatura, p, { 30, 35 }, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA)
			end
		end
	end
end

-- ══ J1 · LOS GUARDIANES DE BRASA ═══════════════════════════════════════════════════════════════════════════════════
local function custodios(inst)
	local j = inst.datos.jefes.guardianes
	return j, Creature(j.diestro or 0), Creature(j.siniestro or 0)
end

local function iniciarGuardianes(inst, j)
	barrera(inst, "puestos", true)
	j.proxTajo, j.proxAscuas, j.proxCadena = ahora() + 5000, ahora() + 8000, ahora() + 2000
	j.avisos = {
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tajo de Brasa", tipo = "MUEVETE", ms = 5000, jugadores = inst:vivos() }),
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Lluvia de Ascuas", tipo = "MUEVETE", ms = 8000, jugadores = inst:vivos() }),
	}
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "Un tanque para cada Custodio: llévenlos a su puesto, lejos uno del otro", ms = 6000, jugadores = inst:vivos() })
	inst:avisar("La reja de los puestos cae a sus espaldas.")
	local _, d, s = custodios(inst)
	for _, c in ipairs({ d, s }) do
		if c then
			c:say("\161Al puesto!", TALKTYPE_MONSTER_YELL)
		end
	end
end

local function reiniciarGuardianes(inst, j)
	for _, k in ipairs({ "diestro", "siniestro" }) do
		local c = Creature(j[k] or 0)
		if c then
			c:addHealth(c:getMaxHealth() - c:getHealth())
			c:teleportTo(inst:pos(j[k .. "Sitio"]), true)
			F.mult[c:getId()] = 1
		elseif j[k .. "Nombre"] then -- el que había caído vuelve
			local m = crearJefe(inst, j[k .. "Nombre"], j[k .. "Sitio"], "guardianes")
			if m then
				j[k] = m:getId()
			end
		end
	end
	j.id, j.unoCaido, j.furia = j.diestro, nil, nil
	limpiarAvisos(inst, j)
	barrera(inst, "puestos", false)
	inst:avisar("Los Custodios vuelven a sus puestos. La reja se abre.", true)
end

local function tickGuardianes(inst)
	local K = DungeonKit
	local j, d, s = custodios(inst)
	if j.estado ~= "COMBATE" then
		K.presentar(inst, "guardianes", "Custodio Diestro", LOOK.custodio, "Dos puestos, dos guardias. Así se sostuvo la primera noche.")
		return
	end
	-- que abatido.lua vea el combate mientras quede uno vivo
	j.id = (d and d:getId()) or (s and s:getId()) or j.id
	if K.vigilarArena(inst, "guardianes", CFG.REINICIO_MS, reiniciarGuardianes) then
		return
	end
	local vivos = enArena(inst, "guardianes")
	local principal = d or s
	rabia(inst, j, CFG.RABIA_J1, principal)
	-- la cadena de fuego
	if d and s and ahora() >= j.proxCadena then
		j.proxCadena = ahora() + CFG.CADENA_CADA
		local a, b = d:getPosition(), s:getPosition()
		a:sendDistanceEffect(b, CONST_ANI_FIRE)
		local dist = a:getDistance(b)
		if dist <= CFG.CADENA then
			for _, p in ipairs(vivos) do
				golpe(d, p, CFG.CADENA_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE)
			end
			if ahora() >= (j.avisoCadena or 0) then
				j.avisoCadena = ahora() + 6000
				Avisos.secundario({ encuentro = inst:encuentro(), texto = ("Cadena de fuego: los Custodios están a %d casillas. ¡Sepárenlos más de %d!"):format(dist, CFG.CADENA), ms = 3000, jugadores = vivos })
			end
		elseif dist <= CFG.CADENA + 3 and ahora() >= (j.avisoCadena or 0) then
			j.avisoCadena = ahora() + 8000
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "La cadena se tensa: no acerquen a los Custodios", ms = 2500, jugadores = vivos })
		end
	end
	-- cuentas parejas: el superviviente se enfurece a los 15 s
	if j.unoCaido and not j.furia and principal and ahora() - j.unoCaido >= CFG.FURIA_MS then
		j.furia = true
		F.mult[principal:getId()] = (F.mult[principal:getId()] or 1) * CFG.FURIA
		principal:say("\161Mi puesto y el suyo!", TALKTYPE_MONSTER_YELL)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Furia del superviviente: cayeron con más de 15 s de diferencia", ms = 4000, jugadores = vivos })
	end
	-- Tajo de Brasa (Diestro): cono delante, hacia su objetivo
	if d and ahora() >= j.proxTajo and d:getTarget() then
		j.proxTajo = ahora() + CFG.TAJO_CADA
		local t, o = d:getTarget(), d:getPosition()
		local q = t:getPosition()
		local dx, dy = q.x - o.x, q.y - o.y
		d:setDirection(math.abs(dx) >= math.abs(dy) and (dx >= 0 and DIRECTION_EAST or DIRECTION_WEST) or (dy >= 0 and DIRECTION_SOUTH or DIRECTION_NORTH))
		local DEL = { [DIRECTION_NORTH] = { 0, -1 }, [DIRECTION_EAST] = { 1, 0 }, [DIRECTION_SOUTH] = { 0, 1 }, [DIRECTION_WEST] = { -1, 0 } }
		local e = DEL[d:getDirection()] or { 0, 1 }
		local casillas = {}
		for dist = 1, 3 do
			for lado = -(dist - 1), dist - 1 do
				local p = Position(o.x + e[1] * dist + e[2] * lado, o.y + e[2] * dist + e[1] * lado, o.z)
				if pisable(p) then
					casillas[#casillas + 1] = p
				end
			end
		end
		local cid = d:getId()
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Tajo de Brasa", ms = CFG.TAJO_MS, jugadores = menos(vivos, t), lanza = cid })
		K.marcar(inst, casillas, CFG.TAJO_MS, function(v)
			golpe(Creature(cid) or v, v, CFG.TAJO_PCT, COMBAT_FIREDAMAGE, CONST_ME_FIREATTACK)
		end, CONST_ME_FIREATTACK)
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tajo de Brasa", tipo = "MUEVETE", ms = CFG.TAJO_CADA, jugadores = vivos })
	end
	-- Lluvia de Ascuas (Siniestro): 3 × 3 bajo tres jugadores que no tanquean
	if s and ahora() >= j.proxAscuas and s:getTarget() then
		j.proxAscuas = ahora() + CFG.ASCUAS_CADA
		local l = barajar(noTanques(vivos))
		local casillas, usadas = {}, {}
		for i = 1, math.min(3, #l) do
			for _, p in ipairs(cuadro(l[i]:getPosition(), 1)) do
				local k = p.x .. ":" .. p.y
				if not usadas[k] then
					usadas[k] = true
					casillas[#casillas + 1] = p
				end
			end
		end
		local cid = s:getId()
		s:say("\161Que llueva la brasa!", TALKTYPE_MONSTER_YELL)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Lluvia de Ascuas", ms = CFG.ASCUAS_MS, jugadores = vivos, lanza = cid })
		K.marcar(inst, casillas, CFG.ASCUAS_MS, function(v)
			golpe(Creature(cid) or v, v, CFG.ASCUAS_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE)
		end, CONST_ME_FIREAREA)
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Lluvia de Ascuas", tipo = "MUEVETE", ms = CFG.ASCUAS_CADA, jugadores = vivos })
	end
	K.procesarMarcas(inst)
end

local function custodioMuere(inst, creature)
	local j = inst.datos.jefes.guardianes
	local cual = creature:getId() == j.diestro and "diestro" or "siniestro"
	j[cual] = nil
	local otro = Creature(j[cual == "diestro" and "siniestro" or "diestro"] or 0)
	if otro and otro:getHealth() > 0 then
		j.unoCaido = ahora()
		j.id = otro:getId()
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Furia del superviviente", tipo = "AGRUPENSE", ms = CFG.FURIA_MS, jugadores = inst:vivos() })
		Avisos.secundario({ encuentro = inst:encuentro(), texto = ("Cae el Custodio %s: el otro se enfurece en 15 s"):format(cual == "diestro" and "Diestro" or "Siniestro"), ms = 4000, jugadores = inst:vivos() })
		return
	end
	-- los dos muertos
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	inst.hecho.guardianes = true
	barrera(inst, "puestos", false)
	barrera(inst, "relevo8", false)
	inst:hoguera("relevo8")
	inst:encender(PL().luces.puestos)
	jefeMuertoPlano(inst, "guardianes")
	Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "Dos puestos vacíos. Bajen, entonces. Abajo se aprende a contar braseros.", 4500)
	inst:avisar(("Los Guardianes de Brasa han caído%s. La sala del relevo y el pozo se abren al este."):format(j.furia and " (uno llegó a enfurecerse)" or ""))
	recompensar(inst, 1, "Los Guardianes de Brasa", 2)
	inst:objetivos()
end

-- ══ J2 · LOS SIETE BRASEROS ════════════════════════════════════════════════════════════════════════════════════════
local function braserosLuz(j)
	local n = 0
	for _, b in ipairs(j.braseros) do
		if b.lit then
			n = n + 1
		end
	end
	return n
end

local function luzRueda(inst, j)
	local llama = Creature(j.id or 0)
	if llama then
		llama:addHealth(math.max(1, braserosLuz(j)) - llama:getHealth())
	end
end

local function losasEncendidas(inst, j)
	local l = {}
	for _, b in ipairs(j.braseros) do
		if b.lit then
			for _, r in ipairs(b.losas) do
				l[#l + 1] = inst:pos(r)
			end
		end
	end
	return l
end

local function apagar(inst, j, b, porque)
	if not b.lit then
		return
	end
	b.lit = false
	brasero(inst, b.r, false)
	luzRueda(inst, j)
	inst:avisar(("%s: quedan %d braseros encendidos.%s"):format(porque, braserosLuz(j), b.reaviva and " Su losa de oro lo reaviva." or " Ese no vuelve a prender."))
	if braserosLuz(j) == 0 then
		j.rendida = true
	end
end

local function encenderB(inst, j, b)
	if b.lit then
		return
	end
	b.lit, b.reavivando = true, nil
	brasero(inst, b.r, true)
	luzRueda(inst, j)
	inst:avisar(("Un brasero vuelve a arder: %d encendidos."):format(braserosLuz(j)))
end

-- Acólito Apagador: aparece junto a un brasero encendido y canta 7 s; interrumpido, calla y vuelve a empezar a los 5 s;
-- si termina, apaga el brasero y pasa al siguiente.
local function colocarAcolito(inst, j, a)
	local c = Creature(a.id)
	if not c then
		return
	end
	local libres = {}
	for k, b in ipairs(j.braseros) do
		local ocupado = false
		for _, o in ipairs(j.acolitos) do
			if o ~= a and o.brasero == k and Creature(o.id) then
				ocupado = true
			end
		end
		if b.lit and not ocupado then
			libres[#libres + 1] = k
		end
	end
	if #libres == 0 then
		return
	end
	local k = libres[math.random(#libres)]
	a.brasero = k
	local b = j.braseros[k]
	local C = PL().rueda
	local bp = inst:pos(b.r)
	local cx, cy = inst:pos(C.x, C.y, C.z).x, inst:pos(C.x, C.y, C.z).y
	local vx, vy = bp.x - cx, bp.y - cy
	local l = math.max(1, math.sqrt(vx * vx + vy * vy))
	local destino
	for paso = 1, 3 do -- por fuera del brasero, hacia el borde de la Rueda
		local p = Position(math.floor(bp.x + vx / l * paso + 0.5), math.floor(bp.y + vy / l * paso + 0.5), bp.z)
		local t = Tile(p)
		if pisable(p) and t and not t:getTopCreature() then
			destino = p
			break
		end
	end
	if destino then
		c:teleportTo(destino, true)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
	end
	a.proxima = ahora() + 1500
end

local function cantarAcolito(inst, j, a)
	local c = Creature(a.id)
	local b = a.brasero and j.braseros[a.brasero]
	if not c or not b then
		return
	end
	if not b.lit then
		a.canto = nil
		Combate.quitarInterrumpible(c)
		colocarAcolito(inst, j, a)
		return
	end
	if a.canto then
		if ahora() >= a.canto.fin then
			Combate.quitarInterrumpible(c)
			Avisos.cancelar(a.canto.aviso)
			a.canto = nil
			apagar(inst, j, b, ("Un %s apaga un brasero"):format(Nombres and Nombres.ver(c:getName()) or c:getName()))
			colocarAcolito(inst, j, a)
		end
		return
	end
	if ahora() < (a.proxima or 0) then
		return
	end
	local cerca = {}
	for _, p in ipairs(inst:vivos()) do
		if p:getPosition():getDistance(c:getPosition()) <= 10 then
			cerca[#cerca + 1] = p
		end
	end
	c:say("*canta para apagar el brasero*", TALKTYPE_MONSTER_SAY)
	a.canto = { fin = ahora() + CFG.APAGAR_MS, aviso = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Cántico apagador", ms = CFG.APAGAR_MS, jugadores = cerca, lanza = c:getId() }) }
	Combate.registrarInterrumpible(c, function(fuente)
		if not a.canto then
			return false
		end
		Avisos.cancelar(a.canto.aviso)
		a.canto = nil
		a.proxima = ahora() + CFG.APAGAR_RETOMA
		c:getPosition():sendMagicEffect(CONST_ME_STUN)
		inst:avisar(("%s corta el cántico apagador."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

local function oleada(inst, j, n)
	j.oleada = n
	local puntos = barajar({ unpack(PL().adds.apagadores) })
	local cuantos = (inst.tamano or 10) >= 10 and CFG.POR_OLEADA or CFG.POR_OLEADA - 1
	if n == #CFG.OLEADAS then
		local cel = inst:crear("Celador de la Rueda", puntos[1])
		if cel then
			escalarJefe(inst, cel)
			j.celador = cel:getId()
			j.adds[#j.adds + 1] = cel:getId()
			cel:say("\161Apaguen la Rueda!", TALKTYPE_MONSTER_YELL)
			local t = DungeonKit.objetivo(inst, "tanque")
			if t then
				Amenaza.sumar(cel, t, 50)
				cel:selectTarget(t)
			end
		end
		cuantos = cuantos - 1
	end
	for i = 1, cuantos do
		local m = inst:crear("Acolito Apagador", puntos[(i % #puntos) + 1])
		if m then
			local a = { id = m:getId() }
			j.acolitos[#j.acolitos + 1] = a
			j.adds[#j.adds + 1] = m:getId()
			colocarAcolito(inst, j, a)
		end
	end
	Avisos.secundario({ encuentro = inst:encuentro(), texto = ("Oleada %d de %d: los acólitos van a por los braseros. ¡Interrumpan o mátenlos!"):format(n, #CFG.OLEADAS), ms = 4000, jugadores = inst:vivos() })
	if CFG.OLEADAS[n + 1] then
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = ("Oleada %d"):format(n + 1), ms = CFG.OLEADAS[n + 1] - CFG.OLEADAS[n], jugadores = inst:vivos() })
	end
end

local function iniciarBraseros(inst, j)
	barrera(inst, "rueda", true)
	j.proxFrio = ahora() + 12000
	j.proxParpadeo = ahora() + 20000
	j.oleada = 0
	j.avisos = { Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Frío del Pozo", tipo = "MUEVETE", ms = 12000, jugadores = inst:vivos() }) }
	Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "Siete fuegos y siete losas. Que cada uno encuentre la suya antes del frío.", 4000)
	inst:avisar("La reja de la Rueda cae. El relevo empieza: quédense en las losas de los braseros encendidos cuando llegue el frío.")
end

local function reiniciarBraseros(inst, j)
	limpiarAvisos(inst, j)
	for _, a in ipairs(j.acolitos or {}) do
		local c = Creature(a.id)
		if c then
			Combate.quitarInterrumpible(c)
			c:remove()
		end
	end
	DungeonKit.quitar(inst, j.adds)
	j.adds, j.acolitos, j.celador, j.oleada, j.rendida = {}, {}, nil, 0, nil
	for _, b in ipairs(j.braseros) do
		encenderB(inst, j, b)
		b.parpadea, b.reavivando = nil, nil
	end
	barrera(inst, "rueda", false)
	inst:avisar("La Rueda vuelve a arder entera. La reja se abre.", true)
end

local function tickBraseros(inst)
	local K = DungeonKit
	local j = inst.datos.jefes.braseros
	if j.estado == "ESPERA" then
		K.presentar(inst, "braseros", "El Primer Farero", LOOK.farero, "La Rueda. Aquí se apagaron, uno a uno, los que esperaban relevo.")
		for _, p in ipairs(enArena(inst, "braseros")) do -- empieza al pisar una losa (la luz de la Llama lo enseña)
			for _, b in ipairs(j.braseros) do
				if enLosa(inst, b.losas, p) then
					K.empezar(inst, "braseros", iniciarBraseros)
					return
				end
			end
		end
		if ahora() >= (j.brillo or 0) then -- las losas brillan para invitar a pisarlas
			j.brillo = ahora() + 3000
			for _, b in ipairs(j.braseros) do
				for _, r in ipairs(b.losas) do
					inst:pos(r):sendMagicEffect(b.reaviva and CONST_ME_MAGIC_GREEN or CONST_ME_MAGIC_BLUE)
				end
			end
		end
		return
	end
	if j.estado ~= "COMBATE" then
		return
	end
	if K.vigilarArena(inst, "braseros", CFG.REINICIO_MS, reiniciarBraseros) then
		return
	end
	local vivos = enArena(inst, "braseros")
	local t = ahora() - j.inicio
	-- oleadas
	local sig = CFG.OLEADAS[j.oleada + 1]
	if sig and t >= sig then
		oleada(inst, j, j.oleada + 1)
	end
	for _, a in ipairs(j.acolitos) do
		cantarAcolito(inst, j, a)
	end
	-- Frío del Pozo
	if ahora() >= j.proxFrio then
		j.proxFrio = ahora() + CFG.FRIO_CADA
		local seguras = losasEncendidas(inst, j)
		j.frio = { fin = ahora() + CFG.FRIO_MS, casillas = seguras }
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Frío del Pozo: a una losa encendida", ms = CFG.FRIO_MS, jugadores = vivos })
		Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.FRIO_MS, casillas = seguras, jugadores = vivos })
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Frío del Pozo", tipo = "MUEVETE", ms = CFG.FRIO_CADA, jugadores = vivos })
	end
	if j.frio and ahora() >= j.frio.fin then
		local set = {}
		for _, p in ipairs(j.frio.casillas) do
			set[p.x .. ":" .. p.y] = true
		end
		j.frio = nil
		local llama = Creature(j.id or 0)
		local tocados = 0
		for _, p in ipairs(vivos) do
			local q = p:getPosition()
			if set[q.x .. ":" .. q.y] then
				q:sendMagicEffect(CONST_ME_BLOCKHIT)
			else
				golpe(llama or p, p, CFG.FRIO_PCT, COMBAT_ICEDAMAGE, CONST_ME_ICEAREA)
				aviso(p, "El Frío del Pozo te alcanza: no estabas en una losa encendida.")
				tocados = tocados + 1
			end
		end
		if tocados > 0 then
			Avisos.secundario({ encuentro = inst:encuentro(), texto = ("El frío alcanza a %d: no había losa para todos"):format(tocados), ms = 2500, jugadores = vivos })
		end
	end
	-- parpadeo: un brasero encendido se apaga si nadie pisa su losa
	if ahora() >= j.proxParpadeo then
		j.proxParpadeo = ahora() + CFG.PARPADEO_CADA
		local enc = {}
		for _, b in ipairs(j.braseros) do
			if b.lit and not b.parpadea then
				enc[#enc + 1] = b
			end
		end
		local b = enc[#enc > 0 and math.random(#enc) or 0]
		if b then
			b.parpadea = ahora() + CFG.PARPADEO_MS
			inst:pos(b.r):sendMagicEffect(CONST_ME_POFF)
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.PARPADEO_MS, casillas = casillasDe(inst, b.losas), jugadores = noTanques(vivos) })
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "Un brasero parpadea: que alguien pise su losa (zona verde)", ms = CFG.PARPADEO_MS, jugadores = vivos })
		end
	end
	for _, b in ipairs(j.braseros) do
		local pisada = false
		for _, p in ipairs(vivos) do
			if enLosa(inst, b.losas, p) then
				pisada = true
			end
		end
		if b.parpadea and ahora() >= b.parpadea then
			b.parpadea = nil
			if pisada then
				inst:pos(b.r):sendMagicEffect(CONST_ME_FIREAREA)
			else
				apagar(inst, j, b, "Nadie cuidó un brasero que parpadeaba")
			end
		end
		-- reavivar (solo los de losa de oro): pisar su losa 3 s
		if not b.lit and b.reaviva then
			if pisada then
				b.reavivando = b.reavivando or ahora()
				if ahora() - b.reavivando >= CFG.REAVIVAR_MS then
					encenderB(inst, j, b)
				end
			else
				b.reavivando = nil
			end
		end
	end
	-- la Rueda se apaga entera: el frío se los lleva a todos
	if j.rendida then
		j.rendida = nil
		local llama = Creature(j.id or 0)
		for _, p in ipairs(vivos) do
			golpe(llama or p, p, { 100, 100 }, COMBAT_ICEDAMAGE, CONST_ME_ICEAREA)
		end
		inst:avisar("La Rueda se apaga entera. El Frío del Pozo no deja a nadie en pie.")
	end
	-- victoria: la última oleada y el Celador, muertos
	if j.oleada == #CFG.OLEADAS and #inst:vivosDe(j.adds) == 0 then
		j.estado = "DERROTA"
		limpiarAvisos(inst, j)
		local llama = Creature(j.id or 0)
		if llama then
			llama:remove()
		end
		inst.hecho.braseros = true
		for _, b in ipairs(j.braseros) do
			encenderB(inst, j, b)
		end
		barrera(inst, "rueda", false)
		barrera(inst, "salidaRueda", false)
		inst:hoguera("capilla")
		inst:encender(PL().luces.s2)
		jefeMuertoPlano(inst, "braseros")
		Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "Siete fuegos sin apagar. Hace siglos que nadie cuidaba los siete a la vez.", 4500)
		inst:avisar("La Rueda se rinde: arde entera. La salida del norte se abre hacia la capilla de las mechas.")
		recompensar(inst, 2, "Los Siete Braseros", 2)
		inst:objetivos()
		return
	end
	K.procesarMarcas(inst)
end

-- ══ Marcas en el tanque (J3 Marca de Ceniza, J4 Peso de la Luz) ═══════════════════════════════════════════════════
-- jefe: criatura; def = { nombre, cada, cambio, final, extra, dura, pctFinal }
local function marcas(inst, j, jefe, def, vivos)
	local cid = jefe:getId()
	local m = F.marcas[cid]
	if not m then
		m = { extra = def.extra }
		F.marcas[cid] = m
	end
	-- se borran las que caducaron
	for guid, e in pairs(m) do
		if type(e) == "table" and ahora() - e.ultima > def.dura then
			m[guid] = nil
			local p = Player(guid)
			if p then
				aviso(p, ("Se te borra %s."):format(def.nombre))
			end
		end
	end
	local t = jefe:getTarget()
	if not (t and t:isPlayer()) or ahora() < (j.proxMarca or 0) then
		return
	end
	if t:getPosition():getDistance(jefe:getPosition()) > 1 then
		return
	end
	j.proxMarca = ahora() + def.cada
	local guid = t:getGuid()
	local e = m[guid] or { n = 0 }
	e.n, e.ultima = e.n + 1, ahora()
	m[guid] = e
	t:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
	if e.n >= def.final then
		golpe(jefe, t, def.pctFinal, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
		inst:avisar(("%s: %s acumuló %d y recibe el golpe final."):format(def.nombre, t:getName(), e.n))
		m[guid] = nil
	elseif e.n >= def.cambio then
		local otros = {}
		for _, p in ipairs(vivos) do
			if p:getId() ~= t:getId() and Combate.rol(p) == "tanque" then
				otros[#otros + 1] = p
			end
		end
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", habilidad = ("%s × %d: ¡cambio de tanque!"):format(def.nombre, e.n), ms = def.cada, jugadores = { t } })
		Avisos.secundario({ encuentro = inst:encuentro(), texto = ("%s tiene %d de %s: el otro tanque, ¡provoca!"):format(t:getName(), e.n, def.nombre), ms = def.cada, jugadores = #otros > 0 and otros or vivos })
	else
		aviso(t, ("%s: %d (a las %d, cambio de tanque)."):format(def.nombre, e.n, def.cambio))
	end
end
F.marcasDe = function(cid) return F.marcas[cid] end

-- ══ J3 · EL ACÓLITO DE CENIZA ══════════════════════════════════════════════════════════════════════════════════════
local MARCA_CENIZA = { nombre = "Marca de Ceniza", cada = CFG.MARCA_CADA, cambio = CFG.MARCA_CAMBIO, final = CFG.MARCA_FINAL, extra = CFG.MARCA_EXTRA,
	dura = CFG.MARCA_DURA, pctFinal = CFG.FINAL_PCT }

local function iniciarAcolito(inst, j)
	barrera(inst, "coro", true)
	j.proxCantico, j.proxTizones = ahora() + 9000, ahora() + 15000
	j.avisos = {
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Cántico de Ceniza", tipo = "INTERRUMPE", ms = 9000, jugadores = inst:vivos() }),
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tizones", ms = 15000, jugadores = inst:vivos() }),
	}
	inst:avisar("Las puertas del coro se cierran. Dos tanques: la Marca de Ceniza obliga a turnarse.")
end

local function reiniciarAcolito(inst, j)
	limpiarAvisos(inst, j)
	local c = Creature(j.id or 0)
	if c then
		F.marcas[c:getId()] = nil
		F.mult[c:getId()] = 1
	end
	j.cantico, j.brasa, j.rabia = nil, 0, nil
	j.tizones = {}
	barrera(inst, "coro", false)
	inst:avisar("El Acólito de Ceniza vuelve al centro del coro. Las puertas se abren.", true)
end

local function tickAcolito(inst)
	local K = DungeonKit
	local j, ac = K.jefe(inst, "acolito")
	-- tizones (también si el jefe ya no está en combate, para quitarlos)
	if not ac or j.estado ~= "COMBATE" then
		K.presentar(inst, "acolito", "Acolito de Ceniza", LOOK.acolito, "Canto lo que uno paga. Repítanlo conmigo… o cállenme.")
		return
	end
	if K.vigilarArena(inst, "acolito", CFG.REINICIO_MS, reiniciarAcolito) then
		return
	end
	local vivos = enArena(inst, "acolito")
	rabia(inst, j, CFG.RABIA_J3, ac)
	marcas(inst, j, ac, MARCA_CENIZA, vivos)
	-- Cántico de Ceniza: hay que interrumpirlo
	if j.cantico then
		if ahora() >= j.cantico.fin then
			Combate.quitarInterrumpible(ac)
			for _, id in ipairs(j.cantico.avisos) do
				Avisos.cancelar(id)
			end
			local cortado = j.cantico.cortado
			j.cantico = nil
			if cortado then
				inst:avisar(cortado .. " interrumpe el Cántico de Ceniza.")
			else
				for _, p in ipairs(vivos) do
					golpe(ac, p, CFG.CANTICO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_SMALLCLOUDS)
				end
				inst:avisar("Nadie interrumpió el Cántico de Ceniza: la ceniza los alcanza a todos.")
			end
			j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Cántico de Ceniza", tipo = "INTERRUMPE", ms = CFG.CANTICO_CADA - CFG.CANTICO_MS, jugadores = vivos })
		end
	elseif ahora() >= j.proxCantico then
		j.proxCantico = ahora() + CFG.CANTICO_CADA
		local cortan, otros = {}, {}
		for _, p in ipairs(vivos) do
			if Combate.rol(p) == "sanador" then otros[#otros + 1] = p else cortan[#cortan + 1] = p end
		end
		ac:say(Cine.limpio("*entona el Cántico de Ceniza*"), TALKTYPE_MONSTER_YELL)
		j.cantico = { fin = ahora() + CFG.CANTICO_MS, avisos = {
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Cántico de Ceniza", ms = CFG.CANTICO_MS, jugadores = cortan, lanza = ac:getId() }),
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "Cántico de Ceniza: prepara curación por si no lo cortan", ms = CFG.CANTICO_MS, jugadores = otros }),
		} }
		local cant = j.cantico
		Combate.registrarInterrumpible(ac, function(fuente)
			if j.cantico ~= cant then
				return false
			end
			cant.cortado = fuente and fuente:getName() or "Alguien"
			cant.fin = ahora()
			ac:getPosition():sendMagicEffect(CONST_ME_STUN)
			return true
		end)
	end
	-- Tizones: aparecen en los bordes y caminan hacia el Acólito
	if ahora() >= j.proxTizones then
		j.proxTizones = ahora() + CFG.TIZONES_CADA
		local puntos = barajar({ unpack(PL().adds.tizones) })
		local n = (inst.tamano or 10) >= 10 and CFG.TIZONES or CFG.TIZONES - 1
		for i = 1, n do
			local m = inst:crear("Tizon de Ceniza", puntos[i])
			if m then
				j.adds[#j.adds + 1] = m:getId()
				j.tizones[#j.tizones + 1] = { id = m:getId(), proximo = ahora() + 1500 }
				m:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = ("%d tizones caminan hacia el Acólito: ¡mátenlos antes de que lleguen!"):format(n), ms = 4000, jugadores = vivos })
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tizones", ms = CFG.TIZONES_CADA, jugadores = vivos })
	end
	local quedan = {}
	for _, tz in ipairs(j.tizones) do
		local c = Creature(tz.id)
		if c then
			local o, d = c:getPosition(), ac:getPosition()
			if o:getDistance(d) <= 1 then
				c:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
				c:remove()
				ac:addHealth(math.floor(ac:getMaxHealth() * CFG.TIZON_CURA / 100))
				j.brasa = (j.brasa or 0) + 1
				F.mult[ac:getId()] = (F.mult[ac:getId()] or 1) + CFG.BRASA
				inst:avisar(("Un tizón llega al Acólito: se cura y gana Brasa (%d)."):format(j.brasa))
			else
				quedan[#quedan + 1] = tz
				if ahora() >= tz.proximo then
					tz.proximo = ahora() + 1100
					local dx, dy = d.x - o.x, d.y - o.y
					local sx, sy = dx > 0 and 1 or (dx < 0 and -1 or 0), dy > 0 and 1 or (dy < 0 and -1 or 0)
					local opciones = { { sx, sy }, { sx, 0 }, { 0, sy } }
					for _, e in ipairs(opciones) do
						local q = Position(o.x + e[1], o.y + e[2], o.z)
						local t = Tile(q)
						if (e[1] ~= 0 or e[2] ~= 0) and pisable(q) and t and not t:getTopCreature() then
							c:teleportTo(q, true)
							break
						end
					end
				end
			end
		end
	end
	j.tizones = quedan
end

local function acolitoMuere(inst)
	local j = inst.datos.jefes.acolito
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	DungeonKit.quitar(inst, j.adds)
	inst.hecho.acolito = true
	barrera(inst, "coro", false)
	barrera(inst, "relevo10", false)
	inst:hoguera("relevo10")
	inst:encender(PL().luces.coro)
	jefeMuertoPlano(inst, "acolito")
	Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "El coro calla. Bajen: les espero donde se pagó la primera noche.", 4500)
	inst:avisar("El Acólito de Ceniza ha caído. La cripta del relevo y el último pozo se abren al oeste.")
	recompensar(inst, 3, "El Acolito de Ceniza", 2)
	inst:objetivos()
end

-- ══ J4 · EL PRIMER FARERO ══════════════════════════════════════════════════════════════════════════════════════════
local PESO = { nombre = "Peso de la Luz", cada = CFG.PESO_CADA, cambio = CFG.PESO_CAMBIO, final = CFG.PESO_FINAL, extra = CFG.PESO_EXTRA,
	dura = CFG.MARCA_DURA, pctFinal = CFG.FINAL_PCT }

local function braseros11(inst, j, encendidos)
	for _, b in ipairs(j.braseros) do
		if encendidos then
			b.lit, b.cuidado, b.reavivando = true, nil, nil
		else
			b.lit = false
		end
		brasero(inst, b.r, encendidos)
	end
end

local function iniciarFarero(inst, j)
	barrera(inst, "camara", true)
	j.fase = 1
	j.proxTorre = ahora() + 15000
	j.avisos = { Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Torres de luz", ms = 15000, jugadores = inst:vivos() }) }
	local f = Creature(j.id)
	if f then
		f:say("Nadie baja aqu\237 sin pagar.", TALKTYPE_MONSTER_YELL)
	end
	inst:avisar("El umbral de la Cámara se cierra. Fase 1: cambio de tanque y una torre de luz por subgrupo.")
end

local function reiniciarFarero(inst, j)
	limpiarAvisos(inst, j)
	local c = Creature(j.id or 0)
	if c then
		F.marcas[c:getId()] = nil
		F.mult[c:getId()] = 1
	end
	j.fase, j.torres, j.vinculo, j.rabia, j.pocos = 1, {}, nil, nil, nil
	braseros11(inst, j, true)
	inst:encender(PL().luces.s4)
	barrera(inst, "camara", false)
	inst:avisar("El Primer Farero vuelve a su lente. El umbral se abre.", true)
end

local function torres(inst, j, f, vivos)
	if ahora() >= j.proxTorre then
		j.proxTorre = ahora() + CFG.TORRE_CADA
		local sitios = barajar({ unpack(PL().torres11) })
		j.torres = {}
		for n = 1, 2 do
			local suyos = deSubgrupo(inst, vivos, n)
			local c = inst:pos(sitios[n])
			local casillas = cuadro(c, 1)
			j.torres[#j.torres + 1] = { sub = n, centro = c, casillas = casillas, fin = ahora() + CFG.TORRE_MS }
			if #suyos > 0 then
				Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.TORRE_MS, casillas = casillas, jugadores = noTanques(suyos) })
				Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = ("Torre de luz del subgrupo %d: entra en la zona verde"):format(n), ms = CFG.TORRE_MS, jugadores = suyos })
			end
			c:sendMagicEffect(CONST_ME_HOLYAREA)
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Torres de luz: alguien de cada subgrupo debe estar dentro de la suya", ms = CFG.TORRE_MS, jugadores = vivos })
		j.avisos[#j.avisos + 1] = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Torres de luz", ms = CFG.TORRE_CADA, jugadores = vivos })
	end
	local quedan = {}
	for _, tw in ipairs(j.torres or {}) do
		if ahora() >= tw.fin then
			local set = {}
			for _, p in ipairs(tw.casillas) do
				set[p.x .. ":" .. p.y] = true
				p:sendMagicEffect(CONST_ME_HOLYDAMAGE)
			end
			local dentro = {}
			for _, p in ipairs(vivos) do
				local q = p:getPosition()
				if set[q.x .. ":" .. q.y] and subgrupo(inst, p) == tw.sub then
					dentro[#dentro + 1] = p
				end
			end
			if #dentro > 0 then
				for _, p in ipairs(dentro) do
					golpe(f, p, CFG.TORRE_CUBRE_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA)
				end
				inst:avisar(("La torre del subgrupo %d queda cubierta (%d)."):format(tw.sub, #dentro))
			else
				for _, p in ipairs(vivos) do
					golpe(f, p, CFG.TORRE_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA)
				end
				f:addHealth(math.floor(f:getMaxHealth() * CFG.TORRE_CURA / 100))
				inst:avisar(("Nadie del subgrupo %d cubrió su torre: la luz golpea a todos y el Farero se cura."):format(tw.sub))
			end
		else
			quedan[#quedan + 1] = tw
		end
	end
	j.torres = quedan
end

local function vinculo(inst, j, f, vivos)
	local v = j.vinculo
	if v then
		local a, b = Player(v.a), Player(v.b)
		local fin = ahora() >= v.fin or not a or not b or inst:caido(a) or inst:caido(b) or (Abatido and (Abatido.es(a) or Abatido.es(b)))
		if not fin then
			local d = a:getPosition():getDistance(b:getPosition())
			if d >= CFG.VINCULO_ROMPE then
				golpe(f, a, CFG.LATIGO_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA)
				golpe(f, b, CFG.LATIGO_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA)
				inst:avisar(("%s y %s rompen el Vínculo."):format(a:getName(), b:getName()))
				fin = true
			elseif ahora() >= (v.golpe or 0) then
				v.golpe = ahora() + 1000
				a:getPosition():sendDistanceEffect(b:getPosition(), CONST_ANI_HOLY)
				golpe(f, a, CFG.VINCULO_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYDAMAGE)
				golpe(f, b, CFG.VINCULO_PCT, COMBAT_HOLYDAMAGE, CONST_ME_HOLYDAMAGE)
			end
		end
		if fin then
			for _, id in ipairs(v.avisos) do
				Avisos.cancelar(id)
			end
			j.vinculo = nil
		end
		return
	end
	if ahora() < (j.proxVinculo or 0) then
		return
	end
	j.proxVinculo = ahora() + CFG.VINCULO_CADA
	local l = barajar(noTanques(vivos))
	if #l < 2 then
		return
	end
	local a, b = l[1], l[2]
	local lados = barajar({ { PL().torres11[1] }, { PL().torres11[2] } })
	local za, zb = cuadro(inst:pos(lados[1][1]), 1), cuadro(inst:pos(lados[2][1]), 1)
	f:say("\161Uno paga por los dos!", TALKTYPE_MONSTER_YELL)
	j.vinculo = { a = a:getGuid(), b = b:getGuid(), fin = ahora() + CFG.VINCULO_MS, golpe = ahora() + 1000, avisos = {
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "SEPARENSE", habilidad = "Vínculo: corre a tu lado (zona verde)", ms = CFG.VINCULO_MS, jugadores = { a, b }, lanza = f:getId() }),
		Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.VINCULO_MS, casillas = za, jugadores = { a } }),
		Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.VINCULO_MS, casillas = zb, jugadores = { b } }),
		Avisos.secundario({ encuentro = inst:encuentro(), texto = ("Vínculo sobre %s y %s: cúrenlos hasta que se separen"):format(a:getName(), b:getName()), ms = CFG.VINCULO_MS, jugadores = menos(menos(vivos, a), b) }),
	} }
end

local function defensa(inst, j, f, vivos)
	-- frío constante que sube con cada brasero apagado
	local apagados = 0
	for _, b in ipairs(j.braseros) do
		if not b.lit then
			apagados = apagados + 1
		end
	end
	if ahora() >= (j.proxFrio or 0) then
		j.proxFrio = ahora() + 1000
		local pct = CFG.FRIO11_BASE + CFG.FRIO11_POR * apagados
		for _, p in ipairs(vivos) do
			golpe(f, p, { pct, pct }, COMBAT_ICEDAMAGE, CONST_ME_NONE)
		end
	end
	if 4 - apagados < 3 then
		j.pocos = j.pocos or ahora()
		if ahora() - j.pocos > CFG.RINDE_MS and ahora() >= (j.proxRinde or 0) then
			j.proxRinde = ahora() + 3000
			for _, p in ipairs(vivos) do
				golpe(f, p, CFG.RINDE_PCT, COMBAT_ICEDAMAGE, CONST_ME_ICEAREA)
			end
			inst:avisar("La luz se rinde: menos de tres braseros encendidos.")
		end
	else
		j.pocos = nil
	end
	-- un brasero empieza a apagarse: se salva si alguien pisa su losa al final
	if ahora() >= (j.proxApaga or 0) then
		j.proxApaga = ahora() + CFG.APAGA11_CADA
		local enc = {}
		for _, b in ipairs(j.braseros) do
			if b.lit and not b.cuidado then
				enc[#enc + 1] = b
			end
		end
		local b = enc[#enc > 0 and math.random(#enc) or 0]
		if b then
			b.cuidado = ahora() + CFG.APAGA11_MS
			local cerca = noTanques(vivos)
			table.sort(cerca, function(p, q) return p:getPosition():getDistance(inst:pos(b.r)) < q:getPosition():getDistance(inst:pos(b.r)) end)
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = CFG.APAGA11_MS, casillas = casillasDe(inst, b.losas), jugadores = { cerca[1], cerca[2] } })
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "Un brasero de esquina se apaga: pisen su losa", ms = CFG.APAGA11_MS, jugadores = vivos })
			inst:pos(b.r):sendMagicEffect(CONST_ME_POFF)
		end
	end
	for _, b in ipairs(j.braseros) do
		local pisada = false
		for _, p in ipairs(vivos) do
			if enLosa(inst, b.losas, p) then
				pisada = true
			end
		end
		if b.cuidado and ahora() >= b.cuidado then
			b.cuidado = nil
			if not pisada then
				b.lit = false
				brasero(inst, b.r, false)
				inst:avisar("Un brasero de esquina se apaga. El frío arrecia.")
			end
		end
		if not b.lit then
			if pisada then
				b.reavivando = b.reavivando or ahora()
				if ahora() - b.reavivando >= CFG.REAVIVAR_MS + 1000 then
					b.lit, b.reavivando = true, nil
					brasero(inst, b.r, true)
					inst:avisar("Alguien reaviva un brasero de esquina.")
				end
			else
				b.reavivando = nil
			end
		end
	end
end

local function tickFarero(inst)
	local K = DungeonKit
	local j, f = K.jefe(inst, "farero")
	if not f or j.estado ~= "COMBATE" then
		K.presentar(inst, "farero", "El Primer Farero", LOOK.farero, "Yo encendí la primera noche. Uno paga, y el faro vive. ¿Quién de ustedes paga?")
		return
	end
	if K.vigilarArena(inst, "farero", CFG.REINICIO_MS, reiniciarFarero) then
		return
	end
	local vivos = enArena(inst, "farero")
	rabia(inst, j, CFG.RABIA_J4, f)
	local pct = f:getHealth() * 100 / f:getMaxHealth()
	if j.fase == 1 and pct <= CFG.F2 then
		j.fase = 2
		j.torres = {}
		j.proxVinculo = ahora() + 4000
		braseros11(inst, j, false)
		for _, r in ipairs(PL().luces.s4 or {}) do -- el faro se oscurece: las antorchas de la cámara también
			local t = Tile(inst:pos(r))
			for _, it in ipairs(t and t:getItems() or {}) do
				local apagada = ({ [2929] = 2928, [2931] = 2930 })[it:getId()]
				if apagada then
					it:transform(apagada)
				end
			end
		end
		f:say("\161Que se haga la noche!", TALKTYPE_MONSTER_YELL)
		Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "Así estaba cuando me até. A oscuras. Uno, y luego otro…", 4000)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Fase 2: el faro se oscurece. El Vínculo ata a dos: sepárenlos y cúrenlos", ms = 5000, jugadores = vivos })
	elseif j.fase == 2 and pct <= CFG.F3 then
		j.fase = 3
		if j.vinculo then
			for _, id in ipairs(j.vinculo.avisos) do
				Avisos.cancelar(id)
			end
			j.vinculo = nil
		end
		braseros11(inst, j, true)
		inst:encender(PL().luces.s4)
		j.proxApaga = ahora() + 5000
		f:say("\161Sost\233nganla, entonces! \161Si pueden!", TALKTYPE_MONSTER_YELL)
		Cine.dialogo(inst:vivos(), "El Primer Farero", LOOK.farero, "¿Entre todos? Nunca se hizo así… nunca se dejó hacer así.", 4000)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Fase 3: defensa colectiva. Mantengan encendidos al menos 3 de los 4 braseros", ms = 6000, jugadores = vivos })
	end
	marcas(inst, j, f, PESO, vivos)
	if j.fase == 1 then
		torres(inst, j, f, vivos)
	elseif j.fase == 2 then
		vinculo(inst, j, f, vivos)
	else
		defensa(inst, j, f, vivos)
	end
	K.procesarMarcas(inst)
end

local function fareroMuere(inst)
	local j = inst.datos.jefes.farero
	j.estado = "DERROTA"
	limpiarAvisos(inst, j)
	inst.hecho.farero = true
	barrera(inst, "camara", false)
	braseros11(inst, j, true)
	inst:encender(PL().luces.s4)
	jefeMuertoPlano(inst, "farero")
	local vivos = inst:vivos()
	Cine.escena(vivos, {
		{ en = 0, franjas = true },
		{ en = 200, dialogo = { "El Primer Farero", LOOK.farero, "La sostuvieron… entre todos. Entonces no hacía falta. Nunca hizo falta que pagara uno.", 5000 } },
		{ en = 5400, dialogo = { "El Primer Farero", LOOK.farero, "Pero lo que me pidió el sacrificio no está aquí. Está más abajo, en la Grieta. Tiene voz.", 5000 } },
		{ en = 10600, hacer = function() Cine.victoria(inst:vivos(), "RAID COMPLETADA", 5500) end },
		{ en = 11600, franjas = false },
	})
	recompensar(inst, 4, "El Primer Farero", 3, true)
	if DungeonAdmin and DungeonAdmin.completada then
		pcall(DungeonAdmin.completada, CLAVE, inst)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	local min = math.floor((ahora() - inst.inicio) / 60000)
	inst:avisar(("El Primer Farero ha caído (%d min, %d caídas). El portal de salida está abierto: la raid se cierra en 2 minutos."):format(min, inst.muertes), true)
	inst:objetivos()
end

-- ── Eventos de los jefes ────────────────────────────────────────────────────────────────────────────────────────
local INICIO = { guardianes = iniciarGuardianes, acolito = iniciarAcolito, farero = iniciarFarero }

local jefeDanio = CreatureEvent("FareroJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local jugador = attacker and (attacker:isPlayer() and attacker or (attacker:getMaster() and attacker:getMaster():isPlayer() and attacker:getMaster()))
	if not jugador then -- solo el daño de un jugador (o su invocación) despierta al jefe (plan §7)
		local j = nil
		for _, jj in pairs(inst.datos.jefes) do
			if jj.id == creature:getId() or jj.diestro == creature:getId() or jj.siniestro == creature:getId() then j = jj end
		end
		if j and j.estado == "ESPERA" then
			return 0, primaryType, 0, secondaryType
		end
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() or j.diestro == creature:getId() or j.siniestro == creature:getId() then
			DungeonKit.empezar(inst, clave, INICIO[clave])
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("FareroJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	F.mult[creature:getId()], F.marcas[creature:getId()] = nil, nil
	if not inst then
		return true
	end
	local j = inst.datos.jefes
	local ok, err = true, nil
	if j.guardianes and (j.guardianes.diestro == creature:getId() or j.guardianes.siniestro == creature:getId()) then
		ok, err = pcall(custodioMuere, inst, creature)
	elseif j.acolito and j.acolito.id == creature:getId() then
		ok, err = pcall(acolitoMuere, inst)
	elseif j.farero and j.farero.id == creature:getId() then
		ok, err = pcall(fareroMuere, inst)
	end
	if not ok then
		logger.error("[Farero] muerte de jefe: {}", tostring(err))
	end
	return true
end
jefeMuerte:register()

-- adds: el Celador y los acólitos del J2 (la victoria la mira el tick), los tizones del J3
local addMuerte = CreatureEvent("FareroAddMuerte")
function addMuerte.onDeath(creature)
	F.mult[creature:getId()] = nil
	Combate.quitarInterrumpible(creature)
	return true
end
addMuerte:register()

-- ── Secciones ───────────────────────────────────────────────────────────────────────────────────────────────────
local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "puestos", false)
		inst:encender(PL().luces.s1)
		inst:avisar("La guardia del primer turno ha caído: la reja de los dos puestos se abre al norte.")
		inst:objetivos()
	end
	if h.guardianes and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "rueda", false)
		inst:avisar("Las lámparas y las mechas, en calma: la reja de la Rueda se abre.")
		inst:objetivos()
	end
	if h.braseros and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "coro", false)
		inst:encender(PL().luces.s3)
		inst:avisar("La nave y la sacristía callan: las puertas del coro se abren.")
		inst:objetivos()
	end
	if h.acolito and not h.s4 and inst:packMuerto("P7") then
		h.s4 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("La antecámara queda en silencio: el umbral de la Cámara del Primer Sacrificio se abre.")
		inst:objetivos()
	end
end

local function tick(inst)
	local K = DungeonKit
	revisar(inst)
	K.vigilarEspera(inst, INICIO)
	-- el Custodio Siniestro también espera en su sitio (vigilarEspera solo mira j.id)
	local g = inst.datos.jefes.guardianes
	if g and g.estado == "ESPERA" and Creature(g.siniestro or 0) then
		Dungeon.vigilarEspera(Creature(g.siniestro), inst:pos(g.siniestroSitio))
	end
	K.canalizadores(inst, inst.datos.capellanes, CFG.CAPELLAN)
	K.canalizadores(inst, inst.datos.coristas, CFG.CORISTA)
	K.embestidas(inst, inst.datos.mastines, CFG.EMBESTIDA)
	if inst.hecho.s1 and not inst.hecho.guardianes and g then
		tickGuardianes(inst)
	end
	if inst.hecho.s2 and not inst.hecho.braseros and inst.datos.jefes.braseros then
		tickBraseros(inst)
	end
	if inst.hecho.s3 and not inst.hecho.acolito and inst.datos.jefes.acolito then
		tickAcolito(inst)
	end
	if inst.hecho.s4 and not inst.hecho.farero and inst.datos.jefes.farero then
		tickFarero(inst)
	end
	K.procesarMarcas(inst)
end

-- Qué packs y jefes se saltan con el progreso de la semana (jefe n muerto: su sección limpia)
local SECCION = {
	{ jefe = "guardianes", packs = { "P1", "P2" }, s = "s1", hoguera = "relevo8", barreras = { "puestos", "relevo8" }, luces = { "s1", "puestos" } },
	{ jefe = "braseros", packs = { "P3", "P4" }, s = "s2", hoguera = "capilla", barreras = { "rueda", "salidaRueda" }, luces = { "s2" } },
	{ jefe = "acolito", packs = { "P5", "P6" }, s = "s3", hoguera = "relevo10", barreras = { "coro", "relevo10" }, luces = { "s3", "coro" } },
	{ jefe = "farero", packs = { "P7" }, s = "s4", barreras = { "camara" }, luces = { "s4" } },
}

local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.jefes = {}, {}
	inst.datos.capellanes, inst.datos.coristas, inst.datos.mastines = {}, {}, {}
	-- progreso de la semana del grupo
	local miembros = inst:miembrosEnLinea()
	inst.raidId = Raid.idDeGrupo(CLAVE, miembros)
	local muertos = Raid.jefesMuertos(inst.raidId)
	-- subgrupos de 5 (por orden de entrada; el líder abre el 1)
	inst.datos.sub = {}
	for i, p in ipairs(miembros) do
		inst.datos.sub[p:getGuid()] = i <= math.ceil(#miembros / 2) and 1 or 2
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
			for _, l in ipairs(s.luces) do
				inst:encender(pl.luces[l])
			end
			jefeMuertoPlano(inst, s.jefe)
			ultima = s.hoguera or ultima
		else
			for _, k in ipairs(s.packs) do
				local ids = inst:pack(k, pl.packs[k])
				for _, id in ipairs(ids) do
					local c = Creature(id)
					local nm = c and c:getName()
					if nm == "Capellan del Faro" then
						inst.datos.capellanes[#inst.datos.capellanes + 1] = { id = id, pack = ids }
					elseif nm == "Corista de Ceniza" then
						inst.datos.coristas[#inst.datos.coristas + 1] = { id = id, pack = ids }
					elseif nm == "Mastin de Brasa" then
						inst.datos.mastines[#inst.datos.mastines + 1] = { id = id }
					end
				end
			end
		end
	end
	if inst.hecho.s1 and not inst.hecho.guardianes then
		barrera(inst, "puestos", false)
	end
	if inst.hecho.guardianes and not muertos[2] then
		barrera(inst, "rueda", true)
	end
	-- J1
	if not muertos[1] then
		local d = crearJefe(inst, "Custodio Diestro", pl.P.custodioDiestro, "guardianes")
		local s = crearJefe(inst, "Custodio Siniestro", pl.P.custodioSiniestro, "guardianes")
		nuevoJefe(inst, "guardianes", d, rel(pl.P.custodioDiestro), { clave = "guardianes", diestro = d and d:getId(), siniestro = s and s:getId(),
			diestroSitio = rel(pl.P.custodioDiestro), siniestroSitio = rel(pl.P.custodioSiniestro), diestroNombre = "Custodio Diestro", siniestroNombre = "Custodio Siniestro" })
	end
	-- J2: la Llama (ancla del combate: vida = braseros encendidos) y los siete braseros
	if not muertos[2] then
		local llama = inst:crear("Llama de la Rueda", pl.P.rueda)
		if llama then
			porJefe[llama:getId()] = inst
		end
		local j = nuevoJefe(inst, "braseros", llama, rel(pl.P.rueda), { clave = "braseros", braseros = {}, acolitos = {} })
		local reaviva = {}
		for _, k in ipairs(pl.reaviva9) do
			reaviva[k] = true
		end
		for k, r in ipairs(pl.braseros9) do
			j.braseros[k] = { r = r, losas = pl.losas9[k], lit = true, reaviva = reaviva[k] or false }
		end
	end
	-- J3
	if not muertos[3] then
		local a = crearJefe(inst, "Acolito de Ceniza", pl.P.acolito, "acolito")
		nuevoJefe(inst, "acolito", a, rel(pl.P.acolito), { clave = "acolito", tizones = {} })
	end
	-- J4
	if not muertos[4] then
		local f = crearJefe(inst, "El Primer Farero", pl.P.farero, "farero")
		local j = nuevoJefe(inst, "farero", f, rel(pl.P.farero), { clave = "farero", fase = 1, torres = {}, braseros = {} })
		for k, r in ipairs(pl.braseros11) do
			j.braseros[k] = { r = r, losas = pl.losas11[k], lit = true }
		end
	end
	-- avisos de entrada: subgrupo y progreso
	local n = 0
	for _ in pairs(muertos) do
		n = n + 1
	end
	addEvent(function()
		for _, p in ipairs(inst:miembrosEnLinea()) do
			if inst.copia:contiene(p:getPosition()) then
				aviso(p, ("Subgrupo %d. Las torres de luz del Farero y algunas zonas son de tu subgrupo."):format(subgrupo(inst, p)))
				if n > 0 then
					aviso(p, ("Progreso de esta semana: %d de 4 jefes muertos. Siguen muertos; vuelves a la última hoguera."):format(n))
				end
			end
		end
		if ultima then -- con progreso: todos a la última hoguera encendida
			inst:hoguera(ultima, true)
			for _, p in ipairs(inst:miembrosEnLinea()) do
				if inst.copia:contiene(p:getPosition()) then
					p:teleportTo(inst:reaparicion())
				end
			end
		end
	end, 2500)
	log("copia {}: {} jugadores, raid ID {} ({} jefes muertos)", inst.id, #miembros, tostring(inst.raidId), n)
end

local function objetivos(inst)
	local h = inst.hecho
	return {
		{ "Abre los dos puestos (la guardia del primer turno)", h.s1 },
		{ "Derrota a los Guardianes de Brasa", h.guardianes },
		{ "Calma las lámparas y las mechas", h.s2 },
		{ "Sostén la Rueda de los Siete Braseros", h.braseros },
		{ "Calla la nave y la sacristía", h.s3 },
		{ "Derrota al Acólito de Ceniza", h.acolito },
		{ "Cruza la antecámara", h.s4 },
		{ "Derrota al Primer Farero", h.farero },
	}
end

-- ── Entrada ─────────────────────────────────────────────────────────────────────────────────────────────────────
local FICHA = {
	nombre = NOMBRE, dificultad = "Raid", nivel = { CFG.NIVEL, CFG.NIVEL }, jugadores = CFG.JUGADORES,
	lema = "Bajo el Último Faro, el custodio del primer sacrificio. Raid de 10, cuatro jefes, 60-90 min. Equipo de índice 120 y emblemas del Umbral. El progreso se guarda toda la semana.",
	radio = CFG.RADIO_GRUPO,
	enemigos = { { "Centinela del Faro", { lookType = 134, lookHead = 94, lookBody = 114, lookLegs = 94, lookFeet = 114, lookAddons = 1 } },
		{ "Capellan del Faro", { lookType = 130, lookHead = 79, lookBody = 79, lookLegs = 94, lookFeet = 94, lookAddons = 1 } },
		{ "Mastin de Brasa", { lookType = 240 } }, { "Corista de Ceniza", { lookType = 141, lookHead = 114, lookBody = 114, lookAddons = 1 } } },
	jefe = { "El Primer Farero", { lookType = LOOK.farero, lookHead = 79, lookBody = 94, lookLegs = 79, lookFeet = 94, lookAddons = 3 }, "Torres de luz · Vínculo · braseros" },
	encuentros = { "Los Guardianes de Brasa", "Los Siete Braseros", "El Acólito de Ceniza", "El Primer Farero" },
	botin = {},
}
for voc, lista in pairs(F.POOL) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do
		FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 3 }
	end
end
F.FICHA = FICHA

function F.entrar(grupo)
	local id, porque = Raid.idDeGrupo(CLAVE, grupo)
	if porque then
		for _, m in ipairs(grupo) do
			aviso(m, porque)
		end
		return false
	end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en El Primer Farero. Escribe !salir para volver; el portal te devuelve a la última hoguera.")
	end
	Dungeon.entrar(CLAVE, grupo)
	return true
end
FICHA.entrar = F.entrar

local function salidaMundo()
	for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 } }) do
		local p = Position(CFG.PORTAL.x + d[1], CFG.PORTAL.y + d[2], CFG.PORTAL.z)
		local t = Tile(p)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
			return p
		end
	end
end

local arranque = GlobalEvent("FareroArranque")
function arranque.onStartup()
	if not (Raid and Raid.ACTIVA) then
		return true
	end
	if not PL() then
		logger.error("[Farero] falta raid/farero_plano.lua (FareroPlano): la raid no se abre")
		return true
	end
	FICHA.portal = CFG.PORTAL
	local tile = Tile(CFG.PORTAL)
	if not (tile and tile:getGround()) or tile:hasFlag(TILESTATE_BLOCKSOLID) then
		logger.error("[Farero] el portal {} no tiene suelo libre: la raid no se abre", CFG.PORTAL:toString())
		return true
	end
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	Dungeon.definir(CLAVE, {
		plantilla = "raid_farero.otbm", filas = { 17, 19 }, cada = 2, desfase = 1, -- filas impares libres; columnas impares: en diagonal de las del Santuario (16, 18)
		 lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = salidaMundo(),
		duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN, resPorCombate = CFG.RES_POR_COMBATE,
		hogueras = { entrada = PL().P.hoguera1, relevo8 = PL().P.hoguera2, capilla = PL().P.hoguera3, relevo10 = PL().P.hoguera4 }, hoguera = "entrada",
		ordenHogueras = { "entrada", "relevo8", "capilla", "relevo10" }, salidaRel = PL().P.salida, ordenJefes = { "guardianes", "braseros", "acolito", "farero" },
		jefes = { guardianes = { x = PL().P.custodioDiestro.x, y = PL().P.custodioDiestro.y, z = 8, nombre = "Los Guardianes de Brasa" },
			braseros = { x = PL().P.rueda.x, y = PL().P.rueda.y, z = 9, nombre = "Los Siete Braseros" },
			acolito = { x = PL().P.acolito.x, y = PL().P.acolito.y, z = 10, nombre = "El Acólito de Ceniza" },
			farero = { x = PL().P.farero.x, y = PL().P.farero.y, z = 11, nombre = "El Primer Farero" } },
		titulo = NOMBRE, subtitulo = "Raid · 10 aventureros · nivel 100",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do
				if i == inst then
					porJefe[id] = nil
					F.mult[id], F.marcas[id] = nil, nil
				end
			end
		end,
	})
	if DungeonAdmin and DungeonAdmin.registrar then
		DungeonAdmin.registrar(CLAVE, NOMBRE)
	end
	Raid.registrar(CLAVE, {
		nombre = NOMBRE, portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO, meta = "Raid · 10 aventureros (mínimo 8) · nivel 100 · equipo de índice 120",
		jefes = {
			{ "Los Guardianes de Brasa", { "Un tanque para cada Custodio", "Sepáralos: la cadena quema a 6", "Que caigan casi a la vez" } },
			{ "Los Siete Braseros", { "Frío: a una losa encendida", "Interrumpe a los apagadores", "Pisa la losa de oro: reaviva" } },
			{ "El Acólito de Ceniza", { "Interrumpe el Cántico", "Cambio de tanque a 4 marcas", "Mata los tizones antes" } },
			{ "El Primer Farero", { "Torre de luz por subgrupo", "Vínculo: cada uno a su lado", "Mantén 3 de 4 braseros" } },
		},
		pedir = function(player)
			Sala.pedir(player, FICHA)
		end,
	})
	log("registrada: portal {}, filas 17 y 19", CFG.PORTAL:toString())
	return true
end
arranque:register()

local portal = MoveEvent()
function portal.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Raid and Raid.ACTIVA and not Dungeon.volver(player, CLAVE) then
		if player:getLevel() < CFG.NIVEL then
			aviso(player, ("El Primer Farero es una raid de nivel %d."):format(CFG.NIVEL))
		end
		Raid.abrir(player, CLAVE)
		aviso(player, "El Primer Farero: el líder del grupo pulsa «Entrar» en la ventana de la raid (o escribe !raid entrar).")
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
		Dungeon.salir(player)
	end
	return true
end
salida:type("stepin")
salida:aid(CFG.AID_SALIDA)
salida:register()

-- !farero …: SOLO PRUEBAS (Canary aislado: MODO_PRUEBAS o PRUEBA_JUEGO, personajes «Qa …»). Como !cripta.
--   !farero jefe guardianes|acolito|farero N   deja al jefe (los dos Custodios) en N %
--   !farero limpiar P1…P7                      mata ese pack
--   !farero ir NOMBRE                          a un punto del plano
--   !farero estado
local prueba = TalkAction("!farero")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) then
		return false
	end
	if not player:getName():find("^Qa ") then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= CLAVE then
		aviso(player, "Primero entra a la raid.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	local j = inst.datos.jefes[a or ""]
	if que == "jefe" and j and tonumber(b) then
		for _, id in ipairs({ j.id, j.diestro, j.siniestro }) do
			local c = Creature(id or 0)
			if c and c:isMonster() and c:getName() ~= "Llama de la Rueda" then
				c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth())
			end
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
			partes[#partes + 1] = k .. ":" .. tostring(jj.estado) .. (jj.fase and ("/f" .. jj.fase) or "")
		end
		table.sort(partes)
		aviso(player, ("copia %d raidId %s sub %d | %s"):format(inst.id, tostring(inst.raidId), subgrupo(inst, player), table.concat(partes, " ")))
	else
		aviso(player, "Uso: !farero jefe farero 40 | limpiar P1 | ir farero | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
