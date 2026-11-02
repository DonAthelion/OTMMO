-- El Santuario de los Juramentos: dungeon INSTANCIADA de la Isla de la Raíz Antigua (nivel 56-60, de 2 a 4). Diseño:
-- vault OT-MMO/mapas/region-6/plano.md §7 (decisiones del 25-oct: el Tallador sin nombre; montura rara Woodland Prince).
-- Plantilla: santuario.otbm (tools/map-editor/scripts/construir_santuario.mts, que escribe los puntos en
-- santuario/plano.lua → SantuarioPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y reaparecer,
-- cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio. Modelo: fundicion/fundicion.lua.
-- Lema: «Lo que se jura entre todos, entre todos se carga.» Nadie es villano: los tres están presos de una frase falsa.
--
--   1. z7 · el Atrio de las Cortezas: P1 (arcos) y P2 (jardín podado) → puerta de madera → J1 Cardo el Podador en el
--      Jardín Podado: «Siembra» cada 20 s (3 semillas marcadas 3 × 3; a los 4 s brotan Zarcillos que sujetan 3 s a quien
--      siga dentro; con 2 jugadores, 2 semillas). Al 55 %: «Poda» (¡JUNTOS!): ata con un hilo a dos jugadores (nunca el
--      tanque, salvo con 2) y a los 6 s estalla: a ≤ 2 casillas, un 10 % a cada uno; si no, un 40 %. Fase 2: 4 semillas y
--      la Poda cada 25 s. [el hilo que brilla → la Cámara del Cincel, opcional: 3 Olvidados, cofre y las herramientas del
--      Tallador] → trampilla.
--   2. z8 · la Sala de los Hilos: P3 (telares) y P4 (husos) → reja → J2 Mirra la Tejedora en la Sala del Telar: cada 15 s
--      «tiende un hilo» entre dos husos (la línea brilla 1,5 s y quema un 30 % al tocarla durante 10 s). Al 50 % (y al 25 %,
--      con cuatro): «Tres palabras» (RECUERDA): tres símbolos y tres pedestales; pisarlos en orden en 10 s da Hilo dorado
--      (el grupo se cura un 10 %); equivocarse levanta un Eco y da a Mirra +25 % de daño 10 s. Fase 2: dos hilos a la vez.
--   3. z9 · el Corazón de la Raíz: P5 (nave) y P6 (rellano) → J3 Guardián de Corteza en la Cámara del Corazón: «Golpe de
--      la Raíz» cada 25 s (barra de 3 s, JURA): un golpe del 160 % de la vida del tanque que se reparte a partes iguales
--      entre los Ligados a un mismo pilar a ≤ 10 casillas (usar un pilar, 2 s; dura 60 s); quien no está en el reparto lo
--      recibe entero. Fase 2 (65-35): «Muda de corteza» cada 35 s (-95 % de daño hasta matar 3 retoños o 15 s) y
--      «Gemido» cada 20 s (8 % a cada no Ligado). Fase 3 (< 35): «Juramento roto» cada 15 s: un cuarto de la sala se
--      marca 5 s (AL VERDE) y luego quema un 15 % por segundo durante 8 s; los Ligados a su pilar quedan sueltos.
-- Inerte hasta que exista el mapa de la Raíz (la casilla del portal de las Calvas) Y la plantilla en
-- data-canary/world/otmmo/instancias/santuario.otbm: antes no registra la dungeon.
-- Avisos nuevos (JURA, AL VERDE, RECUERDA, ¡JUNTOS!, ROMPE): el servidor los usa solo si Avisos.TIPOS los conoce; si no,
-- AGRÚPENSE / MUÉVETE / INTERRUMPE, que el cliente publicado ya pinta.

Santuario = {}

local CFG = {
	AID_PORTAL = 45370, AID_SALIDA = 45371, AID_HILO = 45372, AID_COFRE = 45373, AID_PILAR = 45374,
	ITEM_PORTAL = 1949, HILO = 3901, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472, PILAR = 2255, PEDESTAL = 2140,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47262,
	-- Cardo
	SIEMBRA_CADA = 20000, SIEMBRA_MS = 4000, SUJETA_MS = 3000, PODA_CADA = 25000, PODA_MS = 6000, PODA_JUNTOS = 10, PODA_LEJOS = 40,
	-- Mirra
	HILO_CADA = 15000, HILO_AVISO = 1500, HILO_MS = 10000, HILO_PCT = 30, PALABRAS_MS = 10000, PALABRAS_VER = 3000, DEBIL_MS = 10000, DEBIL = 1.25,
	-- Guardián
	GOLPE_CADA = 25000, GOLPE_AVISO = 3000, GOLPE_PCT = 160, LIGADO_MS = 60000, LIGADO_RADIO = 10,
	MUDA_CADA = 35000, MUDA_MS = 15000, GEMIDO_CADA = 20000, GEMIDO_PCT = 8, ROTO_CADA = 15000, ROTO_AVISO = 5000, ROTO_MS = 8000, ROTO_PCT = 15,
	TRANSICION_MS = 3000,
}
local NOMBRE = "El Santuario de los Juramentos"
local LOOK = { cardo = 64, mirra = 63, guardian = 573 }
local ORO, SEDA, LENTE = 3031, 5879, 16119

local function PL()
	return SantuarioPlano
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

-- Bono diario: el 15 % del tramo en ≈ 18-19 pasadas (plano §0): ≈ 11 300 a nivel 54-60; la mitad hasta el 63.
local function bonoXp(nivel)
	if nivel < 54 then return 0 end
	local factor = nivel <= 60 and 1 or (nivel <= 63 and 0.5 or 0)
	return math.floor(0.2723 * 41500 * factor / 50 + 0.5) * 50
end
Santuario.bonoXp = bonoXp

-- Botín: piezas de nivel 58 de la Raíz (scripts/generar-items.py, AJUSTES_RAIZ), calidad de Equipo.
local BOTIN = {
	[4] = { { 11657, "hoja del Podador" }, { 3360, "peto del Esqueje" }, { 3363, "grebas de corteza" }, { 26187, "corona de hojas" }, { 3432, "escudo de los Juramentos" } },
	[2] = { { 16118, "vara del Esqueje" }, { 824, "manto de la Raíz" }, { 9013, "corona de flores del Esqueje" }, { 13996, "calzas de la Tejedora" } },
	[1] = { { 16115, "varita de savia" }, { 824, "manto de la Raíz" }, { 9013, "corona de flores del Esqueje" }, { 13996, "calzas de la Tejedora" } },
	[3] = { { 8028, "arco de los juramentos" }, { 3394, "coraza de los Guardabosques" }, { 3406, "tocado del guardabosques" }, { 35517, "perneras de corteza" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 22086, "botas de los Juramentos" }, { 3021, "amuleto de la Raíz" }, { 22170, "sello de los Juramentos" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Santuario de los Juramentos", { pieza[1] } })
	end
end
-- La nota de Hiedra (§9): tres hojas; la segunda sale del Cincel y la tercera del Guardián
local NOTA2 = {
	storage = 47313, item = 2821, nombre = "Nota de Hiedra, hoja segunda",
	descripcion = "«Todo juramento tiene su puerta de salida: el que no la tiene no es juramento, es cadena.» Debajo, la plantilla del Tallador: una balanza dentro de una lámpara apagada.",
	aviso = "Entre las herramientas del Tallador queda una hoja con la letra de Madre Hiedra.",
}
local NOTA3 = {
	storage = 47314, item = 2821, nombre = "Nota de Hiedra, hoja tercera",
	descripcion = "«Si se pierde la voz, la Raíz calla.» Escrito en la corteza, con letra torpe: «nadie debería cargar solo».",
	aviso = "El Guardián de Corteza deja caer una hoja de corteza escrita.",
}
local ESQUEJE = {
	storage = 47315, item = 2821, nombre = "Esqueje de la Raíz",
	descripcion = "Un brote verde, tibio, que late despacio. Madre Hiedra sabrá sacar de él una semilla de juramento.",
	aviso = "Donde estaba el Guardián queda un esqueje verde de la Raíz.",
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
		if not ok then logger.error("[Santuario] suceso: {}", tostring(err)) end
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

-- ── J1 · Cardo el Podador (el Jardín Podado) ──────────────────────────────────────────────────────────────────────
local function siembra(inst, j, m)
	local n = (inst.tamano or 4) <= 2 and 2 or 3
	if j.fase == 2 then n = n + 1 end
	m:say(Cine.limpio("*esparce semillas con las tijeras*"), TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Siembra: sal de las marcas", ms = CFG.SIEMBRA_MS, jugadores = inst:vivos() })
	local vivos = enArena(inst, "cardo")
	local a = PL().arenas.cardo
	for i = 1, n do
		local c
		local v = vivos[(i - 1) % math.max(1, #vivos) + 1]
		if v and i <= #vivos then c = v:getPosition() else c = inst:pos(math.random(a.x0 + 1, a.x1 - 1), math.random(a.y0 + 1, a.y1 - 1), a.z) end
		local cas = {}
		for dy = -1, 1 do for dx = -1, 1 do local q = Position(c.x + dx, c.y + dy, c.z); if pisable(q) then cas[#cas + 1] = q end end end
		marcar(inst, cas, CFG.SIEMBRA_MS, "PELIGRO", function(p)
			local cnd = Condition(CONDITION_PARALYZE)
			cnd:setParameter(CONDITION_PARAM_TICKS, CFG.SUJETA_MS)
			cnd:setFormula(-0.9, 0, -0.9, 0)
			p:addCondition(cnd)
			p:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
			aviso(p, "Los zarcillos de la semilla te sujetan. Rómpelos.")
		end)
		luego(inst, CFG.SIEMBRA_MS, function()
			local mm = Creature(j.id)
			if not mm or j.estado ~= "COMBATE" then return end
			local z = inst:crear("Zarcillo de Cardo", { x = select(1, inst:rel(c)), y = select(2, inst:rel(c)), z = a.z })
			if z then j.adds[#j.adds + 1] = z:getId(); z:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS) end
		end)
	end
end
local function poda(inst, j, m)
	local vivos = enArena(inst, "cardo")
	if #vivos < 2 then return end
	local tanque = m:getTarget()
	local cand = {}
	for _, p in ipairs(vivos) do if not tanque or p:getId() ~= tanque:getId() then cand[#cand + 1] = p end end
	local a, b
	if #cand >= 2 then
		local i = math.random(#cand); a = table.remove(cand, i); b = cand[math.random(#cand)]
	else
		a, b = tanque, cand[1]
	end
	if not (a and b) then return end
	Cine.dialogo(inst:vivos(), "Cardo", LOOK.cardo, "Este hilo sobra. ¡Poda!", 2000)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("JUNTOS", "AGRUPENSE"), habilidad = "Poda: " .. a:getName() .. " y " .. b:getName() .. ", ¡juntos!", ms = CFG.PODA_MS, jugadores = inst:vivos() })
	a:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS); b:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
	local ga, gb = a:getId(), b:getId()
	luego(inst, CFG.PODA_MS, function()
		local mm, pa, pb = Creature(j.id), Player(ga), Player(gb)
		if not mm or j.estado ~= "COMBATE" or not pa or not pb then return end
		local juntos = pa:getPosition():getDistance(pb:getPosition()) <= 2
		for _, p in ipairs({ pa, pb }) do golpe(inst, mm, p, juntos and CFG.PODA_JUNTOS or CFG.PODA_LEJOS, COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD) end
		inst:avisar(juntos and "El hilo estalla entre dos que están juntos: aguantan." or "El hilo estalla entre dos que están lejos: duele.")
	end)
end
local function tickCardo(inst)
	local j, m = jefe(inst, "cardo")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.cardo) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Cardo", LOOK.cardo, "Cada juramento tiene una línea de más. Yo la corto. ¿Dónde... dónde se corta?", 3500)
		end
		return
	end
	if vigilarArena(inst, "cardo", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase = {}, 1
		barrera(inst, "puerta", false)
		inst:avisar("Cardo vuelve a sus arbustos. La puerta de madera se abre.", true)
	end) then
		return
	end
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.55 then
		j.fase = 2
		poda(inst, j, m)
		j.poda = ahora() + CFG.PODA_CADA
	end
	if ahora() >= (j.siembra or 0) then
		j.siembra = ahora() + CFG.SIEMBRA_CADA
		siembra(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.poda or 0) then
		j.poda = ahora() + CFG.PODA_CADA
		poda(inst, j, m)
	end
	procesarMarcas(inst)
end
local function cardoMuere(inst)
	local j = inst.datos.jefes.cardo
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.cardo = true
	barrera(inst, "pesador", false)
	inst:hoguera("pesador")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "Cardo", LOOK.cardo, "...ya no sabía dónde cortar...", 3000)
	inst:avisar("Cardo el Podador ha caído. Suelta el cincel de poda. En el claro, al este, un hilo brilla junto a una puerta.")
	botinJefe(inst, "Cardo el Podador", { 110, 190 }, { { SEDA, 1, 40 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · Mirra la Tejedora (la Sala del Telar) ────────────────────────────────────────────────────────────────────
-- casillas entre dos husos (línea de Bresenham, sin los husos)
local function entre(a, b)
	local l, x0, y0, x1, y1 = {}, a.x, a.y, b.x, b.y
	local dx, dy, sx, sy = math.abs(x1 - x0), -math.abs(y1 - y0), x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
	local err = dx + dy
	while true do
		if not (x0 == a.x and y0 == a.y) and not (x0 == x1 and y0 == y1) then l[#l + 1] = { x0, y0 } end
		if x0 == x1 and y0 == y1 then break end
		local e2 = 2 * err
		if e2 >= dy then err = err + dy; x0 = x0 + sx end
		if e2 <= dx then err = err + dx; y0 = y0 + sy end
	end
	return l
end
local function tenderHilo(inst, j, m, n)
	local husos = PL().husos
	m:say(n > 1 and "*tiende dos hilos de savia*" or "*tiende un hilo de savia*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = n > 1 and "Hilos: no los toques" or "Hilo: no lo toques", ms = CFG.HILO_AVISO, jugadores = inst:vivos() })
	for _ = 1, n do
		local i = math.random(#husos)
		local k = (i + math.random(2, #husos - 1) - 1) % #husos + 1
		local cas = {}
		for _, c in ipairs(entre(husos[i], husos[k])) do local p = inst:pos(c[1], c[2], husos[i].z); if pisable(p) then cas[#cas + 1] = p end end
		marcar(inst, cas, CFG.HILO_AVISO, "PELIGRO", nil)
		luego(inst, CFG.HILO_AVISO, function()
			j.paredes[#j.paredes + 1] = { cas = cas, fin = ahora() + CFG.HILO_MS, dados = {} }
			local id = Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = CFG.HILO_MS, jugadores = inst:vivos(), casillas = cas })
		end)
	end
end
local function paredes(inst, j, m)
	local quedan = {}
	for _, w in ipairs(j.paredes) do
		if ahora() < w.fin then
			quedan[#quedan + 1] = w
			local en = {}
			for _, p in ipairs(w.cas) do en[p.x .. "," .. p.y] = true end
			if ahora() >= (w.brillo or 0) then w.brillo = ahora() + 1000; for _, p in ipairs(w.cas) do p:sendMagicEffect(CONST_ME_GREEN_RINGS) end end
			for _, p in ipairs(enArena(inst, "mirra")) do
				local q = p:getPosition()
				if en[q.x .. "," .. q.y] and not w.dados[p:getGuid()] then
					w.dados[p:getGuid()] = true
					golpe(inst, m, p, CFG.HILO_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE)
					aviso(p, "El hilo de savia quema.")
				end
			end
		end
	end
	j.paredes = quedan
end
local SIMBOLOS = { "hoja", "estrella", "ola", "raíz" }
local function palabras(inst, j, m, n)
	local cuantos = math.min(n, #PL().pedestales, math.max(2, #inst:vivos() - (#inst:vivos() >= 4 and 1 or 0)))
	if (inst.tamano or 4) <= 2 then cuantos = 2 end
	local idx = {}
	for i = 1, #PL().pedestales do idx[i] = i end
	for i = #idx, 2, -1 do local k = math.random(i); idx[i], idx[k] = idx[k], idx[i] end
	local orden, nombres = {}, {}
	for i = 1, cuantos do orden[i] = idx[i]; nombres[i] = SIMBOLOS[idx[i]] end
	j.palabras = { orden = orden, paso = 1, fin = ahora() + CFG.PALABRAS_VER + CFG.PALABRAS_MS, desde = ahora() + CFG.PALABRAS_VER }
	Cine.dialogo(inst:vivos(), "Mirra", LOOK.mirra, "Tres palabras me dictaron... " .. table.concat(nombres, ", ") .. ".", CFG.PALABRAS_VER)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("RECUERDA", "INTERRUMPE"), habilidad = "Recuerda: " .. table.concat(nombres, " · ") .. " (pisa los pedestales en orden)", ms = CFG.PALABRAS_VER + CFG.PALABRAS_MS, jugadores = inst:vivos() })
	for i, k in ipairs(orden) do
		local p = inst:pos(PL().pedestales[k])
		local it = itemEn(inst, PL().pedestales[k], CFG.PEDESTAL) or Game.createItem(CFG.PEDESTAL, 1, p)
		if it then it:setAttribute(ITEM_ATTRIBUTE_NAME, Cine.limpio("pedestal de la " .. SIMBOLOS[k])) end
		p:sendMagicEffect(CONST_ME_MAGIC_GREEN)
	end
end
local function finPalabras(inst, j, m, bien)
	for _, k in ipairs(j.palabras.orden) do local it = itemEn(inst, PL().pedestales[k], CFG.PEDESTAL); if it then it:remove() end end
	j.palabras = nil
	if bien then
		inst:avisar("Hilo dorado: el orden era el bueno. El grupo recupera fuerzas.")
		for _, v in ipairs(inst:vivos()) do v:addHealth(pct(v, 10)); v:getPosition():sendMagicEffect(CONST_ME_HOLYAREA) end
	else
		inst:avisar("Ceniza: el orden estaba mal. Se levanta un Eco y Mirra teje con más fuerza.")
		j.debil = ahora() + CFG.DEBIL_MS
		adds(inst, j, "Eco del Telar", PL().adds.mirra, 1, masLejos(inst, m))
	end
end
local function vigilarPedestales(inst, j, m)
	local s = j.palabras
	if not s or ahora() < s.desde then return end
	if ahora() >= s.fin then return finPalabras(inst, j, m, false) end
	for _, p in ipairs(enArena(inst, "mirra")) do
		local x, y = inst:rel(p:getPosition())
		for i, k in ipairs(s.orden) do
			local r = PL().pedestales[k]
			if r.x == x and r.y == y then
				if i == s.paso then
					s.paso = s.paso + 1
					p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
					if s.paso > #s.orden then return finPalabras(inst, j, m, true) end
				elseif i > s.paso then
					return finPalabras(inst, j, m, false)
				end
			end
		end
	end
end
local function tickMirra(inst)
	local j, m = jefe(inst, "mirra")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.mirra) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Mirra", LOOK.mirra, "Tejo lo que me dictan. Siempre lo hice. ¿Venís a dictarme algo vosotros?", 3500)
		end
		return
	end
	if vigilarArena(inst, "mirra", function(jj)
		quitar(inst, jj.adds)
		if jj.palabras then for _, k in ipairs(jj.palabras.orden) do local it = itemEn(inst, PL().pedestales[k], CFG.PEDESTAL); if it then it:remove() end end end
		jj.adds, jj.fase, jj.paredes, jj.palabras, jj.dichas = {}, 1, {}, nil, {}
		barrera(inst, "reja", false)
		inst:avisar("Mirra vuelve a su telar. La reja se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.5 then
		j.fase = 2
		palabras(inst, j, m, 3)
	elseif j.fase == 2 and v <= 0.25 and not j.dichas.cuatro and not j.palabras then
		j.dichas.cuatro = true
		palabras(inst, j, m, 4)
	end
	if ahora() >= (j.hilo or 0) and not j.palabras then
		j.hilo = ahora() + CFG.HILO_CADA
		tenderHilo(inst, j, m, j.fase == 2 and ((inst.tamano or 4) <= 2 and 1 or 2) or 1)
	end
	paredes(inst, j, m)
	vigilarPedestales(inst, j, m)
	procesarMarcas(inst)
end
local function mirraMuere(inst)
	local j = inst.datos.jefes.mirra
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	if j.palabras then for _, k in ipairs(j.palabras.orden) do local it = itemEn(inst, PL().pedestales[k], CFG.PEDESTAL); if it then it:remove() end end end
	inst.hecho.mirra = true
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "Mirra", LOOK.mirra, "...me dictaron... una línea... más...", 3000)
	inst:avisar("Mirra la Tejedora ha caído. Suelta su huso. La Capilla del Hilo, al oeste, está abierta.")
	botinJefe(inst, "Mirra la Tejedora", { 130, 220 }, { { SEDA, 2, 60 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J3 · Guardián de Corteza (la Cámara del Corazón) ──────────────────────────────────────────────────────────────
local function cuadrante(inst, q)
	local a = PL().arenas.guardian
	local mx, my = math.floor((a.x0 + a.x1) / 2), math.floor((a.y0 + a.y1) / 2)
	local r = ({ { a.x0, a.y0, mx, my }, { mx + 1, a.y0, a.x1, my }, { a.x0, my + 1, mx, a.y1 }, { mx + 1, my + 1, a.x1, a.y1 } })[q]
	return r
end
local function enCuadrante(inst, q, x, y)
	local r = cuadrante(inst, q)
	return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
end
local function pilarCuadrante(inst, i)
	local r = PL().pilares[i]
	for q = 1, 4 do if enCuadrante(inst, q, r.x, r.y) then return q end end
end
local function ligadosVivos(inst, j)
	local por = {}
	for _, p in ipairs(enArena(inst, "guardian")) do
		local s = j.ligado[p:getGuid()]
		if s and s.fin > ahora() then por[s.pilar] = por[s.pilar] or {}; table.insert(por[s.pilar], p) end
	end
	return por
end
local function golpeRaiz(inst, j, m)
	m:say(Cine.limpio("*levanta la Raíz entera*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("JURA", "AGRUPENSE"), habilidad = "Golpe de la Raíz: jurad todos en el mismo pilar", ms = CFG.GOLPE_AVISO, jugadores = inst:vivos() })
	luego(inst, CFG.GOLPE_AVISO, function()
		local mm = Creature(j.id)
		if not mm or j.estado ~= "COMBATE" then return end
		local tanque = mm:getTarget()
		local base = tanque and tanque:isPlayer() and tanque:getMaxHealth() or 1000
		local n = inst.tamano or 4
		local total = math.floor(base * (n <= 2 and 100 or n == 3 and 130 or CFG.GOLPE_PCT) / 100)
		-- el reparto: el pilar con más Ligados; de ellos, los que están a ≤ 10 del primero
		local por, mejor = ligadosVivos(inst, j), nil
		for _, l in pairs(por) do if not mejor or #l > #mejor then mejor = l end end
		local grupo = {}
		if mejor then
			local c = mejor[1]:getPosition()
			for _, p in ipairs(mejor) do if p:getPosition():getDistance(c) <= CFG.LIGADO_RADIO then grupo[p:getGuid()] = p end end
		end
		local enGrupo = 0
		for _ in pairs(grupo) do enGrupo = enGrupo + 1 end
		for _, p in ipairs(enArena(inst, "guardian")) do
			local d = grupo[p:getGuid()] and math.floor(total / math.max(1, enGrupo)) or total
			doTargetCombatHealth(mm, p, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_GROUNDSHAKER)
		end
		inst:avisar(enGrupo >= 2 and ("El Golpe de la Raíz se reparte entre %d: nadie lo carga solo."):format(enGrupo) or "El Golpe de la Raíz cae entero: nadie lo compartió.")
	end)
end
local function muda(inst, j, m)
	j.muda = ahora() + CFG.MUDA_MS
	m:say(Cine.limpio("*muda la corteza*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ROMPE", "INTERRUMPE"), habilidad = "Muda de corteza: matad los tres retoños", ms = 4000, jugadores = inst:vivos() })
	j.retonos = {}
	for i, r in ipairs(PL().adds.guardian) do
		if i > ((inst.tamano or 4) <= 2 and 2 or 3) then break end
		local a = inst:crear("Retono del Guardian", r)
		if a then j.retonos[#j.retonos + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId(); a:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS) end
	end
end
local function gemido(inst, j, m)
	m:say(Cine.limpio("*GIME*"), TALKTYPE_MONSTER_YELL)
	for _, p in ipairs(enArena(inst, "guardian")) do
		local s = j.ligado[p:getGuid()]
		if not (s and s.fin > ahora()) then golpe(inst, m, p, CFG.GEMIDO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_SOUND_RED) end
	end
end
local function juramentoRoto(inst, j, m)
	local q = math.random(4)
	if q == j.ultimoQ then q = q % 4 + 1 end
	j.ultimoQ = q
	local r = cuadrante(inst, q)
	local cas = {}
	for y = r[2], r[4] do for x = r[1], r[3] do local p = inst:pos(x, y, PL().arenas.guardian.z); if pisable(p) then cas[#cas + 1] = p end end end
	m:say(Cine.limpio("*la ceniza cubre un rincón de la cámara*"), TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("AL_VERDE", "MUEVETE"), habilidad = "Juramento roto: ¡al verde!", ms = CFG.ROTO_AVISO, jugadores = inst:vivos() })
	marcar(inst, cas, CFG.ROTO_AVISO, "PELIGRO", nil)
	luego(inst, CFG.ROTO_AVISO, function()
		j.ceniza = { q = q, fin = ahora() + CFG.ROTO_MS }
		Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = CFG.ROTO_MS, jugadores = inst:vivos(), casillas = cas })
		for g, s in pairs(j.ligado) do
			if pilarCuadrante(inst, s.pilar) == q then
				j.ligado[g] = nil
				local p = Player(g)
				if p then aviso(p, "La ceniza cubre tu pilar: el juramento se rompe. Jura en otro.") end
			end
		end
	end)
end
local function quemarCeniza(inst, j, m)
	local c = j.ceniza
	if not c then return end
	if ahora() >= c.fin then j.ceniza = nil; return end
	if ahora() < (c.siguiente or 0) then return end
	c.siguiente = ahora() + 1000
	for _, p in ipairs(enArena(inst, "guardian")) do
		local x, y = inst:rel(p:getPosition())
		if enCuadrante(inst, c.q, x, y) then golpe(inst, m, p, CFG.ROTO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA) end
	end
end
local function tickGuardian(inst)
	local j, m = jefe(inst, "guardian")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.guardian) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Guardian de Corteza", LOOK.guardian, "Juré no soltar la Raíz. Nunca. Aunque ya no haga falta. Aunque duela.", 4000)
		end
		return
	end
	if vigilarArena(inst, "guardian", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.ligado, jj.muda, jj.ceniza, jj.retonos = {}, 1, {}, 0, nil, {}
		barrera(inst, "camara", false)
		inst:avisar("El Guardián de Corteza vuelve a su círculo. La entrada de la cámara se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "Guardian de Corteza", LOOK.guardian, "Corteza nueva sobre la vieja. Así se aguanta.", 2500)
		j.mudaEn, j.gemido = ahora() + 4000, ahora() + 8000
	elseif j.fase == 2 and v <= 0.35 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "Guardian de Corteza", LOOK.guardian, "La ceniza... es mía. Toda.", 2500)
		j.roto = ahora() + 3000
	end
	if (j.muda or 0) > ahora() then
		local vivos = 0
		for _, rid in ipairs(j.retonos or {}) do if Creature(rid) then vivos = vivos + 1 end end
		if vivos == 0 then j.muda = 0; inst:avisar("La corteza nueva del Guardián se raja: vuelve a sangrar savia.") end
	end
	if ahora() >= (j.golpe or 0) then
		j.golpe = ahora() + CFG.GOLPE_CADA
		golpeRaiz(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.mudaEn or 0) then
		j.mudaEn = ahora() + CFG.MUDA_CADA
		muda(inst, j, m)
	end
	if j.fase >= 2 and ahora() >= (j.gemido or 0) then
		j.gemido = ahora() + CFG.GEMIDO_CADA
		gemido(inst, j, m)
	end
	if j.fase == 3 and ahora() >= (j.roto or 0) then
		j.roto = ahora() + CFG.ROTO_CADA
		juramentoRoto(inst, j, m)
	end
	quemarCeniza(inst, j, m)
	procesarMarcas(inst)
end
local function guardianMuere(inst)
	local j = inst.datos.jefes.guardian
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.guardian = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Guardian de Corteza", LOOK.guardian, "Suéltenme... lo pido... ahora sí puedo pedirlo...", 4500)
	Cine.escena(vivos, { { en = 4000, franjas = true }, { en = 4200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 8000, franjas = false } })
	botinJefe(inst, "Guardian de Corteza", { 260, 460 }, { { SEDA, 2, 100 }, { LENTE, 1, 40 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(vivos) do
		pista(p, "nota_hiedra_3", NOTA3)
		pista(p, "esqueje_raiz", ESQUEJE)
	end
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("santuario", inst) end
	inst:avisar(("El Guardián de Corteza se ha soltado (%d min, %d caídas). El portal de salida está en la cámara: el Santuario se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	cardo = function(inst, j)
		barrera(inst, "puerta", true)
		j.siembra, j.adds = ahora() + 5000, j.adds or {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Siembra", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta de madera se cierra. Cuando Cardo siembre, sal de las marcas; si os ata con un hilo, juntaos.")
	end,
	mirra = function(inst, j)
		barrera(inst, "reja", true)
		j.hilo, j.paredes, j.dichas = ahora() + 4000, {}, {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Hilo", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. Los hilos de savia queman: pasad por los huecos. Cuando hable de palabras, recordadlas.")
	end,
	guardian = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.ligado, j.golpe, j.muda = 1, {}, ahora() + 8000, 0
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Golpe de la Raíz", ms = 8000, jugadores = inst:vivos() })
		inst:avisar("La entrada de la cámara se cierra. Jurad en un mismo pilar antes de cada Golpe de la Raíz: nadie lo aguanta solo.")
	end,
}
local MUERTE = { cardo = cardoMuere, mirra = mirraMuere, guardian = guardianMuere }

local jefeDanio = CreatureEvent("SantuarioJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "cardo" or inst.hecho.s1) and (clave ~= "mirra" or inst.hecho.s2) and (clave ~= "guardian" or inst.hecho.s3) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if (j.inmune or 0) > ahora() then
					return 0, primaryType, 0, secondaryType
				end
				if clave == "guardian" and (j.muda or 0) > ahora() then   -- muda de corteza: -95 %
					creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					return math.floor(primaryDamage * 0.05), primaryType, math.floor(secondaryDamage * 0.05), secondaryType
				end
				if clave == "mirra" and (j.debil or 0) > ahora() then     -- ceniza de las tres palabras: +25 %
					return math.floor(primaryDamage * CFG.DEBIL), primaryType, math.floor(secondaryDamage * CFG.DEBIL), secondaryType
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("SantuarioJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Santuario] muerte de {}: {}", clave, tostring(err)) end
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
		inst:avisar("El atrio está despejado: la puerta de madera del Jardín Podado se abre. Se oyen unas tijeras.")
		inst:objetivos()
	end
	if h.cardo and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La Sala de los Hilos está despejada: la reja de la Sala del Telar se abre.")
		inst:objetivos()
	end
	if h.mirra and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: la Cámara del Corazón, al oeste, está abierta. Los pilares laten.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.cincel and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La Cámara del Cincel es vuestra: el cofre y las herramientas del Tallador, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { cardo = "s1", mirra = "s2", guardian = "s3" }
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
	if not inst.hecho.cardo then tickCardo(inst) end
	if inst.hecho.s2 and not inst.hecho.mirra then tickMirra(inst) end
	if inst.hecho.s3 and not inst.hecho.guardian then tickGuardian(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.cardo and not inst.datos.cincel then inst:pos(PL().P.hilo):sendMagicEffect(CONST_ME_MAGIC_GREEN) end
		local g = inst.datos.jefes.guardian
		if inst.hecho.s3 and not inst.hecho.guardian then
			for i, r in ipairs(PL().pilares) do inst:pos(r):sendMagicEffect(CONST_ME_GREEN_RINGS) end
		end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ cardo = "Cardo el Podador", mirra = "Mirra la Tejedora", guardian = "Guardian de Corteza" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("SantuarioJefeDanio")
			m:registerEvent("SantuarioJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1, paredes = {}, dichas = {}, ligado = {}, retonos = {} }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.hilo, CFG.HILO, CFG.AID_HILO, "hilo que brilla")
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for i, r in ipairs(pl.pilares) do
		local it = itemEn(inst, r, CFG.PILAR)
		if it then it:setActionId(CFG.AID_PILAR); it:setAttribute(ITEM_ATTRIBUTE_NAME, "pilar de juramento") end
	end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja el Atrio de las Cortezas", h.s1 }, { "Derrota a Cardo el Podador", h.cardo },
		{ "Despeja la Sala de los Hilos", h.s2 }, { "Derrota a Mirra la Tejedora", h.mirra },
		{ "Baja al Corazón de la Raíz y despeja el rellano", h.s3 }, { "Suelta al Guardián de Corteza", h.guardian },
	}
	if inst.datos.cincel then l[#l + 1] = { "Opcional: la Cámara del Cincel", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = RaizPlano and RaizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 56, 60 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Lo que se jura entre todos, entre todos se carga. Tres jefes, ~30 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Retono Arraigado del Santuario", { lookType = 310 } }, { "Olvidado del Santuario", { lookType = 64 } },
		{ "Driada Marchita del Santuario", { lookType = 137 } }, { "Lobo de Corteza del Santuario", { lookType = 414 } }, { "Ent de Raiz del Santuario", { lookType = 567 } },
	},
	jefe = { "Guardian de Corteza", { lookType = LOOK.guardian }, "El Golpe de la Raíz · la muda · el juramento roto" },
	encuentros = { "Cardo el Podador (el Jardín Podado)", "Mirra la Tejedora (la Sala del Telar)", "Guardián de Corteza (la Cámara del Corazón)" },
	botin = {},
	entrar = function(grupo) Santuario.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Santuario.FICHA = FICHA

function Santuario.disponible()
	return Santuario.activa == true
end
function Santuario.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("santuario") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en el Santuario de los Juramentos. Escribe !salir para volver; la puerta tallada de la Raíz Antigua te devuelve a la última hoguera.")
	end
	Dungeon.entrar("santuario", grupo)
end
function Santuario.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "santuario" and Dungeon.salir(player)
end

local arranque = GlobalEvent("SantuarioArranque")
function arranque.onStartup()
	local portal = sitio("portal_santuario")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de la Raíz sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "santuario.otbm", "rb")
	if not f then
		logger.warn("[Santuario] el mapa de la Raíz está publicado pero falta {}santuario.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	Dungeon.definir("santuario", {
		plantilla = "santuario.otbm", filas = { 16, 18 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_santuario"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, pesador = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Santuario.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: el Santuario se engancha a esa pregunta (como la Fundición)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conSantuario then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Santuario.salir(p) end
		Fortaleza._conSantuario = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Santuario.activa and not Dungeon.volver(player, "santuario") then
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
	if not inst or inst.tipo ~= "santuario" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_PILAR then
		local j = inst.datos.jefes.guardian
		if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate al pilar para jurar."); return true end
		local i
		for k, r in ipairs(pl.pilares) do if inst:pos(r) == pos then i = k end end
		if not i or not j then return true end
		Lanzamiento.iniciar(player, nil, 0, "Jurando", 2000, function(p)
			j.ligado[p:getGuid()] = { pilar = i, fin = ahora() + CFG.LIGADO_MS }
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			aviso(p, "Juras sobre el pilar. Quedas Ligado: el Golpe de la Raíz se repartirá entre los que juren en este mismo pilar.")
		end)
	elseif aid == CFG.AID_HILO then
		if not inst.hecho.cardo then aviso(player, "El hilo no se deja tocar mientras Cardo poda."); return true end
		if not inst.datos.cincel then
			local t = Tile(inst:pos(pl.P.puertaCincel))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.cincel = true
			inst:avisar("Con el cincel de poda de Cardo, el hilo se suelta: al este del claro se abre la Cámara del Cincel.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los Olvidados de la cámara no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la cámara.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(140, 240), inst, "Cámara del Cincel")
			if math.random(100) <= 25 then entregar(player, LENTE, 1, inst, "Cámara del Cincel") end
			pista(player, "nota_hiedra_2", NOTA2)
			if Misiones and Misiones.recogerExterno then Misiones.recogerExterno(player, "sello_lampara", "cincel", 86400) end
			player:popupFYI(Cine.limpio("Junto al cofre están las herramientas del Tallador: un cincel y una plantilla con el sello de la tasación, una balanza dentro de una lámpara apagada.\n\n"
				.. "En la plantilla, la línea que añadía a cada juramento: «y no volverá». Debajo, a lápiz: «No cargues solo lo que se jura entre cuatro.»\n\nMadre Hiedra querrá ver ese sello."))
			pos:sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_PILAR, CFG.AID_HILO, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !santuario ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !santuario limpiar P1|…|Op · jefe cardo|mirra|guardian N · ir NOMBRE · estado · jurar N
local prueba = TalkAction("!santuario")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "santuario" then
		aviso(player, "Primero entra al Santuario.")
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
	elseif que == "jurar" and tonumber(a) and inst.datos.jefes.guardian then
		inst.datos.jefes.guardian.ligado[player:getGuid()] = { pilar = tonumber(a), fin = ahora() + CFG.LIGADO_MS }
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%"
		end
		table.sort(partes)
		aviso(player, ("santuario copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !santuario limpiar P1 | jefe guardian 40 | ir guardian | jurar 1 | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
