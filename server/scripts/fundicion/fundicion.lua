-- La Fundición del Sol Roto: dungeon INSTANCIADA de la Cicatriz de Vidrio (nivel 46-50, de 2 a 4). Diseño: vault
-- OT-MMO/mapas/cicatriz/plano.md §7 (decisiones del 25-oct: Maese Urd, enano vivo; montura rara del jefe final).
-- Plantilla: fundicion.otbm (tools/map-editor/scripts/construir_fundicion.mts, que escribe los puntos en
-- fundicion/plano.lua → FundicionPlano). Lo común (huecos, packs enlazados, barreras, hogueras, caer y reaparecer,
-- cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio. Modelo: bastion/bastion.lua.
--
--   1. z7 · el Patio de Escoria: P1 (vagonetas) y P2 (almacén) → puerta de hierro → J1 Hurgón en la Sala de la Carga:
--      «Fuelle» cada 18 s (barra de 2 s; viento de oeste a este: 35 % y empuja 3 a quien no tenga un yunque entre él y el
--      fuelle; el yunque que para el viento se rompe y vuelve a los 30 s) y «Látigo» al más lejano que no es el tanque.
--      Al 50 %: ¡A la carga! — 2 cautivos (1 con dos jugadores) en la cinta, que los lleva al horno en 20 s; usarlos
--      (2 s) los salva («Agradecido»: el grupo se cura un 15 %); perder uno = «Horno vivo», +15 % al daño de Hurgón.
--      Fase 2: el fuelle sopla dos veces (oeste → este y norte → sur) y los yunques se rompen de un golpe.
--      [palanca → Galería de los Cautivos, opcional: 3 guardias, cofre y Tobías, el hermano de Orsa] → trampilla.
--   2. z8 · la Vidriería: P3 (moldes) y P4 (galería de las lentes) → reja → J2 Vitra: «Burbuja» cada 14 s que va hacia el
--      más lejano y estalla (3 × 3, 40 %) si le llega; un golpe la revienta. Al 50 %: «Jaula de vidrio» cada 22 s sobre
--      el sanador (inmóvil 5 s; si no se rompe en 8 s, estalla un 50 % a todos). Fase 2: burbujas cada 11 s, dos a la vez.
--   3. z9 · el Sol Roto: P5 (nave) y P6 (rellano) → J3 Maese Urd en la Cámara del Sol Roto: «Calor» (cada golpe al
--      tanque, charcos y haz), «Colada» (3 charcos 2 × 2, 25 % y +2 Calor), «Temple» (barra de 8 s: quien tenga ≥ 3 de
--      Calor queda encerrado en vidrio 4 s y recibe 60 %), pilas de agua (usar 1 s: Calor a 0; se vacían 6 s). Al 65 %
--      salen Fundidores por las bocas; fase 2 (65-30): la Lente Madre lanza un HAZ que barre la sala de oeste a este y
--      los pilares de vidrio lo paran (y se parten); fase 3 (< 30): el Calor sube solo y las pilas solo lo bajan a la mitad.
-- Inerte hasta que exista el mapa de la Cicatriz (la casilla del portal de la Cantera) Y la plantilla en
-- data-canary/world/otmmo/instancias/fundicion.otbm: antes no registra la dungeon.
-- Avisos nuevos (¡ENFRÍATE!, ¡AL PILAR!, ¡LIBERA!, ROMPE): el servidor los usa solo si Avisos.TIPOS los conoce; si no,
-- DEFIÉNDETE / ESCÓNDETE / INTERRUMPE / MUÉVETE, que el cliente publicado ya pinta.

Fundicion = {}

local CFG = {
	AID_PORTAL = 45350, AID_SALIDA = 45351, AID_PALANCA = 45352, AID_COFRE = 45353, AID_CAUTIVO = 45354, AID_PILA = 45355,
	ITEM_PORTAL = 1949, PALANCA = 2772, PALANCA_ON = 2773, PUERTA = 1628, PUERTA_ABIERTA = 1630, COFRE = 2472,
	YUNQUE = 7843, CAUTIVO = 5480, PILAR = 7809, PILA = 1926,
	RADIO_GRUPO = 5, MAX_GRUPO = 4, DURACION = 60 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	REINICIO_MS = 3000, BONO_STORAGE = 47253, ST_TOBIAS = 47251,
	-- Hurgón
	FUELLE_CADA = 18000, FUELLE_AVISO = 2000, FUELLE_PCT = 35, FUELLE_EMPUJE = 3, YUNQUE_VUELVE = 30000,
	LATIGO_CADA = 16000, CINTA_MS = 20000, HORNO_VIVO = 1.15,
	-- Vitra
	BURBUJA_CADA = 14000, BURBUJA_RAPIDA = 11000, BURBUJA_MS = 6000, BURBUJA_PCT = 40,
	JAULA_CADA = 22000, JAULA_PRESO = 5000, JAULA_MS = 8000, JAULA_PCT = 50,
	-- Urd
	COLADA_CADA = 22000, COLADA_AVISO = 1800, COLADA_PCT = 25, TEMPLE_CADA = 40000, TEMPLE_2 = 30000, TEMPLE_3 = 25000,
	TEMPLE_MS = 8000, TEMPLE_PCT = 60, TEMPLE_PRESO = 4000, PILA_VACIA = 6000,
	HAZ_CADA = 24000, HAZ_3 = 18000, HAZ_2J = 30000, HAZ_AVISO = 2000, HAZ_MS = 5000, HAZ_PCT = 55, CALOR_PASIVO = 8000,
	TRANSICION_MS = 3000,
}
local NOMBRE = "La Fundición del Sol Roto"
local LOOK = { hurgon = 277, vitra = 138, urd = 66 }
local ORO, ACEITE, LENTE = 3031, 16130, 16119

local function PL()
	return FundicionPlano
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

-- Bono diario (fórmula de la Fortaleza v2): 0,225 × 33 200/h ≈ 7 470 a nivel 46-50; la mitad hasta el 53.
local function bonoXp(nivel)
	if nivel < 44 then return 0 end
	local factor = nivel <= 50 and 1 or (nivel <= 53 and 0.5 or 0)
	return math.floor(0.225 * 33200 * factor / 50 + 0.5) * 50
end
Fundicion.bonoXp = bonoXp

-- Botín: piezas de nivel 48 de la Cicatriz (scripts/generar-items.py, AJUSTES_CICATRIZ), calidad de Equipo.
local BOTIN = {
	[4] = { { 661, "espada del Sol Roto" }, { 8049, "peto de la Lente Madre" }, { 821, "grebas del fundidor" }, { 3384, "yelmo de la Lente Madre" }, { 3445, "escudo del Sol Roto" } },
	[2] = { { 12732, "vara de cadencia" }, { 811, "manto del Sol Roto" }, { 3407, "tiara del vidriero" }, { 16106, "calzas del Sol Roto" } },
	[1] = { { 8094, "varita de Urd" }, { 811, "manto del Sol Roto" }, { 3407, "tiara del vidriero" }, { 16106, "calzas del Sol Roto" } },
	[3] = { { 47371, "arco de ámbar" }, { 8052, "coraza de vidrio verde" }, { 3395, "máscara del fundidor" }, { 14087, "perneras de élitro" } },
}
BOTIN[11] = BOTIN[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 4033, "botas de la Fundición" }, { 3013, "amuleto de Urd" }, { 3007, "anillo de vidrio" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Fundición del Sol Roto", { pieza[1] } })
	end
end
local HOJA1 = {
	storage = 47306, item = 2821, nombre = "Hoja primera del manual",
	descripcion = "«Arena de la costa y cenizas del cabo. Se funde con la luz, no con el fuego.» Al margen, con letra de Vitra: "
		.. "«la ceniza se pega mejor al vidrio caliente».",
	aviso = "Entre los moldes de Vitra queda una hoja del manual de los vidrieros.",
}
local HOJA3 = {
	storage = 47307, item = 2821, nombre = "Hoja que guardaba Urd",
	descripcion = "«Si se pierde la voz, la lente calla.» Debajo, rascado con un punzón: «la ceniza no era de nadie, nos dijeron».",
	aviso = "Maese Urd guardaba la última hoja del manual bajo el delantal.",
}
local FRAGMENTO = {
	storage = 47308, item = 2821, nombre = "Fragmento de la Lente Madre",
	descripcion = "Un pedazo de vidrio verde, pesado y tibio. Si lo acercas al oído, late: tres y uno.",
	aviso = "De la Lente Madre se desprende un fragmento que late como el faro de Vigilia.",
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
		if not ok then logger.error("[Fundicion] suceso: {}", tostring(err)) end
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

-- ── J1 · Hurgón (la Sala de la Carga) ─────────────────────────────────────────────────────────────────────────────
local function yunquesFuera(inst)
	for _, y in ipairs(PL().yunques) do
		local it = itemEn(inst, y, CFG.YUNQUE)
		if it then it:remove() end
	end
end
local function ponerYunques(inst, j)
	local n = (inst.tamano or 4) <= 2 and 3 or 4
	for i, y in ipairs(PL().yunques) do
		if i <= n and not itemEn(inst, y, CFG.YUNQUE) and (j.yunqueRoto[i] or 0) <= ahora() then
			ponerItem(inst, y, CFG.YUNQUE, nil, "yunque suelto")
		end
	end
end
-- ¿hay un yunque entero entre el fuelle y el jugador? (viento oeste → este: mismo y, x menor; norte → sur: mismo x, y menor)
local function parapeto(inst, j, p, norte)
	local x, y = inst:rel(p:getPosition())
	for i, r in ipairs(PL().yunques) do
		local it = itemEn(inst, r, CFG.YUNQUE)
		if it and ((not norte and r.y == y and r.x < x) or (norte and r.x == x and r.y < y)) then
			it:remove()   -- el yunque para un soplido y se rompe (vuelve a los 30 s)
			inst:pos(r):sendMagicEffect(CONST_ME_BLOCKHIT)
			j.yunqueRoto[i] = ahora() + CFG.YUNQUE_VUELVE
			return true
		end
	end
	return false
end
local function soplar(inst, j, m, norte)
	m:say(norte and "*el fuelle ruge desde el norte*" or "*el fuelle ruge*", TALKTYPE_MONSTER_YELL)
	local mult = j.hornoVivo and CFG.HORNO_VIVO or 1
	for _, p in ipairs(enArena(inst, "hurgon")) do
		if parapeto(inst, j, p, norte) then
			p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		else
			golpe(inst, m, p, math.floor(CFG.FUELLE_PCT * mult), COMBAT_FIREDAMAGE, CONST_ME_FIREAREA)
			local q = p:getPosition()
			for _ = 1, CFG.FUELLE_EMPUJE do
				local s = norte and Position(q.x, q.y + 1, q.z) or Position(q.x + 1, q.y, q.z)
				if not pisable(s) then break end
				p:teleportTo(s, true)
				q = s
			end
		end
	end
end
local function fuelle(inst, j, m)
	local dos = j.fase == 2
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ESCONDETE", "MUEVETE"), habilidad = dos and "Fuelle: dos soplidos (oeste y norte)" or "Fuelle: escóndete tras un yunque", ms = CFG.FUELLE_AVISO, jugadores = inst:vivos() })
	local a = PL().arenas.hurgon
	local cas = {}
	for x = a.x0, a.x0 + 1 do for y = a.y0, a.y1 do cas[#cas + 1] = inst:pos(x, y, a.z) end end
	marcar(inst, cas, CFG.FUELLE_AVISO, "PELIGRO", nil)
	luego(inst, CFG.FUELLE_AVISO, function()
		local mm = Creature(j.id)
		if mm and j.estado == "COMBATE" then soplar(inst, j, mm, false) end
	end)
	if dos then
		luego(inst, CFG.FUELLE_AVISO + 2500, function()
			local mm = Creature(j.id)
			if mm and j.estado == "COMBATE" then soplar(inst, j, mm, true) end
		end)
	end
end
-- cautivos en la cinta: un objeto (grilletes con nombre) que avanza de este a oeste; se salva usándolo (2 s)
local function cautivos(inst, j)
	local n = (inst.tamano or 4) <= 2 and 1 or 2
	j.cautivos = {}
	for i = 1, n do
		j.cautivos[i] = { paso = 1 - (i - 1) * 3, vivo = true }
	end
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("LIBERA", "INTERRUMPE"), habilidad = "¡A la carga! Libera a los cautivos de la cinta (úsalos, 2 s)", ms = 4000, jugadores = inst:vivos() })
end
local function moverCinta(inst, j)
	if not j.cautivos then return end
	local cinta = PL().cinta
	local cada = math.floor(CFG.CINTA_MS / #cinta)
	if ahora() < (j.cintaEn or 0) then return end
	j.cintaEn = ahora() + cada
	for i, c in ipairs(j.cautivos) do
		if c.vivo then
			local antes = cinta[c.paso]
			if antes then local it = itemEn(inst, antes, CFG.CAUTIVO); if it then it:remove() end end
			c.paso = c.paso + 1
			local ahoraC = cinta[c.paso]
			if c.paso > #cinta then
				c.vivo = false
				j.hornoVivo = true
				inst:pos(PL().horno_carga):sendMagicEffect(CONST_ME_FIREAREA)
				Cine.dialogo(inst:vivos(), "Hurgon", LOOK.hurgon, "¡Al horno! ¡El horno bebe!", 2500)
				inst:avisar("Un cautivo cae al horno de carga: Horno vivo, Hurgón golpea más fuerte.")
			elseif c.paso >= 1 and ahoraC then
				ponerItem(inst, ahoraC, CFG.CAUTIVO, CFG.AID_CAUTIVO, "cautivo encadenado")
			end
		end
	end
end
local function tickHurgon(inst)
	local j, m = jefe(inst, "hurgon")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and inst.hecho.s1 and #inst:en(PL().arenas.hurgon) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Hurgon", LOOK.hurgon, "¿Más manos? Bien. El horno tiene hambre.", 3500)
		end
		return
	end
	if vigilarArena(inst, "hurgon", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.cautivos, jj.hornoVivo = {}, 1, nil, false
		for _, r in ipairs(PL().cinta) do local it = itemEn(inst, r, CFG.CAUTIVO); if it then it:remove() end end
		jj.yunqueRoto = {}
		ponerYunques(inst, jj)
		barrera(inst, "puerta", false)
		inst:avisar("Hurgón vuelve a su cinta. La puerta de hierro se abre.", true)
	end) then
		return
	end
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.5 then
		j.fase = 2
		Cine.dialogo(inst:vivos(), "Hurgon", LOOK.hurgon, "¡A la carga! ¡Al horno con ellos!", 2500)
		cautivos(inst, j)
		adds(inst, j, "Ayudante de Hurgon", PL().adds.hurgon, (inst.tamano or 4) <= 2 and 0 or 1, sanador(inst))
	end
	ponerYunques(inst, j)
	moverCinta(inst, j)
	if ahora() >= (j.fuelle or 0) then
		j.fuelle = ahora() + CFG.FUELLE_CADA
		fuelle(inst, j, m)
	end
	if ahora() >= (j.latigo or 0) and #inst:vivos() > 1 and Costa and Costa.garfio then
		j.latigo = ahora() + CFG.LATIGO_CADA
		local v = masLejos(inst, m)
		if v then
			Costa.garfio(m, v, inst:encuentro(), 3)
			local mid, vid = m:getId(), v:getId()
			addEvent(function()
				local mm, vv = Creature(mid), Player(vid)
				if mm and vv and not inst:caido(vv) and vv:getPosition():getDistance(mm:getPosition()) <= 2 then
					golpe(inst, mm, vv, math.floor(25 * (j.hornoVivo and CFG.HORNO_VIVO or 1)), COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD)
				end
			end, 2500)
		end
	end
	procesarMarcas(inst)
end
local function hurgonMuere(inst)
	local j = inst.datos.jefes.hurgon
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	for _, r in ipairs(PL().cinta) do local it = itemEn(inst, r, CFG.CAUTIVO); if it then it:remove() end end
	inst.hecho.hurgon = true
	barrera(inst, "pesador", false)
	inst:hoguera("pesador")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "Hurgon", LOOK.hurgon, "...yo solo cargo... el horno manda...", 3000)
	inst:avisar("Hurgón ha caído. Suelta un llavero de grilletes. La casilla del pesador, al este, está abierta: hay una palanca que brilla.")
	botinJefe(inst, "Hurgon", { 90, 160 }, { { ACEITE, 1, 30 } }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- ── J2 · Vitra (la Sala de los Soplos) ────────────────────────────────────────────────────────────────────────────
local function burbuja(inst, j, m)
	local v = masLejos(inst, m)
	if not v then return end
	local b = inst:crear("Burbuja de Vidrio", PL().P.vitra)
	if not b then return end
	j.burbujas[#j.burbujas + 1] = { id = b:getId(), victima = v:getId(), fin = ahora() + CFG.BURBUJA_MS }
	b:selectTarget(v)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ROMPE", "INTERRUMPE"), habilidad = "Burbuja de vidrio hacia " .. v:getName() .. ": rómpela antes de que llegue", ms = 3000, jugadores = inst:vivos() })
end
local function estallar(inst, pos, pctD, m)
	for dy = -1, 1 do for dx = -1, 1 do Position(pos.x + dx, pos.y + dy, pos.z):sendMagicEffect(CONST_ME_FIREAREA) end end
	for _, p in ipairs(inst:vivos()) do
		local q = p:getPosition()
		if q.z == pos.z and math.abs(q.x - pos.x) <= 1 and math.abs(q.y - pos.y) <= 1 then golpe(inst, m, p, pctD) end
	end
end
local function moverBurbujas(inst, j, m)
	local quedan = {}
	for _, b in ipairs(j.burbujas) do
		local c, v = Creature(b.id), Player(b.victima)
		if c then
			if (v and c:getPosition():getDistance(v:getPosition()) <= 1) or ahora() >= b.fin then
				estallar(inst, c:getPosition(), CFG.BURBUJA_PCT, m)
				c:remove()
			else
				quedan[#quedan + 1] = b
			end
		end
	end
	j.burbujas = quedan
end
local function jaula(inst, j, m)
	local p = sanador(inst)
	if not p then return end
	local q = p:getPosition()
	local preso = Condition(CONDITION_ROOTED)
	preso:setParameter(CONDITION_PARAM_TICKS, CFG.JAULA_PRESO)
	p:addCondition(preso)
	local sitio
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local s = Position(q.x + d[1], q.y + d[2], q.z)
		if pisable(s) and not Tile(s):getTopCreature() then sitio = s; break end
	end
	local c = sitio and Game.createMonster("Jaula de Vidrio", sitio, false, true)
	if not c then return end
	j.jaula = { id = c:getId(), fin = ahora() + CFG.JAULA_MS }
	m:say(Cine.limpio("¡Una buena pieza!"), TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ROMPE", "INTERRUMPE"), habilidad = "Jaula de vidrio sobre " .. p:getName() .. ": rómpela", ms = CFG.JAULA_MS, jugadores = inst:vivos() })
end
local function tickVitra(inst)
	local j, m = jefe(inst, "vitra")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.vitra) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Vitra", LOOK.vitra, "Sin mí no sale una lente. Y vosotros no salís de aquí.", 3500)
		end
		return
	end
	if vigilarArena(inst, "vitra", function(jj)
		for _, b in ipairs(jj.burbujas or {}) do local c = Creature(b.id); if c then c:remove() end end
		if jj.jaula then local c = Creature(jj.jaula.id); if c then c:remove() end end
		jj.burbujas, jj.jaula, jj.fase = {}, nil, 1
		barrera(inst, "reja", false)
		inst:avisar("Vitra vuelve a su horno. La reja se abre.", true)
	end) then
		return
	end
	if j.fase == 1 and m:getHealth() <= m:getMaxHealth() * 0.5 then
		j.fase = 2
		j.jaulaEn = ahora() + 3000
		Cine.dialogo(inst:vivos(), "Vitra", LOOK.vitra, "Vamos a ver qué forma tenéis dentro del vidrio.", 2500)
	end
	if ahora() >= (j.burbuja or 0) then
		local dos = j.fase == 2 and (inst.tamano or 4) > 2
		j.burbuja = ahora() + (j.fase == 2 and CFG.BURBUJA_RAPIDA or CFG.BURBUJA_CADA)
		m:say("*sopla una burbuja de vidrio fundido*", TALKTYPE_MONSTER_SAY)
		burbuja(inst, j, m)
		if dos then luego(inst, 600, function() local mm = Creature(j.id); if mm then burbuja(inst, j, mm) end end) end
	end
	moverBurbujas(inst, j, m)
	if j.fase == 2 and #inst:vivos() > 1 and ahora() >= (j.jaulaEn or 0) and not j.jaula then
		j.jaulaEn = ahora() + ((inst.tamano or 4) <= 2 and 30000 or CFG.JAULA_CADA)
		jaula(inst, j, m)
	end
	if j.jaula then
		local c = Creature(j.jaula.id)
		if not c then
			j.jaula = nil
		elseif ahora() >= j.jaula.fin then
			c:remove()
			j.jaula = nil
			m:say("*la jaula estalla*", TALKTYPE_MONSTER_YELL)
			for _, p in ipairs(enArena(inst, "vitra")) do golpe(inst, m, p, CFG.JAULA_PCT) end
		end
	end
	procesarMarcas(inst)
end
local function vitraMuere(inst)
	local j = inst.datos.jefes.vitra
	j.estado = "DERROTA"
	for _, b in ipairs(j.burbujas or {}) do local c = Creature(b.id); if c then c:remove() end end
	if j.jaula then local c = Creature(j.jaula.id); if c then c:remove() end end
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	inst.hecho.vitra = true
	barrera(inst, "reja", false)
	barrera(inst, "capilla", false)
	inst:hoguera("capilla")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "Vitra", LOOK.vitra, "...la ceniza se pega mejor al vidrio caliente... eso decía el maestro...", 3500)
	inst:avisar("Vitra ha caído. Al oeste de la sala, la Capilla del Crisol está abierta: allí se baja al Sol Roto, y no hay vuelta.")
	for _, p in ipairs(inst:vivos()) do pista(p, "hoja_manual_1", HOJA1) end
	botinJefe(inst, "Vitra", { 110, 190 }, { { LENTE, 1, 40 } }, 1)
	inst:objetivos()
end

-- ── J3 · Maese Urd (la Cámara del Sol Roto) ───────────────────────────────────────────────────────────────────────
local function calor(j, p)
	return j.calor[p:getGuid()] or 0
end
local function sumarCalor(inst, j, p, n)
	local g = p:getGuid()
	local antes = j.calor[g] or 0
	j.calor[g] = math.min(9, antes + n)
	if j.calor[g] ~= antes then p:sendTextMessage(MESSAGE_STATUS, ("Calor: %d"):format(j.calor[g])) end
	if j.calor[g] >= 3 then p:getPosition():sendMagicEffect(CONST_ME_HITBYFIRE) end
end
local function pilares(inst)
	for i, r in ipairs(PL().pilares) do
		if i <= ((inst.tamano or 4) <= 2 and 1 or 2) and not itemEn(inst, r, CFG.PILAR) then ponerItem(inst, r, CFG.PILAR, nil, "pilar de vidrio") end
	end
end
local function colada(inst, j, m)
	local a = PL().arenas.urd
	m:say("*vierte una colada de vidrio fundido*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Colada", ms = CFG.COLADA_AVISO, jugadores = inst:vivos() })
	for _ = 1, 3 do
		local cx, cy = math.random(a.x0, a.x1 - 1), math.random(a.y0 + 2, a.y1 - 2)
		local cas = {}
		for dy = 0, 1 do for dx = 0, 1 do local p = inst:pos(cx + dx, cy + dy, a.z); if pisable(p) then cas[#cas + 1] = p end end end
		marcar(inst, cas, CFG.COLADA_AVISO, "PELIGRO", function(p)
			golpe(inst, Creature(j.id), p, CFG.COLADA_PCT)
			sumarCalor(inst, j, p, 2)
		end)
	end
	pilares(inst)   -- los pilares partidos vuelven con la colada
end
local function temple(inst, j, m)
	local ms = CFG.TEMPLE_MS
	m:say(Cine.limpio("¡Temple!"), TALKTYPE_MONSTER_YELL)
	local calientes = {}
	for _, p in ipairs(inst:vivos()) do if calor(j, p) >= 2 then calientes[#calientes + 1] = p end end
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("ENFRIATE", "DEFIENDETE"), habilidad = "Temple: con 3 de Calor o más, a una pila de agua", ms = ms, jugadores = inst:vivos() })
	luego(inst, ms, function()
		local mm = Creature(j.id)
		if not mm or j.estado ~= "COMBATE" then return end
		for _, p in ipairs(enArena(inst, "urd")) do
			if calor(j, p) >= 3 then
				local r = Condition(CONDITION_ROOTED)
				r:setParameter(CONDITION_PARAM_TICKS, CFG.TEMPLE_PRESO)
				p:addCondition(r)
				golpe(inst, mm, p, CFG.TEMPLE_PCT, COMBAT_FIREDAMAGE, CONST_ME_HOLYAREA)
				aviso(p, "Demasiado calor: el temple te encierra en vidrio.")
			end
		end
	end)
end
-- el haz de la Lente Madre: una banda de 3 columnas que barre la sala de oeste a este en HAZ_MS; un pilar de vidrio entero
-- al norte del jugador en su columna lo para (y se parte)
local function haz(inst, j, m)
	local a = PL().arenas.urd
	m:say("*despierta la Lente Madre*", TALKTYPE_MONSTER_YELL)
	Avisos.anunciar({ encuentro = inst:encuentro(), tipo = tipo("AL_PILAR", "ESCONDETE"), habilidad = "Haz de la Lente Madre: detrás de un pilar", ms = CFG.HAZ_AVISO, jugadores = inst:vivos() })
	local ancho = a.x1 - a.x0 + 1
	local cada = math.floor(CFG.HAZ_MS / ancho)
	local primera = {}
	for y = a.y0, a.y1 do primera[#primera + 1] = inst:pos(a.x0, y, a.z) end
	marcar(inst, primera, CFG.HAZ_AVISO, "PELIGRO", nil)
	local dados = {}
	for k = 0, ancho - 1 do
		luego(inst, CFG.HAZ_AVISO + k * cada, function()
			local mm = Creature(j.id)
			if not mm or j.estado ~= "COMBATE" then return end
			local x = a.x0 + k
			for y = a.y0, a.y1 do inst:pos(x, y, a.z):sendMagicEffect(CONST_ME_YELLOW_RINGS) end
			for _, p in ipairs(enArena(inst, "urd")) do
				local px, py = inst:rel(p:getPosition())
				if math.abs(px - x) <= 1 and not dados[p:getGuid()] then
					dados[p:getGuid()] = true
					local tapado = false
					for _, r in ipairs(PL().pilares) do
						local it = itemEn(inst, r, CFG.PILAR)
						if it and math.abs(r.x - px) <= 1 and r.y < py then
							it:remove(); inst:pos(r):sendMagicEffect(CONST_ME_BLOCKHIT); tapado = true; break
						end
					end
					if tapado then
						p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
					else
						golpe(inst, mm, p, CFG.HAZ_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE)
						sumarCalor(inst, j, p, 3)
					end
				end
			end
		end)
	end
end
local function tickUrd(inst)
	local j, m = jefe(inst, "urd")
	if not m or j.estado == "ESPERA" then
		if m and not j.presentado and #inst:en(PL().arenas.urd) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Maese Urd", LOOK.urd, "¿Venís a apagarlo? Tres generaciones de enanos lo han mantenido. No seréis vosotros.", 4000)
		end
		return
	end
	if vigilarArena(inst, "urd", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.fase, jj.calor = {}, 1, {}
		pilares(inst)
		barrera(inst, "camara", false)
		inst:avisar("Maese Urd vuelve a su horno. La entrada de la cámara se abre.", true)
	end) then
		return
	end
	local dos = (inst.tamano or 4) <= 2
	local pctV = m:getHealth() / m:getMaxHealth()
	if j.fase == 1 and pctV <= 0.65 then
		j.fase, j.inmune = 2, ahora() + CFG.TRANSICION_MS
		Cine.dialogo(inst:vivos(), "Maese Urd", LOOK.urd, "¡Fundidores! ¡A por el que cura!", 2500)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "¡Fundidores! Salen de las bocas del horno", ms = CFG.TRANSICION_MS, jugadores = inst:vivos() })
		adds(inst, j, "Fundidor de Urd", PL().adds.urd, dos and 1 or 2, sanador(inst))
		j.haz = ahora() + CFG.TRANSICION_MS + 3000
	elseif j.fase == 2 and pctV <= 0.3 then
		j.fase = 3
		Cine.dialogo(inst:vivos(), "Maese Urd", LOOK.urd, "¡Que arda! ¡Que arda todo!", 3000)
		inst:avisar("Urd ya no cede: el Calor sube solo y las pilas solo lo bajan a la mitad.")
	end
	if (j.inmune or 0) > ahora() then
		procesarMarcas(inst)
		return
	end
	if ahora() >= (j.colada or 0) then
		j.colada = ahora() + CFG.COLADA_CADA
		colada(inst, j, m)
	end
	if ahora() >= (j.temple or 0) then
		j.temple = ahora() + (j.fase == 3 and CFG.TEMPLE_3 or j.fase == 2 and CFG.TEMPLE_2 or CFG.TEMPLE_CADA) + CFG.TEMPLE_MS
		temple(inst, j, m)
	end
	if j.fase >= 2 and ahora() >= (j.haz or 0) then
		j.haz = ahora() + (dos and CFG.HAZ_2J or j.fase == 3 and CFG.HAZ_3 or CFG.HAZ_CADA)
		haz(inst, j, m)
	end
	if j.fase == 3 and not dos and ahora() >= (j.pasivo or 0) then
		j.pasivo = ahora() + CFG.CALOR_PASIVO
		for _, p in ipairs(enArena(inst, "urd")) do sumarCalor(inst, j, p, 1) end
	end
	-- cada golpe al tanque suma 1 de Calor (se cuenta por segundos de cuerpo a cuerpo)
	local t = m:getTarget()
	if t and t:isPlayer() and t:getPosition():getDistance(m:getPosition()) <= 1 and ahora() >= (j.golpeCalor or 0) then
		j.golpeCalor = ahora() + 2000
		sumarCalor(inst, j, t, 1)
	end
	procesarMarcas(inst)
end
local function urdMuere(inst)
	local j = inst.datos.jefes.urd
	j.estado = "DERROTA"
	inst.datos.marcas, inst.datos.cola = {}, {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.urd = true
	barrera(inst, "camara", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Maese Urd", LOOK.urd, "...la ceniza no era de nadie... eso nos dijeron... ¿de quién iba a ser?...", 4500)
	Cine.escena(vivos, { { en = 4000, franjas = true }, { en = 4200, hacer = function() Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500) end }, { en = 8000, franjas = false } })
	botinJefe(inst, "Maese Urd", { 220, 400 }, { { ACEITE, 2, 100 }, { LENTE, 1, 60 } }, BotinDados.cuantas(inst.tamano))
	for _, p in ipairs(vivos) do
		pista(p, "hoja_manual_3", HOJA3)
		pista(p, "fragmento_lente_madre", FRAGMENTO)
	end
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then salida:setActionId(CFG.AID_SALIDA) end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("fundicion", inst) end
	inst:avisar(("Maese Urd ha caído (%d min, %d caídas). El portal de salida está en la cámara: la Fundición se cierra en 1 minuto.")
		:format(math.floor((ahora() - inst.inicio) / 60000), inst.muertes), true)
	inst:objetivos()
end

-- ── Daño, muerte y secciones ──────────────────────────────────────────────────────────────────────────────────────
local INICIO = {
	hurgon = function(inst, j)
		barrera(inst, "puerta", true)
		j.fuelle, j.latigo, j.yunqueRoto = ahora() + 5000, ahora() + 9000, j.yunqueRoto or {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Fuelle", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("La puerta de hierro se cierra. Cuando ruja el fuelle, ponte detrás de un yunque.")
	end,
	vitra = function(inst, j)
		barrera(inst, "reja", true)
		j.burbuja, j.burbujas = ahora() + 4000, {}
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Burbuja", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja se cierra. Las burbujas van hacia el que está más lejos: rompedlas por el camino.")
	end,
	urd = function(inst, j)
		barrera(inst, "camara", true)
		j.fase, j.calor, j.colada, j.temple = 1, {}, ahora() + 6000, ahora() + 12000
		pilares(inst)
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Colada", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La entrada de la cámara se cierra. El que aguanta el calor se rompe: enfríate en las pilas.")
	end,
}
local MUERTE = { hurgon = hurgonMuere, vitra = vitraMuere, urd = urdMuere }

local jefeDanio = CreatureEvent("FundicionJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				if j.estado == "ESPERA" and (clave ~= "hurgon" or inst.hecho.s1) and (clave ~= "vitra" or inst.hecho.s2) and (clave ~= "urd" or inst.hecho.s3) then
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

local jefeMuerte = CreatureEvent("FundicionJefeMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then return true end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			local ok, err = pcall(MUERTE[clave], inst, j)
			if not ok then logger.error("[Fundicion] muerte de {}: {}", clave, tostring(err)) end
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
		inst:avisar("El patio está despejado: la puerta de hierro de la Sala de la Carga se abre. Se oye un fuelle.")
		inst:objetivos()
	end
	if h.hurgon and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "reja", false)
		inst:avisar("La vidriería está despejada: la reja de la Sala de los Soplos se abre.")
		inst:objetivos()
	end
	if h.vitra and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "camara", false)
		inst:encender(PL().luces.s4)
		inst:avisar("El rellano está despejado: la Cámara del Sol Roto, al oeste, está abierta. El suelo quema.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.galeria and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La Galería de los Cautivos es vuestra: el cofre y el preso, al fondo.")
		inst:objetivos()
	end
end
local function vigilarEspera(inst)
	local req = { hurgon = "s1", vitra = "s2", urd = "s3" }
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
	if not inst.hecho.hurgon then tickHurgon(inst) end
	if inst.hecho.s2 and not inst.hecho.vitra then tickVitra(inst) end
	if inst.hecho.s3 and not inst.hecho.urd then tickUrd(inst) end
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if inst.hecho.hurgon and not inst.datos.galeria then inst:pos(PL().P.palanca):sendMagicEffect(CONST_ME_MAGIC_BLUE) end
	end
end
local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.cola = {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		inst:pack(k, pl.packs[k])
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ hurgon = "Hurgon", vitra = "Vitra", urd = "Maese Urd" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("FundicionJefeDanio")
			m:registerEvent("FundicionJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, fase = 1, yunqueRoto = {}, burbujas = {}, calor = {} }
		end
	end
	for _, b in ipairs({ "puerta", "pesador", "reja", "capilla", "camara" }) do
		barrera(inst, b, true)
	end
	ponerItem(inst, pl.P.palanca, CFG.PALANCA, CFG.AID_PALANCA)
	ponerItem(inst, pl.P.cofre, CFG.COFRE, CFG.AID_COFRE)
	for _, par in ipairs(pl.pilas) do
		for _, r in ipairs(par) do
			local t = Tile(inst:pos(r))
			for _, it in ipairs(t and t:getItems() or {}) do
				if it:getId() >= 1926 and it:getId() <= 1929 then it:setActionId(CFG.AID_PILA); it:setAttribute(ITEM_ATTRIBUTE_NAME, "pila de agua fria") end
			end
		end
	end
	if inst.datos.jefes.hurgon then ponerYunques(inst, inst.datos.jefes.hurgon) end
	pilares(inst)
end
local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Toma el patio y el almacén", h.s1 }, { "Derrota a Hurgón", h.hurgon },
		{ "Despeja la vidriería", h.s2 }, { "Derrota a Vitra", h.vitra },
		{ "Baja al Sol Roto y despeja el rellano", h.s3 }, { "Derrota a Maese Urd", h.urd },
	}
	if inst.datos.galeria then l[#l + 1] = { "Opcional: la Galería de los Cautivos", h.opcional } end
	return l
end

-- ── Ficha, entrada, eventos ───────────────────────────────────────────────────────────────────────────────────────
local function sitio(clave)
	local p = CicatrizPlano and CicatrizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 46, 50 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Lo que se funde aquí no se olvida. Tres jefes, ~28 min. Si caes, vuelves a la última hoguera.",
	radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Ciclope de Carga de la Fundicion", { lookType = 280 } }, { "Guardia Colmillo de la Fundicion", { lookType = 59 } },
		{ "Arana de Cristal de la Fundicion", { lookType = 263 } }, { "Gusano de Fulgurita de la Fundicion", { lookType = 527 } }, { "Golem de Vidrio de la Fundicion", { lookType = 301 } },
	},
	jefe = { "Maese Urd", { lookType = LOOK.urd }, "El temple · la Lente Madre · las pilas de agua" },
	encuentros = { "Hurgón (la Sala de la Carga)", "Vitra (la Sala de los Soplos)", "Maese Urd (la Cámara del Sol Roto)" },
	botin = {},
	entrar = function(grupo) Fundicion.entrar(grupo) end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 } end
end
Fundicion.FICHA = FICHA

function Fundicion.disponible()
	return Fundicion.activa == true
end
function Fundicion.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("fundicion") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Fundición del Sol Roto. Escribe !salir para volver; el portal de la Cantera te devuelve a la última hoguera.")
	end
	Dungeon.entrar("fundicion", grupo)
end
function Fundicion.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "fundicion" and Dungeon.salir(player)
end

local arranque = GlobalEvent("FundicionArranque")
function arranque.onStartup()
	local portal = sitio("portal_fundicion")
	local tile = portal and Tile(portal)
	if not (tile and tile:getGround()) or not PL() then
		return true -- mapa de la Cicatriz sin publicar: la dungeon no existe todavía
	end
	local f = io.open(Instancias.RUTA .. "fundicion.otbm", "rb")
	if not f then
		logger.warn("[Fundicion] el mapa de la Cicatriz está publicado pero falta {}fundicion.otbm (maps/staging/instancias): la dungeon no se abre", Instancias.RUTA)
		return true
	end
	f:close()
	FICHA.portal = portal
	if not tile:getItemById(CFG.ITEM_PORTAL) then
		local it = Game.createItem(CFG.ITEM_PORTAL, 1, portal)
		if it then it:setActionId(CFG.AID_PORTAL) end
	end
	Dungeon.definir("fundicion", {
		plantilla = "fundicion.otbm", filas = { 20, 22 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 1, salida = sitio("salida_fundicion"), duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, pesador = PL().P.hoguera2, capilla = PL().P.hoguera3 }, hoguera = "entrada",
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do if i == inst then porJefe[id] = nil end end
		end,
	})
	Fundicion.activa = true
	-- !salir vive en cripta.lua y pregunta a Fortaleza: la Fundición se engancha a esa pregunta (como el Bastión)
	if Fortaleza and Fortaleza.salir and not Fortaleza._conFundicion then
		local antes = Fortaleza.salir
		Fortaleza.salir = function(p) return antes(p) or Fundicion.salir(p) end
		Fortaleza._conFundicion = true
	end
	return true
end
arranque:register()

local portalEv = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and Fundicion.activa and not Dungeon.volver(player, "fundicion") then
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
	if not inst or inst.tipo ~= "fundicion" or not inst.miembros[player:getGuid()] then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	local pos = item:getPosition()
	if aid == CFG.AID_CAUTIVO then
		local j = inst.datos.jefes.hurgon
		if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate al cautivo."); return true end
		local c
		for _, cc in ipairs(j and j.cautivos or {}) do
			local r = cc.vivo and pl.cinta[cc.paso]
			if r and inst:pos(r) == pos then c = cc end
		end
		if not c then return true end
		Lanzamiento.iniciar(player, nil, 0, "Soltando al cautivo", 2000, function(p)
			if not c.vivo then return end
			c.vivo = false
			local r = pl.cinta[c.paso]
			if r then local it = itemEn(inst, r, CFG.CAUTIVO); if it then it:remove() end end
			inst:avisar(p:getName() .. " suelta a un cautivo de la cinta. Agradecido: el grupo recupera fuerzas.")
			for _, v in ipairs(inst:vivos()) do v:addHealth(pct(v, 15)); v:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN) end
		end, { danio = true })
	elseif aid == CFG.AID_PILA then
		local j = inst.datos.jefes.urd
		if player:getPosition():getDistance(pos) > 1 then aviso(player, "Acércate a la pila."); return true end
		local clave = ("pila%d,%d"):format(pos.x, pos.y)
		if (inst.datos.usado[clave] or 0) > ahora() then aviso(player, "La pila está vacía: se llena en unos segundos."); return true end
		if (inst.tamano or 4) <= 2 and pos.x > inst:pos(9, 0, 9).x then aviso(player, "Esta pila está seca."); return true end
		Lanzamiento.iniciar(player, nil, 0, "Enfriándote", 1000, function(p)
			inst.datos.usado[clave] = ahora() + CFG.PILA_VACIA
			if j and j.calor then
				local g = p:getGuid()
				j.calor[g] = j.fase == 3 and math.floor((j.calor[g] or 0) / 2) or 0
				p:sendTextMessage(MESSAGE_STATUS, ("Calor: %d"):format(j.calor[g]))
			end
			pos:sendMagicEffect(CONST_ME_LOSEENERGY)
		end)
	elseif aid == CFG.AID_PALANCA then
		if not inst.hecho.hurgon then aviso(player, "La palanca no se mueve mientras el capataz vigila."); return true end
		if item:getId() == CFG.PALANCA then
			item:transform(CFG.PALANCA_ON)
			local t = Tile(inst:pos(pl.P.puertaGaleria))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then puerta:transform(CFG.PUERTA_ABIERTA) end
			inst.datos.galeria = true
			inst:avisar("Con el llavero de Hurgón la palanca cede: al este del pesador se abre la Galería de los Cautivos.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los guardias de la galería no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte de la galería.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(120, 220), inst, "Galería de los Cautivos")
			if math.random(100) <= 25 then entregar(player, LENTE, 1, inst, "Galería de los Cautivos") end
			player:setStorageValue(CFG.ST_TOBIAS, 1)
			player:popupFYI(Cine.limpio("Junto al cofre, encadenado a un pico, está Tobías, el hermano de Orsa. Lo tenían cavando para el horno.\n\n"
				.. "Al soltarlo te da una nota: «El horno bebe cuando el fundidor aguanta el calor, no cuando se pega a él.»\n\nTobías vuelve a Hollín Alto, a El Martillo Tibio."))
			pos:sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_CAUTIVO, CFG.AID_PILA, CFG.AID_PALANCA, CFG.AID_COFRE }) do
	usar:aid(aid)
end
usar:register()

-- !fundicion ...: SOLO PRUEBAS (MODO_PRUEBAS, o PRUEBA_JUEGO que pone la sonda del Canary aislado, y los «Qa …»).
--   !fundicion limpiar P1|…|Op · jefe hurgon|vitra|urd N · ir NOMBRE · estado
local prueba = TalkAction("!fundicion")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "fundicion" then
		aviso(player, "Primero entra a la Fundición.")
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
		aviso(player, ("fundicion copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !fundicion limpiar P1 | jefe urd 40 | ir urd | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
