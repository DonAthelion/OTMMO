-- La Fortaleza de los Bandidos v2: dungeon INSTANCIADA del área 1-10 (nivel 8-12, de 2 a 4). Diseño: vault
-- OT-MMO/dungeons/piloto-fortaleza.md y fortaleza-v2.md. Plantilla: server/world/instancias/fortaleza.otbm, hecha por
-- tools/map-editor/scripts/construir_fortaleza_v2.mts, que también escribe los puntos en fortaleza/plano.lua
-- (FortalezaPlano: coordenadas de la plantilla). La administración común (huecos, grupo, packs enlazados, barreras,
-- luces, hogueras, reaparecer, cierre, rescate, bono diario) está en dungeon.lua; aquí solo lo propio.
-- Se entra por la sala de entrada (sala_dungeon.lua: ventana del grupo, «Listo» y cuenta atrás) o por el buscador.
--
-- Recorrido (3 secciones, D2):
--   1. z7 · la Senda del Barranco (P1 en el Recodo del Carro) → puente → Explanada (P2) → el portón se abre →
--      J1 Sargento Garra en el Patio de Armas: «¡Andanada!» (círculo de 3 × 3 bajo cada jugador, 2 s) y, al 50 %,
--      «¡A la puerta!» (2 veteranos entran por el portón). Al morir: se destapa la trampilla, hoguera del patio,
--      se encienden las antorchas del sótano. Botín menor personal (oro y cuero).
--   2. z8 · la Galería de las Jaulas (P3, P4: perros y carceleros con «Cadena») → [palanca → Almacén del Contable,
--      opcional, con cofre y el prisionero] → la barricada del pasillo se abre → agujero sin vuelta → z9 · J2 el
--      Domador en el Foso: «Silbido» (¡INTERRUMPE!; si termina, salen 2 perros de las jaulas y corren al sanador).
--      Al morir: escala al túnel, hoguera de la Bodega, antorchas de la torre. Botín: 1 pieza a dados y oro.
--   3. z8 → z7 · el túnel (Bodega: barril de vigor) sube al Cuerpo de Guardia (P5); su puerta al patio se abre desde
--      dentro (atajo); escalera al adarve z6 (P6) → pasarela → el Salón de Varg se abre al limpiar P5 y P6 →
--      J3 Varg el Tuerto: «Hacha giratoria» (5 × 5) y, al 50 %, la jauría entra por las dos perreras laterales.
--      Al morir: portal de salida, botín a dados (botin_dados.lua) y el bono diario de experiencia.
-- Morir dentro NO te saca (decisión del usuario, 23-oct): reapareces en la última hoguera encendida, debilitado.

Fortaleza = {}

local CFG = {
	PORTAL = Position(1178, 1400, 7), -- explanada delante del portón de la fortaleza (Bosque del Tuerto)
	SALIDA = Position(1176, 1400, 7), -- al lado del portal (no encima: pisarlo abriría otra vez la entrada)
	AID_PORTAL = 45101, AID_SALIDA = 45102, AID_PUERTA = 45103, AID_PALANCA = 45104, AID_COFRE = 45105,
	AID_PRISIONERO = 45106, AID_BARRIL = 45107, AID_ESCALA = 45108,
	ITEM_PORTAL = 1949, PALANCA = 2772, PALANCA_ON = 2773, PUERTA_TORRE_ABIERTA = 6255, PUERTA_ALMACEN_ABIERTA = 6257,
	ESCALA = 1948, COFRE = 2472, BARRIL = 2523,
	ESTACAS = 27315, -- barricada de estacas (el portón de troncos); el resto, tablones (Dungeon.BARRERA)
	RADIO_GRUPO = 5, MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	ANDANADA_CADA = 12000, ANDANADA_MS = 2000, ANDANADA_PCT = { 15, 22 },
	SILBIDO_CADA = 15000, SILBIDO_MS = 3000,
	HACHA_CADA = 13000, HACHA_MS = 2500, HACHA_PCT = { 30, 40 },
	CADENA_CADA = 12000, CADENA_MS = 1500, CADENA_RANGO = 6,
	REINICIO_MS = 3000, -- arena sin nadie vivo durante 3 s = el jefe vuelve a su sitio
	BONO_STORAGE = 47110,
}
local NOMBRE = "La Fortaleza de los Bandidos"
local VARG_LOOK, GARRA_LOOK, DOMADOR_LOOK = 129, 131, 129

local function PL()
	return FortalezaPlano -- fortaleza/plano.lua (generado); los archivos se cargan en cualquier orden
end

local function ahora()
	return systemTime()
end

local aviso = function(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(t))
end

local porJefe = {} -- [id de criatura] = inst

-- Bono diario (decisión del usuario: una vez al día por personaje). Calibrado con progresion-1-100.md: las dungeons
-- dan el 15 % de la experiencia del tramo; a 3 h de juego al día, la parte diaria de dungeons es 0,15 × 3 h × la
-- experiencia por hora del tramo. El bono pone la mitad (la otra mitad sale de los monstruos de 2-3 vueltas):
-- 0,225 × experiencia por hora → nivel 8-9: ≈ 1 050 (tramo 1-10, 4 650/h); nivel 10-12: ≈ 3 350 (tramo 10-20,
-- 14 900/h); 13-15: la mitad; desde 16 la fortaleza ya no enseña nada: 0.
local function bonoXp(nivel)
	local porHora = nivel < 10 and 4650 or 14900
	local factor = nivel <= 12 and 1 or (nivel <= 15 and 0.5 or 0)
	return math.floor(0.225 * porHora * factor / 50 + 0.5) * 50
end
Fortaleza.bonoXp = bonoXp

-- Botín ------------------------------------------------------------------------------------------------------
-- [vocación] = { { objeto, nombre } } (tipo de armadura de cada clase: equipo/equipo.lua). J3 reparte 2-3 a dados;
-- J2 suelta 1 a dados; J1 solo oro y cuero (D29b: J1 y J2 menor).
local BOTIN = {
	[4] = { { 3316, "hacha de bandido" }, { 3409, "escudo de acero" }, { 3359, "armadura de latón" }, { 3351, "yelmo de acero" }, { 3372, "grebas de latón" } },
	[2] = { { 3070, "vara de luz de luna" }, { 7991, "túnica de mago" }, { 7992, "sombrero de mago" }, { 3401, "calzas élficas" } },
	[1] = { { 3075, "varita de aliento de dragón" }, { 7991, "túnica de mago" }, { 7992, "sombrero de mago" }, { 3401, "calzas élficas" } },
	[3] = { { 7438, "arco élfico" }, { 3571, "capa de explorador" }, { 3575, "capucha de guardabosques" }, { 8095, "pantalones de explorador" } },
}
BOTIN[11] = BOTIN[1] -- Brujo: viste tela y usa varita, como el Hechicero
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 3556, "botas de bandido" }, { 3009, "collar del Tuerto" }, { 3063, "anillo del Tuerto" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Fortaleza de los Bandidos", { pieza[1] } })
	end
end
local ORO, CUERO, HIERRO = 3031, 5878, 3110

local function entregar(player, id, cantidad, inst, jefe)
	local item = player:addItem(id, cantidad, false)
	if not item then
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, %d, %d)")
		:format(player:getGuid(), inst.id, db.escapeString(jefe), id, cantidad, os.time()))
	return item
end

-- Cobran los vivos dentro de la copia (los caídos en ese momento no: están en la hoguera).
local function botinJefe(inst, jefe, oro, cuero, piezas)
	local vivos = inst:vivos()
	for _, p in ipairs(vivos) do
		entregar(p, ORO, math.random(oro[1], oro[2]), inst, jefe)
		if cuero then
			entregar(p, CUERO, math.random(cuero[1], cuero[2]), inst, jefe)
		end
		p:save()
		aviso(p, ("Tu botín de %s: monedas de oro%s.%s"):format(jefe, cuero and " y cuero" or "", piezas > 0 and " El equipo se reparte a dados." or ""))
	end
	if piezas > 0 and #vivos > 0 then
		BotinDados.repartir({ jefe = jefe, inst = inst.id, origen = "Botín de " .. jefe, jugadores = vivos, pool = BOTIN, piezas = piezas })
	end
end

function Fortaleza.recompensar(inst)
	botinJefe(inst, "Varg el Tuerto", { 60, 140 }, { 1, 3 }, BotinDados.cuantas(inst.tamano))
end

-- Utilidades de la copia -------------------------------------------------------------------------------------
local function barrera(inst, nombre, si)
	local item = nombre == "porton" and CFG.ESTACAS or nil
	local empuje = ({ porton = { 1, 0 }, salon = { 1, 0 }, trampilla = { 0, -1 }, foso = { 0, 1 } })[nombre]
	inst:barrera(nombre, PL().barreras[nombre], si, empuje, item)
end

local function marcar(inst, casillas, ms, golpe)
	local id = Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = ms, jugadores = inst:vivos(), casillas = casillas })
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
				p:sendMagicEffect(CONST_ME_GROUNDSHAKER)
			end
			for _, j in ipairs(inst:vivos()) do
				local q = j:getPosition()
				if tocadas[q.x .. "," .. q.y .. "," .. q.z] then
					m.golpe(j)
				end
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.datos.marcas = quedan
end

local function cuadro(c, r)
	local l = {}
	for dy = -r, r do
		for dx = -r, r do
			local p = Position(c.x + dx, c.y + dy, c.z)
			local t = Tile(p)
			if t and t:getGround() then
				l[#l + 1] = p
			end
		end
	end
	return l
end

local function quitar(inst, ids)
	for _, c in ipairs(inst:vivosDe(ids)) do
		c:remove()
	end
end

-- Jefe genérico: ESPERA (quieto hasta el primer golpe, D16) → COMBATE → reinicio si la arena se queda sin vivos.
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

-- La arena vacía de vivos durante REINICIO_MS reinicia el encuentro. Devuelve true si se reinició.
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

local function objetivo(inst, preferir) -- preferir = "sanador" | "tanque" (Combate.rol: por rama o rol, no por vocación)
	local vivos = inst:vivos()
	for _, p in ipairs(vivos) do
		if preferir and Combate.rol(p) == preferir then
			return p
		end
	end
	table.sort(vivos, function(a, b)
		return a:getHealth() / a:getMaxHealth() < b:getHealth() / b:getMaxHealth()
	end)
	return vivos[1]
end

local function perroA(inst, r, presa, lista)
	local perro = inst:crear("Perro de Guerra", r)
	if not perro then
		return
	end
	lista[#lista + 1] = perro:getId()
	perro:getPosition():sendMagicEffect(CONST_ME_POFF)
	if presa then
		-- recién creado aún no «ve» a nadie: el objetivo se le impone durante 4 s desde el reloj (cazas)
		Amenaza.sumar(perro, presa, 500)
		inst.datos.cazas[#inst.datos.cazas + 1] = { id = perro:getId(), presa = presa:getId(), hasta = ahora() + 4000 }
	end
end

-- E2: los perros corren a su presa (el sanador) sin desviarse hasta llegar o hasta que pasen 4 s.
local function tickCazas(inst)
	local quedan = {}
	for _, c in ipairs(inst.datos.cazas) do
		local perro, presa = Creature(c.id), Player(c.presa)
		if perro and presa and ahora() < c.hasta and not inst:caido(presa) then
			local t = perro:getTarget()
			if not t or t:getId() ~= presa:getId() then
				Amenaza.sumar(perro, presa, 500)
				perro:selectTarget(presa)
			end
			quedan[#quedan + 1] = c
		end
	end
	inst.datos.cazas = quedan
end

-- J1 · Sargento Garra --------------------------------------------------------------------------------------
local function tickGarra(inst)
	local j, garra = jefe(inst, "garra")
	if not garra or j.estado == "ESPERA" then
		if garra and not j.presentado and #inst:en(PL().arenas.garra) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Sargento Garra", GARRA_LOOK, "¡Arqueros al adarve! Que no quede ni uno en pie.", 3500)
		end
		return
	end
	if vigilarArena(inst, "garra", function(jj)
		quitar(inst, jj.adds)
		jj.adds, jj.puerta = {}, false
		barrera(inst, "porton", false)
		inst:avisar("Garra se repliega al centro del patio. El portón vuelve a abrirse.", true)
	end) then
		return
	end
	if not j.puerta and garra:getHealth() <= garra:getMaxHealth() / 2 then
		j.puerta = true
		garra:say("\161A la puerta!", TALKTYPE_MONSTER_YELL)
		for _, r in ipairs(PL().adds.garraPorton) do
			local m = inst:crear("Bandido Veterano", r)
			if m then
				j.adds[#j.adds + 1] = m:getId()
				m:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
				local presa = objetivo(inst)
				if presa then
					Amenaza.sumar(m, presa, 50)
					m:selectTarget(presa)
				end
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Dos veteranos entran por el portón", ms = 3000, jugadores = inst:vivos() })
	end
	if ahora() >= (j.proxima or 0) then
		j.proxima = ahora() + CFG.ANDANADA_CADA
		local en = inst:en(PL().arenas.garra)
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "SEPARENSE", habilidad = "¡Andanada!", ms = CFG.ANDANADA_MS, jugadores = inst:vivos() })
		garra:say("\161Andanada!", TALKTYPE_MONSTER_YELL)
		local gid = garra:getId()
		for _, p in ipairs(en) do
			marcar(inst, cuadro(p:getPosition(), 1), CFG.ANDANADA_MS, function(v)
				local g = Creature(gid)
				Combate.golpe(g or v, v, CFG.ANDANADA_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_HITAREA, {})
			end)
		end
	end
	procesarMarcas(inst)
end

local function garraMuere(inst)
	local j = inst.datos.jefes.garra
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.adds)
	inst.hecho.garra = true
	barrera(inst, "porton", false)
	barrera(inst, "trampilla", false)
	inst:hoguera("patio")
	inst:encender(PL().luces.s2)
	Cine.dialogo(inst:vivos(), "Sargento Garra", GARRA_LOOK, "El Domador... los hará pedazos... abajo...", 3000)
	inst:avisar("Garra ha caído. Alguien quita los tablones de la trampilla: el sótano está abierto.")
	botinJefe(inst, "Sargento Garra", { 20, 45 }, { 1, 2 }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- J2 · el Domador ------------------------------------------------------------------------------------------
local function tickDomador(inst)
	local j, dom = jefe(inst, "domador")
	if not dom or j.estado == "ESPERA" then
		if dom and not j.presentado and #inst:en(PL().arenas.domador) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "El Domador", DOMADOR_LOOK, "¿Oyen eso? Mis niños tienen hambre.", 3500)
		end
		return
	end
	if vigilarArena(inst, "domador", function(jj)
		quitar(inst, jj.perros)
		jj.perros, jj.jaulas, jj.silbido = {}, nil, nil
		if dom then
			Combate.quitarInterrumpible(dom)
		end
		inst:avisar("El Domador vuelve a encerrar a sus perros.", true)
	end) then
		return
	end
	if not j.jaulas then
		j.jaulas = {}
		for i, r in ipairs(PL().adds.jaulasFoso) do
			j.jaulas[i] = r
		end
	end
	if j.silbido then
		if ahora() >= j.silbido.fin then
			Combate.quitarInterrumpible(dom)
			Avisos.cancelar(j.silbido.aviso)
			j.silbido = nil
			j.proximo = ahora() + CFG.SILBIDO_CADA
			-- E2: los perros corren en línea desde su jaula al sanador (Druida), o al más herido
			local presa = objetivo(inst, "sanador")
			local sueltos = 0
			for _ = 1, 2 do
				local r = table.remove(j.jaulas, 1)
				if r then
					perroA(inst, r, presa, j.perros)
					sueltos = sueltos + 1
				end
			end
			dom:say("\161A por el curandero!", TALKTYPE_MONSTER_YELL)
			if sueltos > 0 then
				Avisos.secundario({ encuentro = inst:encuentro(), texto = "Dos perros salen de las jaulas hacia " .. (presa and presa:getName() or "el grupo"), ms = 3000, jugadores = inst:vivos() })
			end
		end
		return
	end
	if ahora() < (j.proximo or 0) or #j.jaulas == 0 then
		return
	end
	local id = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Silbido del Domador", ms = CFG.SILBIDO_MS, jugadores = inst:vivos() })
	j.silbido = { fin = ahora() + CFG.SILBIDO_MS, aviso = id }
	dom:say("*silba*", TALKTYPE_MONSTER_SAY)
	Combate.registrarInterrumpible(dom, function(fuente)
		if not j.silbido then
			return false
		end
		Avisos.cancelar(j.silbido.aviso)
		j.silbido = nil
		j.proximo = ahora() + CFG.SILBIDO_CADA
		dom:getPosition():sendMagicEffect(CONST_ME_STUN)
		inst:avisar(("%s interrumpió el silbido del Domador."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

local function domadorMuere(inst)
	local j = inst.datos.jefes.domador
	j.estado = "DERROTA"
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.perros)
	inst.hecho.domador = true
	-- La arena 8770 tiene forceuse: intercepta el clic de la escalera en clientes antiguos.
	local tileEscala = Tile(inst:pos(PL().P.escalaFoso))
	local sueloEscala = tileEscala and tileEscala:getGround()
	if sueloEscala and sueloEscala:getId() == 8770 then sueloEscala:transform(7756) end
	local escala = Game.createItem(CFG.ESCALA, 1, inst:pos(PL().P.escalaFoso))
	if escala then
		escala:setActionId(CFG.AID_ESCALA)
		inst:pos(PL().P.escalaFoso):sendMagicEffect(CONST_ME_MAGIC_GREEN)
	end
	inst:hoguera("bodega")
	inst:encender(PL().luces.s3)
	Cine.dialogo(inst:vivos(), "El Domador", DOMADOR_LOOK, "Varg... no los dejará... salir...", 3000)
	inst:avisar("El Domador ha caído. Una escala de mano cuelga en el borde este del foso: lleva al túnel de la torre.")
	botinJefe(inst, "El Domador", { 30, 60 }, nil, 1)
	inst:objetivos()
end

-- J3 · Varg el Tuerto --------------------------------------------------------------------------------------
local function tickVarg(inst)
	local j, varg = jefe(inst, "varg")
	if not varg or j.estado == "ESPERA" then
		if varg and not j.presentado and #inst:en(PL().arenas.varg) > 0 then
			j.presentado = true
			Cine.dialogo(inst:vivos(), "Varg el Tuerto", VARG_LOOK, "¿Vienen a pagar el peaje? Lo cobro en sangre.", 3500)
		end
		return
	end
	if vigilarArena(inst, "varg", function(jj)
		quitar(inst, jj.jauria)
		jj.jauria, jj.llamada = {}, false
		barrera(inst, "salon", false)
		barrera(inst, "perreraN", true)
		barrera(inst, "perreraS", true)
		inst:avisar("Varg se ríe de ustedes y vuelve a su trono.", true)
	end) then
		return
	end
	if not j.llamada and varg:getHealth() <= varg:getMaxHealth() / 2 then
		j.llamada = true
		Cine.dialogo(inst:vivos(), "Varg el Tuerto", VARG_LOOK, "¡A mí, perros! ¡Destrócenlos!", 3000)
		barrera(inst, "perreraN", false)
		barrera(inst, "perreraS", false)
		local por = (inst.tamano or 4) >= 4 and 2 or 1
		for _, lado in ipairs({ "jauriaN", "jauriaS" }) do
			for i = 1, por do
				perroA(inst, PL().adds[lado][i], objetivo(inst), j.jauria)
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "La jauría entra por las perreras", ms = 3000, jugadores = inst:vivos() })
	end
	if ahora() >= (j.proxima or 0) then
		j.proxima = ahora() + CFG.HACHA_CADA
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Hacha Giratoria", ms = CFG.HACHA_MS, jugadores = inst:vivos() })
		varg:say("\161Gira, hacha!", TALKTYPE_MONSTER_YELL)
		local c, casillas = varg:getPosition(), {}
		for _, p in ipairs(cuadro(c, 2)) do
			if p.x ~= c.x or p.y ~= c.y then
				casillas[#casillas + 1] = p
			end
		end
		local vid = varg:getId()
		marcar(inst, casillas, CFG.HACHA_MS, function(v)
			local g = Creature(vid)
			Combate.golpe(g or v, v, CFG.HACHA_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD, {})
		end)
	end
	procesarMarcas(inst)
end

local function vargMuere(inst)
	local j = inst.datos.jefes.varg
	j.estado = "DERROTA"
	inst.datos.marcas = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	quitar(inst, j.jauria)
	inst.hecho.varg = true
	barrera(inst, "salon", false)
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Varg el Tuerto", VARG_LOOK, "El bosque... ya no... es mío...", 3000)
	Cine.escena(vivos, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	Fortaleza.recompensar(inst)
	for _, p in ipairs(inst:dentro()) do -- el bono es por completarla: también para quien está caído en la hoguera
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("fortaleza", inst) end
	local min = math.floor((ahora() - inst.inicio) / 60000)
	inst:avisar(("Varg el Tuerto ha caído (%d min, %d caídas). El portal de salida está abierto: la fortaleza se cierra en 1 minuto."):format(min, inst.muertes), true)
	inst:objetivos()
end

-- Daño y muerte de los jefes: el primer golpe empieza el encuentro (y cierra la arena) -----------------------
local INICIO = {
	garra = function(inst, j)
		barrera(inst, "porton", true)
		j.proxima = ahora() + 5000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "¡Andanada!", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("El portón se cierra detrás de ustedes.")
	end,
	domador = function(inst, j)
		j.proximo = ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Silbido del Domador", ms = 6000, jugadores = inst:vivos() })
	end,
	varg = function(inst, j)
		barrera(inst, "salon", true)
		j.proxima = ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Hacha Giratoria", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("La puerta del salón se cierra detrás de ustedes.")
	end,
}
local MUERTE = { garra = garraMuere, domador = domadorMuere, varg = vargMuere }

local jefeDanio = CreatureEvent("FortalezaJefeDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() and j.estado == "ESPERA" then
				j.estado = "COMBATE"
				INICIO[clave](inst, j)
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("FortalezaJefeMuerte")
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
				logger.error("[Fortaleza] muerte de {}: {}", clave, tostring(err))
			end
		end
	end
	return true
end
jefeMuerte:register()

-- Carcelero: «Cadena» (presenta lo que hará el Domador con sus perros): cada 12 s, con aviso de 1,5 s, atrae a su
-- objetivo 2 casillas hacia él.
local function tickCarceleros(inst)
	for _, d in ipairs(inst.datos.carceleros) do
		local c = Creature(d.id)
		local t = c and c:getTarget()
		if t and t:isPlayer() and not inst:caido(t) then
			if d.tirar and ahora() >= d.tirar.fin then
				local p, q = t:getPosition(), c:getPosition()
				local paso = function(a, b)
					return a == b and 0 or (b > a and 1 or -1)
				end
				local destino = p
				for _ = 1, 2 do
					local n = Position(destino.x + paso(destino.x, q.x), destino.y + paso(destino.y, q.y), destino.z)
					local tile = Tile(n)
					if n.x == q.x and n.y == q.y or not tile or tile:hasFlag(TILESTATE_BLOCKSOLID) or tile:getTopCreature() then
						break
					end
					destino = n
				end
				Avisos.cancelar(d.tirar.aviso)
				d.tirar = nil
				if destino ~= p then
					t:teleportTo(destino, true)
					destino:sendMagicEffect(CONST_ME_GROUNDSHAKER)
					aviso(t, "La cadena del carcelero te arrastra.")
				end
			elseif not d.tirar and ahora() >= (d.proxima or 0) and t:getPosition():getDistance(c:getPosition()) <= CFG.CADENA_RANGO then
				d.proxima = ahora() + CFG.CADENA_CADA
				c:say("*hace girar la cadena*", TALKTYPE_MONSTER_SAY)
				d.tirar = { fin = ahora() + CFG.CADENA_MS, aviso = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", habilidad = "Cadena del Carcelero", ms = CFG.CADENA_MS, jugadores = { t } }) }
			end
		end
	end
end

-- Secciones: barreras que se abren al limpiar (D27) -----------------------------------------------------------
local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "porton", false)
		inst:avisar("La explanada está despejada: el portón del patio se abre.")
		inst:objetivos()
	end
	if h.garra and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "foso", false)
		inst:avisar("La galería está despejada: la barricada del pasillo cae. Al fondo, el foso.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.almacenAbierto and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("El almacén del Contable es suyo: el cofre ya se puede abrir.")
		inst:objetivos()
	end
	if h.domador and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "salon", false)
		inst:encender(PL().luces.salon)
		inst:avisar("La torre es suya: la puerta del salón de Varg se abre.")
		inst:objetivos()
	end
end

-- D16: el jefe espera QUIETO en su sitio hasta el primer golpe; si es él quien elige objetivo (alguien entró en su
-- radio de aviso), el encuentro empieza igual (se cierra la arena) en vez de pegar con la puerta abierta.
local function vigilarEspera(inst)
	for clave, j in pairs(inst.datos.jefes) do
		local c = j.estado == "ESPERA" and Creature(j.id)
		if c then
			Dungeon.vigilarEspera(c, inst:pos(PL().P[clave]), function()
				j.estado = "COMBATE"
				INICIO[clave](inst, j)
			end)
		end
	end
end

local function tick(inst)
	revisar(inst)
	vigilarEspera(inst)
	tickCarceleros(inst)
	tickCazas(inst)
	if inst.hecho.s1 and not inst.hecho.garra then
		tickGarra(inst)
	end
	if inst.hecho.s2 and not inst.hecho.domador then
		tickDomador(inst)
	end
	if inst.hecho.s3 and not inst.hecho.varg then
		tickVarg(inst)
	end
	-- lo que se puede usar brilla (D20): palanca y agujero del foso
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if not inst.datos.almacenAbierto then
			inst:pos(PL().P.palanca):sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
		if inst.hecho.s2 and not inst.hecho.domador then
			inst:pos(PL().P.agujero):sendMagicEffect(CONST_ME_MAGIC_RED)
		end
	end
end

local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.carceleros, inst.datos.usado, inst.datos.cazas = {}, {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		local ids = inst:pack(k, pl.packs[k])
		for _, id in ipairs(ids) do
			local c = Creature(id)
			if c and c:getName() == "Carcelero" then
				inst.datos.carceleros[#inst.datos.carceleros + 1] = { id = id }
			end
		end
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ garra = "Sargento Garra", domador = "Domador de Perros", varg = "Varg el Tuerto" }) do
		local m = inst:crear(nombre, pl.P[clave], true) -- radio corto también: quieto hasta que entras en la arena (D16)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("FortalezaJefeDanio")
			m:registerEvent("FortalezaJefeMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", adds = {}, perros = {}, jauria = {} }
		end
	end
	for _, b in ipairs({ "porton", "trampilla", "foso", "salon", "perreraN", "perreraS" }) do
		barrera(inst, b, true)
	end
	-- actionid y objetos usables (D40: la plantilla no los trae)
	local function conAid(r, id, aid, crear)
		local p = inst:pos(r)
		local t = Tile(p)
		local it = t and t:getItemById(id)
		if not it and crear then
			it = Game.createItem(id, 1, p)
		end
		if it then
			it:setActionId(aid)
		else
			logger.error("[Fortaleza] falta el objeto {} en {}", id, p:toString())
		end
		return it
	end
	conAid(pl.P.puertaTorre, 6254, CFG.AID_PUERTA)
	conAid(pl.P.palanca, CFG.PALANCA, CFG.AID_PALANCA, true)
	conAid(pl.P.cofreOpcional, CFG.COFRE, CFG.AID_COFRE, true)
	conAid(pl.P.barrilBodega, CFG.BARRIL, CFG.AID_BARRIL, true)
	local t = Tile(inst:pos(pl.P.prisionero))
	for _, it in ipairs(t and t:getItems() or {}) do
		if not it:getType():isGroundTile() then
			it:setActionId(CFG.AID_PRISIONERO)
		end
	end
end

local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Abre el portón: bandidos del barranco", h.s1 },
		{ "Derrota al sargento Garra", h.garra },
		{ "Limpia la Galería de las Jaulas", h.s2 },
		{ "Derrota al Domador en el foso", h.domador },
		{ "Toma la torre y el adarve", h.s3 },
		{ "Derrota a Varg el Tuerto", h.varg },
	}
	if inst.datos.almacenAbierto then
		l[#l + 1] = { "Opcional: el almacén del Contable", h.opcional }
	end
	return l
end

-- Ficha para la ventana de entrada (sala_dungeon.lua) y el buscador ------------------------------------------
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 8, 12 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Varg el Tuerto cobra peaje en el paso del bosque. Tres secciones, tres jefes, 17-21 min. Si caes, vuelves a la última hoguera.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Bandido Veterano", { lookType = 129, lookHead = 114, lookBody = 40, lookLegs = 114, lookFeet = 95, lookAddons = 1 } },
		{ "Arquero Bandido", { lookType = 129, lookHead = 60, lookBody = 114, lookLegs = 114, lookFeet = 116, lookAddons = 1 } },
		{ "Carcelero", { lookType = 129, lookHead = 95, lookBody = 116, lookLegs = 95, lookFeet = 114, lookAddons = 2 } },
		{ "Perro de Guerra", { lookType = 3 } },
	},
	jefe = { "Varg el Tuerto", { lookType = VARG_LOOK, lookHead = 114, lookBody = 94, lookLegs = 114, lookFeet = 114, lookAddons = 3 }, "Hacha giratoria · la jauría entra por las perreras" },
	encuentros = { "Sargento Garra (Patio de Armas)", "El Domador (el Foso)", "Varg el Tuerto (su Salón)" },
	botin = {},
	entrar = function(grupo)
		Fortaleza.entrar(grupo)
	end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do
		FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 }
	end
end
Fortaleza.FICHA = FICHA -- el buscador de grupo (buscador.lua) entra con FICHA.entrar

function Fortaleza.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("fortaleza") end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Fortaleza de los Bandidos. Escribe !salir para volver; el portal te devuelve a la última hoguera.")
	end
	Dungeon.entrar("fortaleza", grupo)
end

-- !salir (cripta.lua) pregunta aquí antes de decir que no estás en ningún dungeon.
function Fortaleza.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "fortaleza" and Dungeon.salir(player)
end

-- Eventos ------------------------------------------------------------------------------------------------
local arranque = GlobalEvent("FortalezaArranque")
function arranque.onStartup()
	local tile = Tile(CFG.PORTAL)
	if tile and not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	local salida = Tile(CFG.SALIDA)
	Dungeon.definir("fortaleza", {
		plantilla = "fortaleza.otbm", filas = { 0, 2 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 2, salida = salida and salida:getGround() and CFG.SALIDA or nil,
		duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, patio = PL().P.hoguera2, bodega = PL().P.hoguera3 }, hoguera = "entrada",
		-- plano sin niebla (dungeon.lua, opcode 123): orden de las marcas, jefes (tachados con inst.hecho) y salida
		ordenHogueras = { "entrada", "patio", "bodega" }, salidaRel = PL().P.salida, ordenJefes = { "garra", "domador", "varg" },
		jefes = { garra = { x = PL().P.garra.x, y = PL().P.garra.y, z = PL().P.garra.z, nombre = "Sargento Garra" },
			domador = { x = PL().P.domador.x, y = PL().P.domador.y, z = PL().P.domador.z, nombre = "El Domador" },
			varg = { x = PL().P.varg.x, y = PL().P.varg.y, z = PL().P.varg.z, nombre = "Varg el Tuerto" } },
		bono = { storage = CFG.BONO_STORAGE, xp = bonoXp },
		titulo = NOMBRE, subtitulo = "Mazmorra · de 2 a 4 aventureros",
		poblar = poblar, tick = tick, objetivos = objetivos,
		alCerrar = function(inst)
			for id, i in pairs(porJefe) do
				if i == inst then
					porJefe[id] = nil
				end
			end
		end,
	})
	return true
end
arranque:register()

local portal = MoveEvent()
local function entrarPortal(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player and not Dungeon.volver(player, "fortaleza") then
		Sala.pedir(player, FICHA)
	end
	return true
end
portal.onStepIn = entrarPortal
portal:type("stepin")
portal:aid(CFG.AID_PORTAL)
PortalesUso = PortalesUso or {} -- viaje.lua: el portal no se atraviesa, se usa (clic) y llama a esto
PortalesUso[CFG.AID_PORTAL] = entrarPortal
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

local function instUsa(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst and inst.tipo == "fortaleza" and inst.miembros[player:getGuid()] and inst
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local inst = instUsa(player)
	if not inst then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	if aid == CFG.AID_PUERTA then -- atajo D28: solo se abre desde dentro de la torre
		local x = inst:rel(player:getPosition())
		if item:getId() ~= 6254 then
			return true
		end
		if x > pl.P.puertaTorre.x then
			item:transform(CFG.PUERTA_TORRE_ABIERTA)
			inst:avisar(player:getName() .. " quita la tranca: la puerta de la torre da al patio (atajo).", true)
		else
			aviso(player, "Está atrancada desde dentro.")
		end
	elseif aid == CFG.AID_PALANCA then
		if item:getId() == CFG.PALANCA then
			item:transform(CFG.PALANCA_ON)
			local t = Tile(inst:pos(pl.P.puertaAlmacen))
			local puerta = t and t:getItemById(6256)
			if puerta then
				puerta:transform(CFG.PUERTA_ALMACEN_ABIERTA)
			end
			inst.datos.almacenAbierto = true
			inst:avisar("Algo cruje en la pared sur: la puerta del almacén del Contable se abre.")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "El Contable y sus matones no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte del cofre.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(40, 80), inst, "Cofre del Contable")
			entregar(player, CUERO, math.random(2, 4), inst, "Cofre del Contable")
			local raro = math.random(100) <= 25
			if raro then
				entregar(player, HIERRO, 1, inst, "Cofre del Contable")
			end
			aviso(player, "El cofre del Contable: monedas de oro y cuero" .. (raro and ", y un trozo de hierro." or "."))
			item:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	elseif aid == CFG.AID_PRISIONERO then
		if not inst.datos.usado["nota" .. player:getGuid()] then
			inst.datos.usado["nota" .. player:getGuid()] = true
			player:popupFYI(Cine.limpio("Una nota arrugada entre los dedos del prisionero:\n\n«Las cajas del faro no van a Vigilia. El Contable las " ..
				"apunta y los del Hollín pagan en plata. Si alguien lee esto: el Tuerto no manda solo. Hay alguien que le compra todo.»"))
		end
	elseif aid == CFG.AID_BARRIL then
		if inst.datos.usado["barril" .. player:getGuid()] then
			aviso(player, "Ya bebiste de este barril.")
		else
			inst.datos.usado["barril" .. player:getGuid()] = true
			local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
			c:setParameter(CONDITION_PARAM_SUBID, 47102)
			c:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
			c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 110)
			c:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
			player:addCondition(c)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			aviso(player, "Hidromiel de los bandidos: +10 % de vida máxima durante 10 minutos.")
		end
	elseif aid == CFG.AID_ESCALA then
		local destino = inst:pos(pl.P.llegadaTunel)
		player:teleportTo(destino)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
	end
	return true
end
for _, aid in ipairs({ CFG.AID_PUERTA, CFG.AID_PALANCA, CFG.AID_COFRE, CFG.AID_PRISIONERO, CFG.AID_BARRIL, CFG.AID_ESCALA }) do
	usar:aid(aid)
end
usar:register()

-- !fortaleza ...: SOLO PRUEBAS (Prueba Uno/Dos y los «Qa …» del Canary aislado), quitar antes de abrir.
--   !fortaleza limpiar P1|…|Op   mata ese pack      !fortaleza jefe garra|domador|varg N   deja al jefe en N %
--   !fortaleza ir NOMBRE         a un punto del plano (p. ej. garra, P5, hoguera2)    !fortaleza estado
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local prueba = TalkAction("!fortaleza")
function prueba.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] and not player:getName():find("^Qa ") then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst then
		aviso(player, "Primero entra a la fortaleza por el portal.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	if que == "limpiar" and inst.packs[a] then
		quitar(inst, inst.packs[a])
	elseif que == "jefe" and inst.datos.jefes[a] and tonumber(b) then
		local c = Creature(inst.datos.jefes[a].id)
		if c then
			c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth())
		end
	elseif que == "ir" and PL().P[a] then
		player:teleportTo(inst:pos(PL().P[a]))
	elseif que == "estado" then
		local partes = {}
		for k, v in pairs(inst.hecho) do
			partes[#partes + 1] = k .. "=" .. tostring(v)
		end
		for k in pairs(inst.packs) do
			partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k])
		end
		table.sort(partes)
		aviso(player, ("copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !fortaleza limpiar P1 | jefe varg 40 | ir garra | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
