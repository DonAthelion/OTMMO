-- El Palacio de las Voces: dungeon INSTANCIADA de las Ruinas de Ardamar (nivel 86-90, de 2 a 4). Diseño: vault
-- OT-MMO/mapas/region-9/plano.md §7 (decisiones tomadas: filas 5 y 7, columnas impares; montura rara el ciervo emperador).
-- Plantilla: palacio.otbm (tools/map-editor/scripts/construir_palacio.mts, que escribe los puntos en palacio/plano.lua →
-- PalacioPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y reaparecer, cierre, rescate, bono diario)
-- está en dungeon.lua; aquí solo lo propio. Modelo: bateria/bateria.lua. Lema: «Aquí se votó la Noche de las Cenizas.»
--
--   1. z7 · el Salón del Pregón: P1 y P2 → puerta → J1 El Heraldo de la Regencia: «Proclama» cada 20 s (barra de 5 s), uno
--      de los tres decretos de la región: QUIETUD (al terminar, quien se movió más de 1 casilla desde que empezó: 45 %),
--      SÉQUITO (quien no tiene a otro jugador a ≤ 2: 45 %) o LUTO (quien le golpeó durante la barra: 45 %). Nunca el mismo
--      dos veces seguidas. Pregoneros (adds) que empujan.
--      [el sello suelto → la sala opcional: cofre con el voto de Edric] → trampilla.
--   2. z8 · la Sala del Veredicto: P3 y P4 → reja → J2 La Jurada Mayor: «Veredicto» cada 22 s (barra de 7 s): un Acusado (no
--      el tanque si hay más); al terminar, si hay al menos dos losas del voto ocupadas por OTROS jugadores (con 2 jugadores,
--      una), queda absuelto y la Jurada pierde un 4 %; si no, el Acusado recibe un 70 %. Fase 2 (60-30 %): dos Jurados que
--      la curan hasta que se matan. Fase 3 (< 30 %): dos Acusados a la vez (con 3 o más).
--   3. z9 · el Salón del Trono: P5 y P6 → J3 El Regente de los Ecos, con diálogo: fase 1 (100-65 %) «Eco» cada 16 s (3 × 3
--      bajo dos jugadores, aviso 2 s, 50 %; 3 s después se repite en las mismas casillas). Transición (3 s, inmune): ¡VOCES!
--      Fase 2 (65-30 %): «Las Voces» cada 25 s: tres Ecos del Regente; solo uno HABLA; mientras viva alguno, el Regente es
--      inmune; matar al que habla calla a los otros; matar a uno que no habla: grito, 15 % a todos. Fase 3 (< 30 %): «La
--      Corona» cada 14 s (barra de 6 s): Sobrecarga del 80 % menos lo que sostengan las lámparas (cada lámpara con un jugador
--      a ≤ 1 resta 80 % / lámparas activas; con 2 jugadores, 2 lámparas; con 3, 3).
-- Inerte hasta que exista el mapa de Ardamar (la casilla de la Puerta del Palacio) Y la plantilla en
-- data-canary/world/otmmo/instancias/palacio.otbm: antes no registra la dungeon.
-- Avisos: PROCLAMA, VEREDICTO, ¡VOCES! y CORONA se usan solo si Avisos.TIPOS los conoce; si no, MUÉVETE / SEPÁRENSE /
-- INTERRUMPE / AGRÚPENSE, que el cliente publicado ya pinta.

Palacio = {}

local CFG = {
	AID_PORTAL = 45422, AID_SALIDA = 45423, AID_FICHA = 45424, AID_COFRE = 45425,
	ITEM_PORTAL = 1949, FICHA = 3901, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47361,
	-- el Heraldo
	PROCLAMA_CADA = 20000, PROCLAMA_MS = 5000, PROCLAMA_PCT = 45, PREGONERO_CADA = 30000,
	-- la Jurada Mayor
	VEREDICTO_CADA = 22000, VEREDICTO_MS = 7000, VEREDICTO_PCT = 70, ABSUELTO_PCT = 4, JURADO_CADA = 30000, JURADO_CURA = 3,
	-- el Regente de los Ecos
	ECO_CADA = 16000, ECO_MS = 2000, ECO_REPITE = 3000, ECO_PCT = 50, VOCES_CADA = 25000, GRITO_PCT = 15, VOZ_HABLA = 3000,
	CORONA_CADA = 14000, CORONA_MS = 6000, CORONA_PCT = 80, TRANSICION_MS = 3000,
}
local NOMBRE = "El Palacio de las Voces"
local LOOK = { heraldo = 1137, jurada = 433, regente = 1224 }
local ORO, COLLAR, COLMILLO, POLVO = 3031, 3012, 3044, 11484

local function PL()
	return PalacioPlano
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
local porJefe = {}

-- Bono diario: el 15 % del tramo en ≈ 25 pasadas (plano §0): 20 700 a nivel 84-90; la mitad hasta el 93.
local function bonoXp(nivel)
	if nivel < 84 then return 0 end
	local factor = nivel <= 90 and 1 or (nivel <= 93 and 0.5 or 0)
	return math.floor(0.3236 * 63900 * factor / 50 + 0.5) * 50
end
Palacio.bonoXp = bonoXp

-- Botín: piezas de nivel 88 de Ardamar (scripts/generar-items.py, AJUSTES_ARDAMAR), calidad de Equipo.
local BOTIN = {
	[4] = { { 7450, "martillo de la Proclama" }, { 13993, "coraza de la Corona" }, { 35516, "grebas del Jurado" }, { 31577, "yelmo del Palacio" }, { 3419, "escudo de la Corona" } },
	[2] = { { 27458, "vara de la Corona" }, { 29423, "manto del Regente" }, { 8864, "máscara del Regente" }, { 34092, "calzas de los Ecos" } },
	[1] = { { 27457, "varita del Regente" }, { 29423, "manto del Regente" }, { 8864, "máscara del Regente" }, { 34092, "calzas de los Ecos" } },
	[3] = { { 20083, "arco del Heraldo" }, { 13994, "loriga de los Ecos" }, { 29427, "capucha del Heraldo" }, { 8863, "perneras del Coto" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 3555, "botas del Palacio" }, { 3055, "amuleto de la Regencia" }, { 3245, "anillo de la Corona" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Palacio de las Voces", { pieza[1] } })
	end
end
-- El voto de Edric (sala opcional: el rey dijo que no, §9)
local VOTO_EDRIC = {
	storage = 47365, item = 2821, nombre = "El voto de Edric",
	descripcion = "Una hoja doblada con el sello del rey, sin abrir hasta hoy: «No. Que no se toque la red. Si la Corona tira de los nueve, se romperá lo que no se puede atar otra vez. E.» Alguien escribió detrás: «Recibido. Contado. Desestimado.»",
	aviso = "Entre los legajos del cofre hay una hoja con el sello del rey Edric.",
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
			if math.random(100) <= e[3] then entregar(p, e[1], e[2], inst, jefe) end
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

-- ── Utilidades (como en el Bastión) ───────────────────────────────────────────────────────────────────────────────
local function barrera(inst, nombre, si)
	local empuje = ({ puerta = { 0, 1 }, pesador = { -1, 0 }, reja = { 0, -1 }, capilla = { 1, 0 }, camara = { 1, 0 } })[nombre]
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
					p:sendMagicEffect(CONST_ME_FIREAREA)
				end
				for _, j in ipairs(inst:vivos()) do
					local q = j:getPosition()
					if tocadas[q.x .. "," .. q.y .. "," .. q.z] then m.golpe(j) end
				end
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.datos.marcas = quedan
end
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
		if not ok then logger.error("[Palacio] suceso: {}", tostring(err)) end
	end
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)
end
local function pct(p, n)
	return math.floor(p:getMaxHealth() * n / 100)
end
local function golpe(inst, m, p, n, tipoC, efecto)
	if inst:caido(p) then return end
	local d = pct(p, n)
	doTargetCombatHealth(m or 0, p, tipoC or COMBAT_FIREDAMAGE, -d, -d, efecto or CONST_ME_FIREAREA)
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
	end
	if alReiniciar then alReiniciar(j) end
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
local function porVocacion(inst, base)
	for _, p in ipairs(inst:vivos()) do
		if p:getVocation():getBaseId() == base then return p end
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
			a:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
			if presa then Amenaza.sumar(a, presa, 300); a:selectTarget(presa) end
		end
	end
end
local function rect(r)
	local l = {}
	for y = r.y0, r.y1 do for x = r.x0, r.x1 do l[#l + 1] = { x, y } end end
	return l
end
local function masLejos(inst, m)
	local tanque, mejor, d = m:getTarget(), nil, -1
	for _, p in ipairs(inst:vivos()) do
		local dd = p:getPosition():getDistance(m:getPosition())
		if (not tanque or p:getId() ~= tanque:getId()) and dd > d then mejor, d = p, dd end
	end
	return mejor or tanque
end
local function enArena(inst, clave)
	local l = {}
	for _, p in ipairs(inst:en(PL().arenas[clave])) do
		if not inst:caido(p) then l[#l + 1] = p end
	end
	return l
end
local function itemEn(inst, r, id)
	local t = Tile(inst:pos(r))
	return t and t:getItemById(id)
end
local function ponerItem(inst, r, id, aid, nombre)
	local p = inst:pos(r)
	local t = Tile(p)
	local it = t and t:getItemById(id) or Game.createItem(id, 1, p)
	if it and aid then it:setActionId(aid) end
	if it and nombre then it:setAttribute(ITEM_ATTRIBUTE_NAME, nombre) end
	return it
end


local function casillasArena(inst, clave, f)
	local a = PL().arenas[clave]
	local l = {}
	for y = a.y0, a.y1 do for x = a.x0, a.x1 do if not f or f(x, y) then local p = inst:pos(x, y, a.z); if pisable(p) then l[#l + 1] = p end end end end
	return l
end

-- ── J1 · El Heraldo de la Regencia (el Salón del Pregón) ─────────────────────────────────────────────────────────
local DECRETOS = {
	quietud = { "Quietud", "Que nadie se mueva mientras habla la Voz", "no te muevas", "INTERRUMPE" },
	sequito = { "Séquito", "Nadie camina solo por la capital", "ponte junto a otro", "AGRUPENSE" },
	luto = { "Luto", "Ni una espada se alza ante la Voz", "no le golpees", "DEFIENDETE" },
}
local function proclama(inst, j, m)
	local l = {}
	for k in pairs(DECRETOS) do if k ~= j.anterior then l[#l + 1] = k end end
	table.sort(l)
	if #enArena(inst, "heraldo") < 2 then for i = #l, 1, -1 do if l[i] == "sequito" then table.remove(l, i) end end end
	local d = l[math.random(#l)]
	j.anterior, j.proclama = d, { decreto = d, fin = ahora() + CFG.PROCLAMA_MS, pos = {}, golpes = {} }
	for _, p in ipairs(enArena(inst, "heraldo")) do j.proclama.pos[p:getGuid()] = p:getPosition() end
	local def = DECRETOS[d]
	Cine.dialogo(inst:vivos(), "El Heraldo", LOOK.heraldo, "¡Oíd, oíd! " .. def[2] .. ".", 2000)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("PROCLAMA", def[4]), habilidad = "Proclama: " .. def[1] .. " (" .. def[3] .. ")", ms = CFG.PROCLAMA_MS, jugadores = inst:vivos() })
end
local function finProclama(inst, j, m)
	local pr = j.proclama
	j.proclama = nil
	local caen = 0
	local vivos = enArena(inst, "heraldo")
	for _, p in ipairs(vivos) do
		local g, q = p:getGuid(), p:getPosition()
		local falla = false
		if pr.decreto == "quietud" then
			local antes = pr.pos[g]
			falla = antes ~= nil and q:getDistance(antes) > 1
		elseif pr.decreto == "sequito" then
			falla = true
			for _, o in ipairs(vivos) do if o:getId() ~= p:getId() and o:getPosition():getDistance(q) <= 2 then falla = false end end
		else
			falla = pr.golpes[g] == true
		end
		if falla then
			caen = caen + 1
			golpe(inst, m, p, CFG.PROCLAMA_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
			aviso(p, "Rompiste la Proclama del Heraldo.")
		end
	end
	inst:avisar(caen == 0 and "La Proclama pasa: nadie la rompió." or ("La Proclama castiga: %d la rompieron."):format(caen))
end
local function tickHeraldo(inst)
	local j, m = jefe(inst, "heraldo")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.heraldo) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Heraldo", LOOK.heraldo, "¡Silencio! El Palacio está en sesión. Lo que se proclama, se cumple.", 3500)
		end
		return
	end
	if vigilarArena(inst, "heraldo", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.proclama = {}, nil
		barrera(inst, "puerta", false)
		inst:avisar("El Heraldo enrolla su pregón. La puerta del Salón se abre.", true)
	end) then
		return
	end
	if j.proclama and ahora() >= j.proclama.fin then finProclama(inst, j, m) end
	if not j.proclama and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.PROCLAMA_CADA
		proclama(inst, j, m)
	end
	if ahora() >= (j.pregoneros or 0) then
		j.pregoneros = ahora() + CFG.PREGONERO_CADA
		local vivos = #inst:vivosDe(j.adds)
		if vivos < 3 then adds(inst, j, "Pregonero", PL().adds.heraldo, math.min(3 - vivos, (inst.tamano or 4) <= 2 and 1 or 2), nil) end
	end
	procesarMarcas(inst)
end
local function heraldoMuere(inst)
	local j = inst.datos.jefes.heraldo
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.heraldo = true
	barrera(inst, "pesador", false)
	inst:hoguera("archivo")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "El Heraldo", LOOK.heraldo, "...se levanta la sesión...", 3000)
	inst:avisar("El Heraldo ha caído. En el archivo, al este, un sello suelto asoma de un legajo.")
	botinJefe(inst, "El Heraldo de la Regencia", { 200, 320 }, { { COLLAR, 2, 50 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · La Jurada Mayor (la Sala del Veredicto) ───────────────────────────────────────────────────────────────────
local function enLosa(inst, p)
	local x, y = inst:rel(p:getPosition())
	for i, r in ipairs(PL().losas) do
		if r.x == x and r.y == y and p:getPosition().z == inst:pos(r).z then return i end
	end
end
Palacio.enLosa = enLosa
local function veredicto(inst, j, m)
	local vivos = enArena(inst, "jurada")
	if #vivos == 0 then return end
	local cand = {}
	for _, p in ipairs(vivos) do if not Combate.esTanque(p) then cand[#cand + 1] = p end end
	if #cand == 0 then cand = vivos end
	for i = #cand, 2, -1 do local k = math.random(i); cand[i], cand[k] = cand[k], cand[i] end
	local n = (j.fase == 3 and #vivos >= 3) and 2 or 1
	j.veredicto = { fin = ahora() + CFG.VEREDICTO_MS, acusados = {} }
	for i = 1, math.min(n, #cand) do j.veredicto.acusados[cand[i]:getGuid()] = true end
	m:say(Cine.limpio("*la Jurada Mayor señala con el dedo*"), TALKTYPE_MONSTER_YELL)
	for g in pairs(j.veredicto.acusados) do
		local p = Player(g)
		if p then
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
			Cine.dialogo(inst:vivos(), "La Jurada Mayor", LOOK.jurada, "Se acusa a " .. p:getName() .. ". ¿Quién vota que no?", 2000)
		end
	end
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("VEREDICTO", "AGRUPENSE"), habilidad = "Veredicto: los demás, a las losas negras del voto", ms = CFG.VEREDICTO_MS, jugadores = inst:vivos() })
end
local function finVeredicto(inst, j, m)
	local v = j.veredicto
	j.veredicto = nil
	local votos, usadas = 0, {}
	for _, p in ipairs(enArena(inst, "jurada")) do
		local i = enLosa(inst, p)
		if i and not v.acusados[p:getGuid()] and not usadas[i] then usadas[i] = true; votos = votos + 1 end
	end
	local hacen = (inst.tamano or 4) <= 2 and 1 or 2
	local n = 0
	for _ in pairs(v.acusados) do n = n + 1 end
	if votos >= hacen then
		m:addHealth(-math.floor(m:getMaxHealth() * CFG.ABSUELTO_PCT / 100))
		m:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		inst:avisar(("Absuelto: %d votos en contra. El voto se vuelve contra la Jurada."):format(votos))
		return
	end
	for g in pairs(v.acusados) do
		local p = Player(g)
		if p then golpe(inst, m, p, CFG.VEREDICTO_PCT, COMBAT_ICEDAMAGE, CONST_ME_ICEAREA); aviso(p, "Culpable: nadie votó que no.") end
	end
	inst:avisar(("Culpable: %d votos de %d. El Jurado no perdona."):format(votos, hacen))
end
local function jurados(inst, j, m)
	m:say(Cine.limpio("*dos jurados ocupan sus escaños*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Jurados: matadlos, votan con ella", ms = 4000, jugadores = inst:vivos() })
	j.jurados = j.jurados or {}
	local n = (inst.tamano or 4) <= 2 and 1 or 2
	for i = 1, n do
		if #inst:vivosDe(j.jurados) < 2 then
			local a = inst:crear("Jurado del Palacio", PL().jurados[i])
			if a then j.jurados[#j.jurados + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId(); a:getPosition():sendMagicEffect(CONST_ME_ICEAREA) end
		end
	end
end
local function tickJurada(inst)
	local j, m = jefe(inst, "jurada")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.jurada) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "La Jurada Mayor", LOOK.jurada, "Se abre la sesión. Siete votarán que sí. Siempre votan siete.", 3500)
		end
		return
	end
	if vigilarArena(inst, "jurada", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.veredicto, jj.jurados = {}, 1, nil, {}
		barrera(inst, "reja", false)
		inst:avisar("La Jurada Mayor levanta la sesión. La reja se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.60 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "La Jurada Mayor", LOOK.jurada, "Que se sienten los demás jurados. Hace falta mayoría.", 2500)
		j.jur = ahora() + 2000
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "La Jurada Mayor", LOOK.jurada, "Dos acusados. Que se defiendan entre ellos.", 2500)
	end
	if j.veredicto and ahora() >= j.veredicto.fin then finVeredicto(inst, j, m) end
	if not j.veredicto and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.VEREDICTO_CADA
		veredicto(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.jur or 0) then
		j.jur = ahora() + CFG.JURADO_CADA
		jurados(inst, j, m)
	end
	if ahora() >= (j.cura or 0) then
		j.cura = ahora() + 4000
		local vivas = #inst:vivosDe(j.jurados or {})
		if vivas > 0 then m:addHealth(math.floor(m:getMaxHealth() * CFG.JURADO_CURA / 100 * vivas)); m:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
	procesarMarcas(inst)
end
local function juradaMuere(inst)
	local j = inst.datos.jefes.jurada
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.jurada = true
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "La Jurada Mayor", LOOK.jurada, "Siete... contra... cinco... yo conté mal... a propósito...", 3000)
	inst:avisar("La Jurada Mayor ha caído. La capilla del Jurado, al oeste, está abierta.")
	botinJefe(inst, "La Jurada Mayor", { 220, 340 }, { { POLVO, 2, 60 } }, 1)
	inst:objetivos()
end

-- ── J3 · El Regente de los Ecos (el Salón del Trono) ────────────────────────────────────────────────────────────────
local function lamparasActivas(inst)
	return math.max(2, math.min(#PL().lamparas, inst.tamano or 4))
end
local function eco(inst, j, m)
	local vivos = enArena(inst, "regente")
	for i = #vivos, 2, -1 do local k = math.random(i); vivos[i], vivos[k] = vivos[k], vivos[i] end
	local cas, vistos = {}, {}
	for i = 1, math.min(2, #vivos) do
		local c = vivos[i]:getPosition()
		for dy = -1, 1 do for dx = -1, 1 do
			local q = Position(c.x + dx, c.y + dy, c.z)
			local k = q.x .. "," .. q.y
			if not vistos[k] and pisable(q) then vistos[k] = true; cas[#cas + 1] = q end
		end end
	end
	if #cas == 0 then return end
	Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "Lo dije una vez. Lo diré otra.", 1500)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Eco: sal y no vuelvas (se repite)", ms = CFG.ECO_MS, jugadores = inst:vivos() })
	local danio = function(p) golpe(inst, Creature(j.id), p, CFG.ECO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA) end
	marcar(inst, cas, CFG.ECO_MS, "PELIGRO", danio)
	luego(inst, CFG.ECO_MS + CFG.ECO_REPITE - 1500, function()
		if not Creature(j.id) or j.estado ~= "COMBATE" then return end
		marcar(inst, cas, 1500, "PELIGRO", danio)
	end)
end
local function voces(inst, j, m)
	j.ecos, j.voz = {}, nil
	Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "¿Cuál de nosotros habla? Todos. Ninguno.", 2500)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("VOCES", "INTERRUMPE"), habilidad = "¡Voces! Matad al eco que HABLA", ms = 4000, jugadores = inst:vivos() })
	local l = PL().adds.regente
	local real = math.random(#l)
	for i, r in ipairs(l) do
		local a = inst:crear("Eco del Regente", r)
		if a then
			j.ecos[#j.ecos + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId()
			porJefe[a:getId()] = inst
			if i == real then j.voz = a:getId() end
			a:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		end
	end
	j.habla = ahora() + 1000
end
local FRASES_VOZ = { "Quietud.", "Séquito.", "Luto.", "Siete contra cinco.", "La luz se paga.", "Firmé yo." }
local function regenteInmune(inst, j)
	if (j.inmune or 0) > ahora() then return true end
	return j.fase == 2 and #inst:vivosDe(j.ecos or {}) > 0
end
local function corona(inst, j, m)
	j.corona = { fin = ahora() + CFG.CORONA_MS }
	Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, j.coronas and "Otra vez, la Corona." or "Siete contra cinco. Firmé yo. Y la Corona tiró de los nueve.", 2500)
	j.coronas = (j.coronas or 0) + 1
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("CORONA", "AGRUPENSE"), habilidad = "La Corona: sostened una lámpara cada uno", ms = CFG.CORONA_MS, jugadores = inst:vivos() })
	for i = 1, lamparasActivas(inst) do inst:pos(PL().lamparas[i]):sendMagicEffect(CONST_ME_HOLYAREA) end
end
local function finCorona(inst, j, m)
	j.corona = nil
	local activas = lamparasActivas(inst)
	local vivos = enArena(inst, "regente")
	local sostenidas = 0
	for i = 1, activas do
		local q = inst:pos(PL().lamparas[i])
		for _, p in ipairs(vivos) do
			local pp = p:getPosition()
			if pp.z == q.z and math.max(math.abs(pp.x - q.x), math.abs(pp.y - q.y)) <= 1 then sostenidas = sostenidas + 1; q:sendMagicEffect(CONST_ME_HOLYDAMAGE); break end
		end
	end
	local pct = math.floor(CFG.CORONA_PCT * (1 - sostenidas / activas) + 0.5)
	if pct > 0 then for _, p in ipairs(vivos) do golpe(inst, m, p, pct, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA) end end
	inst:avisar(pct == 0 and ("La Sobrecarga se reparte entre las %d lámparas: nadie cae."):format(activas) or ("La Sobrecarga: %d de %d lámparas sostenidas, un %d %% a cada uno."):format(sostenidas, activas, pct))
end
Palacio.lamparasActivas = lamparasActivas
local function tickRegente(inst)
	local j, m = jefe(inst, "regente")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.regente) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "Regente de Ardamar. La Voz. Acercaos y obedeced: la sesión no ha terminado nunca.", 4000)
		end
		return
	end
	if vigilarArena(inst, "regente", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.ecos, jj.voz, jj.inmune, jj.corona = {}, 1, {}, nil, 0, nil
		barrera(inst, "camara", false)
		inst:avisar("El Regente vuelve a su trono. La entrada del Salón se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		j.inmune = ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "Habla la Voz. Y la Voz somos muchos.", 2500)
		j.voces = ahora() + CFG.TRANSICION_MS
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		quitar(inst, j.ecos or {})
		j.ecos, j.voz = {}, nil
		Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "Quise beber del Pozo... y el Pozo bebió de nosotros. Que la Corona lo pague.", 3500)
		j.cor = ahora() + 3500
	end
	if j.fase == 1 and ahora() >= (j.eco or 0) then
		j.eco = ahora() + CFG.ECO_CADA
		eco(inst, j, m)
	end
	if j.fase == 2 and #inst:vivosDe(j.ecos or {}) == 0 and ahora() >= (j.voces or 0) then
		j.voces = ahora() + CFG.VOCES_CADA
		voces(inst, j, m)
	end
	if j.fase == 2 and j.voz and Creature(j.voz) and ahora() >= (j.habla or 0) then
		j.habla = ahora() + CFG.VOZ_HABLA
		Creature(j.voz):say(Cine.limpio(FRASES_VOZ[math.random(#FRASES_VOZ)]), TALKTYPE_MONSTER_YELL)
	end
	if j.fase == 3 then
		if j.corona and ahora() >= j.corona.fin then finCorona(inst, j, m) end
		if not j.corona and ahora() >= (j.cor or 0) then
			j.cor = ahora() + CFG.CORONA_CADA
			corona(inst, j, m)
		end
	end
	procesarMarcas(inst)
end
-- los Ecos del Regente: matar al que habla calla a los demás; matar a otro, grito a todos
local ecoMuerte = CreatureEvent("PalacioEcoMuerte")
function ecoMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	local j = inst and inst.datos.jefes.regente
	if not j or j.estado ~= "COMBATE" then return true end
	if creature:getId() == j.voz then
		j.voz = nil
		for _, id in ipairs(j.ecos or {}) do local c = Creature(id); if c and c:getId() ~= creature:getId() then c:getPosition():sendMagicEffect(CONST_ME_POFF); c:remove() end end
		j.ecos = {}
		Cine.dialogo(inst:vivos(), "El Regente de los Ecos", LOOK.regente, "...¿quién me ha quitado la voz?", 2000)
		inst:avisar("El eco que hablaba calla, y los demás con él. El Regente vuelve a sangrar.")
	else
		local m = Creature(j.id)
		for _, p in ipairs(enArena(inst, "regente")) do golpe(inst, m, p, CFG.GRITO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_SOUND_RED) end
		inst:avisar("Ese eco no hablaba: los demás gritan a la vez.")
	end
	return true
end
ecoMuerte:register()
local function regenteMuere(inst)
	local j = inst.datos.jefes.regente
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.regente = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "El Regente de los Ecos", LOOK.regente, "Aurelio... Regente de Ardamar... La luz se paga... la paga quien no manda... El Cónclave lo aprendió de mí... ya enciende en el Umbral...", 5500)
	Cine.escena(vivos, { { en = 5500, franjas = true }, { en = 5700, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 9500, franjas = false } })
	botinJefe(inst, "El Regente de los Ecos", { 380, 640 }, { { POLVO, 2, 100 }, { COLMILLO, 2, 60 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("palacio", inst) end
	inst:avisar(("El Regente de los Ecos ha caído (%d min, %d caídas). El portal de salida está en el Salón del Trono: el Palacio se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	heraldo = function(inst, j)
		barrera(inst, "puerta", true)
		j.siguiente, j.adds, j.pregoneros = ahora() + 5000, j.adds or {}, ahora() + 8000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Proclama", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta se cierra. Cuando el Heraldo proclame, obedece: Quietud, no te muevas; Séquito, júntate; Luto, no le golpees.")
	end,
	jurada = function(inst, j)
		barrera(inst, "reja", true)
		j.siguiente, j.jurados = ahora() + 4000, {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Veredicto", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. Cuando la Jurada acuse a alguien, los demás a las losas negras: es el voto en contra.")
	end,
	regente = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.ecos, j.eco = 1, {}, ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Eco", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La entrada del Salón se cierra. Sal de donde golpee el Eco: se repite. Con las Voces, al que habla. Con la Corona, cada uno a una lámpara.")
	end,
}
local MUERTE = { heraldo = heraldoMuere, jurada = juradaMuere, regente = regenteMuere }

local jefeDanio = CreatureEvent("PalacioJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "heraldo" or inst.hecho.s1) and (clave ~= "jurada" or inst.hecho.s2) and (clave ~= "regente" or inst.hecho.s3) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if clave == "heraldo" and j.proclama and attacker and attacker:isPlayer() then j.proclama.golpes[attacker:getGuid()] = true end
				if clave == "regente" and regenteInmune(inst, j) then
					creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					return 0, primaryType, 0, secondaryType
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

local jefeMuerte = CreatureEvent("PalacioJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Palacio] muerte de {}: {}", clave, tostring(err)) end
		end
	end
	return true
end
jefeMuerte:register()

local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "puerta", false)
		inst:encender(PL().luces.s1)
		inst:avisar("La galería y la antesala están despejadas: la puerta del Salón del Pregón se abre. Alguien carraspea.")
		inst:objetivos()
	end
	if h.heraldo and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La galería de los votos está despejada: la reja de la Sala del Veredicto se abre.")
		inst:objetivos()
	end
	if h.jurada and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: el Salón del Trono, al oeste, está abierto. Cuatro lámparas apagadas.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.opcional and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La sala opcional es vuestra: el cofre, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { heraldo = "s1", jurada = "s2", regente = "s3" }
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
	if not inst.hecho.heraldo then tickHeraldo(inst) end
	if inst.hecho.s2 and not inst.hecho.jurada then tickJurada(inst) end
	if inst.hecho.s3 and not inst.hecho.regente then tickRegente(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.heraldo and not inst.datos.opcional then inst:pos(PL().P.ficha):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ heraldo = "El Heraldo de la Regencia", jurada = "La Jurada Mayor", regente = "El Regente de los Ecos" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("PalacioJefeDanio")
			m:registerEvent("PalacioJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1, jurados = {}, ecos = {} }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.ficha, CFG.FICHA, CFG.AID_FICHA, "sello suelto")
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for _, r in ipairs(pl.lamparas) do
		local it = itemEn(inst, r, 2110)
		if it then it:setAttribute(ITEM_ATTRIBUTE_NAME, "lámpara de la Corona") end
	end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja la galería de los escaños y la antesala", h.s1 }, { "Derrota al Heraldo de la Regencia", h.heraldo },
		{ "Despeja la galería de los votos", h.s2 }, { "Derrota a la Jurada Mayor", h.jurada },
		{ "Baja al Salón del Trono y despeja el rellano", h.s3 }, { "Derrota al Regente de los Ecos", h.regente },
	}
	if inst.datos.opcional then l[#l + 1] = { "Opcional: el archivo del sello suelto", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = ArdamarPlano and ArdamarPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 86, 90 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Aquí se votó la Noche de las Cenizas. Tres jefes, ~30 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Caballero del Palacio", { lookType = 1317, lookHead = 95, lookBody = 114, lookLegs = 79, lookFeet = 95 } }, { "Eco del Palacio", { lookType = 1268 } },
		{ "Estatua del Palacio", { lookType = 345 } }, { "Anima del Palacio", { lookType = 560 } }, { "Guardian del Palacio", { lookType = 1190 } },
	},
	jefe = { "El Regente de los Ecos", { lookType = LOOK.regente }, "El eco que se repite · las voces · la Corona y las lámparas" },
	encuentros = { "El Heraldo (el Salón del Pregón)", "La Jurada Mayor (la Sala del Veredicto)", "El Regente de los Ecos (el Salón del Trono)" },
	botin = {},
	entrar = function(grupo) Palacio.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Palacio.FICHA = FICHA

function Palacio.disponible()
	return Palacio.activa == true
end
function Palacio.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("palacio") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en el Palacio de las Voces. Escribe !salir para volver; la Puerta del Palacio te devuelve a la última hoguera.")
	end
	Dungeon.entrar("palacio", grupo)
end
function Palacio.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "palacio" and Dungeon.salir(player)
end

local arranque = GlobalEvent("PalacioArranque")
function arranque.onStartup()
	local portal = sitio("portal_palacio")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de Ardamar sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "palacio.otbm", "rb")
	if not f then
		logger.warn("[Palacio] el mapa de Ardamar está publicado pero falta {}palacio.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	-- filas 5 y 7 de la región de instancias, columnas IMPARES (cada = 2, desfase = 1, como la Batería en las 1 y 3): las pares
	-- tienen dueño (Gorruk 4/6, Cripta 8); las copias quedan en diagonal de las suyas, a 8 casillas en x y en y
	Dungeon.definir("palacio", {
		plantilla = "palacio.otbm", filas = { 5, 7 }, cada = 2, desfase = 1, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_palacio"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, archivo = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Palacio.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: el Palacio se engancha a esa pregunta (como la Batería)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conPalacio then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Palacio.salir(p) end
		Fortaleza._conPalacio = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Palacio.activa and not Dungeon.volver(player, "palacio") then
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
	if not inst or inst.tipo ~= "palacio" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_FICHA then
		if not inst.hecho.heraldo then aviso(player, "El sello no se despega mientras el Heraldo pregona."); return true end
		if not inst.datos.opcional then
			local t = Tile(inst:pos(pl.P.puertaCincel))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.opcional = true
			inst:avisar("Despegas el sello suelto: al este del archivo se abre una sala que no está en ningún inventario de la Regencia.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los de la sala no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la sala.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(200, 320), inst, "Sala opcional")
			if math.random(100) <= 30 then entregar(player, POLVO, 2, inst, "Sala opcional") end
			pista(player, "voto_edric_palacio", VOTO_EDRIC)
			pos:sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_FICHA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !palacio ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !palacio limpiar P1|…|Op · jefe heraldo|jurada|regente N · ir NOMBRE · estado · losa N (a la losa del voto N) ·
--   lampara N (junto a la lámpara N) · voz (junto al eco que habla)
local prueba = TalkAction("!palacio")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "palacio" then
		aviso(player, "Primero entra al Palacio.")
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
	elseif que == "losa" and PL().losas[tonumber(a) or 0] then
		player:teleportTo(inst:pos(PL().losas[tonumber(a)]))
	elseif que == "lampara" and PL().lamparas[tonumber(a) or 0] then
		local r = PL().lamparas[tonumber(a)]
		player:teleportTo(inst:pos({ x = r.x + (r.x < 9 and 1 or -1), y = r.y, z = r.z }))
	elseif que == "voz" and inst.datos.jefes.regente then
		local v = inst.datos.jefes.regente.voz and Creature(inst.datos.jefes.regente.voz)
		if v then player:teleportTo(v:getPosition()); aviso(player, "Junto al eco que habla.") else aviso(player, "Ningún eco habla.") end
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%"
		end
		local re = inst.datos.jefes.regente
		if re then partes[#partes + 1] = "ecos=" .. #inst:vivosDe(re.ecos or {}) end
		local he = inst.datos.jefes.heraldo
		if he and he.proclama then partes[#partes + 1] = "proclama=" .. he.proclama.decreto end
		table.sort(partes)
		aviso(player, ("palacio copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !palacio limpiar P1 | jefe regente 40 | ir regente | losa 1 | lampara 1 | voz | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
