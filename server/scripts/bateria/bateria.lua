-- La Batería del Cielo: dungeon INSTANCIADA de las Mesetas del Viento Roto (nivel 76-80, de 2 a 4). Diseño: vault
-- OT-MMO/mapas/region-8/plano.md §7 (decisiones tomadas: filas 1 y 3, columnas impares; montura rara Tempest). Plantilla:
-- bateria.otbm (tools/map-editor/scripts/construir_bateria.mts, que escribe los puntos en bateria/plano.lua →
-- BateriaPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y reaparecer, cierre, rescate, bono diario)
-- está en dungeon.lua; aquí solo lo propio. Modelo: archivo/archivo.lua. Lema: «Aquí se apuntó contra la luz.»
--
--   1. z7 · el Patio de Armas: P1 y P2 → puerta → J1 La Veleta: «Rumbo» cada 20 s (barra de 6 s): anuncia de dónde sopla
--      (norte, este, sur u oeste); al terminar, una ráfaga barre el patio y quien no esté A SOTAVENTO de un parapeto (la
--      casilla justo detrás, mirando desde el viento) recibe un 45 % y sale empujado 2 casillas. Cada 40 s, «Contragiro» a
--      mitad de barra: el viento gira y hay 2 s para cambiar de lado. Remolinos (adds) que empujan.
--      [el cartucho suelto → la sala opcional: cofre con un parte de Edric] → trampilla.
--   2. z8 · la Sala de las Bobinas: P3 y P4 → reja → J2 El Condensador: «Polaridad» cada 18 s (barra de 7 s): cada jugador
--      recibe + o − (mitad y mitad); al terminar, quien tenga a ≤ 2 a otro de su MISMO signo recibe un 60 %. Fase 2 (65-30 %):
--      dos Bobinas se encienden en los extremos de la sala y lo curan hasta que se matan. Fase 3 (< 30 %): la polaridad se
--      invierte a mitad de barra (2 s para recolocarse).
--   3. z9 · el Puesto de Mando: P5 y P6 → J3 El Mariscal Lorre, con diálogo: fase 1 (100-65 %) «Salva» cada 20 s (2 filas y
--      2 columnas marcadas 2,5 s; con 2 jugadores, 1 y 1): 55 %. Transición (3 s, inmune): ¡ESCUDO! Fase 2 (65-30 %):
--      inmune tras el escudo de tormenta; cuatro palancas en las esquinas (con 2 jugadores, 2; con 3, 3): si DOS se bajan
--      con menos de 2 s de diferencia, el escudo cae 8 s (daño doble los 4 primeros). Salva cada 25 s. Fase 3 (< 30 %):
--      «Ojo de la tormenta» cada 10 s (aviso 3 s): solo un cuadrante de la sala queda a salvo; fuera, un 50 %.
-- Inerte hasta que exista el mapa de las Mesetas (la casilla de la Puerta de la Batería) Y la plantilla en
-- data-canary/world/otmmo/instancias/bateria.otbm: antes no registra la dungeon.
-- Avisos: RUMBO, POLARIDAD, SALVA, ¡ESCUDO!, ¡PALANCAS! y OJO se usan solo si Avisos.TIPOS los conoce; si no, MUÉVETE /
-- SEPÁRENSE / INTERRUMPE / AGRÚPENSE, que el cliente publicado ya pinta.

Bateria = {}

local CFG = {
	AID_PORTAL = 45404, AID_SALIDA = 45405, AID_FICHA = 45406, AID_COFRE = 45407, AID_PALANCA = 45408,
	ITEM_PORTAL = 1949, FICHA = 3901, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472, PALANCA = 2772,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47341,
	-- la Veleta
	RUMBO_CADA = 20000, RUMBO_MS = 6000, RUMBO_PCT = 45, EMPUJE = 2, CONTRAGIRO_CADA = 40000, REMOLINO_CADA = 30000,
	-- el Condensador
	POLARIDAD_CADA = 18000, POLARIDAD_MS = 7000, POLARIDAD_PCT = 60, BOBINA_CADA = 30000, BOBINA_CURA = 3,
	-- el Mariscal Lorre
	SALVA_CADA = 20000, SALVA_CADA2 = 25000, SALVA_MS = 2500, SALVA_PCT = 55, PALANCAS_MS = 2000, ABIERTO_MS = 8000, DOBLE_MS = 4000,
	OJO_CADA = 10000, OJO_MS = 3000, OJO_PCT = 50, TRANSICION_MS = 3000,
}
local NOMBRE = "La Batería del Cielo"
local LOOK = { veleta = 601, condensador = 1063, lorre = 268 }
local ORO, PLUMA, CUERNO, CRISTAL = 3031, 40585, 24389, 7290

local function PL()
	return BateriaPlano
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

-- Bono diario: el 15 % del tramo en ≈ 21 pasadas (plano §0): 18 750 a nivel 74-80; la mitad hasta el 83.
local function bonoXp(nivel)
	if nivel < 74 then return 0 end
	local factor = nivel <= 80 and 1 or (nivel <= 83 and 0.5 or 0)
	return math.floor(0.3236 * 58000 * factor / 50 + 0.5) * 50
end
Bateria.bonoXp = bonoXp

-- Botín: piezas de nivel 78 de las Mesetas (scripts/generar-items.py, AJUSTES_MESETAS), calidad de Equipo.
local BOTIN = {
	[4] = { { 3309, "martillo del trueno" }, { 22526, "coraza del trueno" }, { 32617, "grebas del Mariscal" }, { 16109, "yelmo de la Batería" }, { 3433, "escudo del grifo" } },
	[2] = { { 34151, "vara de la Batería" }, { 44623, "túnica del Puesto de Mando" }, { 21165, "capucha del Condensador" }, { 51266, "calzas del trueno" } },
	[1] = { { 34152, "varita del Mariscal" }, { 44623, "túnica del Puesto de Mando" }, { 21165, "capucha del Condensador" }, { 51266, "calzas del trueno" } },
	[3] = { { 8026, "arco del Viento Roto" }, { 44622, "jubón del artillero" }, { 32100, "sombrero del artillero" }, { 16111, "perneras del Viento Roto" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 10200, "botas de la Batería" }, { 21170, "cadena de engranajes" }, { 34080, "anillo del Mariscal" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Batería del Cielo", { pieza[1] } })
	end
end
-- El parte de Edric (sala opcional: Edric dio órdenes a la Guarnición antes de la Noche de las Cenizas, §9)
local PARTE_EDRIC = {
	storage = 47335, item = 2821, nombre = "Parte de la Guarnición, con firma real",
	descripcion = "Un parte viejo, anterior a la Noche de las Cenizas. «Por orden del rey Edric: la Batería queda lista y apuntada al cabo. No se dispara sin mi palabra.» Debajo, otra mano, años después: «La palabra la dio la Regencia».",
	aviso = "Entre los cartuchos del cofre queda un parte con la firma del rey Edric.",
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
		if not ok then logger.error("[Bateria] suceso: {}", tostring(err)) end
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

-- ── J1 · La Veleta (el Patio de Armas) ──────────────────────────────────────────────────────────────────────────
-- de dónde sopla → hacia dónde empuja (dx, dy)
local VIENTOS = { { "norte", 0, 1 }, { "este", -1, 0 }, { "sur", 0, -1 }, { "oeste", 1, 0 } }
local function aSotavento(x, y, dx, dy)
	for _, r in ipairs(PL().parapetos) do
		if r.x == x - dx and r.y == y - dy then return true end
	end
	return false
end
Bateria.aSotavento = aSotavento
local function anunciarRumbo(inst, j, giro)
	local v = VIENTOS[j.viento]
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = giro and tipo("CONTRAGIRO", "MUEVETE") or tipo("RUMBO", "MUEVETE"),
		habilidad = (giro and "¡Contragiro! " or "Rumbo: ") .. "sopla del " .. v[1] .. ": ponte detrás de un parapeto", ms = giro and 2000 or CFG.RUMBO_MS, jugadores = inst:vivos() })
end
local function rumbo(inst, j, m)
	j.viento = math.random(#VIENTOS)
	m:say(Cine.limpio("*la veleta gira con un chirrido: viento del " .. VIENTOS[j.viento][1] .. "*"), TALKTYPE_MONSTER_YELL)
	anunciarRumbo(inst, j, false)
	j.rumbo = { fin = ahora() + CFG.RUMBO_MS }
	if ahora() >= (j.contragiro or 0) then
		j.contragiro = ahora() + CFG.CONTRAGIRO_CADA
		luego(inst, CFG.RUMBO_MS - 2000, function()
			if not Creature(j.id) or j.estado ~= "COMBATE" or not j.rumbo then return end
			j.viento = (j.viento + math.random(1, 3) - 1) % #VIENTOS + 1
			Cine.dialogo(inst:vivos(), "La Veleta", LOOK.veleta, "Contragiro.", 1500)
			anunciarRumbo(inst, j, true)
		end)
	end
end
local function finRumbo(inst, j, m)
	j.rumbo = nil
	local v = VIENTOS[j.viento]
	local caen = 0
	for _, p in ipairs(enArena(inst, "veleta")) do
		local x, y = inst:rel(p:getPosition())
		if not aSotavento(x, y, v[2], v[3]) then
			caen = caen + 1
			golpe(inst, m, p, CFG.RUMBO_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_POFF)
			if Mesetas and Mesetas.empujar then Mesetas.empujar(p, v[2], v[3], CFG.EMPUJE) end
		end
	end
	inst:avisar(caen == 0 and "La ráfaga pasa: todos a sotavento." or ("La ráfaga barre el patio: %d al raso."):format(caen))
end
local function tickVeleta(inst)
	local j, m = jefe(inst, "veleta")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.veleta) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "La Veleta", LOOK.veleta, "*gira sobre su eje, chirriando: norte, este, sur, oeste*", 3500)
		end
		return
	end
	if vigilarArena(inst, "veleta", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.rumbo = {}, nil
		barrera(inst, "puerta", false)
		inst:avisar("La Veleta se detiene. La puerta del Patio de Armas se abre.", true)
	end) then
		return
	end
	if j.rumbo and ahora() >= j.rumbo.fin then finRumbo(inst, j, m) end
	if not j.rumbo and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.RUMBO_CADA
		rumbo(inst, j, m)
	end
	-- Remolinos: dos cada 30 s (uno con 2 jugadores), máximo 3; empujan a quien tocan (bateria/monstruos.lua)
	if ahora() >= (j.remolinos or 0) then
		j.remolinos = ahora() + CFG.REMOLINO_CADA
		local vivos = #inst:vivosDe(j.adds)
		if vivos < 3 then adds(inst, j, "Remolino", PL().adds.veleta, math.min(3 - vivos, (inst.tamano or 4) <= 2 and 1 or 2), nil) end
	end
	procesarMarcas(inst)
end
local function veletaMuere(inst)
	local j = inst.datos.jefes.veleta
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.veleta = true
	barrera(inst, "pesador", false)
	inst:hoguera("polvorin")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "La Veleta", LOOK.veleta, "*se queda clavada mirando al cabo*", 3000)
	inst:avisar("La Veleta ha caído. En el polvorín, al este, un cartucho suelto asoma de una caja.")
	botinJefe(inst, "La Veleta", { 170, 270 }, { { PLUMA, 2, 50 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · El Condensador (la Sala de las Bobinas) ──────────────────────────────────────────────────────────────────
local function anunciarPolos(inst, j, invertida)
	for g, s in pairs(j.polos or {}) do
		local p = Player(g)
		if p then
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("POLARIDAD", "SEPARENSE"),
				habilidad = (invertida and "¡Se invierte! Ahora eres " or "Polaridad: eres ") .. (s > 0 and "+" or "−") .. " (júntate con el signo contrario)",
				ms = invertida and 2000 or CFG.POLARIDAD_MS, jugadores = { p } })
			p:getPosition():sendMagicEffect(s > 0 and CONST_ME_ENERGYHIT or CONST_ME_MAGIC_BLUE)
		end
	end
end
local function polaridad(inst, j, m)
	m:say(Cine.limpio("*las bobinas zumban: más y menos*"), TALKTYPE_MONSTER_SAY)
	local vivos = enArena(inst, "condensador")
	for i = #vivos, 2, -1 do local k = math.random(i); vivos[i], vivos[k] = vivos[k], vivos[i] end
	j.polos = {}
	for i, p in ipairs(vivos) do j.polos[p:getGuid()] = i % 2 == 1 and 1 or -1 end
	anunciarPolos(inst, j, false)
	j.polaridad = { fin = ahora() + CFG.POLARIDAD_MS }
	if j.fase == 3 then
		luego(inst, CFG.POLARIDAD_MS - 2000, function()
			if not Creature(j.id) or j.estado ~= "COMBATE" or not j.polaridad then return end
			for g, s in pairs(j.polos) do j.polos[g] = -s end
			Cine.dialogo(inst:vivos(), "El Condensador", LOOK.condensador, "Inversión.", 1500)
			anunciarPolos(inst, j, true)
		end)
	end
end
local function finPolaridad(inst, j, m)
	j.polaridad = nil
	local caen = 0
	local lista = {}
	for g, s in pairs(j.polos or {}) do local p = Player(g); if p and not inst:caido(p) then lista[#lista + 1] = { p, s } end end
	for _, a in ipairs(lista) do
		for _, b in ipairs(lista) do
			if a[1]:getId() ~= b[1]:getId() and a[2] == b[2] and a[1]:getPosition():getDistance(b[1]:getPosition()) <= 2 then
				caen = caen + 1
				golpe(inst, m, a[1], CFG.POLARIDAD_PCT, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA)
				aviso(a[1], "Estabas junto a alguien de tu mismo signo: la descarga os atraviesa.")
				break
			end
		end
	end
	inst:avisar(caen == 0 and "La descarga se anula: cada polo con su contrario." or ("Descarga: %d con su mismo signo."):format(caen))
end
local function bobinas(inst, j, m)
	m:say(Cine.limpio("*dos bobinas se encienden en los extremos de la sala*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Bobinas: matadlas, cargan al Condensador", ms = 4000, jugadores = inst:vivos() })
	j.bobinas = j.bobinas or {}
	local n = (inst.tamano or 4) <= 2 and 1 or 2
	for i = 1, n do
		if #inst:vivosDe(j.bobinas) < 2 then
			local a = inst:crear("Bobina", PL().bobinas[i])
			if a then j.bobinas[#j.bobinas + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId(); a:getPosition():sendMagicEffect(CONST_ME_ENERGYAREA) end
		end
	end
end
local function tickCondensador(inst)
	local j, m = jefe(inst, "condensador")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.condensador) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Condensador", LOOK.condensador, "Más y menos. Lo igual se rechaza. Lo contrario se sostiene.", 3500)
		end
		return
	end
	if vigilarArena(inst, "condensador", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.polaridad, jj.bobinas, jj.polos = {}, 1, nil, {}, {}
		barrera(inst, "reja", false)
		inst:avisar("El Condensador se descarga. La reja se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "El Condensador", LOOK.condensador, "Hace falta carga. Siempre hace falta más carga.", 2500)
		j.bob = ahora() + 2000
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "El Condensador", LOOK.condensador, "Los polos se cansan. Se invierten.", 2500)
	end
	if j.polaridad and ahora() >= j.polaridad.fin then finPolaridad(inst, j, m) end
	if not j.polaridad and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.POLARIDAD_CADA
		polaridad(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.bob or 0) then
		j.bob = ahora() + CFG.BOBINA_CADA
		bobinas(inst, j, m)
	end
	if ahora() >= (j.cura or 0) then
		j.cura = ahora() + 4000
		local vivas = #inst:vivosDe(j.bobinas or {})
		if vivas > 0 then m:addHealth(math.floor(m:getMaxHealth() * CFG.BOBINA_CURA / 100 * vivas)); m:getPosition():sendMagicEffect(CONST_ME_ENERGYHIT) end
	end
	procesarMarcas(inst)
end
local function condensadorMuere(inst)
	local j = inst.datos.jefes.condensador
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.condensador = true
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "El Condensador", LOOK.condensador, "...sin carga... por fin...", 3000)
	inst:avisar("El Condensador ha caído. La capilla de la Guarnición, al oeste, está abierta.")
	botinJefe(inst, "El Condensador", { 190, 300 }, { { CRISTAL, 2, 60 } }, 1)
	inst:objetivos()
end

-- ── J3 · El Mariscal Lorre (el Puesto de Mando) ───────────────────────────────────────────────────────────────────
local function palancasActivas(inst)
	return math.max(2, math.min(#PL().palancas, inst.tamano or 4))
end
local function salva(inst, j, m)
	local a = PL().arenas.lorre
	local n = (inst.tamano or 4) <= 2 and 1 or 2
	local filas, cols = {}, {}
	while #filas < n do local y = math.random(a.y0 + 1, a.y1 - 1); local nueva = true; for _, f in ipairs(filas) do if math.abs(f - y) < 2 then nueva = false end end; if nueva then filas[#filas + 1] = y end end
	while #cols < n do local x = math.random(a.x0 + 1, a.x1 - 1); local nueva = true; for _, c in ipairs(cols) do if math.abs(c - x) < 2 then nueva = false end end; if nueva then cols[#cols + 1] = x end end
	local enF, enC = {}, {}
	for _, y in ipairs(filas) do enF[y] = true end
	for _, x in ipairs(cols) do enC[x] = true end
	Cine.dialogo(inst:vivos(), "El Mariscal Lorre", LOOK.lorre, j.fase == 1 and "¡Batería, salva!" or "¡Fuego a discreción!", 1500)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("SALVA", "MUEVETE"), habilidad = "Salva: sal de las filas y columnas marcadas", ms = CFG.SALVA_MS, jugadores = inst:vivos() })
	marcar(inst, casillasArena(inst, "lorre", function(x, y) return enF[y] or enC[x] end), CFG.SALVA_MS, "PELIGRO", function(p)
		golpe(inst, Creature(j.id), p, CFG.SALVA_PCT, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA)
	end)
end
local function ojo(inst, j, m)
	local a = PL().arenas.lorre
	local cx, cy = math.floor((a.x0 + a.x1) / 2), math.floor((a.y0 + a.y1) / 2)
	local q = math.random(4)
	local nombres = { "noroeste", "nordeste", "sudoeste", "sudeste" }
	local dentro = function(x, y)
		local oeste, norte = x <= cx, y <= cy
		return (q == 1 and oeste and norte) or (q == 2 and not oeste and norte) or (q == 3 and oeste and not norte) or (q == 4 and not oeste and not norte)
	end
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("OJO", "AGRUPENSE"), habilidad = "Ojo de la tormenta: todos al " .. nombres[q], ms = CFG.OJO_MS, jugadores = inst:vivos() })
	marcar(inst, casillasArena(inst, "lorre", function(x, y) return not dentro(x, y) end), CFG.OJO_MS, "PELIGRO", function(p)
		golpe(inst, Creature(j.id), p, CFG.OJO_PCT, COMBAT_ENERGYDAMAGE, CONST_ME_BIGCLOUDS)
		aviso(p, "Te quedaste fuera del ojo de la tormenta.")
	end)
end
local function lorreInmune(inst, j)
	if (j.inmune or 0) > ahora() then return true end
	return j.fase == 2 and (j.abierto or 0) <= ahora()
end
local function tickLorre(inst)
	local j, m = jefe(inst, "lorre")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.lorre) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Mariscal Lorre", LOOK.lorre, "Mariscal Lorre, de la Guarnición de las Mesetas. Nadie vuelve a encender ese faro. Nadie.", 4000)
		end
		return
	end
	if vigilarArena(inst, "lorre", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.palancas, jj.inmune, jj.abierto = {}, 1, {}, 0, 0
		barrera(inst, "camara", false)
		inst:avisar("Lorre vuelve a su mesa de mando. La entrada del Puesto de Mando se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		j.inmune = ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "El Mariscal Lorre", LOOK.lorre, "¡Cargad la Batería! ¡Escudo de tormenta!", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ESCUDO", "INTERRUMPE"), habilidad = "¡Escudo! Bajad dos palancas a la vez", ms = CFG.TRANSICION_MS, jugadores = inst:vivos() })
		j.salva = ahora() + CFG.SALVA_CADA2
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		j.abierto = 0
		Cine.dialogo(inst:vivos(), "El Mariscal Lorre", LOOK.lorre, "Disparé contra mi propio faro. La orden traía el sello de la Regencia.", 3000)
		j.ojo = ahora() + 3000
	end
	if j.fase == 2 and ahora() >= (j.brillo or 0) then
		j.brillo = ahora() + 2500
		if (j.abierto or 0) <= ahora() then m:getPosition():sendMagicEffect(CONST_ME_ENERGYAREA) end
	end
	if j.fase <= 2 and ahora() >= (j.salva or 0) then
		j.salva = ahora() + (j.fase == 1 and CFG.SALVA_CADA or CFG.SALVA_CADA2)
		salva(inst, j, m)
	end
	if j.fase == 3 and ahora() >= (j.ojo or 0) then
		j.ojo = ahora() + CFG.OJO_CADA
		ojo(inst, j, m)
	end
	procesarMarcas(inst)
end
local function lorreMuere(inst)
	local j = inst.datos.jefes.lorre
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.lorre = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "El Mariscal Lorre", LOOK.lorre, "Si se encendía... se llevaba a los demás... Pregunta en Ardamar... quién firmó... el Regente todavía habla...", 5000)
	Cine.escena(vivos, { { en = 5000, franjas = true }, { en = 5200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 9000, franjas = false } })
	botinJefe(inst, "El Mariscal Lorre", { 340, 580 }, { { CRISTAL, 2, 100 }, { CUERNO, 2, 60 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("bateria", inst) end
	inst:avisar(("El Mariscal Lorre ha caído (%d min, %d caídas). El portal de salida está en el Puesto de Mando: la Batería se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	veleta = function(inst, j)
		barrera(inst, "puerta", true)
		j.siguiente, j.adds, j.contragiro, j.remolinos = ahora() + 5000, j.adds or {}, ahora() + 20000, ahora() + 8000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Rumbo", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta se cierra. Cuando la Veleta marque el viento, poneos detrás de un parapeto, a sotavento.")
	end,
	condensador = function(inst, j)
		barrera(inst, "reja", true)
		j.siguiente, j.bobinas, j.polos = ahora() + 4000, {}, {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Polaridad", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. En cada Polaridad, júntate con alguien del signo contrario y aléjate de los de tu signo.")
	end,
	lorre = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.palancas, j.salva = 1, {}, ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Salva", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La entrada del Puesto de Mando se cierra. Salid de las filas que marque la Salva. Con el escudo, bajad dos palancas a la vez.")
	end,
}
local MUERTE = { veleta = veletaMuere, condensador = condensadorMuere, lorre = lorreMuere }

local jefeDanio = CreatureEvent("BateriaJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "veleta" or inst.hecho.s1) and (clave ~= "condensador" or inst.hecho.s2) and (clave ~= "lorre" or inst.hecho.s3) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if clave == "lorre" and lorreInmune(inst, j) then
					creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					return 0, primaryType, 0, secondaryType
				end
				if (j.inmune or 0) > ahora() then
					return 0, primaryType, 0, secondaryType
				end
				if clave == "lorre" and (j.doble or 0) > ahora() then   -- el escudo recién caído: daño doble
					return primaryDamage * 2, primaryType, secondaryDamage * 2, secondaryType
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("BateriaJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Bateria] muerte de {}: {}", clave, tostring(err)) end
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
		inst:avisar("La galería y el cuerpo de guardia están despejados: la puerta del Patio de Armas se abre. Algo chirría al viento.")
		inst:objetivos()
	end
	if h.veleta and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La galería de los condensadores está despejada: la reja de la Sala de las Bobinas se abre.")
		inst:objetivos()
	end
	if h.condensador and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: el Puesto de Mando, al oeste, está abierto. Cuatro palancas esperan.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.opcional and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La sala opcional es vuestra: el cofre, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { veleta = "s1", condensador = "s2", lorre = "s3" }
	for clave, j in pairs(inst.datos.jefes) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			local sitio = inst:pos(PL().P[clave])
			if c:getTarget() and inst.hecho[req[clave]] then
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
	procesarCola(inst)
	if not inst.hecho.veleta then tickVeleta(inst) end
	if inst.hecho.s2 and not inst.hecho.condensador then tickCondensador(inst) end
	if inst.hecho.s3 and not inst.hecho.lorre then tickLorre(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.veleta and not inst.datos.opcional then inst:pos(PL().P.ficha):sendMagicEffect(CONST_ME_ENERGYHIT) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ veleta = "La Veleta", condensador = "El Condensador", lorre = "El Mariscal Lorre" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("BateriaJefeDanio")
			m:registerEvent("BateriaJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1, polos = {}, bobinas = {}, palancas = {} }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.ficha, CFG.FICHA, CFG.AID_FICHA, "cartucho suelto")
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for _, r in ipairs(pl.palancas) do
		local it = itemEn(inst, r, CFG.PALANCA)
		if it then it:setActionId(CFG.AID_PALANCA); it:setAttribute(ITEM_ATTRIBUTE_NAME, "palanca de la Batería") end
	end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja la galería de los cañones y el cuerpo de guardia", h.s1 }, { "Derrota a la Veleta", h.veleta },
		{ "Despeja la galería de los condensadores", h.s2 }, { "Derrota al Condensador", h.condensador },
		{ "Baja al Puesto de Mando y despeja el rellano", h.s3 }, { "Derrota al Mariscal Lorre", h.lorre },
	}
	if inst.datos.opcional then l[#l + 1] = { "Opcional: la sala del cartucho suelto", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = MesetasPlano and MesetasPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 76, 80 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Aquí se apuntó contra la luz. Tres jefes, ~30 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Centinela de la Bateria", { lookType = 1071 } }, { "Elemental de la Bateria", { lookType = 290 } },
		{ "Grifo de la Bateria", { lookType = 1220 } }, { "Behemot de la Bateria", { lookType = 55 } }, { "Chispa de la Bateria", { lookType = 877 } },
	},
	jefe = { "El Mariscal Lorre", { lookType = LOOK.lorre }, "La salva · el escudo y las palancas · el ojo de la tormenta" },
	encuentros = { "La Veleta (el Patio de Armas)", "El Condensador (la Sala de las Bobinas)", "El Mariscal Lorre (el Puesto de Mando)" },
	botin = {},
	entrar = function(grupo) Bateria.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Bateria.FICHA = FICHA

function Bateria.disponible()
	return Bateria.activa == true
end
function Bateria.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("bateria") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Batería del Cielo. Escribe !salir para volver; la Puerta de la Batería te devuelve a la última hoguera.")
	end
	Dungeon.entrar("bateria", grupo)
end
function Bateria.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "bateria" and Dungeon.salir(player)
end

local arranque = GlobalEvent("BateriaArranque")
function arranque.onStartup()
	local portal = sitio("portal_bateria")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de las Mesetas sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "bateria.otbm", "rb")
	if not f then
		logger.warn("[Bateria] el mapa de las Mesetas está publicado pero falta {}bateria.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	-- filas 1 y 3 de la región de instancias, columnas IMPARES (cada = 2, desfase = 1): las pares ya tienen dueño (Fortaleza
	-- 0/2, Gorruk 4/6, Cripta 8/10, Archivo 12/14, Santuario 16/18, Fundición 20/22, Abadía 24/26, Bastión 28/30)
	Dungeon.definir("bateria", {
		plantilla = "bateria.otbm", filas = { 1, 3 }, cada = 2, desfase = 1, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_bateria"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, polvorin = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Bateria.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: la Batería se engancha a esa pregunta (como el Archivo)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conBateria then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Bateria.salir(p) end
		Fortaleza._conBateria = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Bateria.activa and not Dungeon.volver(player, "bateria") then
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
	if not inst or inst.tipo ~= "bateria" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_PALANCA then
		local j = inst.datos.jefes.lorre
		if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate a la palanca."); return true end
		local i
		for k, r in ipairs(pl.palancas) do if inst:pos(r) == pos then i = k end end
		if not i or not j or j.fase ~= 2 or i > palancasActivas(inst) then aviso(player, "La palanca no responde."); return true end
		if (j.abierto or 0) > ahora() then aviso(player, "El escudo ya está abierto: ¡atacad!"); return true end
		pos:sendMagicEffect(CONST_ME_ENERGYHIT)
		j.palancas = j.palancas or {}
		j.palancas[i] = ahora()
		for k, t in pairs(j.palancas) do
			if k ~= i and ahora() - t <= CFG.PALANCAS_MS then
				j.abierto, j.doble, j.palancas = ahora() + CFG.ABIERTO_MS, ahora() + CFG.DOBLE_MS, {}
				Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("PALANCAS", "INTERRUMPE"), habilidad = "¡El escudo cae! 8 s (doble daño los 4 primeros)", ms = CFG.ABIERTO_MS, jugadores = inst:vivos() })
				inst:avisar("¡Dos palancas a la vez! El escudo de tormenta de Lorre cae 8 segundos.")
				local m = Creature(j.id)
				if m then m:getPosition():sendMagicEffect(CONST_ME_POFF) end
				return true
			end
		end
		aviso(player, "Bajas la palanca. Hace falta otra, a la vez.")
	elseif aid == CFG.AID_FICHA then
		if not inst.hecho.veleta then aviso(player, "El cartucho no se deja sacar mientras la Veleta gira."); return true end
		if not inst.datos.opcional then
			local t = Tile(inst:pos(pl.P.puertaCincel))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.opcional = true
			inst:avisar("Sacas el cartucho suelto: al este del polvorín se abre una sala que no está en ningún plano.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los de la sala no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la sala.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(180, 290), inst, "Sala opcional")
			if math.random(100) <= 30 then entregar(player, CRISTAL, 2, inst, "Sala opcional") end
			pista(player, "parte_edric_bateria", PARTE_EDRIC)
			pos:sendMagicEffect(CONST_ME_ENERGYHIT)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_PALANCA, CFG.AID_FICHA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !bateria ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !bateria limpiar P1|…|Op · jefe veleta|condensador|lorre N · ir NOMBRE · estado · sotavento (detrás del parapeto 1) ·
--   polo (tu signo)
local prueba = TalkAction("!bateria")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "bateria" then
		aviso(player, "Primero entra a la Batería.")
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
	elseif que == "sotavento" and inst.datos.jefes.veleta then
		local j = inst.datos.jefes.veleta
		local v = VIENTOS[j.viento or 1]
		local n = tonumber(a) or 1
		local r = PL().parapetos[n]
		player:teleportTo(inst:pos({ x = r.x + v[2], y = r.y + v[3], z = r.z }))
		aviso(player, "Viento del " .. v[1] .. ": detrás del parapeto " .. n)
	elseif que == "polo" and inst.datos.jefes.condensador then
		local s = (inst.datos.jefes.condensador.polos or {})[player:getGuid()]
		aviso(player, "Tu signo: " .. tostring(s))
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%"
		end
		local lo = inst.datos.jefes.lorre
		if lo then partes[#partes + 1] = "escudo=" .. ((lo.abierto or 0) > ahora() and "abierto" or "arriba") end
		table.sort(partes)
		aviso(player, ("bateria copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !bateria limpiar P1 | jefe lorre 40 | ir lorre | sotavento 1 | polo | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
