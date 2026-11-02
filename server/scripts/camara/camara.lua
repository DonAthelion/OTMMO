-- La Cámara del Noveno Sello: dungeon INSTANCIADA del Umbral de Brasa (nivel 96-100, de 2 a 4) y el ENCUENTRO FINAL de la
-- campaña «El Último Faro». Diseño: vault OT-MMO/mapas/region-10/plano.md §7 (decisiones tomadas: filas 13 y 15, columnas
-- impares; montura rara el cascoceniza). Plantilla: camara.otbm (tools/map-editor/scripts/construir_camara.mts, que escribe
-- los puntos en camara/plano.lua → CamaraPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y reaparecer,
-- cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio. Modelo: palacio/palacio.lua.
-- Lema: «Bajo el faro, la luz la pagaba uno.»
-- Los TRES JEFES DUERMEN hasta que un jugador les hace daño (plan de raids §7): quietos, sin moverse ni atacar
-- (Umbral.dormir, monstruos/umbral.lua); entrar en su radio no los despierta. Si la arena se vacía, vuelven a dormirse.
--
--   1. z7 · la Sala de los Grilletes: P1 y P2 → puerta → J1 El Carcelero de Ascuas: «Grilletes» cada 20 s (8 s): encadena a
--      dos jugadores (no al tanque si hay otro); cada segundo que estén a más de 3 casillas, un 8 % a los dos. Con 2
--      jugadores, los dos. «Chispas» cada 25 s: persiguen a alguien y estallan al alcanzarlo (25 %): hay que correr o
--      matarlas. [el sello suelto → la sala opcional: cofre con la carta de Severo] → trampilla.
--   2. z8 · la Sala de las Cadencias: P3 y P4 → reja → J2 La Lectora de Cadencias: «Cadencia» cada 22 s: lee la cadencia de
--      uno de los ocho faros apagados (p. ej. «dos y dos») y golpea una mitad de la sala (oeste o este, la raya de basalto
--      cuenta para las dos) tantas veces como el primer número, luego la otra mitad tantas como el segundo… (12 % por
--      golpe, 1,5 s entre golpes). Hay que cambiar de mitad al compás. Fase 2 (< 50 %): dos Lentes Rotas que mientras vivan
--      suben el golpe al 18 % y acortan el compás a 1,1 s.
--   3. z9 · el Salón del Sello: P5 y P6 → J3 El Portaascuas, con diálogo: fase 1 (100-65 %) «El Precio» cada 18 s (barra de
--      6 s): un Elegido (no el tanque si hay otro); al terminar, un 90 % REPARTIDO entre todos los que estén a ≤ 2 del
--      Elegido (solo 90 %, dos 45 %, tres 30 %, cuatro 22 %). Transición (3 s, inmune). Fase 2 (65-30 %): «Los Ocho
--      Fuegos»: tantas Ascuas de Faro como jugadores (2-4); mientras viva alguna, el Portaascuas recibe un 75 % menos y cada
--      una quema un 4 % a todos cada 4 s; si muere una y las demás siguen vivas 10 s, la muerta se reaviva. Fase 3 (< 30 %):
--      «La Contención» cada 15 s (barra de 6 s): la Sobrecarga del Noveno Sello reparte un 100 % entre los que estén SOBRE el
--      Sello (3 × 3 de mármol negro); quien esté fuera recibe un 60 %. A los 2 s, «Ofrenda»: aparta a uno 3 casillas.
--      El Portaascuas cae diciendo dónde se equivocó: el cierre de la campaña sigue en umbral/reencendido.lua.
-- Inerte hasta que exista el mapa del Umbral (la casilla de la Puerta del Sello) Y la plantilla en
-- data-canary/world/otmmo/instancias/camara.otbm: antes no registra la dungeon.
-- Avisos: GRILLETES, CADENCIA, PRECIO y SELLO se usan solo si Avisos.TIPOS los conoce; si no, SEPÁRENSE / MUÉVETE /
-- AGRÚPENSE, que el cliente publicado ya pinta.

Camara = {}

local CFG = {
	AID_PORTAL = 45432, AID_SALIDA = 45433, AID_FICHA = 45434, AID_COFRE = 45435,
	ITEM_PORTAL = 1949, FICHA = 3901, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47411,
	-- el Carcelero
	GRILLETE_CADA = 20000, GRILLETE_MS = 8000, GRILLETE_DIST = 3, GRILLETE_PCT = 8, CHISPA_CADA = 25000,
	-- la Lectora
	CADENCIA_CADA = 22000, CADENCIA_PASO = 1500, CADENCIA_PASO2 = 1100, CADENCIA_PCT = 12, CADENCIA_PCT2 = 18, LENTES_CADA = 30000,
	-- el Portaascuas
	PRECIO_CADA = 18000, PRECIO_MS = 6000, PRECIO_PCT = 90, PRECIO_RADIO = 2, TRANSICION_MS = 3000,
	ASCUA_PULSO = 4000, ASCUA_PCT = 4, ASCUA_REAVIVA = 10000, ASCUA_REDUCE = 75,
	SELLO_CADA = 15000, SELLO_MS = 6000, SELLO_PCT = 100, FUERA_PCT = 60, OFRENDA_MS = 2000,
}
local NOMBRE = "La Cámara del Noveno Sello"
local LOOK = { carcelero = 243, lectora = 150, portaascuas = 145 }
local ORO, BABA, MAGMA, CORAZON = 3031, 9637, 16130, 9636

local function PL()
	return CamaraPlano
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

-- Bono diario: el 15 % del tramo en ≈ 27 pasadas (plano §0): 24 150 a nivel 94-100.
local function bonoXp(nivel)
	if nivel < 94 then return 0 end
	return math.floor(0.3236 * 74600 / 50 + 0.5) * 50
end
Camara.bonoXp = bonoXp

-- Botín: piezas de nivel 98 del Umbral (scripts/generar-items.py, AJUSTES_UMBRAL), calidad de Equipo.
local BOTIN = {
	[4] = { { 49530, "espada del Portaascuas" }, { 8053, "armadura del Umbral" }, { 3400, "yelmo de los Ocho Fuegos" }, { 37607, "grebas del Portaascuas" }, { 3439, "escudo del Portaascuas" } },
	[2] = { { 49885, "vara de las Cadencias" }, { 39164, "manto del Noveno Sello" }, { 39166, "calzas de la Lectora" }, { 49533, "tocado de brasa" } },
	[1] = { { 49882, "varita de las Ascuas" }, { 39164, "manto del Noveno Sello" }, { 39166, "calzas de la Lectora" }, { 49533, "tocado de brasa" } },
	[3] = { { 49522, "ballesta del Faro" }, { 8058, "coraza de colada" }, { 49532, "visera del Carcelero" }, { 22087, "perneras del Carcelero" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 10201, "botas del Noveno Sello" }, { 22767, "amuleto de la Lectora" }, { 20182, "anillo de las Ascuas" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Cámara del Noveno Sello", { pieza[1] } })
	end
end
-- La carta de Severo (sala opcional: por qué el Portaascuas cree lo que cree, §9)
local CARTA_SEVERO = {
	storage = 47412, item = 2821, nombre = "La carta de Severo",
	descripcion = "Una carta sin enviar, con la letra de un farero joven: «Majestad: si os atáis solo a la luz de Vigilia, todos aprenderán que así se hace. Dejad que os ayudemos. Somos nueve por faro.» Debajo, con letra vieja: «No esperó. Lo hizo solo. Y yo aprendí.»",
	aviso = "Entre las herramientas del cofre hay una carta que nunca se envió.",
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

-- ── Utilidades (como en el Palacio) ───────────────────────────────────────────────────────────────────────────────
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
		if not ok then logger.error("[Camara] suceso: {}", tostring(err)) end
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
	if inst:caido(p) or n <= 0 then return end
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
		Umbral.dormir(c)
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
local function barajar(l)
	for i = #l, 2, -1 do local k = math.random(i); l[i], l[k] = l[k], l[i] end
	return l
end
-- jugadores de la arena sin el tanque (Guardián) si hay otro; barajados
local function sinTanque(inst, clave)
	local vivos, cand = enArena(inst, clave), {}
	for _, p in ipairs(vivos) do if not Combate.esTanque(p) then cand[#cand + 1] = p end end
	if #cand == 0 then cand = vivos end
	return barajar(cand), vivos
end

-- ── J1 · El Carcelero de Ascuas (la Sala de los Grilletes) ─────────────────────────────────────────────────────────
local function grilletes(inst, j, m)
	local cand, vivos = sinTanque(inst, "carcelero")
	if #vivos < 2 then return end
	local a, b = cand[1], nil
	for _, p in ipairs(vivos) do if p:getId() ~= a:getId() and (not b or not Combate.esTanque(p)) then b = p end end
	if not b then return end
	j.grillete = { a = a:getGuid(), b = b:getGuid(), fin = ahora() + CFG.GRILLETE_MS, tic = ahora() + 1000 }
	m:say(Cine.limpio("*arrastra dos cadenas al rojo*"), TALKTYPE_MONSTER_YELL)
	Cine.dialogo(inst:vivos(), "El Carcelero de Ascuas", LOOK.carcelero, a:getName() .. " y " .. b:getName() .. ". Juntos, o ardéis los dos.", 2000)
	for _, p in ipairs({ a, b }) do p:getPosition():sendMagicEffect(CONST_ME_HITBYFIRE) end
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("GRILLETES", "AGRUPENSE"), habilidad = "Grilletes: " .. a:getName() .. " y " .. b:getName() .. ", a ≤ 3 el uno del otro", ms = CFG.GRILLETE_MS, jugadores = inst:vivos() })
end
local function vigilarGrilletes(inst, j, m)
	local g = j.grillete
	if not g then return end
	if ahora() >= g.fin then j.grillete = nil; inst:avisar("Las cadenas se enfrían."); return end
	if ahora() < g.tic then return end
	g.tic = ahora() + 1000
	local a, b = Player(g.a), Player(g.b)
	if not (a and b) or inst:caido(a) or inst:caido(b) then j.grillete = nil; return end
	if a:getPosition():getDistance(b:getPosition()) > CFG.GRILLETE_DIST then
		for _, p in ipairs({ a, b }) do golpe(inst, m, p, CFG.GRILLETE_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE) end
	end
end
local function chispas(inst, j, m)
	local cand = sinTanque(inst, "carcelero")
	local n = (inst.tamano or 4) <= 2 and 1 or 2
	for i = 1, math.min(n, #cand) do
		local a = inst:crear("Chispa del Carcelero", PL().adds.carcelero[i])
		if a then
			j.adds[#j.adds + 1] = a:getId()
			a:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
			Amenaza.sumar(a, cand[i], 1000); a:selectTarget(cand[i])
			aviso(cand[i], "Una chispa del Carcelero te persigue: córrele o mátala antes de que te alcance.")
		end
	end
end
local function tickCarcelero(inst)
	local j, m = jefe(inst, "carcelero")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.carcelero) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Carcelero de Ascuas", LOOK.carcelero, "Bajo el faro, la luz la pagaba uno. Yo le ponía los grilletes. ¿Quién de vosotros?", 3500)
		end
		return
	end
	if vigilarArena(inst, "carcelero", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.grillete = {}, nil
		barrera(inst, "puerta", false)
		inst:avisar("El Carcelero cuelga las cadenas. La puerta de la Sala se abre.", true)
	end) then
		return
	end
	vigilarGrilletes(inst, j, m)
	if not j.grillete and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.GRILLETE_CADA
		grilletes(inst, j, m)
	end
	if ahora() >= (j.chispas or 0) then
		j.chispas = ahora() + CFG.CHISPA_CADA
		chispas(inst, j, m)
	end
	procesarMarcas(inst)
end
local function carceleroMuere(inst)
	local j = inst.datos.jefes.carcelero
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.carcelero = true
	barrera(inst, "pesador", false)
	inst:hoguera("herreria")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "El Carcelero de Ascuas", LOOK.carcelero, "...dos a la vez... no se puede encadenar a dos que no se sueltan...", 3000)
	inst:avisar("El Carcelero de Ascuas ha caído. En la herrería, al este, un sello suelto asoma de un yunque.")
	botinJefe(inst, "El Carcelero de Ascuas", { 240, 360 }, { { BABA, 2, 50 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · La Lectora de Cadencias (la Sala de las Cadencias) ─────────────────────────────────────────────────────────
local CADENCIAS = {
	{ "Faro Anegado", "dos y dos", { 2, 2 } }, { "Faro del Cabo Roto", "uno, uno y tres", { 1, 1, 3 } }, { "Faro Caído", "cuatro", { 4 } },
	{ "Faro de la Raíz", "uno y dos", { 1, 2 } }, { "Faro de Levante", "dos, uno y uno", { 2, 1, 1 } }, { "Faro del Viento Roto", "cinco", { 5 } },
	{ "Faro de la Corona", "uno y cuatro", { 1, 4 } }, { "Faro del Umbral", "tres y dos", { 3, 2 } },
}
local function mitad(inst, cual)
	local raya = PL().raya
	local a = PL().arenas.lectora
	local l = {}
	for y = a.y0, a.y1 do for x = a.x0, a.x1 do
		if (cual == "oeste" and x <= raya) or (cual == "este" and x >= raya) then
			local p = inst:pos(x, y, a.z)
			if pisable(p) then l[#l + 1] = p end
		end
	end end
	return l
end
local function cadencia(inst, j, m)
	local c = CADENCIAS[math.random(#CADENCIAS)]
	if c[1] == j.anterior then c = CADENCIAS[(math.random(#CADENCIAS - 1) % #CADENCIAS) + 1] end
	j.anterior = c[1]
	local lado = math.random(2) == 1 and "oeste" or "este"
	local paso = #inst:vivosDe(j.lentes or {}) > 0 and CFG.CADENCIA_PASO2 or CFG.CADENCIA_PASO
	local dano = #inst:vivosDe(j.lentes or {}) > 0 and CFG.CADENCIA_PCT2 or CFG.CADENCIA_PCT
	Cine.dialogo(inst:vivos(), "La Lectora de Cadencias", LOOK.lectora, c[1] .. ": " .. c[2] .. ".", 2000)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("CADENCIA", "MUEVETE"), habilidad = "Cadencia " .. c[2] .. ": empieza por el " .. lado .. "; cambia de mitad al compás", ms = 2500, jugadores = inst:vivos() })
	local t = 2500
	for _, n in ipairs(c[3]) do
		local cas = mitad(inst, lado)
		for _ = 1, n do
			local esto = t
			luego(inst, esto - 1200, function()
				if j.estado ~= "COMBATE" then return end
				marcar(inst, cas, 1200, "PELIGRO", function(p) golpe(inst, Creature(j.id), p, dano, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA) end)
			end)
			t = t + paso
		end
		lado = lado == "oeste" and "este" or "oeste"
		t = t + paso   -- un compás de silencio para cambiar de mitad
	end
	j.libre = ahora() + t
end
local function lentes(inst, j, m)
	m:say(Cine.limpio("*dos lentes rotas giran hacia ella*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Lentes Rotas: rompedlas, afinan la cadencia", ms = 4000, jugadores = inst:vivos() })
	j.lentes = j.lentes or {}
	for i = 1, 2 do
		if #inst:vivosDe(j.lentes) < 2 then
			local a = inst:crear("Lente Rota", PL().adds.lectora[i])
			if a then j.lentes[#j.lentes + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId(); a:getPosition():sendMagicEffect(CONST_ME_ENERGYAREA) end
		end
	end
end
local function tickLectora(inst)
	local j, m = jefe(inst, "lectora")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.lectora) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "La Lectora de Cadencias", LOOK.lectora, "Ocho faros, ocho cadencias. Yo las leo todas. Bailad al compás o ardéis.", 3500)
		end
		return
	end
	if vigilarArena(inst, "lectora", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.lentes, jj.libre = {}, 1, {}, nil
		barrera(inst, "reja", false)
		inst:avisar("La Lectora cierra el portulano. La reja se abre.", true)
	end) then
		return
	end
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.5 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "La Lectora de Cadencias", LOOK.lectora, "Más deprisa. Las lentes saben contar mejor que vosotros.", 2500)
		j.len = ahora() + 2000
	end
	if ahora() >= (j.libre or 0) and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.CADENCIA_CADA
		cadencia(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.len or 0) then
		j.len = ahora() + CFG.LENTES_CADA
		lentes(inst, j, m)
	end
	procesarMarcas(inst)
end
local function lectoraMuere(inst)
	local j = inst.datos.jefes.lectora
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.lectora = true
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "La Lectora de Cadencias", LOOK.lectora, "...nueve cadencias... y yo solo leía ocho... la novena no se lee: se sostiene...", 3000)
	inst:avisar("La Lectora de Cadencias ha caído. La capilla de la Guardia, al oeste, está abierta.")
	botinJefe(inst, "La Lectora de Cadencias", { 260, 380 }, { { MAGMA, 2, 60 } }, 1)
	inst:objetivos()
end

-- ── J3 · El Portaascuas (el Salón del Sello) ────────────────────────────────────────────────────────────────────────
local function enSello(inst, p)
	local x, y = inst:rel(p:getPosition())
	for _, r in ipairs(PL().sello) do
		if r.x == x and r.y == y and p:getPosition().z == inst:pos(r).z then return true end
	end
	return false
end
Camara.enSello = enSello
local function precio(inst, j, m)
	local cand = sinTanque(inst, "portaascuas")
	if #cand == 0 then return end
	local e = cand[1]
	j.precio = { fin = ahora() + CFG.PRECIO_MS, elegido = e:getGuid() }
	e:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "Paga tú, " .. e:getName() .. ". Uno paga. Siempre uno.", 2000)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("PRECIO", "AGRUPENSE"), habilidad = "El Precio: todos junto a " .. e:getName() .. " (a ≤ 2): se reparte", ms = CFG.PRECIO_MS, jugadores = inst:vivos() })
end
local function finPrecio(inst, j, m)
	local pr = j.precio
	j.precio = nil
	local e = Player(pr.elegido)
	if not e or inst:caido(e) then return end
	local junto = {}
	for _, p in ipairs(enArena(inst, "portaascuas")) do
		if p:getPosition():getDistance(e:getPosition()) <= CFG.PRECIO_RADIO then junto[#junto + 1] = p end
	end
	local n = math.max(1, #junto)
	local cada = math.floor(CFG.PRECIO_PCT / n + 0.5)
	for _, p in ipairs(junto) do golpe(inst, m, p, cada, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA) end
	inst:avisar(n == 1 and ("El Precio cae entero sobre %s: un %d %%."):format(e:getName(), cada) or ("El Precio se reparte entre %d: un %d %% a cada uno."):format(n, cada))
end
local function fuegos(inst, j, m)
	j.ascuas, j.muertas = {}, {}
	local n = math.max(2, math.min(4, inst.tamano or 4))
	Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "Ocho faros apagados. Ocho ascuas. Las llevo yo solo, como debe ser.", 2500)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Los Ocho Fuegos: matad las ascuas a la vez (10 s) o se reavivan", ms = 4000, jugadores = inst:vivos() })
	for i = 1, n do
		local r = PL().adds.portaascuas[i]
		local a = inst:crear("Ascua de Faro", r)
		if a then
			j.ascuas[i] = { id = a:getId(), r = r }
			j.adds[#j.adds + 1] = a:getId()
			porJefe[a:getId()] = inst
			a:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
		end
	end
	j.pulso = ahora() + CFG.ASCUA_PULSO
end
local function ascuasVivas(inst, j)
	local n = 0
	for _, a in pairs(j.ascuas or {}) do if a.id and Creature(a.id) then n = n + 1 end end
	return n
end
local function vigilarFuegos(inst, j, m)
	if not j.ascuas then return end
	local vivas = ascuasVivas(inst, j)
	if vivas > 0 and ahora() >= (j.pulso or 0) then
		j.pulso = ahora() + CFG.ASCUA_PULSO
		for _, p in ipairs(enArena(inst, "portaascuas")) do golpe(inst, m, p, CFG.ASCUA_PCT * vivas, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE) end
	end
	-- una ascua muerta con otras vivas durante 10 s se reaviva
	for i, a in pairs(j.ascuas) do
		if a.muerta and vivas > 0 and ahora() - a.muerta >= CFG.ASCUA_REAVIVA then
			local na = inst:crear("Ascua de Faro", a.r)
			if na then
				a.id, a.muerta = na:getId(), nil
				j.adds[#j.adds + 1] = na:getId()
				porJefe[na:getId()] = inst
				na:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
				inst:avisar("Un fuego se reaviva: las ascuas hay que apagarlas a la vez, no de una en una.")
			end
		end
	end
	if vivas == 0 and not j.apagadas then
		j.apagadas = true
		Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "...¿todas a la vez? Eso no lo hace uno solo.", 2500)
	end
end
local function contencion(inst, j, m)
	j.sello = { fin = ahora() + CFG.SELLO_MS }
	Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, j.sellos and "Otra vez el Sello. ¿Quién lo sostiene?" or "El Noveno Sello se desborda. ¡Que lo sostenga uno!", 2500)
	j.sellos = (j.sellos or 0) + 1
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("SELLO", "AGRUPENSE"), habilidad = "La Contención: todos SOBRE el Sello negro", ms = CFG.SELLO_MS, jugadores = inst:vivos() })
	for _, r in ipairs(PL().sello) do inst:pos(r):sendMagicEffect(CONST_ME_HOLYAREA) end
	luego(inst, CFG.OFRENDA_MS, function()
		if j.estado ~= "COMBATE" or not Creature(j.id) then return end
		local cand = sinTanque(inst, "portaascuas")
		local v = cand[1]
		if not v or #inst:vivos() < 2 then return end
		local c = inst:pos(PL().sello[5])
		local q = v:getPosition()
		local dx, dy = q.x - c.x, q.y - c.y
		if dx == 0 and dy == 0 then dx = 1 end
		dx, dy = dx ~= 0 and (dx > 0 and 1 or -1) or 0, dy ~= 0 and (dy > 0 and 1 or -1) or 0
		local destino
		for i = 1, 3 do local r = Position(q.x + dx * i, q.y + dy * i, q.z); if pisable(r) and not Tile(r):getTopCreature() then destino = r else break end end
		if destino then v:teleportTo(destino, true); destino:sendMagicEffect(CONST_ME_POFF) end
		Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "Ofrenda. Tú no estás con ellos, " .. v:getName() .. ".", 1500)
		aviso(v, "El Portaascuas te aparta del Sello: vuelve con los demás.")
	end)
end
local function finContencion(inst, j, m)
	j.sello = nil
	local vivos = enArena(inst, "portaascuas")
	local dentro, fuera = {}, {}
	for _, p in ipairs(vivos) do if enSello(inst, p) then dentro[#dentro + 1] = p else fuera[#fuera + 1] = p end end
	local cada = #dentro > 0 and math.floor(CFG.SELLO_PCT / #dentro + 0.5) or 0
	for _, p in ipairs(dentro) do golpe(inst, m, p, cada, COMBAT_HOLYDAMAGE, CONST_ME_HOLYAREA) end
	for _, p in ipairs(fuera) do golpe(inst, m, p, CFG.FUERA_PCT, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA) end
	inst:avisar(#dentro == 0 and ("Nadie sostiene el Sello: un %d %% a cada uno."):format(CFG.FUERA_PCT)
		or ("La Sobrecarga se reparte entre los %d del Sello: un %d %% a cada uno%s."):format(#dentro, cada, #fuera > 0 and (", y un " .. CFG.FUERA_PCT .. " % a los de fuera") or ""))
end
local function portaascuasInmune(inst, j)
	return (j.inmune or 0) > ahora()
end
local function tickPortaascuas(inst)
	local j, m = jefe(inst, "portaascuas")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.portaascuas) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "Severo, último farero del Umbral. Te esperaba: tu nombre estaba subrayado tres veces. Ven y paga.", 4000)
		end
		return
	end
	if vigilarArena(inst, "portaascuas", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.ascuas, jj.inmune, jj.precio, jj.sello, jj.apagadas = {}, 1, nil, 0, nil, nil, nil
		barrera(inst, "camara", false)
		inst:avisar("El Portaascuas vuelve a su brasero. La entrada del Salón se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		j.precio = nil
		j.inmune = ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "Edric lo sostuvo solo. Yo lo sostendré solo. Así se hace.", 2500)
		j.fue = ahora() + CFG.TRANSICION_MS
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		quitar(inst, j.adds)
		j.ascuas, j.precio = nil, nil
		Cine.dialogo(inst:vivos(), "El Portaascuas", LOOK.portaascuas, "No... el Sello tira de todos... ¡que lo pague uno, uno solo!", 3000)
		j.sel = ahora() + 3000
	end
	if j.fase == 1 or (j.fase == 2 and j.ascuas and ascuasVivas(inst, j) == 0) then
		if j.precio and ahora() >= j.precio.fin then finPrecio(inst, j, m) end
		if not j.precio and ahora() >= (j.pre or 0) then
			j.pre = ahora() + CFG.PRECIO_CADA
			precio(inst, j, m)
		end
	end
	if j.fase == 2 and not j.ascuas and ahora() >= (j.fue or 0) then fuegos(inst, j, m) end
	if j.fase == 2 then vigilarFuegos(inst, j, m) end
	if j.fase == 3 then
		if j.sello and ahora() >= j.sello.fin then finContencion(inst, j, m) end
		if not j.sello and ahora() >= (j.sel or 0) then
			j.sel = ahora() + CFG.SELLO_CADA
			contencion(inst, j, m)
		end
	end
	procesarMarcas(inst)
end
-- las Ascuas de Faro: al morir se apunta la hora (si las demás siguen vivas 10 s, se reaviva)
local ascuaMuerte = CreatureEvent("CamaraAscuaMuerte")
function ascuaMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	local j = inst and inst.datos.jefes.portaascuas
	if not j or not j.ascuas then return true end
	for _, a in pairs(j.ascuas) do
		if a.id == creature:getId() then a.id, a.muerta = nil, ahora() end
	end
	return true
end
ascuaMuerte:register()
local function portaascuasMuere(inst)
	local j = inst.datos.jefes.portaascuas
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.portaascuas = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "El Portaascuas", LOOK.portaascuas, "Severo... farero del Umbral... Éramos nueve por faro... Edric no esperó... y yo aprendí lo que no era... Tomad las ascuas. No las llevéis solos.", 6000)
	Cine.escena(vivos, { { en = 6000, franjas = true }, { en = 6200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 10000, franjas = false } })
	botinJefe(inst, "El Portaascuas", { 420, 700 }, { { CORAZON, 1, 100 }, { MAGMA, 2, 60 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("camara", inst) end
	inst:avisar(("El Portaascuas ha caído (%d min, %d caídas). El portal de salida está en el Salón del Sello: la Cámara se cierra en 1 minuto. El brasero del faro espera arriba.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	carcelero = function(inst, j)
		barrera(inst, "puerta", true)
		j.siguiente, j.adds, j.chispas = ahora() + 5000, j.adds or {}, ahora() + 10000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Grilletes", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta se cierra. Si el Carcelero os encadena, no os separéis más de tres casillas. Las chispas, lejos.")
	end,
	lectora = function(inst, j)
		barrera(inst, "reja", true)
		j.siguiente, j.lentes, j.fase = ahora() + 4000, {}, 1
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Cadencia", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. Cuando la Lectora lea una cadencia, cambiad de mitad de la sala al compás: la raya de basalto no os salva.")
	end,
	portaascuas = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.pre = 1, ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "El Precio", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La entrada del Salón se cierra. El Precio: junto al elegido, se reparte. Las ascuas: a la vez. El Sello: todos encima.")
	end,
}
local MUERTE = { carcelero = carceleroMuere, lectora = lectoraMuere, portaascuas = portaascuasMuere }
local REQ = { carcelero = "s1", lectora = "s2", portaascuas = "s3" }

local jefeDanio = CreatureEvent("CamaraJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				local jugador = attacker and (attacker:isPlayer() and attacker or (attacker:getMaster() and attacker:getMaster():isPlayer() and attacker:getMaster())) or nil
				if j.estado == "ESPERA" then
					-- dormido: solo despierta con daño de un jugador (o su mascota) y con su sección despejada
					if not (jugador and inst.hecho[REQ[clave]]) then return 0, primaryType, 0, secondaryType end
					j.estado = "COMBATE"
					Umbral.despertar(creature, jugador)
					INICIO[clave](inst, j)
				end
				if portaascuasInmune(inst, j) then
					creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					return 0, primaryType, 0, secondaryType
				end
				if clave == "portaascuas" and j.fase == 2 and j.ascuas and ascuasVivas(inst, j) > 0 then
					local f = 1 - CFG.ASCUA_REDUCE / 100
					if math.random(4) == 1 then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT) end
					return math.floor(primaryDamage * f), primaryType, math.floor(secondaryDamage * f), secondaryType
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("CamaraJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Camara] muerte de {}: {}", clave, tostring(err)) end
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
		inst:avisar("La galería y la antesala están despejadas: la puerta de la Sala de los Grilletes se abre. Suenan cadenas.")
		inst:objetivos()
	end
	if h.carcelero and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La galería de las lentes está despejada: la reja de la Sala de las Cadencias se abre.")
		inst:objetivos()
	end
	if h.lectora and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: el Salón del Sello, al oeste, está abierto. Un sello negro en el suelo.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.opcional and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La sala opcional es vuestra: el cofre, al fondo.")
		inst:objetivos()
	end
end
-- dormidos: si algo los movió de su sitio (empujón, área ajena), vuelven a él
local function vigilarEspera(inst)
	for clave, j in pairs(inst.datos.jefes) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			if not Umbral.dormido(c) then Umbral.dormir(c) end
			if c:getPosition():getDistance(inst:pos(PL().P[clave])) > 0 then c:teleportTo(inst:pos(PL().P[clave]), true) end
		end
	end
end
local function tick(inst)
	revisar(inst)
	vigilarEspera(inst)
	procesarCola(inst)
	if not inst.hecho.carcelero then tickCarcelero(inst) end
	if inst.hecho.s2 and not inst.hecho.lectora then tickLectora(inst) end
	if inst.hecho.s3 and not inst.hecho.portaascuas then tickPortaascuas(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.carcelero and not inst.datos.opcional then inst:pos(PL().P.ficha):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ carcelero = "El Carcelero de Ascuas", lectora = "La Lectora de Cadencias", portaascuas = "El Portaascuas" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("CamaraJefeDanio")
			m:registerEvent("CamaraJefeMuerte")
			Umbral.dormir(m)
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1 }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.ficha, CFG.FICHA, CFG.AID_FICHA, "sello suelto")
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for _, r in ipairs(pl.braseros) do
		local it = itemEn(inst, r, 2110)
		if it then it:setAttribute(ITEM_ATTRIBUTE_NAME, "brasero de la Guardia") end
	end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja la galería de las ascuas y la antesala", h.s1 }, { "Derrota al Carcelero de Ascuas", h.carcelero },
		{ "Despeja la galería de las lentes", h.s2 }, { "Derrota a la Lectora de Cadencias", h.lectora },
		{ "Baja al Salón del Sello y despeja el rellano", h.s3 }, { "Derrota al Portaascuas", h.portaascuas },
	}
	if inst.datos.opcional then l[#l + 1] = { "Opcional: la herrería del sello suelto", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = UmbralPlano and UmbralPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 96, 100 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Bajo el faro, la luz la pagaba uno. Tres jefes, ~30 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Custodio de la Camara", { lookType = 333 } }, { "Elector de la Camara", { lookType = 132, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114, lookAddons = 1 } },
		{ "Igneo de la Camara", { lookType = 242 } }, { "Acechador de la Camara", { lookType = 1041 } }, { "Golem de la Camara", { lookType = 491 } },
	},
	jefe = { "El Portaascuas", { lookType = LOOK.portaascuas, lookHead = 114, lookBody = 114, lookLegs = 94, lookFeet = 94, lookAddons = 3 }, "El Precio repartido · los ocho fuegos · todos sobre el Sello" },
	encuentros = { "El Carcelero de Ascuas (la Sala de los Grilletes)", "La Lectora de Cadencias (la Sala de las Cadencias)", "El Portaascuas (el Salón del Sello)" },
	botin = {},
	entrar = function(grupo) Camara.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Camara.FICHA = FICHA

function Camara.disponible()
	return Camara.activa == true
end
function Camara.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("camara") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Cámara del Noveno Sello. Escribe !salir para volver; la Puerta del Sello te devuelve a la última hoguera.")
	end
	Dungeon.entrar("camara", grupo)
end
function Camara.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "camara" and Dungeon.salir(player)
end

local arranque = GlobalEvent("CamaraArranque")
function arranque.onStartup()
	local portal = sitio("portal_camara")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa del Umbral sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "camara.otbm", "rb")
	if not f then
		logger.warn("[Camara] el mapa del Umbral está publicado pero falta {}camara.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	-- filas 13 y 15 de la región de instancias, columnas IMPARES (cada = 2, desfase = 1, como la Batería y el Palacio): las
	-- pares son del Archivo (12/14); las copias quedan en diagonal de las suyas, a 8 casillas en x y en y
	Dungeon.definir("camara", {
		plantilla = "camara.otbm", filas = { 13, 15 }, cada = 2, desfase = 1, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_camara"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, herreria = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Camara.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: la Cámara se engancha a esa pregunta (como el Palacio)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conCamara then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Camara.salir(p) end
		Fortaleza._conCamara = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Camara.activa and not Dungeon.volver(player, "camara") then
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
	if not inst or inst.tipo ~= "camara" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_FICHA then
		if not inst.hecho.carcelero then aviso(player, "El sello no se despega mientras el Carcelero vigila."); return true end
		if not inst.datos.opcional then
			local t = Tile(inst:pos(pl.P.puertaCincel))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.opcional = true
			inst:avisar("Despegas el sello suelto: al este de la herrería se abre la sala donde Severo guardaba sus herramientas.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los de la sala no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la sala.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(240, 360), inst, "Sala opcional")
			if math.random(100) <= 30 then entregar(player, CORAZON, 1, inst, "Sala opcional") end
			pista(player, "carta_severo_camara", CARTA_SEVERO)
			pos:sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_FICHA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !camara ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !camara limpiar P1|…|Op · jefe carcelero|lectora|portaascuas N · ir NOMBRE · estado · sello (al Noveno Sello) ·
--   mitad oeste|este · ascuas (mata todas las Ascuas de Faro a la vez) · pegar CLAVE N (daño de jugador: despierta)
local prueba = TalkAction("!camara")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "camara" then
		aviso(player, "Primero entra a la Cámara.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	if que == "limpiar" and inst.packs[a] then
		quitar(inst, inst.packs[a])
	elseif que == "jefe" and inst.datos.jefes[a] and tonumber(b) then
		local c = Creature(inst.datos.jefes[a].id)
		if c then c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth()) end
	elseif que == "pegar" and inst.datos.jefes[a] then   -- daño de un JUGADOR (despierta al jefe dormido si toca)
		local c = Creature(inst.datos.jefes[a].id)
		local n = tonumber(b) or 500
		if c then doTargetCombatHealth(player:getId(), c, COMBAT_PHYSICALDAMAGE, -n, -n, CONST_ME_DRAWBLOOD) end
	elseif que == "ir" and PL().P[a] then
		player:teleportTo(inst:pos(PL().P[a]))
	elseif que == "sello" then
		player:teleportTo(inst:pos(PL().sello[5]))
	elseif que == "mitad" and (a == "oeste" or a == "este") then
		local ar = PL().arenas.lectora
		player:teleportTo(inst:pos({ x = a == "oeste" and ar.x0 + 2 or ar.x1 - 2, y = ar.y0 + 5, z = ar.z }))
	elseif que == "ascuas" and inst.datos.jefes.portaascuas then
		local j = inst.datos.jefes.portaascuas
		for _, x in pairs(j.ascuas or {}) do local c = x.id and Creature(x.id); if c then c:addHealth(-c:getHealth()) end end
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%" .. (c and Umbral.dormido(c) and "/dormido" or "")
		end
		local pa = inst.datos.jefes.portaascuas
		if pa and pa.ascuas then partes[#partes + 1] = "ascuas=" .. ascuasVivas(inst, pa) end
		local ca = inst.datos.jefes.carcelero
		if ca and ca.grillete then partes[#partes + 1] = "grillete=1" end
		table.sort(partes)
		aviso(player, ("camara copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !camara limpiar P1 | jefe portaascuas 40 | pegar carcelero 500 | ir portaascuas | sello | mitad oeste | ascuas | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
