-- El Archivo de los Nombres: dungeon INSTANCIADA de las Bóvedas de Micelio (nivel 66-70, de 2 a 4). Diseño: vault
-- OT-MMO/mapas/region-7/plano.md §7 (decisiones del 25-oct: el Tallador es Ilario Mensor, el Tasador; el Cónclave se
-- nombra; montura rara Mould Shell). Plantilla: archivo.otbm (tools/map-editor/scripts/construir_archivo.mts, que escribe
-- los puntos en archivo/plano.lua → ArchivoPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y
-- reaparecer, cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio. Modelo: santuario/santuario.lua.
-- Lema: «Aquí se guarda lo que se vendió.» Hifa no tiene voluntad propia; el Fiel pesa; el Tasador decide qué se vende.
--
--   1. z7 · la Sala de las Fichas: P1 y P2 → puerta → J1 Hifa la Archivera: «Cotejo» cada 22 s (barra de 6 s): cada
--      jugador recibe un número 1-4 (con 3, 1-3; con 2, 1-2; los demás pedestales se apagan) y al terminar, quien no esté
--      en el pedestal de su número recibe un 45 % y 2 s de aturdimiento. Cada 40 s, «Reclasificación» a mitad de barra:
--      los números pasan +1 y hay 2 s para moverse (¡CAMBIAN!). Las Esporas Lectoras curan a Hifa hasta que se matan.
--      [la ficha suelta → la sala opcional: cofre con una hoja de Hiedra] → trampilla.
--   2. z8 · la Sala del Pesaje: P3 y P4 → reja → J2 El Fiel de la Balanza: «Pesaje» cada 18 s (barra de 7 s): al terminar,
--      el plato con MÁS peso se hunde y todos en él reciben un 70 % (el fiel central es neutro; empate, nadie). Fase 2
--      (65-30 %): «Contrapesos», 3 Contrapesos salen a un plato y CUENTAN como peso: se matan o se cambia de plato. Fase 3
--      (< 30 %): el fiel se llena de Recargo: quien lo pise al terminar queda marcado 20 s (+20 % de daño recibido) pero
--      absorbe el Pesaje: el plato hundido recibe la mitad.
--   3. z9 · la Cámara de la Tasación: P5 y P6 → J3 El Tasador (Ilario Mensor), con diálogo: fase 1 (100-65 %) «Tasación»
--      cada 25 s (barra de 6 s, nunca al tanque si hay otro): se levanta el Recibo del tasado (su copia hostil, 50 % de
--      su vida); si no muere en 15 s, el tasado recibe un 60 % y el Tasador se cura un 5 %. Transición (3 s, inmune):
--      ¡LÁMPARAS! Fase 2 (65-30 %): inmune mientras quede alguna lámpara ENCENDIDA; enciende una cada 20 s; apagar una
--      (usarla, 1 s) le quita un 3 %; si están todas apagadas a la vez, 6 s de daño doble. Fase 3 (< 30 %): «Liquidación»
--      cada 20 s (barra de 8 s): el círculo se cierra hacia el centro; quien quede a más de 3 del centro (o lejos de su
--      propio Recibo) pierde un 50 %. Con 2 jugadores, 2 lámparas; con 3, 3.
-- Inerte hasta que exista el mapa de las Bóvedas (la casilla del portal del Cráter) Y la plantilla en
-- data-canary/world/otmmo/instancias/archivo.otbm: antes no registra la dungeon.
-- Avisos: COTEJO, ¡CAMBIAN!, PESAJE, TASACIÓN, ¡LÁMPARAS!, ¡APAGUEN! y LIQUIDACIÓN se usan solo si Avisos.TIPOS los conoce;
-- si no, AGRÚPENSE / MUÉVETE / INTERRUMPE / SEPÁRENSE, que el cliente publicado ya pinta.

Archivo = {}

local CFG = {
	AID_PORTAL = 45384, AID_SALIDA = 45385, AID_FICHA = 45386, AID_COFRE = 45387, AID_LAMPARA = 45388,
	ITEM_PORTAL = 1949, FICHA = 3901, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472, LAMPARA = 3263, PEDESTAL = 2140,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47272,
	-- Hifa
	COTEJO_CADA = 22000, COTEJO_MS = 6000, COTEJO_PCT = 45, ATURDE_MS = 2000, RECLASIF_CADA = 40000, ESPORA_CADA = 30000, ESPORA_CURA = 3,
	-- el Fiel
	PESAJE_CADA = 18000, PESAJE_MS = 7000, PESAJE_PCT = 70, CONTRAPESO_CADA = 30000, RECARGO_MS = 20000,
	-- el Tasador
	TASACION_CADA = 25000, TASACION_CADA2 = 30000, TASACION_MS = 6000, RECIBO_MS = 15000, RECIBO_PCT = 60, RECIBO_CURA = 5,
	LAMPARA_CADA = 20000, LAMPARA_PCT = 3, DOBLE_MS = 6000, LIQUIDACION_CADA = 20000, LIQUIDACION_MS = 8000, LIQUIDACION_PCT = 50,
	TRANSICION_MS = 3000,
}
local NOMBRE = "El Archivo de los Nombres"
local LOOK = { hifa = 517, fiel = 362, tasador = 289 }
local ORO, CHITINA, PIEDRA = 3031, 24381, 10426

local function PL()
	return ArchivoPlano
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

-- Bono diario: el 15 % del tramo en ≈ 18-19 pasadas (plano §0): ≈ 16 000 a nivel 64-70; la mitad hasta el 73.
local function bonoXp(nivel)
	if nivel < 64 then return 0 end
	local factor = nivel <= 70 and 1 or (nivel <= 73 and 0.5 or 0)
	return math.floor(0.3236 * 49700 * factor / 50 + 0.5) * 50
end
Archivo.bonoXp = bonoXp

-- Botín: piezas de nivel 68 de las Bóvedas (scripts/generar-items.py, AJUSTES_MICELIO), calidad de Equipo.
local BOTIN = {
	[4] = { { 7428, "quebrantahuesos" }, { 8061, "peto de hueso pálido" }, { 3389, "grebas de chitina" }, { 3229, "yelmo del Fiel" }, { 3418, "escudo de hueso pálido" } },
	[2] = { { 28717, "vara de la Archivera" }, { 8039, "túnica del Archivo" }, { 12599, "gorro de la Archivera" }, { 40595, "faldón de hueso pálido" } },
	[1] = { { 12603, "varita del Recibo" }, { 8039, "túnica del Archivo" }, { 12599, "gorro de la Archivera" }, { 40595, "faldón de hueso pálido" } },
	[3] = { { 16164, "arco micológico" }, { 8060, "jubón del Tasador" }, { 32630, "capucha del Tasador" }, { 40590, "perneras de micelio" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 21981, "zapatos del Archivo" }, { 3019, "amuleto del Fiel" }, { 31306, "anillo del Recibo" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Archivo de los Nombres", { pieza[1] } })
	end
end
-- La hoja de Hiedra (guiño a la región 6) y la página de Edric (§9: aquí aparece Edric en su página)
local HOJA_HIEDRA = {
	storage = 47321, item = 2821, nombre = "Nota de Hiedra, hoja perdida",
	descripcion = "Una hoja con la letra de Madre Hiedra, archivada entre fichas ajenas: «Lo que se jura entre todos se suelta entre todos. Lo que se vende, no lo suelta nadie.»",
	aviso = "Entre las fichas del cofre queda una hoja con la letra de Madre Hiedra. ¿Cómo llegó aquí?",
}
local PAGINA = {
	storage = 47322, item = 2821, nombre = "Página de Edric de Valdren",
	descripcion = "Una página del Archivo, con un sello de balanza dentro de una lámpara apagada. «Edric de Valdren, rey. Se ofreció. Precio: todo lo que recuerde. Sin cláusula de soltar.» Al margen, otra letra: «yo solo puse el precio».",
	aviso = "Al caer, Mensor suelta una página que no quería soltar: la de Edric de Valdren.",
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
		if not ok then logger.error("[Archivo] suceso: {}", tostring(err)) end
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

-- ── J1 · Hifa la Archivera (la Sala de las Fichas) ────────────────────────────────────────────────────────────────
-- cuántos pedestales cuentan: tantos como vivos en la sala (2-4); los demás se apagan
local function pedestalesActivos(inst)
	return math.max(2, math.min(#PL().pedestales, #enArena(inst, "hifa")))
end
local function encenderPedestales(inst, n)
	for i, r in ipairs(PL().pedestales) do
		local it = itemEn(inst, r, CFG.PEDESTAL)
		if i <= n then
			if not it then it = Game.createItem(CFG.PEDESTAL, 1, inst:pos(r)) end
			if it then it:setAttribute(ITEM_ATTRIBUTE_NAME, "pedestal " .. i) end
			inst:pos(r):sendMagicEffect(CONST_ME_MAGIC_BLUE)
		elseif it then
			it:remove()
		end
	end
end
local function apagarPedestales(inst)
	for _, r in ipairs(PL().pedestales) do local it = itemEn(inst, r, CFG.PEDESTAL); if it then it:remove() end end
end
local function numerar(inst, j)
	local vivos = enArena(inst, "hifa")
	local n = pedestalesActivos(inst)
	j.numeros = {}
	for i, p in ipairs(vivos) do
		if i > n then break end
		j.numeros[p:getGuid()] = ((i - 1 + (j.giro or 0)) % n) + 1
	end
	encenderPedestales(inst, n)
	for g, k in pairs(j.numeros) do
		local p = Player(g)
		if p then
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("COTEJO", "AGRUPENSE"), habilidad = ("Cotejo: tu número es %d (pisa el pedestal %d)"):format(k, k), ms = CFG.COTEJO_MS, jugadores = { p } })
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	end
end
local function cotejo(inst, j, m)
	j.giro = j.giro or 0
	m:say(Cine.limpio("*abre el fichero: cada cual a su número*"), TALKTYPE_MONSTER_SAY)
	numerar(inst, j)
	j.cotejo = { fin = ahora() + CFG.COTEJO_MS }
	-- Reclasificación a mitad de barra (cada 40 s): los números pasan +1 y hay 2 s para moverse
	if ahora() >= (j.reclasif or 0) then
		j.reclasif = ahora() + CFG.RECLASIF_CADA
		luego(inst, CFG.COTEJO_MS - 2000, function()
			local mm = Creature(j.id)
			if not mm or j.estado ~= "COMBATE" or not j.cotejo then return end
			j.giro = j.giro + 1
			Cine.dialogo(inst:vivos(), "Hifa", LOOK.hifa, "Reclasificación.", 1500)
			local n = pedestalesActivos(inst)
			for g, k in pairs(j.numeros) do
				j.numeros[g] = k % n + 1
				local p = Player(g)
				if p then Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("CAMBIAN", "MUEVETE"), habilidad = ("¡Cambian! Ahora eres el %d"):format(j.numeros[g]), ms = 2000, jugadores = { p } }) end
			end
		end)
	end
end
local function finCotejo(inst, j, m)
	j.cotejo = nil
	local fallan = 0
	for g, k in pairs(j.numeros or {}) do
		local p = Player(g)
		if p and not inst:caido(p) then
			local x, y = inst:rel(p:getPosition())
			local r = PL().pedestales[k]
			if not (r and r.x == x and r.y == y) then
				fallan = fallan + 1
				golpe(inst, m, p, CFG.COTEJO_PCT, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYHIT)
				local c = Condition(CONDITION_PARALYZE)
				c:setParameter(CONDITION_PARAM_TICKS, CFG.ATURDE_MS)
				c:setFormula(-1, 0, -1, 0)
				p:addCondition(c)
				aviso(p, "No estabas en tu pedestal: Hifa te archiva fuera de sitio.")
			end
		end
	end
	inst:avisar(fallan == 0 and "Cotejo correcto: cada ficha en su sitio." or ("Cotejo: %d fuera de sitio."):format(fallan))
end
local function tickHifa(inst)
	local j, m = jefe(inst, "hifa")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.hifa) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Hifa", LOOK.hifa, "Ficha, número, estante. Todo lo que entra se archiva. Vosotros también.", 3500)
		end
		return
	end
	if vigilarArena(inst, "hifa", function(jj)
		quitar(inst, jj.adds)
		apagarPedestales(inst)
		jj.adds, jj.cotejo, jj.numeros, jj.giro = {}, nil, {}, 0
		barrera(inst, "puerta", false)
		inst:avisar("Hifa vuelve a su fichero. La puerta de la Sala de las Fichas se abre.", true)
	end) then
		return
	end
	if j.cotejo and ahora() >= j.cotejo.fin then finCotejo(inst, j, m) end
	if not j.cotejo and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.COTEJO_CADA
		cotejo(inst, j, m)
	end
	-- Esporas Lectoras: curan a Hifa un 3 % cada 4 s cada una mientras vivan; salen de nuevo cada 30 s (máximo 3)
	if ahora() >= (j.esporas or 0) then
		j.esporas = ahora() + CFG.ESPORA_CADA
		local vivas = #inst:vivosDe(j.adds)
		if vivas < 3 then adds(inst, j, "Espora Lectora", PL().adds.hifa, math.min(3 - vivas, (inst.tamano or 4) <= 2 and 1 or 2), nil) end
	end
	if ahora() >= (j.cura or 0) then
		j.cura = ahora() + 4000
		local vivas = #inst:vivosDe(j.adds)
		if vivas > 0 then m:addHealth(math.floor(m:getMaxHealth() * CFG.ESPORA_CURA / 100 * vivas)); m:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN) end
	end
	procesarMarcas(inst)
end
local function hifaMuere(inst)
	local j = inst.datos.jefes.hifa
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	apagarPedestales(inst)
	inst.hecho.hifa = true
	barrera(inst, "pesador", false)
	inst:hoguera("pasillo")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "Hifa", LOOK.hifa, "...ficha... sin... número...", 3000)
	inst:avisar("Hifa la Archivera ha caído. En el Pasillo de las Cuentas, al este, una ficha suelta asoma de un cajón.")
	botinJefe(inst, "Hifa la Archivera", { 140, 230 }, { { CHITINA, 2, 50 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · El Fiel de la Balanza (la Sala del Pesaje) ───────────────────────────────────────────────────────────────
local function enPlato(nombre, x, y)
	local r = PL().platos[nombre]
	return x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1
end
local function pesaje(inst, j, m)
	m:say(Cine.limpio("*los platos tiemblan*"), TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("PESAJE", "SEPARENSE"), habilidad = "Pesaje: repartíos entre los dos platos", ms = CFG.PESAJE_MS, jugadores = inst:vivos() })
	j.pesaje = { fin = ahora() + CFG.PESAJE_MS }
end
local function finPesaje(inst, j, m)
	j.pesaje = nil
	local peso, en = { izquierdo = 0, derecho = 0 }, { izquierdo = {}, derecho = {}, fiel = {} }
	for _, p in ipairs(enArena(inst, "fiel")) do
		local x, y = inst:rel(p:getPosition())
		for _, lado in ipairs({ "izquierdo", "derecho", "fiel" }) do
			if enPlato(lado, x, y) then
				table.insert(en[lado], p)
				if peso[lado] then peso[lado] = peso[lado] + 1 end
			end
		end
	end
	for _, c in ipairs(inst:vivosDe(j.contrapesos or {})) do
		local x, y = inst:rel(c:getPosition())
		for _, lado in ipairs({ "izquierdo", "derecho" }) do if enPlato(lado, x, y) then peso[lado] = peso[lado] + 1 end end
	end
	if peso.izquierdo == peso.derecho then
		inst:avisar(("Pesaje: %d contra %d. El fiel no se mueve."):format(peso.izquierdo, peso.derecho))
		return
	end
	local hundido = peso.izquierdo > peso.derecho and "izquierdo" or "derecho"
	local pct = CFG.PESAJE_PCT
	if j.fase == 3 and #en.fiel > 0 then
		pct = math.floor(pct / 2)
		for _, p in ipairs(en.fiel) do
			Micelio.marcados = Micelio.marcados or {}
			Micelio.marcados[p:getGuid()] = os.time() + math.floor(CFG.RECARGO_MS / 1000)
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			aviso(p, "Pisas el fiel lleno de Recargo: absorbes el Pesaje, pero quedas marcado 20 s (+20 % de daño recibido).")
		end
	end
	for _, p in ipairs(en[hundido]) do golpe(inst, m, p, pct, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER) end
	inst:avisar(("Pesaje: %d contra %d. Se hunde el plato %s."):format(peso.izquierdo, peso.derecho, hundido))
end
local function contrapesos(inst, j, m)
	local lado = math.random(2) == 1 and "izquierdo" or "derecho"
	local r = PL().platos[lado]
	m:say(Cine.limpio("*añade contrapesos al plato " .. lado .. "*"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Contrapesos en el plato " .. lado .. ": matadlos o cambiad de plato", ms = 4000, jugadores = inst:vivos() })
	j.contrapesos = j.contrapesos or {}
	local n = (inst.tamano or 4) <= 2 and 2 or 3
	for i = 1, n do
		local a = inst:crear("Contrapeso", { x = math.random(r.x0 + 1, r.x1 - 1), y = math.random(r.y0 + 1, r.y1 - 1), z = r.z })
		if a then j.contrapesos[#j.contrapesos + 1] = a:getId(); j.adds[#j.adds + 1] = a:getId(); a:getPosition():sendMagicEffect(CONST_ME_POFF) end
	end
end
local function tickFiel(inst)
	local j, m = jefe(inst, "fiel")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.fiel) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Fiel", LOOK.fiel, "Yo no decido. Peso. Lo que pesa más, se hunde.", 3500)
		end
		return
	end
	if vigilarArena(inst, "fiel", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.pesaje, jj.contrapesos = {}, 1, nil, {}
		barrera(inst, "reja", false)
		inst:avisar("El Fiel vuelve al centro. La reja se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "El Fiel", LOOK.fiel, "Hace falta peso. Siempre hace falta más peso.", 2500)
		j.contra = ahora() + 2000
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "El Fiel", LOOK.fiel, "El fiel se llena. Quien lo pise, paga por todos.", 2500)
	end
	if j.pesaje and ahora() >= j.pesaje.fin then finPesaje(inst, j, m) end
	if not j.pesaje and ahora() >= (j.siguiente or 0) then
		j.siguiente = ahora() + CFG.PESAJE_CADA
		pesaje(inst, j, m)
	end
	if j.fase == 2 and ahora() >= (j.contra or 0) then
		j.contra = ahora() + CFG.CONTRAPESO_CADA
		contrapesos(inst, j, m)
	end
	procesarMarcas(inst)
end
local function fielMuere(inst)
	local j = inst.datos.jefes.fiel
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.fiel = true
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "El Fiel", LOOK.fiel, "...los platos... vacíos... por fin...", 3000)
	inst:avisar("El Fiel de la Balanza ha caído. La capilla de las pesas, al oeste, está abierta.")
	botinJefe(inst, "El Fiel de la Balanza", { 160, 260 }, { { PIEDRA, 2, 60 } }, 1)
	inst:objetivos()
end

-- ── J3 · El Tasador (la Cámara de la Tasación) ────────────────────────────────────────────────────────────────────
local function lamparasActivas(inst)
	return math.max(2, math.min(#PL().lamparas, inst.tamano or 4))
end
local function encendida(inst, j, i)
	return j.lamparas and j.lamparas[i]
end
local function encender(inst, j, i, si)
	j.lamparas = j.lamparas or {}
	j.lamparas[i] = si or nil
	local p = inst:pos(PL().lamparas[i])
	p:sendMagicEffect(si and CONST_ME_FIREAREA or CONST_ME_POFF)
end
local function tasacion(inst, j, m)
	local tanque = m:getTarget()
	local cand = {}
	for _, p in ipairs(enArena(inst, "tasador")) do if not tanque or p:getId() ~= tanque:getId() then cand[#cand + 1] = p end end
	if #cand == 0 then cand = enArena(inst, "tasador") end
	local v = cand[math.random(math.max(1, #cand))]
	if not v then return end
	Cine.dialogo(inst:vivos(), "El Tasador", LOOK.tasador, "Veamos cuánto vales, " .. v:getName() .. ".", 2000)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("TASACION", "INTERRUMPE"), habilidad = "Tasación: " .. v:getName(), ms = CFG.TASACION_MS, jugadores = inst:vivos() })
	v:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	local gv = v:getGuid()
	luego(inst, CFG.TASACION_MS, function()
		local mm, pv = Creature(j.id), Player(gv)
		if not mm or j.estado ~= "COMBATE" or not pv or inst:caido(pv) then return end
		local x, y = inst:rel(pv:getPosition())
		local a = inst:crear("Recibo", { x = x, y = y, z = PL().arenas.tasador.z })
		if not a then return end
		local o = pv:getOutfit()
		a:setOutfit(o)
		pcall(function() a:setMaxHealth(math.max(500, math.floor(pv:getMaxHealth() * 0.5))); a:addHealth(a:getMaxHealth()) end)
		pcall(function() a:setName(("Recibo de %s"):format(pv:getName())) end)
		j.adds[#j.adds + 1] = a:getId()
		j.recibos = j.recibos or {}
		j.recibos[gv] = { id = a:getId(), fin = ahora() + CFG.RECIBO_MS }
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("TU_RECIBO", "INTERRUMPE"), habilidad = "¡Tu recibo! Matadlo en 15 s", ms = CFG.RECIBO_MS, jugadores = inst:vivos() })
		inst:avisar("Se levanta el Recibo de " .. pv:getName() .. ": matadlo antes de 15 s.")
	end)
end
local function vigilarRecibos(inst, j, m)
	for g, r in pairs(j.recibos or {}) do
		local a = Creature(r.id)
		if not a then
			j.recibos[g] = nil
		elseif ahora() >= r.fin then
			j.recibos[g] = nil
			a:remove()
			local p = Player(g)
			if p and not inst:caido(p) then golpe(inst, m, p, CFG.RECIBO_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA) end
			m:addHealth(math.floor(m:getMaxHealth() * CFG.RECIBO_CURA / 100))
			inst:avisar("El Recibo se cobra: el Tasador se cura.")
		end
	end
end
local function liquidacion(inst, j, m)
	Cine.dialogo(inst:vivos(), "El Tasador", LOOK.tasador, "Liquidación. Todos al centro: lo que queda fuera, se vende.", 2500)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("LIQUIDACION", "AGRUPENSE"), habilidad = "Liquidación: todos al centro de la cámara", ms = CFG.LIQUIDACION_MS, jugadores = inst:vivos() })
	local a = PL().arenas.tasador
	local cx, cy = math.floor((a.x0 + a.x1) / 2), math.floor((a.y0 + a.y1) / 2)
	local cas = {}
	for y = a.y0, a.y1 do for x = a.x0, a.x1 do if math.max(math.abs(x - cx), math.abs(y - cy)) > 3 then local p = inst:pos(x, y, a.z); if pisable(p) then cas[#cas + 1] = p end end end end
	marcar(inst, cas, CFG.LIQUIDACION_MS, "PELIGRO", function(p)
		local r = j.recibos and j.recibos[p:getGuid()]
		local rc = r and Creature(r.id)
		if rc and rc:getPosition():getDistance(p:getPosition()) <= 2 then return end
		golpe(inst, Creature(j.id), p, CFG.LIQUIDACION_PCT, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
		aviso(p, "Te quedaste fuera de la Liquidación.")
	end)
end
local function tickTasador(inst)
	local j, m = jefe(inst, "tasador")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.tasador) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Tasador", LOOK.tasador, "Ilario Mensor, farero y tasador de Levante. Todo tiene un precio. Hasta vosotros.", 4000)
		end
		return
	end
	if vigilarArena(inst, "tasador", function(jj)
		quitar(inst, jj.adds)
		for i in ipairs(PL().lamparas) do encender(inst, jj, i, false) end
		jj.adds, jj.fase, jj.recibos, jj.lamparas, jj.inmune, jj.doble = {}, 1, {}, {}, 0, 0
		barrera(inst, "camara", false)
		inst:avisar("El Tasador cierra su libro. La entrada de la cámara se abre.", true)
	end) then
		return
	end
	local v = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and v <= 0.65 then
		j.fase = 2
		j.inmune = ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "El Tasador", LOOK.tasador, "Sellos. Que se enciendan las lámparas.", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("LAMPARAS", "INTERRUMPE"), habilidad = "¡Lámparas! Apagadlas (úsalas, 1 s)", ms = CFG.TRANSICION_MS, jugadores = inst:vivos() })
		for i = 1, lamparasActivas(inst) do encender(inst, j, i, true) end
		j.enciende = ahora() + CFG.LAMPARA_CADA
		j.tasacion = ahora() + CFG.TASACION_CADA2
	elseif j.fase == 2 and v <= 0.30 then
		j.fase = 3
		for i in ipairs(PL().lamparas) do encender(inst, j, i, false) end
		Cine.dialogo(inst:vivos(), "El Tasador", LOOK.tasador, "Yo solo tasé. Él se ofreció.", 2500)
		j.liquida = ahora() + 3000
	end
	if j.fase == 2 then
		if ahora() >= (j.enciende or 0) then
			j.enciende = ahora() + CFG.LAMPARA_CADA
			for i = 1, lamparasActivas(inst) do
				if not encendida(inst, j, i) then
					encender(inst, j, i, true)
					m:say(Cine.limpio("*enciende una lámpara apagada*"), TALKTYPE_MONSTER_SAY)
					Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("APAGUEN", "INTERRUMPE"), habilidad = "¡Apaguen! Una lámpara encendida", ms = 3000, jugadores = inst:vivos() })
					break
				end
			end
		end
		if ahora() >= (j.brillo or 0) then
			j.brillo = ahora() + 2000
			for i = 1, lamparasActivas(inst) do if encendida(inst, j, i) then inst:pos(PL().lamparas[i]):sendMagicEffect(CONST_ME_FIREAREA) end end
		end
	end
	if ahora() >= (j.tasacion or 0) and j.fase <= 2 then
		j.tasacion = ahora() + (j.fase == 1 and CFG.TASACION_CADA or CFG.TASACION_CADA2)
		tasacion(inst, j, m)
	end
	if j.fase == 3 and ahora() >= (j.liquida or 0) then
		j.liquida = ahora() + CFG.LIQUIDACION_CADA
		liquidacion(inst, j, m)
	end
	vigilarRecibos(inst, j, m)
	procesarMarcas(inst)
end
-- ¿inmune? (transición, o fase 2 con alguna lámpara encendida)
local function tasadorInmune(inst, j)
	if (j.inmune or 0) > ahora() then return true end
	if j.fase ~= 2 then return false end
	for i = 1, lamparasActivas(inst) do if encendida(inst, j, i) then return true end end
	return false
end
local function tasadorMuere(inst)
	local j = inst.datos.jefes.tasador
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.tasador = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "El Tasador", LOOK.tasador, "No soy yo quien cobra... el Cónclave... seguirá llevando la cuenta...", 4500)
	Cine.escena(vivos, { { en = 4000, franjas = true }, { en = 4200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 8000, franjas = false } })
	botinJefe(inst, "El Tasador", { 300, 520 }, { { CHITINA, 2, 100 }, { PIEDRA, 2, 60 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(vivos) do
		pista(p, "pagina_edric", PAGINA)
	end
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("archivo", inst) end
	inst:avisar(("El Tasador ha caído (%d min, %d caídas). El portal de salida está en la cámara: el Archivo se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	hifa = function(inst, j)
		barrera(inst, "puerta", true)
		j.siguiente, j.adds, j.giro, j.reclasif, j.esporas = ahora() + 5000, j.adds or {}, 0, ahora() + 20000, ahora() + 3000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Cotejo", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta se cierra. Cuando Hifa coteje, pisad el pedestal de vuestro número. Matad las Esporas Lectoras: la curan.")
	end,
	fiel = function(inst, j)
		barrera(inst, "reja", true)
		j.siguiente, j.contrapesos = ahora() + 4000, {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Pesaje", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. En cada Pesaje, repartíos por igual entre los dos platos: el que pesa más, se hunde.")
	end,
	tasador = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.recibos, j.lamparas, j.tasacion = 1, {}, {}, ahora() + 8000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Tasación", ms = 8000, jugadores = inst:vivos() })
		inst:avisar("La entrada de la cámara se cierra. Cuando el Tasador tase a alguien, matad su Recibo. Cuando se enciendan las lámparas, apagadlas.")
	end,
}
local MUERTE = { hifa = hifaMuere, fiel = fielMuere, tasador = tasadorMuere }

local jefeDanio = CreatureEvent("ArchivoJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "hifa" or inst.hecho.s1) and (clave ~= "fiel" or inst.hecho.s2) and (clave ~= "tasador" or inst.hecho.s3) then
					j.estado = "COMBATE"
					INICIO[clave](inst, j)
				end
				if clave == "tasador" and tasadorInmune(inst, j) then
					creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					return 0, primaryType, 0, secondaryType
				end
				if (j.inmune or 0) > ahora() then
					return 0, primaryType, 0, secondaryType
				end
				if clave == "tasador" and (j.doble or 0) > ahora() then   -- las cuatro lámparas apagadas a la vez: daño doble
					return primaryDamage * 2, primaryType, secondaryDamage * 2, secondaryType
				end
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("ArchivoJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Archivo] muerte de {}: {}", clave, tostring(err)) end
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
		inst:avisar("Los estantes están despejados: la puerta de la Sala de las Fichas se abre. Se oye pasar fichas.")
		inst:objetivos()
	end
	if h.hifa and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La galería de los pesos está despejada: la reja de la Sala del Pesaje se abre.")
		inst:objetivos()
	end
	if h.fiel and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: la Cámara de la Tasación, al oeste, está abierta. Cuatro lámparas apagadas esperan.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.opcional and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La sala opcional es vuestra: el cofre, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { hifa = "s1", fiel = "s2", tasador = "s3" }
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
	if not inst.hecho.hifa then tickHifa(inst) end
	if inst.hecho.s2 and not inst.hecho.fiel then tickFiel(inst) end
	if inst.hecho.s3 and not inst.hecho.tasador then tickTasador(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.hifa and not inst.datos.opcional then inst:pos(PL().P.ficha):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ hifa = "Hifa la Archivera", fiel = "El Fiel de la Balanza", tasador = "El Tasador" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("ArchivoJefeDanio")
			m:registerEvent("ArchivoJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1, numeros = {}, recibos = {}, lamparas = {}, contrapesos = {} }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.ficha, CFG.FICHA, CFG.AID_FICHA, "ficha suelta")
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for _, r in ipairs(pl.lamparas) do
		local it = itemEn(inst, r, CFG.LAMPARA)
		if it then it:setActionId(CFG.AID_LAMPARA); it:setAttribute(ITEM_ATTRIBUTE_NAME, "lámpara apagada") end
	end
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja los estantes de fichas", h.s1 }, { "Derrota a Hifa la Archivera", h.hifa },
		{ "Despeja la galería de los pesos", h.s2 }, { "Derrota al Fiel de la Balanza", h.fiel },
		{ "Baja a la Cámara de la Tasación y despeja el rellano", h.s3 }, { "Derrota al Tasador", h.tasador },
	}
	if inst.datos.opcional then l[#l + 1] = { "Opcional: la sala de la ficha suelta", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = MicelioPlano and MicelioPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 66, 70 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Aquí se guarda lo que se vendió. Tres jefes, ~30 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Escultor Sordo del Archivo", { lookType = 990 } }, { "Ojo de Eco del Archivo", { lookType = 108 } },
		{ "Fantasma de Moho del Archivo", { lookType = 1298 } }, { "Cobrador Menor del Archivo", { lookType = 133 } }, { "Fungosaurio del Archivo", { lookType = 1555 } },
	},
	jefe = { "El Tasador", { lookType = LOOK.tasador }, "La tasación · las lámparas · la liquidación" },
	encuentros = { "Hifa la Archivera (la Sala de las Fichas)", "El Fiel de la Balanza (la Sala del Pesaje)", "El Tasador (la Cámara de la Tasación)" },
	botin = {},
	entrar = function(grupo) Archivo.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Archivo.FICHA = FICHA

function Archivo.disponible()
	return Archivo.activa == true
end
function Archivo.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("archivo") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en el Archivo de los Nombres. Escribe !salir para volver; la Puerta del Archivo te devuelve a la última hoguera.")
	end
	Dungeon.entrar("archivo", grupo)
end
function Archivo.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "archivo" and Dungeon.salir(player)
end

local arranque = GlobalEvent("ArchivoArranque")
function arranque.onStartup()
	local portal = sitio("portal_archivo")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de las Bóvedas sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "archivo.otbm", "rb")
	if not f then
		logger.warn("[Archivo] el mapa de las Bóvedas está publicado pero falta {}archivo.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	-- filas 12 y 14 de la región de instancias (y 4864-5119): libres (Fortaleza 0/2, Gorruk 4/6, Cripta 8/10, Santuario
	-- 16/18, Fundición 20/22, Abadía 24/26, Bastión 28/30); las 20-23 que proponía el plano §7 son de la Fundición
	Dungeon.definir("archivo", {
		plantilla = "archivo.otbm", filas = { 12, 14 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_archivo"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, pasillo = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Archivo.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: el Archivo se engancha a esa pregunta (como el Santuario)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conArchivo then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Archivo.salir(p) end
		Fortaleza._conArchivo = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Archivo.activa and not Dungeon.volver(player, "archivo") then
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
	if not inst or inst.tipo ~= "archivo" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_LAMPARA then
		local j = inst.datos.jefes.tasador
		if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate a la lámpara."); return true end
		local i
		for k, r in ipairs(pl.lamparas) do if inst:pos(r) == pos then i = k end end
		if not i or not j or not encendida(inst, j, i) then aviso(player, "La lámpara está apagada."); return true end
		Lanzamiento.iniciar(player, nil, 0, "Apagando", 1000, function(p)
			if not encendida(inst, j, i) then return end
			encender(inst, j, i, false)
			local m = Creature(j.id)
			if m then m:addHealth(-math.floor(m:getMaxHealth() * CFG.LAMPARA_PCT / 100)); m:getPosition():sendMagicEffect(CONST_ME_POFF) end
			aviso(p, "Apagas la lámpara: el sello del Tasador se debilita.")
			local quedan = 0
			for k = 1, lamparasActivas(inst) do if encendida(inst, j, k) then quedan = quedan + 1 end end
			if quedan == 0 then
				j.doble = ahora() + CFG.DOBLE_MS
				inst:avisar("¡Todas las lámparas apagadas! El Tasador queda sin sello: 6 s de daño doble.")
			end
		end)
	elseif aid == CFG.AID_FICHA then
		if not inst.hecho.hifa then aviso(player, "La ficha no se deja sacar mientras Hifa coteja."); return true end
		if not inst.datos.opcional then
			local t = Tile(inst:pos(pl.P.puertaCincel))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.opcional = true
			inst:avisar("Sacas la ficha suelta: al este del pasillo se abre una sala que no está en ningún índice.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los cobradores de la sala no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la sala.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(160, 260), inst, "Sala opcional")
			if math.random(100) <= 30 then entregar(player, CHITINA, 2, inst, "Sala opcional") end
			pista(player, "hoja_hiedra_archivo", HOJA_HIEDRA)
			pos:sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_LAMPARA, CFG.AID_FICHA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !archivo ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !archivo limpiar P1|…|Op · jefe hifa|fiel|tasador N · ir NOMBRE · estado · apagar N · pedestal (al de tu número)
local prueba = TalkAction("!archivo")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "archivo" then
		aviso(player, "Primero entra al Archivo.")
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
	elseif que == "pedestal" and inst.datos.jefes.hifa then
		local k = (inst.datos.jefes.hifa.numeros or {})[player:getGuid()]
		if k then player:teleportTo(inst:pos(PL().pedestales[k])) end
		aviso(player, "Tu número: " .. tostring(k))
	elseif que == "apagar" and tonumber(a) and inst.datos.jefes.tasador then
		encender(inst, inst.datos.jefes.tasador, tonumber(a), false)
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do partes[#partes + 1] = k .. "=" .. tostring(v) end
		for k in pairs(inst.packs) do partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k]) end
		for k, j in pairs(inst.datos.jefes) do
			local c = Creature(j.id)
			partes[#partes + 1] = k .. "@" .. j.estado .. "/" .. (j.fase or "-") .. "/" .. (c and math.floor(100 * c:getHealth() / c:getMaxHealth()) or 0) .. "%"
		end
		local lt = inst.datos.jefes.tasador
		if lt then local n = 0; for _ in pairs(lt.lamparas or {}) do n = n + 1 end; partes[#partes + 1] = "lamparas=" .. n end
		table.sort(partes)
		aviso(player, ("archivo copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !archivo limpiar P1 | jefe tasador 40 | ir tasador | apagar 1 | pedestal | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
