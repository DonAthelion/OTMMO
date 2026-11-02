-- El Bastión del Campanario Hundido: dungeon INSTANCIADA de la Costa de las Campanas (nivel 36-40, de 2 a 4). Diseño:
-- vault OT-MMO/mapas/costa-campanas/plano.md §6 (decisiones del usuario: Neral hombre vivo, 3 fases de luces; con dos
-- jugadores la campana suena sola). Plantilla: bastion.otbm (tools/map-editor/scripts/construir_bastion.mts, que
-- escribe los puntos en bastion/plano.lua → BastionPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer
-- y reaparecer, cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio.
--
--   1. z7 · la Puerta de Mar: P1 (muelle) y P2 (patio) → rastrillo → J1 Brea en la Dársena: «Barriles de brea» por
--      carriles (marca el carril 1,5 s y el barril baja una fila cada 0,8 s; deja brea que frena 8 s) y Garfio al más
--      lejano (lo arrastra y 2 s después 45 %). Al 50 %, ¡Abordaje! (2 raqueros). Bajo el 50 %, dos carriles cada 12 s.
--      [palanca → Bodega del Raque, opcional: 3 guardias, cofre y Teodoro] → trampilla al archivo.
--   2. z8 · el Archivo Ahogado: P3 (legajos) y P4 (galería) → reja → J2 el Archivero: «Rumbos» (dicta 3 rumbos, uno por
--      segundo; luego 3 golpes de tinta cada 4,5 s: toda la sala recibe 40 % salvo la franja dictada en ese turno; nunca
--      dos rumbos opuestos seguidos) y Sello de lacre (SEPÁRENSE). Al 50 %: 2 Ecos; bajo el 50 %: 4 rumbos, solo de palabra.
--   3. z9 · la Torre Volcada: P5 (fuste) y P6 (rellano) → J3 Capitán Neral en la Cámara de la Campana: «Luces falsas»
--      cada 30 s con la barra Rompiente: quien no está en el cuarto del farol verdadero recibe 45 % y es empujado 2
--      casillas a la brecha (caer = foso del piso 10 y escala de vuelta); quien está con un farol falso, 60 % y
--      Encallado 3 s. Fase 1 (100-60): el verdadero es blanco. Fase 2 (60-30): iguales; la campana toca sola «tres y
--      uno» y solo el verdadero late con cada golpe. Fase 3 (< 30): Neral arranca el badajo y alguien tiene que TOCAR la
--      campana (usarla, 2 s) para que el verdadero se delate. Con dos jugadores: 2 faroles y la campana suena sola.
-- Inerte hasta que exista el mapa de la Costa (la casilla del portal de la Escollera) Y la plantilla en
-- data-canary/world/otmmo/instancias/bastion.otbm: antes no registra la dungeon.
-- Avisos nuevos (RUMBO, ¡TOCA!, CONTROLA): el servidor los usa solo si Avisos.TIPOS los conoce; si no, MUÉVETE /
-- INTERRUMPE / AGRÚPENSE, que el cliente publicado ya pinta.

Bastion = {}

local CFG = {
	AID_PORTAL = 45330, AID_SALIDA = 45331, AID_PALANCA = 45332, AID_COFRE = 45333, AID_CAMPANA = 45334, AID_ESCALA = 45335,
	ITEM_PORTAL = 1949, PALANCA = 2772, PALANCA_ON = 2773, PUERTA = 1631, PUERTA_ABIERTA = 1633, COFRE = 2472,
	POSTE = 2107, POSTE_ON = 2108,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 55 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47245, ST_TEODORO = 47243,
	-- Brea
	BARRIL_CADA = 14000, BARRIL_RAPIDO = 12000, BARRIL_AVISO = 1500, BARRIL_FILA = 800, BARRIL_PCT = 30, BREA_MS = 8000,
	GARFIO_BREA = 18000, GARFIO_GOLPE = { 42, 48 },
	-- Archivero
	RUMBOS_CADA = 30000, TINTA_CADA = 4500, TINTA_PCT = 40, SELLO_CADA = 20000, SELLO_MS = 2000, SELLO_DANO = { 120, 200 },
	-- Neral
	LUCES_CADA = 30000, LUCES_RAPIDAS = 25000, ROMPIENTE_1 = 5000, ROMPIENTE_2 = 7000, OLA_PCT = 45, FALSO_PCT = 60, ENCALLADO_MS = 3000,
	GARFIO_NERAL = 16000, GARFIO_ENRAGE = 12000, TRANSICION_MS = 3000,
}
local NOMBRE = "El Bastión del Campanario Hundido"
local LOOK = { brea = 155, archivero = 235, neral = 151 }
local ORO, BRONCE = 3031, 21755

local function PL()
	return BastionPlano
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

-- Bono diario (decisión del 23-oct, fórmula de la Fortaleza v2): 0,225 × 27 500/h ≈ 6 200 a nivel 36-40; la mitad hasta el 43.
local function bonoXp(nivel)
	if nivel < 34 then return 0 end
	local factor = nivel <= 40 and 1 or (nivel <= 43 and 0.5 or 0)
	return math.floor(0.225 * 27500 * factor / 50 + 0.5) * 50
end
Bastion.bonoXp = bonoXp

-- Botín: piezas de nivel 38 de la Costa (scripts/generar-items.py, AJUSTES_COSTA), calidad de Equipo.
local BOTIN = {
	[4] = { { 7402, "mandoble de Neral" }, { 3391, "yelmo del Bastión" }, { 8050, "peto del Campanario" }, { 645, "grebas del Bastión" }, { 6131, "escudo del Campanario" } },
	[2] = { { 8084, "vara de la Rompiente" }, { 9103, "sombrero del Archivero" }, { 10438, "manto de las nueve cadencias" }, { 822, "calzas de las Cadencias" } },
	[1] = { { 8092, "varita de la cadencia" }, { 9103, "sombrero del Archivero" }, { 10438, "manto de las nueve cadencias" }, { 822, "calzas de las Cadencias" } },
	[3] = { { 8027, "arco de la Liga" }, { 10384, "coraza de la Rompiente" }, { 6096, "sombrero de la Rompiente" }, { 24404, "perneras de la Rompiente" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 3554, "botas de la Escollera" }, { 3014, "amuleto de las nueve cadencias" }, { 3006, "anillo de Neral" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Bastión del Campanario Hundido", { pieza[1] } })
	end
end
local CARTA = {
	storage = 47304, item = 2821, nombre = "Carta de las Nueve Cadencias",
	descripcion = "«Nueve fuegos para una sola costa del mundo. Cada uno con su voz, para que ningun piloto confunda uno con otro.» "
		.. "«Vigilia: tres y uno. Las demas cadencias, al margen.» Ocho lineas tachadas con una tinta gris que no mancha. "
		.. "«Todas las demoras al cabo. Si un fuego calla, que los otros ocho lo sostengan.» Al pie, otra letra, reciente: "
		.. "«Ocho tachadas. Queda una. Precio: el doble.» — N.",
	aviso = "Entre la casaca del Capitán Neral, envuelta en hule, hay una carta antigua: la Carta de las Nueve Cadencias.",
}
local INDICE = {
	storage = 47305, item = 2821, nombre = "Índice del Archivo",
	descripcion = "Un cuaderno de tapas hinchadas por el agua. La última entrada: «Carta de las Nueve Cadencias. Llevada a la cámara "
		.. "de la campana por orden del capitán.»",
	aviso = "El Archivero deja caer su índice: alguien se llevó la carta a la cámara de la campana.",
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
local function pista(p, clave, def)
	if Pistas then
		Pistas.LISTA[clave] = def
		Pistas.dar(p, clave)
	end
end

-- ── Utilidades ────────────────────────────────────────────────────────────────────────────────────────────────────
local function barrera(inst, nombre, si)
	local empuje = ({ rastrillo = { 0, 1 }, casa = { -1, 0 }, archivo = { 0, -1 }, capilla = { 1, 0 }, camara = { 1, 0 } })[nombre]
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
			if m.golpe then
				local tocadas = {}
				for _, p in ipairs(m.casillas) do
					tocadas[p.x .. "," .. p.y .. "," .. p.z] = true
					p:sendMagicEffect(CONST_ME_MORTAREA)
				end
				for _, j in ipairs(inst:vivos()) do
					local q = j:getPosition()
					if tocadas[q.x .. "," .. q.y .. "," .. q.z] then
						m.golpe(j)
					end
				end
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.datos.marcas = quedan
end
-- cola de sucesos con hora (el tick de dungeon.lua va cada 500 ms)
local function luego(inst, ms, fn)
	inst.datos.cola[#inst.datos.cola + 1] = { en = ahora() + ms, fn = fn }
end
local function procesarCola(inst)
	local quedan, toca = {}, {}
	for _, e in ipairs(inst.datos.cola) do
		if ahora() >= e.en then toca[#toca + 1] = e else quedan[#quedan + 1] = e end
	end
	inst.datos.cola = quedan
	for _, e in ipairs(toca) do
		local ok, err = pcall(e.fn)
		if not ok then logger.error("[Bastion] suceso: {}", tostring(err)) end
	end
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)
end
local function pct(p, n)
	return math.floor(p:getMaxHealth() * n / 100)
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
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	if c then
		c:addHealth(c:getMaxHealth() - c:getHealth())
		c:teleportTo(inst:pos(PL().P[clave]))
		Combate.quitarInterrumpible(c)
	end
	if alReiniciar then
		alReiniciar(j)
	end
end
local function enFoso(inst)
	local f = PL().P.foso
	return #inst:en({ x0 = f.x - 6, y0 = f.y - 4, x1 = f.x + 6, y1 = f.y + 4, z = f.z }) > 0
end
local function vigilarArena(inst, clave, alReiniciar)
	local j = inst.datos.jefes[clave]
	-- quien cayó por la brecha al foso sigue en el encuentro (vuelve por la escala en ≈ 10 s)
	if #inst:en(PL().arenas[clave]) > 0 or (clave == "neral" and enFoso(inst)) then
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
local function porVocacion(inst, base)
	for _, p in ipairs(inst:vivos()) do
		if p:getVocation():getBaseId() == base then
			return p
		end
	end
end
local function sanador(inst)
	return Combate.sanadorDe(inst:vivos()) or inst:vivos()[1] -- por rama o rol (combate.lua): también el Bardo de Himno
end
local function adds(inst, j, nombre, lista, n, presa)
	for i = 1, n do
		local a = inst:crear(nombre, lista[i])
		if a then
			j.adds[#j.adds + 1] = a:getId()
			a:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
			if presa then Amenaza.sumar(a, presa, 300); a:selectTarget(presa) end
		end
	end
end
local function rect(r)
	local l = {}
	for y = r.y0, r.y1 do
		for x = r.x0, r.x1 do
			l[#l + 1] = { x, y }
		end
	end
	return l
end
local function dentroR(r, x, y)
	return x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1
end
-- garfio de jefe: arrastra al lado y, 2 s después, golpe del % si sigue a 2 casillas
local function garfioJefe(inst, m, v)
	if not (Costa and Costa.garfio) then return end
	Costa.garfio(m, v, inst:encuentro(), 12)
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "Garfio sobre " .. v:getName(), ms = 3500, jugadores = inst:vivos() })
	local mid, vid = m:getId(), v:getId()
	addEvent(function()
		local mm, vv = Creature(mid), Player(vid)
		if mm and vv and not inst:caido(vv) and vv:getPosition():getDistance(mm:getPosition()) <= 2 then
			Combate.golpe(mm, vv, CFG.GARFIO_GOLPE, COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD, { "muro" })
		end
	end, 3500)
end
local function masLejos(inst, m)
	local tanque, mejor, d = m:getTarget(), nil, -1
	for _, p in ipairs(inst:vivos()) do
		local dd = p:getPosition():getDistance(m:getPosition())
		if (not tanque or p:getId() ~= tanque:getId()) and dd > d then mejor, d = p, dd end
	end
	return mejor or tanque
end

-- ── J1 · Brea (la Dársena) ────────────────────────────────────────────────────────────────────────────────────────
local function frenar(p)
	local c = Condition(CONDITION_PARALYZE)
	c:setParameter(CONDITION_PARAM_TICKS, 1500)
	c:setFormula(-0.5, 0, -0.5, 0)
	p:addCondition(c)
end
local function rodarBarril(inst, carril)
	local d, c = PL().darsena, PL().carriles[carril]
	local cas = {}
	for y = d.y0, d.y1 do
		for x = c[1], c[2] do cas[#cas + 1] = inst:pos(x, y, d.z) end
	end
	marcar(inst, cas, CFG.BARRIL_AVISO, "PELIGRO", nil)
	local iid = inst.id
	for k = 0, d.y1 - d.y0 do
		addEvent(function()
			local i2 = Dungeon.abiertas[iid]
			local j = i2 and i2.datos.jefes.brea
			if not j or j.estado ~= "COMBATE" then return end
			local m = Creature(j.id)
			for x = c[1], c[2] do
				local p = i2:pos(x, d.y0 + k, d.z)
				p:sendMagicEffect(k == d.y1 - d.y0 and CONST_ME_WATERSPLASH or CONST_ME_GROUNDSHAKER)
				i2.datos.brea[p.x .. "," .. p.y] = ahora() + CFG.BREA_MS
				local t = Tile(p)
				for _, cr in ipairs(t and t:getCreatures() or {}) do
					if cr:isPlayer() and not i2:caido(cr) then
						doTargetCombatHealth(m or cr, cr, COMBAT_PHYSICALDAMAGE, -pct(cr, CFG.BARRIL_PCT), -pct(cr, CFG.BARRIL_PCT), CONST_ME_EXPLOSIONHIT)
						local atras = Position(p.x, p.y + 1, p.z)
						if pisable(atras) then cr:teleportTo(atras, true) end
					end
				end
			end
		end, CFG.BARRIL_AVISO + k * CFG.BARRIL_FILA)
	end
end
local function tickBrea(inst)
	local j, m = jefe(inst, "brea")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.brea) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Brea", LOOK.brea, "¿Visitas en la dársena? Que rueden los barriles.", 3500)
		end
		return
	end
	if vigilarArena(inst, "brea", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase = {}, 1
		inst.datos.brea = {}
		inst:avisar("Brea vuelve a su rampa de barriles.", true)
	end) then
		return
	end
	local vivos = #inst:vivos()
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.5 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "Brea", LOOK.brea, "¡Abordaje!", 2000)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "¡Abordaje! Raqueros por el este", ms = 2500, jugadores = inst:vivos() })
		adds(inst, j, "Raquero de Abordaje", PL().adds.brea, (inst.tamano or 4) <= 2 and 1 or 2, sanador(inst))
	end
	if ahora() >= (j.barril or 0) then
		j.barril = ahora() + (j.fase == 2 and CFG.BARRIL_RAPIDO or CFG.BARRIL_CADA)
		local n = (j.fase == 2 and (inst.tamano or 4) > 2) and 2 or 1
		local libres = { 1, 2, 3, 4 }
		for i = #libres, 2, -1 do local k = math.random(i); libres[i], libres[k] = libres[k], libres[i] end
		m:say("*empuja un barril de brea*", TALKTYPE_MONSTER_SAY)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = n > 1 and "Barriles de brea: dos carriles" or "Barril de brea: sal del carril", ms = CFG.BARRIL_AVISO, jugadores = inst:vivos() })
		for i = 1, n do rodarBarril(inst, libres[i]) end
	end
	if ahora() >= (j.garfio or 0) and vivos > 1 then
		j.garfio = ahora() + CFG.GARFIO_BREA
		local v = masLejos(inst, m)
		if v then garfioJefe(inst, m, v) end
	end
	-- la brea frena a quien la pisa
	for _, p in ipairs(inst:vivos()) do
		local q = p:getPosition()
		if (inst.datos.brea[q.x .. "," .. q.y] or 0) > ahora() then frenar(p) end
	end
	procesarMarcas(inst)
end
local function breaMuere(inst)
	local j = inst.datos.jefes.brea
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.brea = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.brea = true
	barrera(inst, "casa", false)
	inst:hoguera("casa")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "Brea", LOOK.brea, "El capitán... os hará encallar a todos...", 3000)
	inst:avisar("Brea ha caído. La pasarela de la casa de botes, al este de la dársena, está abierta.")
	botinJefe(inst, "Brea", { 60, 120 }, { { BRONCE, 1, 25 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · El Archivero (la Sala de las Cartas) ─────────────────────────────────────────────────────────────────────
local OPUESTO = { Norte = "Sur", Sur = "Norte", Este = "Oeste", Oeste = "Este" }
local NOMBRES = { "Norte", "Sur", "Este", "Oeste" }
local function franjaRumbo(inst, n)
	local l = {}
	for _, c in ipairs(rect(PL().rumbos[n])) do
		local p = inst:pos(c[1], c[2], 8)
		if pisable(p) then l[#l + 1] = p end
	end
	return l
end
local function tickArchivero(inst)
	local j, m = jefe(inst, "archivero")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.archivero) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Archivero", LOOK.archivero, "Rumbo... y demora. Anoten. Nadie anota ya.", 3500)
		end
		return
	end
	if vigilarArena(inst, "archivero", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase = {}, 1
		barrera(inst, "archivo", false)
		inst:avisar("El Archivero vuelve a sus legajos. La reja se abre.", true)
	end) then
		return
	end
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.5 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "El Archivero", LOOK.archivero, "La guarnición... a sus puestos...", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Salen los ecos de la guarnición", ms = 2500, jugadores = inst:vivos() })
		adds(inst, j, "Eco del Archivo", PL().adds.archivero, (inst.tamano or 4) <= 2 and 1 or 2, sanador(inst))
	end
	if ahora() >= (j.rumbos or 0) then
		j.rumbos = ahora() + CFG.RUMBOS_CADA
		local n, seq = j.fase == 2 and 4 or 3, {}
		for i = 1, n do
			local r
			repeat r = NOMBRES[math.random(4)] until i == 1 or r ~= OPUESTO[seq[i - 1]]
			seq[i] = r
		end
		local soloPalabra = j.fase == 2
		for i, r in ipairs(seq) do
			luego(inst, (i - 1) * 1000, function()
				local mm = Creature(j.id)
				if not mm or j.estado ~= "COMBATE" then return end
				mm:say(("\161%s!"):format(r), TALKTYPE_MONSTER_YELL)
				Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("RUMBO", "MUEVETE"), habilidad = ("Rumbo %d: %s"):format(i, r), ms = 1000, jugadores = inst:vivos() })
				if not soloPalabra then
					for _, p in ipairs(franjaRumbo(inst, r)) do p:sendMagicEffect(CONST_ME_MAGIC_BLUE) end
				end
			end)
		end
		local inicio = n * 1000 + 2000
		for i, r in ipairs(seq) do
			luego(inst, inicio + (i - 1) * CFG.TINTA_CADA, function()
				local mm = Creature(j.id)
				if not mm or j.estado ~= "COMBATE" then return end
				local salvo = {}
				for _, p in ipairs(franjaRumbo(inst, r)) do salvo[p.x .. "," .. p.y] = true end
				mm:say("*la tinta de ceniza inunda la sala*", TALKTYPE_MONSTER_SAY)
				for _, p in ipairs(inst:en(PL().arenas.archivero)) do
					local q = p:getPosition()
					if not salvo[q.x .. "," .. q.y] and not inst:caido(p) then
						doTargetCombatHealth(mm, p, COMBAT_DEATHDAMAGE, -pct(p, CFG.TINTA_PCT), -pct(p, CFG.TINTA_PCT), CONST_ME_MORTAREA)
					end
				end
				for _, p in ipairs(franjaRumbo(inst, r)) do p:sendMagicEffect(CONST_ME_HOLYDAMAGE) end
			end)
		end
	end
	if ahora() >= (j.sello or 0) and #inst:vivos() > 1 then
		j.sello = ahora() + CFG.SELLO_CADA
		local centros = {}
		for _, p in ipairs(inst:vivos()) do centros[#centros + 1] = { id = p:getId(), pos = p:getPosition() } end
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "SEPARENSE", habilidad = "Sello de lacre", ms = CFG.SELLO_MS, jugadores = inst:vivos() })
		for _, c in ipairs(centros) do
			local cas = {}
			for dy = -1, 1 do for dx = -1, 1 do cas[#cas + 1] = Position(c.pos.x + dx, c.pos.y + dy, c.pos.z) end end
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = CFG.SELLO_MS, jugadores = inst:vivos(), casillas = cas })
		end
		luego(inst, CFG.SELLO_MS, function()
			local mm = Creature(j.id)
			for _, c in ipairs(centros) do
				for _, p in ipairs(inst:vivos()) do
					local q = p:getPosition()
					if p:getId() ~= c.id and math.abs(q.x - c.pos.x) <= 1 and math.abs(q.y - c.pos.y) <= 1 and q.z == c.pos.z then
						doTargetCombatHealth(mm or p, p, COMBAT_FIREDAMAGE, -CFG.SELLO_DANO[1], -CFG.SELLO_DANO[2], CONST_ME_FIREAREA)
					end
				end
			end
		end)
	end
	procesarMarcas(inst)
end
local function archiveroMuere(inst)
	local j = inst.datos.jefes.archivero
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.archivero = true
	barrera(inst, "archivo", false)
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "El Archivero", LOOK.archivero, "La carta... a la cámara... por orden del capitán...", 3000)
	inst:avisar("El Archivero ha caído. Al oeste de la sala, la Capilla de los Ahogados está abierta: allí se baja a la torre.")
	for _, p in ipairs(inst:vivos()) do pista(p, "indice_archivo", INDICE) end
	botinJefe(inst, "El Archivero", { 80, 150 }, { { BRONCE, 1, 40 } }, 1)
	inst:objetivos()
end

-- ── J3 · Capitán Neral (la Cámara de la Campana) ──────────────────────────────────────────────────────────────────
local function cuartoDe(inst, p)
	local x, y = inst:rel(p:getPosition())
	for i, q in ipairs(PL().cuartos) do
		if dentroR(q, x, y) then return i end
	end
end
local function poste(inst, i)
	local t = Tile(inst:pos(PL().faroles[i]))
	return t and (t:getItemById(CFG.POSTE) or t:getItemById(CFG.POSTE_ON))
end
local function apagarPostes(inst)
	for i = 1, #PL().faroles do
		local it = poste(inst, i)
		if it and it:getId() == CFG.POSTE_ON then it:transform(CFG.POSTE) end
	end
end
local function latido(inst, j)
	-- un golpe de campana: el verdadero late; los falsos parpadean sin ritmo
	local l = j.luces
	if not l then return end
	inst:pos(PL().faroles[l.verdadero]):sendMagicEffect(CONST_ME_HOLYAREA)
	for _, i in ipairs(l.falsos) do
		local p = inst:pos(PL().faroles[i])
		luego(inst, math.random(0, 2) * 500, function() p:sendMagicEffect(CONST_ME_FIREATTACK) end)
	end
end
local function tresYUno(inst, j)
	for _, t in ipairs({ 300, 800, 1300, 2300 }) do
		luego(inst, t, function()
			local m = Creature(j.id)
			if not m or not j.luces then return end
			inst:pos(PL().P.campana):sendMagicEffect(CONST_ME_SOUND_YELLOW)
			m:say("\161DONG!", TALKTYPE_MONSTER_YELL)
			latido(inst, j)
		end)
	end
end
local function lucesPara(n)
	return n <= 2 and 2 or 3
end
local function empezarLuces(inst, j, m)
	local n = lucesPara(inst.tamano or 4)
	local orden = { 1, 2, 3, 4 }
	for i = #orden, 2, -1 do local k = math.random(i); orden[i], orden[k] = orden[k], orden[i] end
	local l = { verdadero = orden[1], falsos = {}, fin = ahora() + (j.fase == 1 and CFG.ROMPIENTE_1 or CFG.ROMPIENTE_2), tocada = false }
	for i = 2, n do l.falsos[#l.falsos + 1] = orden[i] end
	j.luces = l
	for _, i in ipairs(orden) do
		local it = poste(inst, i)
		local encendido = i == l.verdadero
		for _, f in ipairs(l.falsos) do if f == i then encendido = true end end
		if it and encendido then it:transform(CFG.POSTE_ON) end
	end
	local ms = l.fin - ahora()
	m:say(j.fase == 1 and "*enciende sus faroles*" or "*todos los faroles brillan igual*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("A_LA_LUZ", "AGRUPENSE"), habilidad = "Rompiente: al cuarto del farol verdadero", ms = ms, jugadores = inst:vivos() })
	if j.fase == 1 then
		-- presentación: el verdadero es blanco y los falsos, anaranjados; su cuarto se marca
		local cas = {}
		for _, c in ipairs(rect(PL().cuartos[l.verdadero])) do local p = inst:pos(c[1], c[2], 9); if pisable(p) then cas[#cas + 1] = p end end
		Avisos.zona({ encuentro = inst:encuentro(), tipo = zona("A_LA_LUZ", "AGRUPENSE"), ms = ms, jugadores = inst:vivos(), casillas = cas })
		for t = 0, ms - 500, 1000 do
			luego(inst, t, function()
				if j.luces ~= l then return end
				inst:pos(PL().faroles[l.verdadero]):sendMagicEffect(CONST_ME_MAGIC_BLUE)
				for _, i in ipairs(l.falsos) do inst:pos(PL().faroles[i]):sendMagicEffect(CONST_ME_FIREATTACK) end
			end)
		end
	elseif j.fase == 2 or (inst.tamano or 4) <= 2 then
		tresYUno(inst, j)                                                            -- la campana suena sola
	else
		-- fase 3: hay que tocarla; se elige a uno que no sea tanque ni sanador
		local elegido
		for _, p in ipairs(inst:vivos()) do
			local r = Combate.rol(p) -- por rama o rol (combate.lua)
			if r ~= "tanque" and r ~= "sanador" then elegido = p; break end
		end
		elegido = elegido or inst:vivos()[1]
		if elegido then
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("TOCA", "INTERRUMPE"), habilidad = "¡Toca la campana! (úsala, 2 s)", ms = ms, jugadores = { elegido } })
			Avisos.secundario({ encuentro = inst:encuentro(), texto = elegido:getName() .. " tiene que tocar la campana", ms = ms, jugadores = inst:vivos() })
		end
	end
end
local function encallar(p)
	local c = Condition(CONDITION_ROOTED)
	c:setParameter(CONDITION_PARAM_TICKS, CFG.ENCALLADO_MS)
	p:addCondition(c)
end
local function alFoso(inst, p)
	local f = inst:pos(PL().P.foso)
	p:teleportTo(f)
	f:sendMagicEffect(CONST_ME_WATERSPLASH)
	aviso(p, "La ola te arrastra por la brecha y caes al foso de la resaca. Sube por la escala.")
end
local function rompiente(inst, j, m)
	local l = j.luces
	j.luces = nil
	apagarPostes(inst)
	m:say("\161ROMPIENTE!", TALKTYPE_MONSTER_YELL)
	local falso = {}
	for _, i in ipairs(l.falsos) do falso[i] = true end
	for _, p in ipairs(inst:en(PL().arenas.neral)) do
		if not inst:caido(p) then
			local q = cuartoDe(inst, p)
			if q == l.verdadero then
				p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
			elseif q and falso[q] then
				doTargetCombatHealth(m, p, COMBAT_PHYSICALDAMAGE, -pct(p, CFG.FALSO_PCT), -pct(p, CFG.FALSO_PCT), CONST_ME_WATERSPLASH)
				encallar(p)
				aviso(p, "Esa luz era falsa: la ola te deja encallado.")
			else
				doTargetCombatHealth(m, p, COMBAT_PHYSICALDAMAGE, -pct(p, CFG.OLA_PCT), -pct(p, CFG.OLA_PCT), CONST_ME_WATERSPLASH)
				local pos = p:getPosition()
				for _ = 1, 2 do
					local x, y = inst:rel(pos)
					if y + 1 >= PL().brecha then alFoso(inst, p); break end
					local s = Position(pos.x, pos.y + 1, pos.z)
					if not pisable(s) then break end
					p:teleportTo(s, true)
					pos = s
				end
			end
		end
	end
end
local function tickNeral(inst)
	local j, m = jefe(inst, "neral")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.neral) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Capitan Neral", LOOK.neral, "¿Venís a por la carta? Pagad, como pagan todos. Aquí abajo cobro yo.", 4000)
		end
		return
	end
	if vigilarArena(inst, "neral", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.luces = {}, 1, nil
		apagarPostes(inst)
		barrera(inst, "camara", false)
		inst:avisar("El Capitán Neral vuelve junto a su campana. La entrada de la cámara se abre.", true)
	end) then
		return
	end
	local pctV = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and pctV <= 0.6 then
		j.fase, j.inmune = 2, ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "Capitan Neral", LOOK.neral, "¡Abordaje! ¡A por el que cura!", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "¡Abordaje! Bajan por las cuerdas", ms = CFG.TRANSICION_MS, jugadores = inst:vivos() })
		adds(inst, j, "Raquero de Garfio de Abordaje", PL().adds.neral, (inst.tamano or 4) <= 2 and 1 or 2, sanador(inst))
	elseif j.fase == 2 and pctV <= 0.3 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "Capitan Neral", LOOK.neral, "¡Que calle de una vez! *arranca el badajo*", 3000)
		if (inst.tamano or 4) > 2 then inst:avisar("Neral arranca el badajo: la campana ya no suena sola. Alguien tendrá que tocarla durante la Rompiente.") end
	end
	if (j.inmune or 0) > ahora() then
		procesarMarcas(inst)
		return
	end
	if j.luces then
		if ahora() >= j.luces.fin then rompiente(inst, j, m) end
	elseif ahora() >= (j.lucesEn or 0) then
		j.lucesEn = ahora() + (j.fase == 3 and CFG.LUCES_RAPIDAS or CFG.LUCES_CADA)
		empezarLuces(inst, j, m)
	end
	if ahora() >= (j.garfio or 0) and #inst:vivos() > 1 then
		j.garfio = ahora() + (j.fase == 3 and CFG.GARFIO_ENRAGE or CFG.GARFIO_NERAL)
		local v = masLejos(inst, m)
		if v then garfioJefe(inst, m, v) end
	end
	procesarMarcas(inst)
end
local function neralMuere(inst)
	local j = inst.datos.jefes.neral
	j.estado, j.luces = "DERROTA", nil
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	apagarPostes(inst)
	inst.hecho.neral = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Capitan Neral", LOOK.neral, "...tres y uno... siempre fue la de Vigilia... yo solo la copiaba...", 4000)
	Cine.escena(vivos, { { en = 3500, franjas = true }, { en = 3700, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 7500, franjas = false } })
	botinJefe(inst, "Capitan Neral", { 180, 340 }, { { BRONCE, 3, 100 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(vivos) do
		pista(p, "carta_cadencias", CARTA)
	end
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("bastion", inst) end
	inst:avisar(("El Capitán Neral ha caído (%d min, %d caídas). El portal de salida está en la cámara: el Bastión se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	brea = function(inst, j)
		j.barril, j.garfio = ahora() + 5000, ahora() + 10000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Barril de brea", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("Los barriles bajan por los carriles: cuando se marque uno, sal de él. Lo que dejan frena.")
	end,
	archivero = function(inst, j)
		barrera(inst, "archivo", true)
		j.rumbos, j.sello = ahora() + 4000, ahora() + 12000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Rumbos", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. Escucha los rumbos: en cada golpe de tinta, a la franja que dictó.")
	end,
	neral = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.lucesEn, j.garfio = 1, ahora() + 6000, ahora() + 10000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Luces falsas", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La entrada de la cámara se cierra. Una luz verdadera tiene cadencia; una falsa solo brilla.")
	end,
}
local MUERTE = { brea = breaMuere, archivero = archiveroMuere, neral = neralMuere }

local jefeDanio = CreatureEvent("BastionJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "brea" or inst.hecho.s1) and (clave ~= "archivero" or inst.hecho.s2) and (clave ~= "neral" or inst.hecho.s3) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if (j.inmune or 0) > ahora() then
					return 0, primaryType, 0, secondaryType
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("BastionJefeMuerte")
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
				logger.error("[Bastion] muerte de {}: {}", clave, tostring(err))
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
		barrera(inst, "rastrillo", false)
		inst:encender(PL().luces.s1)
		inst:avisar("El patio está despejado: el rastrillo de la dársena se levanta. Se oyen barriles rodando.")
		inst:objetivos()
	end
	if h.brea and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "archivo", false)
		inst:avisar("El archivo está despejado: la reja de la Sala de las Cartas se abre.")
		inst:objetivos()
	end
	if h.archivero and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("La torre está despejada: la Cámara de la Campana, al oeste del rellano, está abierta. Bajo el agua, algo toca tres y uno.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.bodega and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La bodega es vuestra: el cofre y el preso, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { brea = "s1", archivero = "s2", neral = "s3" }
	for clave, j in pairs(inst.datos.jefes) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			Dungeon.vigilarEspera(c, inst:pos(PL().P[clave]), function()
				j.estado = "COMBATE"
				INICIO[clave](inst, j)
			end, function()
				return inst.hecho[req[clave]]
			end)
		end
	end
end
local function tick(inst)
	revisar(inst)
	vigilarEspera(inst)
	procesarCola(inst)
	if not inst.hecho.brea then tickBrea(inst) end
	if inst.hecho.s2 and not inst.hecho.archivero then tickArchivero(inst) end
	if inst.hecho.s3 and not inst.hecho.neral then tickNeral(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if not inst.datos.bodega then inst:pos(PL().P.palanca):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola, inst.datos.brea = {}, {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ brea = "Brea", archivero = "El Archivero", neral = "Capitan Neral" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("BastionJefeDanio")
			m:registerEvent("BastionJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1 }
		end
	end
	for _, b in ipairs({ "rastrillo", "casa", "archivo", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	local function conAid(r, id, aid)
		local p = inst:pos(r)
		local t = Tile(p)
		local it = t and t:getItemById(id) or Game.createItem(id, 1, p)
		if it then it:setActionId(aid) else logger.error("[Bastion] falta {} en {}", id, p:toString()) end
		return it
	end
	conAid(pl.P.palanca, CFG.PALANCA, CFG.AID_PALANCA)
	conAid(pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	local c = conAid(pl.P.campana, 30324, CFG.AID_CAMPANA)
	if c then c:setAttribute(ITEM_ATTRIBUTE_NAME, "campana del Basti\243n") end
	local t = Tile(inst:pos(pl.P.escala))
	if t and t:getGround() then t:getGround():setActionId(CFG.AID_ESCALA) end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Toma el muelle y el patio", h.s1 }, { "Derrota a Brea", h.brea },
		{ "Despeja el archivo ahogado", h.s2 }, { "Derrota al Archivero", h.archivero },
		{ "Baja a la torre y despéjala", h.s3 }, { "Derrota al Capitán Neral", h.neral },
	}
	if inst.datos.bodega then l[#l + 1] = { "Opcional: la Bodega del Raque", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = CostaPlano and CostaPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 36, 40 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "La campana sigue tocando bajo el agua. Neral la oye contar. Tres jefes, ~25 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Raquero del Bastion", { lookType = 93 } }, { "Farolero del Bastion", { lookType = 97 } },
		{ "Eco de la Guarnicion del Bastion", { lookType = 196 } }, { "Amortajado del Bastion", { lookType = 65 } }, { "Gargola del Bastion", { lookType = 95 } },
	},
	jefe = { "Capitan Neral", { lookType = LOOK.neral, lookBody = 86, lookLegs = 87, lookFeet = 115, lookAddons = 3 }, "Luces falsas · la campana tres y uno · la brecha al mar" },
	encuentros = { "Brea (la Dársena)", "El Archivero (la Sala de las Cartas)", "Capitán Neral (la Cámara de la Campana)" },
	botin = {},
	entrar = function(grupo) Bastion.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Bastion.FICHA = FICHA

function Bastion.disponible()
	return Bastion.activa == true
end
function Bastion.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("bastion") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en el Bastión del Campanario Hundido. Escribe !salir para volver; el portal de la Escollera te devuelve a la última hoguera.")
	end
	Dungeon.entrar("bastion", grupo)
end
function Bastion.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "bastion" and Dungeon.salir(player)
end

local arranque = GlobalEvent("BastionArranque")
function arranque.onStartup()
	local portal = sitio("portal_bastion")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de la Costa sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "bastion.otbm", "rb")
	if not f then
		logger.warn("[Bastion] el mapa de la Costa está publicado pero falta {}bastion.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	Dungeon.definir("bastion", {
		plantilla = "bastion.otbm", filas = { 28, 30 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_bastion"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, casa = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Bastion.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: el Bastión se engancha a esa pregunta (como la Abadía)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conBastion then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Bastion.salir(p) end
		Fortaleza._conBastion = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Bastion.activa and not Dungeon.volver(player, "bastion") then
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

-- la escala del foso de la resaca: vuelve a la cámara (unos 10 s de castigo por caer por la brecha)
local escala = MoveEvent()
function escala.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local inst = player and Dungeon.instEn(player:getPosition())
	if inst and inst.tipo == "bastion" then
		local d = inst:pos(PL().P.vuelta)
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_WATERSPLASH)
		aviso(player, "Trepas por la escala, empapado, de vuelta a la Cámara de la Campana.")
	end
	return true
end
escala:type("stepin")
escala:aid(CFG.AID_ESCALA)
escala:register()

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local inst = Dungeon.instEn(player:getPosition())
	if not inst or inst.tipo ~= "bastion" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	if aid == CFG.AID_CAMPANA then
		local j = inst.datos.jefes.neral
		local pos = item:getPosition()
		if player:getPosition():getDistance(pos) > 1 then
			aviso(player, "Acércate a la campana.")
			return true
		end
		if not (j and j.estado == "COMBATE" and j.fase == 3 and j.luces and not j.luces.tocada) then
			aviso(player, "La campana del Bastión, tumbada. Sin badajo no suena sola.")
			return true
		end
		Lanzamiento.iniciar(player, nil, 0, "Tocando la campana", 2000, function(p)
			if j.luces and not j.luces.tocada then
				j.luces.tocada = true
				inst:avisar(p:getName() .. " toca la campana: ¡mirad qué farol late!")
				tresYUno(inst, j)
			end
		end, { danio = true })
	elseif aid == CFG.AID_PALANCA then
		if item:getId() == CFG.PALANCA then
			item:transform(CFG.PALANCA_ON)
			local t = Tile(inst:pos(pl.P.puertaBodega))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.bodega = true
			inst:avisar("Algo cruje al este de la casa de botes: la puerta de la Bodega del Raque se abre.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los guardias de la bodega no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la bodega.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(90, 170), inst, "Bodega del Raque")
			if math.random(100) <= 25 then entregar(player, BRONCE, 1, inst, "Bodega del Raque") end
			player:setStorageValue(CFG.ST_TEODORO, 1)
			player:popupFYI(Cine.limpio("Junto al cofre, encadenado, está Teodoro, cartógrafo de la Última Ruta. Neral lo tenía para que le leyera la carta.\n\n"
				.. "Al soltarlo te da una nota: «La luz de verdad late con la campana. Las de él solo brillan.»\n\nTeodoro vuelve a Salmuera, a la Casa de las Cartas."))
			item:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_CAMPANA, CFG.AID_PALANCA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !bastion ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !bastion limpiar P1|…|Op · jefe brea|archivero|neral N · ir NOMBRE · estado
local prueba = TalkAction("!bastion")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "bastion" then
		aviso(player, "Primero entra al Bastión.")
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
		aviso(player, ("bastion copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !bastion limpiar P1 | jefe neral 40 | ir neral | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
