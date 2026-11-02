-- La Abadía Sumergida: dungeon INSTANCIADA de las Marismas de Cenagal (nivel 26-30, de 2 a 4). Diseño: vault
-- OT-MMO/mapas/marismas-cenagal/plano.md §6 (decisiones del usuario: Madre Sorda con 3 fases y arte propio, bono
-- diario). Plantilla: server/world/instancias/abadia.otbm (tools/map-editor/scripts/construir_abadia.mts, que escribe
-- los puntos en abadia/plano.lua → AbadiaPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y
-- reaparecer, cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio.
--
--   1. z8 · el Claustro inundado: P1 y P2 en la galería → J1 El Sacristán: apaga un candelabro de las esquinas cada
--      20 s y junto a cada candelabro apagado sale un Eco de Ceniza cada 8 s; se vuelve a encender USÁNDOLO (2 s).
--      Enseña la regla de la región: donde hay luz, no hay ceniza. Al morir: barricada de la sacristía, hoguera 2.
--      [palanca → Relicario (opcional, 2 penitentes y un cofre)] → Sacristía (P3) → escalera a la nave.
--   2. z9 · la Nave (P4, P5) → J2 El Campanero en el Crucero: Badajo (cono) cada 10 s y Tañido cada 12 s (8 s bajo el
--      40 %): 3 franjas en PELIGRO y 1 SEGURA, 2,5 s, orden fijo 1-2-3-4-3-2-1. Al morir: pasillo de la sala, hoguera 3.
--   3. z9 · Madre Sorda en la Sala capitular (15 × 11): fase 1 Golpe de báculo, Ceniza que cae, Salmodia de Ceniza con
--      lámparas que hay que ocupar (rotando por el Deslumbrado); al 65 % el agua sube una fila y salen Ahogados (−30 %
--      de daño a la jefa mientras vivan); bajo el 30 % el Eco repite cada Ceniza que cae 4 s después. No se deja
--      interrumpir: «La Madre Sorda no te oye.» Al morir: botín a dados, Diario de la abadesa, bono diario.
-- Inerte hasta que exista el mapa de Cenagal (la casilla del portal del campanario): no registra la dungeon antes.
-- Avisos nuevos (¡LUZ!, ¡A LA LUZ!, ECO, ¡LIBÉRALO!): el cliente los trae en game_avisos; el servidor solo los usa
-- cuando Avisos.TIPOS los conoce (si no, MUÉVETE / AGRÚPENSE / SEPÁRENSE, que el cliente publicado ya pinta).

Abadia = {}

local CFG = {
	AID_PORTAL = 45301, AID_SALIDA = 45302, AID_CANDELABRO = 45303, AID_PALANCA = 45304, AID_COFRE = 45305,
	ITEM_PORTAL = 1949, VELA_OFF = 2114, VELA_ON = 2113, LAMPARA_OFF = 2114, LAMPARA_ON = 2113, PALANCA = 2772, PALANCA_ON = 2773,
	PUERTA_RELICARIO = 1631, PUERTA_RELICARIO_ABIERTA = 1633, COFRE = 2472, AGUA = 4597,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 50 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47231,
	APAGAR_CADA = 20000, ECO_CADA = 8000, ECOS_MAX = 6,
	BADAJO_CADA = 10000, BADAJO_MS = 2000, TANIDO_CADA = 12000, TANIDO_RAPIDO = 8000, TANIDO_MS = 2500,
	BACULO_CADA = 15000, BACULO_ENRAGE = 12000, BACULO_MS = 2000, BACULO_PCT = { 32, 38 },
	CENIZA_CADA = 12000, CENIZA_MS = 1800, CENIZA_DANO = { 100, 170 }, ECO_RETRASO = 4000,
	SALMODIA_CADA = 35000, SALMODIA_RAPIDA = 25000, SALMODIA_MS = 5000, OLA_PCT = 45, DESLUMBRADO_MS = 40000,
	TRANSICION_MS = 3000,
}
local NOMBRE = "La Abadía Sumergida"
local LOOK = { sacristan = 57, campanero = 225, madre = 2013 }
local ORO, CERA, BRONCE = 3031, 9106, 21755

local function PL()
	return AbadiaPlano
end
local function ahora()
	return systemTime()
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(t))
end
local function tipo(nuevo, viejo)
	return Avisos.TIPOS[nuevo] and nuevo or viejo
end
local function zona(nueva, vieja)
	return Avisos.ZONAS[nueva] and nueva or vieja
end
local porJefe = {}

-- Bono diario (decisión del usuario, plano §13.3): ~5 000 a nivel 26-30 = 0,225 × 22 500/h; la mitad hasta el 33.
local function bonoXp(nivel)
	if nivel < 24 then return 0 end
	local factor = nivel <= 30 and 1 or (nivel <= 33 and 0.5 or 0)
	return math.floor(0.225 * 22500 * factor / 50 + 0.5) * 50
end
Abadia.bonoXp = bonoXp

-- Botín: piezas de nivel 24-28 de Cenagal (scripts/generar-items.py, AJUSTES_CENAGAL), calidad de Equipo.
local BOTIN = {
	[4] = { { 7387, "cetro de la abadesa" }, { 3368, "yelmo de la Vigilia del Junco" }, { 21166, "peto del claustro" }, { 3364, "grebas del claustro" }, { 3425, "escudo del claustro" } },
	[2] = { { 3065, "vara del lodazal" }, { 828, "toca de la abadía" }, { 3567, "hábito de completas" }, { 9383, "calzas de la novicia" } },
	[1] = { { 3073, "varita del eco" }, { 828, "toca de la abadía" }, { 3567, "hábito de completas" }, { 9383, "calzas de la novicia" } },
	[3] = { { 19362, "arco de la cera" }, { 5917, "capucha del campanero" }, { 8063, "coraza del campanero" }, { 5918, "calzas del campanero" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 32098, "zapatos de la abadía" }, { 3016, "rosario de la Madre Sorda" }, { 21955, "anillo de la abadesa" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Abadía Sumergida", { pieza[1] } })
	end
end
local DIARIO = {
	storage = 47302, item = 2821, nombre = "diario de la abadesa",
	descripcion = "Letra apretada, cera en los bordes. «La lámpara tiembla las mismas noches que tiembla el faro de Vigilia. El hermano "
		.. "tornero dice que es el viento. No hay viento en la sala capitular.» «Los que duermen en la turba cantan completas. No son "
		.. "nuestros muertos. Son lo que quedó.» «Me tapé los oídos con cera. Ya no los oigo. Que abran las compuertas.» Al margen, "
		.. "otra letra: «La campana gemela se fundió para la costa. Que suene allí lo que aquí ya no.»",
	aviso = "Entre los pliegues del hábito de la Madre Sorda hay un diario empapado.",
}

local function entregar(player, id, n, inst, jefe)
	local item = player:addItem(id, n, false)
	if not item then
		item = player:getInbox():addItem(id, n, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, %d, %d)")
		:format(player:getGuid(), inst.id, db.escapeString(jefe), id, n, os.time()))
end
local function botinJefe(inst, jefe, oro, extra, piezas)
	local vivos = inst:vivos()
	for _, p in ipairs(vivos) do
		entregar(p, ORO, math.random(oro[1], oro[2]), inst, jefe)
		for _, e in ipairs(extra or {}) do
			if math.random(100) <= e[3] then
				entregar(p, e[1], e[2], inst, jefe)
			end
		end
		p:save()
		aviso(p, ("Tu botín de %s: monedas de oro y materiales.%s"):format(jefe, piezas > 0 and " El equipo se reparte a dados." or ""))
	end
	if piezas > 0 and #vivos > 0 then
		BotinDados.repartir({ jefe = jefe, inst = inst.id, origen = "Botín de " .. jefe, jugadores = vivos, pool = BOTIN, piezas = piezas })
	end
end

-- ── Utilidades ────────────────────────────────────────────────────────────────────────────────────────────────────
local function barrera(inst, nombre, si)
	local empuje = ({ sacristia = { 1, 0 }, crucero = { -1, 0 }, sala = { 0, 1 } })[nombre]
	inst:barrera(nombre, PL().barreras[nombre], si, empuje)
end
local function marcar(inst, casillas, ms, tipoZona, golpe)
	local id = Avisos.zona({ encuentro = inst:encuentro(), tipo = tipoZona or "PELIGRO", ms = ms, jugadores = inst:vivos(), casillas = casillas })
	inst.datos.marcas[#inst.datos.marcas + 1] = { id = id, fin = ahora() + ms, casillas = casillas, golpe = golpe }
end
local function procesarMarcas(inst)
	local quedan = {}
	for _, m in ipairs(inst.datos.marcas) do
		if ahora() >= m.fin then
			Avisos.cancelar(m.id)
			local tocadas = {}
			for _, p in ipairs(m.casillas) do
				tocadas[p.x .. "," .. p.y .. "," .. p.z] = true
				if m.golpe then
					p:sendMagicEffect(CONST_ME_MORTAREA)
				end
			end
			if m.golpe then
				for _, j in ipairs(inst:vivos()) do
					local q = j:getPosition()
					if tocadas[q.x .. "," .. q.y .. "," .. q.z] then
						m.golpe(j)
					end
				end
			end
			if m.alFinal then
				m.alFinal()
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.datos.marcas = quedan
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)
end
local function golpeFijo(origenId, rango, efecto, tipoD)
	return function(v)
		local o = Creature(origenId)
		doTargetCombatHealth(o or v, v, tipoD or COMBAT_PHYSICALDAMAGE, -rango[1], -rango[2], efecto or CONST_ME_HITAREA)
	end
end
local function quitar(inst, ids)
	for _, c in ipairs(inst:vivosDe(ids)) do
		c:remove()
	end
end
local function jefe(inst, clave)
	local j = inst.datos.jefes[clave]
	return j, j and Creature(j.id)
end
local function reiniciarJefe(inst, clave, alReiniciar)
	local j, c = jefe(inst, clave)
	j.estado, j.vacia, j.presentado = "ESPERA", nil, false
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	if c then
		c:addHealth(c:getMaxHealth() - c:getHealth())
		c:teleportTo(inst:pos(PL().P[clave]))
	end
	if alReiniciar then
		alReiniciar(j)
	end
end
local function vigilarArena(inst, clave, alReiniciar)
	local j = inst.datos.jefes[clave]
	if #inst:en(PL().arenas[clave]) > 0 then
		j.vacia = nil
		return false
	end
	j.vacia = j.vacia or ahora()
	if ahora() - j.vacia > CFG.REINICIO_MS then
		reiniciarJefe(inst, clave, alReiniciar)
		return true
	end
	return false
end
local function sanador(inst)
	local vivos = inst:vivos()
	return Combate.sanadorDe(vivos) or vivos[1] -- por rama o rol (combate.lua): también el Bardo de Himno
end

-- ── J1 · El Sacristán ────────────────────────────────────────────────────────────────────────────────────────────
local function vela(inst, i)
	local t = Tile(inst:pos(PL().candelabros[i]))
	return t and (t:getItemById(CFG.VELA_ON) or t:getItemById(CFG.VELA_OFF))
end
local function encenderVela(inst, i)
	local v = vela(inst, i)
	if v and v:getId() == CFG.VELA_OFF then
		v:transform(CFG.VELA_ON)
		v:setActionId(CFG.AID_CANDELABRO)
		inst:pos(PL().candelabros[i]):sendMagicEffect(CONST_ME_FIREAREA)
	end
end
local function tickSacristan(inst)
	local j, s = jefe(inst, "sacristan")
	if not s or j.estado == "ESPERA" then
		if s and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.sacristan) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Sacristan", LOOK.sacristan, "Las completas ya se cantaron. Apaguen las luces.", 3500)
		end
		return
	end
	if vigilarArena(inst, "sacristan", function(jj)
		quitar(inst, jj.ecos)
		jj.ecos = {}
		for i = 1, #PL().candelabros do
			encenderVela(inst, i)
		end
		inst:avisar("El Sacristán vuelve a la galería norte. Los candelabros arden de nuevo.", true)
	end) then
		return
	end
	if ahora() >= (j.apagar or 0) then
		j.apagar = ahora() + CFG.APAGAR_CADA
		local sp, mejor, dist = s:getPosition(), nil, math.huge
		for i = 1, #PL().candelabros do
			local v = vela(inst, i)
			if v and v:getId() == CFG.VELA_ON then
				local d = sp:getDistance(inst:pos(PL().candelabros[i]))
				if d < dist then mejor, dist = i, d end
			end
		end
		if mejor then
			local v = vela(inst, mejor)
			v:transform(CFG.VELA_OFF)
			v:setActionId(CFG.AID_CANDELABRO)
			inst:pos(PL().candelabros[mejor]):sendMagicEffect(CONST_ME_POFF)
			s:say("*sopla el candelabro*", TALKTYPE_MONSTER_SAY)
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("LUZ", "MUEVETE"), habilidad = "¡Vuelve a encender el candelabro!", ms = CFG.ECO_CADA, jugadores = inst:vivos() })
			Avisos.zona({ encuentro = inst:encuentro(), tipo = zona("LUZ", "AGRUPENSE"), ms = CFG.ECO_CADA, jugadores = inst:vivos(), casillas = { inst:pos(PL().candelabros[mejor]) } })
		end
	end
	if ahora() >= (j.ecosEn or 0) then
		j.ecosEn = ahora() + CFG.ECO_CADA
		for i = 1, #PL().candelabros do
			local v = vela(inst, i)
			if v and v:getId() == CFG.VELA_OFF and #inst:vivosDe(j.ecos) < CFG.ECOS_MAX then
				local e = inst:crear("Eco de la Abadia", PL().adds.ecos[i])
				if e then
					j.ecos[#j.ecos + 1] = e:getId()
					e:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
					local presa = inst:vivos()[1]
					if presa then
						Amenaza.sumar(e, presa, 20)
						e:selectTarget(presa)
					end
				end
			end
		end
	end
end
local function sacristanMuere(inst)
	local j = inst.datos.jefes.sacristan
	j.estado = "DERROTA"
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.ecos)
	inst.hecho.sacristan = true
	for i = 1, #PL().candelabros do
		encenderVela(inst, i)
	end
	barrera(inst, "sacristia", false)
	inst:hoguera("sacristia")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "El Sacristan", LOOK.sacristan, "La luz... no los detiene... solo los aleja...", 3000)
	inst:avisar("El Sacristán ha caído. La barricada de la sacristía, al oeste del claustro, cede.")
	botinJefe(inst, "El Sacristan", { 60, 120 }, { { CERA, 3, 100 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · El Campanero ─────────────────────────────────────────────────────────────────────────────────────────────
local ORDEN = { 1, 2, 3, 4, 3, 2, 1 }
local function franja(inst, n)
	local f, c, l = PL().franjas[n], PL().crucero, {}
	for y = c.y0, c.y1 do
		for x = f[1], f[2] do
			local p = inst:pos(x, y, c.z)
			if pisable(p) then
				l[#l + 1] = p
			end
		end
	end
	return l
end
local function tickCampanero(inst)
	local j, c = jefe(inst, "campanero")
	if not c or j.estado == "ESPERA" then
		if c and not j.presentado and #inst:en(PL().arenas.campanero) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Campanero", LOOK.campanero, "¡Vísperas! ¡Que se oiga hasta la costa!", 3500)
		end
		return
	end
	if vigilarArena(inst, "campanero", function(jj)
		jj.paso = 1
		barrera(inst, "crucero", false)
		inst:avisar("El Campanero vuelve a su cuerda. La puerta del crucero se abre.", true)
	end) then
		return
	end
	local cid = c:getId()
	if ahora() >= (j.badajo or 0) then
		j.badajo = ahora() + CFG.BADAJO_CADA
		local p, d = c:getPosition(), c:getDirection()
		local fx, fy = (d == DIRECTION_EAST and 1 or d == DIRECTION_WEST and -1 or 0), (d == DIRECTION_SOUTH and 1 or d == DIRECTION_NORTH and -1 or 0)
		local cas = {}
		for k = 1, 3 do
			for l = -1, 1 do
				local q = Position(p.x + fx * k + (fx == 0 and l or 0), p.y + fy * k + (fy == 0 and l or 0), p.z)
				if pisable(q) then cas[#cas + 1] = q end
			end
		end
		c:say("*alza el badajo*", TALKTYPE_MONSTER_SAY)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Badajo", ms = CFG.BADAJO_MS, jugadores = inst:vivos() })
		marcar(inst, cas, CFG.BADAJO_MS, "PELIGRO", golpeFijo(cid, { 90, 160 }, CONST_ME_GROUNDSHAKER))
	end
	if ahora() >= (j.tanido or 0) then
		local rapido = c:getHealth() <= c:getMaxHealth() * 0.4
		j.tanido = ahora() + (rapido and CFG.TANIDO_RAPIDO or CFG.TANIDO_CADA)
		local seguro = ORDEN[(j.paso or 1)]
		j.paso = (j.paso or 1) % #ORDEN + 1
		c:say("\161DOOONG!", TALKTYPE_MONSTER_YELL)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = ("Tañido: a la franja %d"):format(seguro), ms = CFG.TANIDO_MS, jugadores = inst:vivos() })
		for n = 1, 4 do
			if n == seguro then
				marcar(inst, franja(inst, n), CFG.TANIDO_MS, "SEGURO", nil)
			else
				marcar(inst, franja(inst, n), CFG.TANIDO_MS, "PELIGRO", golpeFijo(cid, { 120, 200 }, CONST_ME_SOUND_RED, COMBAT_ENERGYDAMAGE))
			end
		end
	end
	procesarMarcas(inst)
end
local function campaneroMuere(inst)
	local j = inst.datos.jefes.campanero
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	inst.hecho.campanero = true
	barrera(inst, "crucero", false)
	barrera(inst, "sala", false)
	inst:hoguera("pasillo")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "El Campanero", LOOK.campanero, "Ella... ya no... la oye...", 3000)
	inst:avisar("El Campanero ha caído. Al norte del crucero, el pasillo de la sala capitular está abierto.")
	botinJefe(inst, "El Campanero", { 80, 160 }, { { BRONCE, 2, 60 } }, 1)
	inst:objetivos()
end

-- ── J3 · Madre Sorda ──────────────────────────────────────────────────────────────────────────────────────────────
local function lampara(inst, i)
	local b = Tile(inst:pos(PL().braserosLampara[i]))
	return b and (b:getItemById(CFG.LAMPARA_ON) or b:getItemById(CFG.LAMPARA_OFF))
end
local function casillasLampara(inst, i)
	local l, c = {}, PL().lamparas[i]
	for dy = 0, 1 do
		for dx = 0, 1 do
			l[#l + 1] = inst:pos(c.x + dx, c.y + dy, c.z)
		end
	end
	return l
end
local function apagarLamparas(inst)
	for i = 1, #PL().lamparas do
		local b = lampara(inst, i)
		if b and b:getId() == CFG.LAMPARA_ON then
			b:transform(CFG.LAMPARA_OFF)
		end
	end
end
local function deslumbrado(inst, p)
	return (inst.datos.deslumbrado[p:getGuid()] or 0) > ahora()
end
local function cenizaQueCae(inst, m, conEco)
	local sala, cas, vistos = PL().sala, {}, {}
	local function add(p)
		local k = p.x .. "," .. p.y
		if not vistos[k] and pisable(p) then
			vistos[k] = true
			cas[#cas + 1] = p
		end
	end
	for _, p in ipairs(inst:en(PL().arenas.madre)) do
		add(p:getPosition())
	end
	for _ = 1, 4 do
		add(inst:pos(math.random(sala.x0, sala.x1), math.random(sala.y0 + 2, sala.y1), sala.z))
	end
	local mid = m:getId()
	marcar(inst, cas, CFG.CENIZA_MS, "PELIGRO", golpeFijo(mid, CFG.CENIZA_DANO, CONST_ME_POFF, COMBAT_DEATHDAMAGE))
	if conEco then
		-- el Eco: lo que ya viste vuelve, en las mismas casillas, 4 s después
		local copia = {}
		for _, p in ipairs(cas) do copia[#copia + 1] = Position(p.x, p.y, p.z) end
		local iid = inst.id
		addEvent(function()
			local i2 = Dungeon.abiertas[iid]
			if not i2 or not i2.datos.jefes.madre or i2.datos.jefes.madre.estado ~= "COMBATE" then return end
			Avisos.anunciar({ encuentro = i2:encuentro(), tipo = tipo("ECO", "MUEVETE"), habilidad = "Eco de la ceniza", ms = CFG.CENIZA_MS, jugadores = i2:vivos() })
			marcar(i2, copia, CFG.CENIZA_MS, zona("ECO", "SEPARENSE"), golpeFijo(mid, CFG.CENIZA_DANO, CONST_ME_POFF, COMBAT_DEATHDAMAGE))
		end, CFG.ECO_RETRASO - CFG.CENIZA_MS)
	end
end
-- Escala (regla 0.2.1): 2 jugadores → 1 lámpara de 1; 3 → 1 lámpara de 2; 4 → 2 lámparas de 1
local function lamparasPara(n)
	if n <= 2 then return 1, 1 elseif n == 3 then return 1, 2 end
	return 2, 1
end
local function empezarSalmodia(inst, j, m)
	local cuantas, necesita = lamparasPara(inst.tamano or 4)
	local disponibles = { 1, 2, 3, 4 }
	for i = #disponibles, 2, -1 do
		local k = math.random(i)
		disponibles[i], disponibles[k] = disponibles[k], disponibles[i]
	end
	j.salmodia = { fin = ahora() + CFG.SALMODIA_MS, lamparas = {}, necesita = necesita }
	for n = 1, cuantas do
		local i = disponibles[n]
		j.salmodia.lamparas[#j.salmodia.lamparas + 1] = i
		local b = lampara(inst, i)
		if b then b:transform(CFG.LAMPARA_ON) end
		Avisos.zona({ encuentro = inst:encuentro(), tipo = zona("A_LA_LUZ", "AGRUPENSE"), ms = CFG.SALMODIA_MS, jugadores = inst:vivos(), casillas = casillasLampara(inst, i) })
	end
	m:say("*salmodia con la voz de quien no se oye*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("A_LA_LUZ", "AGRUPENSE"), habilidad = necesita > 1 and "Salmodia de Ceniza: dos en la lámpara" or "Salmodia de Ceniza: alguien a cada lámpara", ms = CFG.SALMODIA_MS, jugadores = inst:vivos() })
	local function sorda(fuente)
		if fuente and fuente.isPlayer and fuente:isPlayer() then
			aviso(fuente, "La Madre Sorda no te oye.")
		end
		if j.salmodia then
			Combate.registrarInterrumpible(m, sorda)
		end
		return false
	end
	Combate.registrarInterrumpible(m, sorda)
end
local function terminarSalmodia(inst, j, m)
	local s = j.salmodia
	j.salmodia = nil
	Combate.quitarInterrumpible(m)
	local vacias = 0
	for _, i in ipairs(s.lamparas) do
		local dentro, en = 0, {}
		local set = {}
		for _, p in ipairs(casillasLampara(inst, i)) do set[p.x .. "," .. p.y] = true end
		for _, p in ipairs(inst:vivos()) do
			local q = p:getPosition()
			if set[q.x .. "," .. q.y] and not deslumbrado(inst, p) then
				dentro = dentro + 1
				en[#en + 1] = p
			end
		end
		if dentro >= s.necesita then
			for _, p in ipairs(en) do
				inst.datos.deslumbrado[p:getGuid()] = ahora() + CFG.DESLUMBRADO_MS
				p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
				aviso(p, ("Absorbes la luz de la lámpara. Deslumbrado %d s: no podrás absorber la siguiente."):format(CFG.DESLUMBRADO_MS / 1000))
			end
		else
			vacias = vacias + 1
		end
	end
	apagarLamparas(inst)
	for _ = 1, vacias do
		for _, p in ipairs(inst:vivos()) do
			doTargetCombatHealth(m, p, COMBAT_DEATHDAMAGE, -math.floor(p:getMaxHealth() * CFG.OLA_PCT / 100), -math.floor(p:getMaxHealth() * CFG.OLA_PCT / 100), CONST_ME_MORTAREA)
		end
		m:addHealth(math.floor(m:getMaxHealth() * 0.05))
	end
	if vacias > 0 then
		inst:avisar(("Una ola de ceniza barre la sala (%d lámpara%s sin nadie). La Madre Sorda se recupera."):format(vacias, vacias > 1 and "s" or ""))
	end
end
local function subirAgua(inst, si)
	local sala, y = PL().sala, PL().subeAgua
	for x = sala.x0, sala.x1 do
		local p = inst:pos(x, y, sala.z)
		local t = Tile(p)
		local g = t and t:getGround()
		if g then
			if si then
				for _, c in ipairs(t:getCreatures() or {}) do
					c:teleportTo(Position(p.x, p.y + 1, p.z), true)
				end
				g:transform(CFG.AGUA)
				p:sendMagicEffect(CONST_ME_WATERSPLASH)
			end
		end
	end
end
local function tickMadre(inst)
	local j, m = jefe(inst, "madre")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.madre) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Madre Sorda", LOOK.madre, "¿Quién canta? ...Nadie canta. Nadie.", 3500)
		end
		return
	end
	if vigilarArena(inst, "madre", function(jj)
		quitar(inst, jj.ahogados)
		jj.ahogados, jj.fase, jj.salmodia = {}, 1, nil
		apagarLamparas(inst)
		if m then Combate.quitarInterrumpible(m) end
		barrera(inst, "sala", false)
		inst:avisar("La Madre Sorda vuelve a su silencio. (El agua no baja: la sala sigue más estrecha.)", true)
	end) then
		return
	end
	local mid, pct = m:getId(), m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and pct <= 0.65 then
		j.fase, j.inmune = 2, ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "Madre Sorda", LOOK.madre, "¡SILENCIO!", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "¡Silencio! El agua sube", ms = CFG.TRANSICION_MS, jugadores = inst:vivos() })
		subirAgua(inst, true)
		local presa = sanador(inst)
		for i = 1, ((inst.tamano or 4) <= 2 and 1 or 2) do
			local a = inst:crear("Ahogado de la Sala", PL().adds.ahogadosSala[i])
			if a then
				j.ahogados[#j.ahogados + 1] = a:getId()
				a:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
				if presa then Amenaza.sumar(a, presa, 300); a:selectTarget(presa) end
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Los ahogados van a por " .. (presa and presa:getName() or "el grupo") .. ": mientras vivan, la Madre Sorda resiste", ms = 4000, jugadores = inst:vivos() })
	elseif j.fase == 2 and pct <= 0.30 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "Madre Sorda", LOOK.madre, "Lo oigo otra vez... lo que ya pasó... vuelve...", 3000)
	end
	if (j.inmune or 0) > ahora() then
		procesarMarcas(inst)
		return
	end
	if j.salmodia then
		if ahora() >= j.salmodia.fin then
			terminarSalmodia(inst, j, m)
		end
	elseif ahora() >= (j.salmodiaEn or 0) then
		j.salmodiaEn = ahora() + (j.fase == 3 and CFG.SALMODIA_RAPIDA or CFG.SALMODIA_CADA)
		empezarSalmodia(inst, j, m)
	end
	if ahora() >= (j.baculo or 0) then
		j.baculo = ahora() + (j.fase == 3 and CFG.BACULO_ENRAGE or CFG.BACULO_CADA)
		local t = m:getTarget()
		if t and t:isPlayer() then
			local tid = t:getId()
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", habilidad = "Golpe de báculo", ms = CFG.BACULO_MS, jugadores = { t } })
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "Golpe de báculo sobre " .. t:getName(), ms = CFG.BACULO_MS, jugadores = inst:vivos() })
			addEvent(function()
				local mm, v = Creature(mid), Player(tid)
				if mm and v and not inst:caido(v) and v:getPosition():getDistance(mm:getPosition()) <= 2 then
					Combate.golpe(mm, v, CFG.BACULO_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, { "muro" })
				end
			end, CFG.BACULO_MS)
		end
	end
	if ahora() >= (j.ceniza or 0) then
		j.ceniza = ahora() + CFG.CENIZA_CADA
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Ceniza que cae", ms = CFG.CENIZA_MS, jugadores = inst:vivos() })
		cenizaQueCae(inst, m, j.fase == 3)
	end
	procesarMarcas(inst)
end
local function madreMuere(inst)
	local j = inst.datos.jefes.madre
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.ahogados)
	apagarLamparas(inst)
	inst.hecho.madre = true
	barrera(inst, "sala", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Madre Sorda", LOOK.madre, "...ya no los oigo... ¿siguen cantando?...", 3500)
	Cine.escena(vivos, { { en = 3000, franjas = true }, { en = 3200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 7000, franjas = false } })
	botinJefe(inst, "Madre Sorda", { 150, 300 }, { { BRONCE, 3, 100 }, { CERA, 4, 100 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(vivos) do
		if Pistas then
			Pistas.LISTA.diario = DIARIO
			Pistas.dar(p, "diario")
		end
	end
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("abadia", inst) end
	inst:avisar(("La Madre Sorda ha caído (%d min, %d caídas). El portal de salida está en la sala: la abadía se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	sacristan = function(inst, j)
		j.apagar, j.ecosEn = ahora() + 8000, ahora() + 8000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Apaga un candelabro", ms = 8000, jugadores = inst:vivos() })
		inst:avisar("Donde hay luz, no hay ceniza: si un candelabro se apaga, úsalo para encenderlo.")
	end,
	campanero = function(inst, j)
		barrera(inst, "crucero", true)
		j.tanido, j.badajo, j.paso = ahora() + 5000, ahora() + 8000, 1
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tañido", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta del crucero se cierra. Cuando suene la campana, busca la franja verde.")
	end,
	madre = function(inst, j)
		barrera(inst, "sala", true)
		j.fase, j.ceniza, j.baculo, j.salmodiaEn = 1, ahora() + 4000, ahora() + 6000, ahora() + 12000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Salmodia de Ceniza", ms = 12000, jugadores = inst:vivos() })
		inst:avisar("La puerta de la sala capitular se cierra detrás de ustedes.")
	end,
}
local MUERTE = { sacristan = sacristanMuere, campanero = campaneroMuere, madre = madreMuere }

local jefeDanio = CreatureEvent("AbadiaJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "sacristan" or inst.hecho.s1) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if clave == "madre" then
					if (j.inmune or 0) > ahora() then
						return 0, primaryType, 0, secondaryType
					end
					if #inst:vivosDe(j.ahogados) > 0 then
						return math.floor(primaryDamage * 0.7), primaryType, math.floor(secondaryDamage * 0.7), secondaryType
					end
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("AbadiaJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then
		return true
	end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then
				logger.error("[Abadia] muerte de {}: {}", clave, tostring(err))
			end
		end
	end
	return true
end
jefeMuerte:register()

local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		inst:avisar("La galería está despejada. En el norte del claustro, el Sacristán se gira hacia los candelabros.")
		inst:objetivos()
	end
	if h.sacristan and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") and inst:packMuerto("P5") then
		h.s2 = true
		barrera(inst, "crucero", false)
		inst:avisar("La nave está despejada: la puerta del crucero se abre. Arriba, una campana empieza a sonar sola.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.relicario and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("El relicario es suyo: el cofre ya se puede abrir.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	for clave, j in pairs(inst.datos.jefes) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			local sitio = inst:pos(PL().P[clave])
			if c:getTarget() and (clave ~= "sacristan" or inst.hecho.s1) then
				j.estado = "COMBATE"
				INICIO[clave](inst, j)
			elseif c:getPosition():getDistance(sitio) > 1 then
				c:teleportTo(sitio, true)
			end
		end
	end
end
local function tick(inst)
	revisar(inst)
	vigilarEspera(inst)
	for _, k in ipairs({ "P1", "P2", "P3" }) do
		for _, c in ipairs(inst:vivosDe(inst.packs[k])) do
			if c:getName() == "Hermana de la Abadia" then
				Cenagal = Cenagal or {}
				if Cenagal.salmodia then Cenagal.salmodia(c, inst:vivos(), inst:encuentro(), 15) end
			end
		end
	end
	if not inst.hecho.sacristan then tickSacristan(inst) end
	if inst.hecho.s2 and not inst.hecho.campanero then tickCampanero(inst) end
	if inst.hecho.campanero and not inst.hecho.madre then tickMadre(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if not inst.datos.relicario then inst:pos(PL().P.palanca):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
		if inst.datos.jefes.sacristan and inst.datos.jefes.sacristan.estado == "COMBATE" then
			for i = 1, #PL().candelabros do
				local v = vela(inst, i)
				if v and v:getId() == CFG.VELA_OFF then inst:pos(PL().candelabros[i]):sendMagicEffect(CONST_ME_MAGIC_RED) end
			end
		end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.deslumbrado = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ sacristan = "El Sacristan", campanero = "El Campanero", madre = "Madre Sorda" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("AbadiaJefeDanio")
			m:registerEvent("AbadiaJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", ecos = {}, ahogados = {}, fase = 1 }
		end
	end
	for _, b in ipairs({ "sacristia", "crucero", "sala" }) do
		barrera(inst, b, true)
	end
	for _, c in ipairs(pl.candelabros) do
		local v = Game.createItem(CFG.VELA_ON, 1, inst:pos(c))
		if v then v:setActionId(CFG.AID_CANDELABRO) end
	end
	local function conAid(r, id, aid)
		local p = inst:pos(r)
		local t = Tile(p)
		local it = t and t:getItemById(id) or Game.createItem(id, 1, p)
		if it then it:setActionId(aid) else logger.error("[Abadia] falta {} en {}", id, p:toString()) end
	end
	conAid(pl.P.palanca, CFG.PALANCA, CFG.AID_PALANCA)
	conAid(pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Limpia la galería del claustro", h.s1 }, { "Derrota al Sacristán", h.sacristan },
		{ "Baja a la nave y despéjala", h.s2 }, { "Derrota al Campanero", h.campanero }, { "Derrota a la Madre Sorda", h.madre },
	}
	if inst.datos.relicario then l[#l + 1] = { "Opcional: el relicario", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = CenagalPlano and CenagalPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 26, 30 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Bajo el agua todavía cantan. Ella ya no los oye. Tres jefes, ~25 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Penitente de la Abadia", { lookType = 57, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 } },
		{ "Hermana de la Abadia", { lookType = 58 } }, { "Ahogado de la Nave", { lookType = 311 } }, { "Eco de Ceniza", { lookType = 2014 } },
	},
	jefe = { "Madre Sorda", { lookType = LOOK.madre }, "Lámparas que hay que ocupar · el agua sube · lo que ya pasó vuelve" },
	encuentros = { "El Sacristán (el Claustro)", "El Campanero (el Crucero)", "Madre Sorda (la Sala capitular)" },
	botin = {},
	entrar = function(grupo) Abadia.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Abadia.FICHA = FICHA

function Abadia.disponible()
	return Abadia.activa == true
end
function Abadia.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("abadia") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Abadía Sumergida. Escribe !salir para volver; el portal del campanario te devuelve a la última hoguera.")
	end
	Dungeon.entrar("abadia", grupo)
end
function Abadia.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "abadia" and Dungeon.salir(player)
end

local arranque = GlobalEvent("AbadiaArranque")
function arranque.onStartup()
	local portal = sitio("portal_abadia")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de Cenagal sin publicar: la dungeon no existe todavía
	end
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	local salida = sitio("salida_abadia")
	Dungeon.definir("abadia", {
		plantilla = "abadia.otbm", filas = { 24, 26 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = salida, duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, sacristia = PL().P.hoguera2, pasillo = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Abadia.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza y Gorruk: la Abadía se engancha a la pregunta de la Fortaleza
	if Fortaleza and Fortaleza.salir and not Fortaleza._conAbadia then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Abadia.salir(p) end
		Fortaleza._conAbadia = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Abadia.activa and not Dungeon.volver(player, "abadia") then
		Sala.pedir(player, FICHA)
	end
	return true
end
portalEv.onStepIn = entrarPortal
portalEv:type("stepin")
portalEv:aid(CFG.AID_PORTAL)
PortalesUso = PortalesUso or {} -- viaje.lua: el portal no se atraviesa, se usa (clic) y llama a esto
PortalesUso[CFG.AID_PORTAL] = entrarPortal
portalEv:register()

local salidaEv = MoveEvent()
function salidaEv.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then Dungeon.salir(player) end
	return true
end
salidaEv:type("stepin")
salidaEv:aid(CFG.AID_SALIDA)
salidaEv:register()

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local inst = Dungeon.instEn(player:getPosition())
	if not inst or inst.tipo ~= "abadia" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	if aid == CFG.AID_CANDELABRO then
		if item:getId() == CFG.VELA_ON then
			aviso(player, "El candelabro arde. Mientras tenga luz, la ceniza no se acerca.")
			return true
		end
		local pos = item:getPosition()
		if player:getPosition():getDistance(pos) > 1 then
			aviso(player, "Acércate al candelabro.")
			return true
		end
		Lanzamiento.iniciar(player, nil, 0, "Encendiendo el candelabro", 2000, function(p)
			local t = Tile(pos)
			local v = t and t:getItemById(CFG.VELA_OFF)
			if v then
				v:transform(CFG.VELA_ON)
				v:setActionId(CFG.AID_CANDELABRO)
				pos:sendMagicEffect(CONST_ME_FIREAREA)
				inst:avisar(p:getName() .. " vuelve a encender un candelabro.")
			end
		end)
	elseif aid == CFG.AID_PALANCA then
		if item:getId() == CFG.PALANCA then
			item:transform(CFG.PALANCA_ON)
			local t = Tile(inst:pos(pl.P.puertaRelicario))
			local puerta = t and t:getItemById(CFG.PUERTA_RELICARIO)
			if puerta then puerta:transform(CFG.PUERTA_RELICARIO_ABIERTA) end
			inst.datos.relicario = true
			inst:avisar("Algo cruje al norte del claustro: la puerta del relicario se abre.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los penitentes rezan delante del cofre y no te dejan acercarte.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte del relicario.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(80, 160), inst, "Relicario")
			entregar(player, CERA, math.random(2, 4), inst, "Relicario")
			if math.random(100) <= 35 then entregar(player, BRONCE, 1, inst, "Relicario") end
			player:popupFYI(Cine.limpio("Entre los cirios del relicario, una hoja doblada:\n\n«Hermano tornero: la lámpara volvió a temblar a completas. "
				.. "Mandé mirar el faro desde la torre del peaje y también temblaba. No se lo digas a la Madre. Ya no quiere oír nada.»"))
			item:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_CANDELABRO, CFG.AID_PALANCA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !abadia ...: SOLO PRUEBAS (MODO_PRUEBAS y los «Qa …» del Canary aislado), como !fortaleza.
--   !abadia limpiar P1|…|Op · jefe sacristan|campanero|madre N · ir NOMBRE · estado
local prueba = TalkAction("!abadia")
function prueba.onSay(player, words, param)
	if not MODO_PRUEBAS or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "abadia" then
		aviso(player, "Primero entra a la abadía.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	if que == "limpiar" and inst.packs[a] then
		quitar(inst, inst.packs[a])
	elseif que == "jefe" and inst.datos.jefes[a] and tonumber(b) then
		local c = Creature(inst.datos.jefes[a].id)
		if c then c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth()) end
	elseif que == "ir" and PL().P[a] then
		player:teleportTo(inst:pos(PL().P[a]))
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%"
		end
		table.sort(partes)
		aviso(player, ("abadia copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !abadia limpiar P1 | jefe madre 40 | ir madre | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
