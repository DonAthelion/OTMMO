-- La Cripta del Rey Hueco v2: dungeon INSTANCIADA (nivel 22-26 desde el 24-oct, de 2 a 4). Diseño: vault
-- OT-MMO/dungeons/cripta-v2.md (reglas D1-D40) y el encuentro del Rey de fase2/BOSS_REY_HUECO.md, que se conserva tal
-- cual. Plantilla: server/world/instancias/cripta.otbm, hecha por tools/map-editor/scripts/construir_cripta_v2.mts, que
-- también escribe los puntos en cripta/plano.lua (CriptaPlano). La administración común está en dungeon.lua y los
-- trozos de encuentro en dungeon_kit.lua; aquí solo lo propio. Se entra por el portal del malecón de Vigilia
-- (sala_dungeon.lua) o el buscador. Los enemigos, en cripta/monstruos.lua.
--
-- Recorrido (3 secciones, D2):
--   1. z8 · La Galería de los Juramentos: P1 (esqueletos) → P2 en la capilla (esqueletos y un espectro) → [la palanca
--      de la capilla abre el Relicario: opcional, con cofre y la inscripción del juramento] → la sala de la guardia se
--      abre → J1 Capitán Osario: «Barrido» (cono de 3 filas delante, 1,5 s; presenta el Golpe del Monarca) y, al 66 % y
--      al 33 %, «¡Formen filas!» (esqueletos que se levantan de los sarcófagos: cambiar de objetivo, presenta el
--      Llamado de los Muertos). Al morir: el suelo de la cripta rota cede, hoguera de la guardia, luces del osario.
--   2. z9 · El Osario: P3 (necrófagos y un espectro) → P4 (esqueletos y un guardia con «Embestida», que presenta la
--      carga) → el puente del canal se abre → J2 Campeón Caído en su fosa (15 × 9): «Carga» en línea (2 s) y, al 50 %,
--      «Juramento roto»: cada carga deja un rastro de ceniza que quema 6 s. Al morir: la escalinata del rey, hoguera,
--      luces de la cámara, 1 pieza a dados.
--   3. z10 · La Cámara del Juramento: P5 (guardias y una doliente con el «Lamento», que hay que INTERRUMPIR: presenta
--      la Maldición) → P6 (guardia y espectros) → el sello se abre → J3 Rey Hueco (las tres fases de siempre: Golpe y
--      Mazazo; Grito con columnas, siervos y Maldición; Furia con Marca y Estallido). Al morir: portal de salida,
--      botín a dados (bloqueo de 24 h; la montura rara sale del reparto: Monturas.JEFES), pista del faro (medallón),
--      bono diario.
-- Caer dentro: abatido (abatido.lua); el wipe y las resurrecciones por combate cuentan también al Rey (inst.datos.rey).
-- Heroica (heroicas/heroicas.lua): la copia sale marcada desde Heroica.entrar; sin el bloqueo diario de este archivo.
-- Instalada el 27-oct desde server/staging-dungeons-v2/ (vault OT-MMO/dungeons/cripta-v2.md §5): sustituye a las 4
-- copias fijas del piso 8 del mapa principal (x 1100-1171, y 900-1039), que quita quitar_copias_cripta.mts.

Cripta = {}

local CFG = {
	PORTAL = Position(1556, 1432, 7), -- en el malecón del puerto de Vigilia
	AID_PORTAL = 45001, AID_SALIDA = 45002, AID_PALANCA = 45003, AID_PUERTA = 45004, AID_COFRE = 45005, AID_INSCRIPCION = 45006, AID_PILA = 45007,
	ITEM_PORTAL = 1949, ITEM_SELLO = 25798, -- «energy barrier»: el sello del rey (lugar mágico, D27)
	PALANCA = 2772, PALANCA_ON = 2773, PUERTA = 6256, PUERTA_ABIERTA = 6257, COFRE = 2472, COLUMNA = 2152, PILA = 2523,
	RADIO_GRUPO = 5, MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	BLOQUEO = 24 * 3600, -- un botín del Rey Hueco por personaje cada 24 h (segundos)
	BARRIDO_CADA = 9000, BARRIDO_MS = 1500, BARRIDO_PCT = { 25, 35 },
	CARGA_CADA = 12000, CARGA_MS = 2000, CARGA_LARGO = 6, CARGA_PCT = { 25, 35 }, RASTRO_MS = 6000, RASTRO_PCT = { 4, 6 },
	EMBESTIDA = { cada = 12000, ms = 1500, largo = 3, pct = { 12, 18 }, frase = "*baja la lanza*" },
	LAMENTO = { nombre = "Lamento de la Doliente", cada = 14000, ms = 2500, pct = 25, frase = "*empieza a llorar*", grito = "...que no lo olviden..." },
	REINICIO_MS = 3000,
	BONO_STORAGE = 47112, SUB_PILA = 47121,
	ANTIGUAS = { x0 = 1100, y0 = 900, x1 = 1171, y1 = 1039, z = 8 }, -- copias viejas del mapa principal
}
local NOMBRE = "La Cripta del Rey Hueco"
local REY_LOOK, CAPITAN_LOOK, CAMPEON_LOOK = 300, 298, 306

local function PL()
	return CriptaPlano -- cripta/plano.lua (generado); los archivos se cargan en cualquier orden
end

local function ahora()
	return systemTime()
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end

local porJefe = {} -- [id de criatura] = inst

-- Bono diario: como la Fortaleza y Gorruk (0,225 × experiencia por hora del tramo 10-20): ≈ 3 350 hasta nivel 26 (la
-- dungeon es 22-26 desde el 24-oct); la mitad de 27 a 29; desde 30 nada.
local function bonoXp(nivel)
	local factor = nivel <= 26 and 1 or (nivel <= 29 and 0.5 or 0)
	return math.floor(0.225 * 14900 * factor / 50 + 0.5) * 50
end
Cripta.bonoXp = bonoXp

-- Botín --------------------------------------------------------------------------------------------------------------
local BOTIN = {
	material = { id = 3115, min = 2, max = 5 }, -- «bone»: material de fabricación (fase 4)
	-- equipo para los dados (Etapa B: nivel 20 para las cinco clases; el Brujo viste tela y usa varita como el Hechicero)
	equipo = {
		[4] = { { 5741, "yelmo de calavera" }, { 3381, "armadura de la corona" }, { 3382, "grebas de la corona" }, { 3441, "escudo de hueso" }, { 3324, "bastón de calavera" } },
		[1] = { { 8093, "varita del eco" }, { 22757, "sudario del osario" }, { 8037, "manto de la corte caída" }, { 32618, "calzas del juramento" } },
		[2] = { { 8083, "vara del viento norte" }, { 22757, "sudario del osario" }, { 8037, "manto de la corte caída" }, { 32618, "calzas del juramento" } },
		[3] = { { 7378, "lanza real" }, { 51260, "máscara de calavera" }, { 17846, "arnés del osario" }, { 10387, "pantalones de la guardia hueca" } },
	},
}
BOTIN.equipo[11] = BOTIN.equipo[1]
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 19374, "zapatillas del osario" }, { 3018, "amuleto del Rey Hueco" }, { 18935, "sello del Rey Hueco" } }) do
		table.insert(BOTIN.equipo[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN.equipo) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "La Cripta del Rey Hueco", { pieza[1] } })
	end
end
local ORO, HIERRO = 3031, 3110

local function bloqueado(guid)
	local q = db.storeQuery(("SELECT 1 FROM `otmmo_recompensas` WHERE `player_id` = %d AND `jefe` = 'Rey Hueco' AND `fecha` > %d LIMIT 1")
		:format(guid, os.time() - CFG.BLOQUEO))
	if q then
		Result.free(q)
		return true
	end
	return false
end

local function entregar(p, id, n, inst, jefe)
	return DungeonKit.entregar(p, id, n, inst, jefe)
end

-- Los vivos dentro de la copia sin el bloqueo del día (el bloqueo se mira ANTES de entregar nada).
local function conBotin(inst)
	local l = {}
	for _, p in ipairs(inst:vivos()) do
		if not inst.heroica and bloqueado(p:getGuid()) then -- la heroica tiene su propio bloqueo (heroicas/heroicas.lua)
			aviso(p, "Hoy ya recibiste el botín del Rey Hueco: esta vez no hay botín de jefe para ti.")
		else
			l[#l + 1] = p
		end
	end
	return l
end

-- J1 y J2: oro y huesos para cada uno (J2, además, 1 pieza a dados). Con el bloqueo del día, nada.
local function botinMenor(inst, jefe, oro, piezas)
	local l = conBotin(inst)
	for _, p in ipairs(l) do
		entregar(p, ORO, math.random(oro[1], oro[2]), inst, jefe)
		entregar(p, BOTIN.material.id, math.random(1, 3), inst, jefe)
		p:save()
		aviso(p, ("Tu botín de %s: monedas de oro y huesos.%s"):format(jefe, piezas > 0 and " El equipo se reparte a dados." or ""))
	end
	if piezas > 0 and #l > 0 then
		BotinDados.repartir({ jefe = jefe, inst = inst.id, origen = "Botín de " .. jefe, jugadores = l, pool = BOTIN.equipo, piezas = piezas })
	end
end

-- Rey Hueco: huesos para cada uno, el equipo a dados (2-3; la montura rara sale del reparto: Monturas.JEFES, solo con
-- botín del día) y la pista del faro (progreso de misión: también para quien le pegó y está caído, haya botín o no).
function Cripta.recompensar(inst)
	local l = conBotin(inst)
	for _, p in ipairs(l) do
		entregar(p, BOTIN.material.id, math.random(BOTIN.material.min, BOTIN.material.max), inst, "Rey Hueco")
		p:save()
		aviso(p, "Tu botín del Rey Hueco: huesos para fabricar. El equipo se reparte a dados.")
	end
	local pista = {}
	for _, nombre in pairs(inst.datos.participantes) do
		pista[nombre] = true
	end
	for _, p in ipairs(inst:dentro()) do
		pista[p:getName()] = true
	end
	for nombre in pairs(pista) do
		local p = Player(nombre)
		if p and Pistas then -- pista del faro (pistas_faro.lua): una vez por personaje
			Pistas.dar(p, "medallon")
		end
	end
	if #l > 0 then
		BotinDados.repartir({ jefe = "Rey Hueco", inst = inst.id, origen = "Botín del Rey Hueco", jugadores = l, pool = BOTIN.equipo, piezas = BotinDados.cuantas(inst.tamano) })
	end
end

-- Utilidades ---------------------------------------------------------------------------------------------------------
local EMPUJE = { guardia = { 1, 0 }, osario = { 0, -1 }, canal = { -1, 0 }, escalinata = { 0, -1 }, sello = { 1, 0 } }
local function barrera(inst, nombre, si)
	inst:barrera(nombre, PL().barreras[nombre], si, EMPUJE[nombre], nombre == "sello" and CFG.ITEM_SELLO or nil)
end

local function jefeMuerto(inst, clave)
	if Dungeon.jefeMuerto then -- plano sin niebla (dungeon.lua): tacha la marca del jefe
		pcall(Dungeon.jefeMuerto, inst, clave)
	end
end

local DELTA = { [DIRECTION_NORTH] = { 0, -1 }, [DIRECTION_EAST] = { 1, 0 }, [DIRECTION_SOUTH] = { 0, 1 }, [DIRECTION_WEST] = { -1, 0 } }
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() ~= nil and not t:hasFlag(TILESTATE_BLOCKSOLID)
end

-- Cono de 3 filas delante de la criatura (1, 3 y 5 casillas de ancho).
local function cono(criatura)
	local o, d = criatura:getPosition(), DELTA[criatura:getDirection()] or DELTA[DIRECTION_SOUTH]
	local lista = {}
	for dist = 1, 3 do
		for lado = -(dist - 1), dist - 1 do
			local p = Position(o.x + d[1] * dist + d[2] * lado, o.y + d[2] * dist + d[1] * lado, o.z)
			if pisable(p) then
				lista[#lista + 1] = p
			end
		end
	end
	return lista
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

-- J1 · Capitán Osario -----------------------------------------------------------------------------------------------
local function tickCapitan(inst)
	local K = DungeonKit
	local j, cap = K.jefe(inst, "capitan")
	if not cap or j.estado ~= "COMBATE" then
		K.presentar(inst, "capitan", "Capitán Osario", CAPITAN_LOOK, "¡Formen filas! La guardia no termina mientras dure la luz.")
		return
	end
	if K.vigilarArena(inst, "capitan", CFG.REINICIO_MS, function(_, jj)
		jj.filas = 0
		barrera(inst, "guardia", false)
		inst:avisar("El Capitán Osario vuelve a su puesto. La sala de la guardia se abre.", true)
	end) then
		return
	end
	local pct = cap:getHealth() * 100 / cap:getMaxHealth()
	local tocan = pct <= 33 and 2 or (pct <= 66 and 1 or 0)
	if tocan > (j.filas or 0) then
		j.filas = tocan
		cap:say("\161Formen filas!", TALKTYPE_MONSTER_YELL)
		local sarc = PL().adds.filas
		local por = (inst.tamano or 4) >= 3 and 2 or 1
		for i = 1, por do
			local r = sarc[((tocan - 1) * 2 + i - 1) % #sarc + 1]
			K.add(inst, "Esqueleto Errante", r, j.adds)
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "La guardia se levanta de los sarcófagos: ¡cambia de objetivo!", ms = 3000, jugadores = inst:vivos() })
	end
	if ahora() >= (j.proximo or 0) and cap:getTarget() then
		j.proximo = ahora() + CFG.BARRIDO_CADA
		local t = cap:getTarget()
		local o, q = cap:getPosition(), t:getPosition()
		local dx, dy = q.x - o.x, q.y - o.y
		cap:setDirection(math.abs(dx) >= math.abs(dy) and (dx >= 0 and DIRECTION_EAST or DIRECTION_WEST) or (dy >= 0 and DIRECTION_SOUTH or DIRECTION_NORTH))
		local cid = cap:getId()
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Barrido del Capitán", ms = CFG.BARRIDO_MS, jugadores = inst:vivos() })
		K.marcar(inst, cono(cap), CFG.BARRIDO_MS, function(v)
			Combate.golpe(Creature(cid) or v, v, CFG.BARRIDO_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_HITAREA, {})
		end, CONST_ME_HITAREA)
	end
	K.procesarMarcas(inst)
end

local function capitanMuere(inst)
	local j = inst.datos.jefes.capitan
	j.estado = "DERROTA"
	DungeonKit.limpiarMarcas(inst)
	Avisos.limpiarEncuentro(inst:encuentro())
	DungeonKit.quitar(inst, j.adds)
	inst.hecho.capitan = true
	barrera(inst, "guardia", false)
	barrera(inst, "osario", false)
	inst:hoguera("guardia")
	inst:encender(PL().luces.s2)
	jefeMuerto(inst, "capitan")
	Cine.dialogo(inst:vivos(), "Rey Hueco", REY_LOOK, "Huesos que montan guardia… sin recordar para quién.", 4000)
	inst:avisar("El Capitán Osario ha caído. En la cripta rota, el suelo cede hacia el osario: no hay vuelta atrás por ahí.")
	botinMenor(inst, "Capitan Osario", { 40, 90 }, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- J2 · Campeón Caído -------------------------------------------------------------------------------------------------
local function tickCampeon(inst)
	local K = DungeonKit
	local j, cam = K.jefe(inst, "campeon")
	-- el rastro de ceniza quema mientras dure (también si el Campeón ya cayó)
	local quedan = {}
	for _, r in ipairs(j and j.rastros or {}) do
		if ahora() < r.fin then
			quedan[#quedan + 1] = r
			if ahora() >= (r.golpe or 0) then
				r.golpe = ahora() + 1000
				for _, v in ipairs(inst:vivos()) do
					local q = v:getPosition()
					if r.casillas[q.x .. "," .. q.y .. "," .. q.z] then
						Combate.golpe(cam or v, v, CFG.RASTRO_PCT, COMBAT_FIREDAMAGE, CONST_ME_HITBYFIRE, {})
					end
				end
			end
		else
			Avisos.cancelar(r.id)
		end
	end
	if j then
		j.rastros = quedan
	end
	if not cam or j.estado ~= "COMBATE" then
		K.presentar(inst, "campeon", "Campeón Caído", CAMPEON_LOOK, "Juré proteger su sueño. Lo cumpliré hasta el final.")
		return
	end
	if K.vigilarArena(inst, "campeon", CFG.REINICIO_MS, function(_, jj)
		jj.furia = false
		for _, r in ipairs(jj.rastros or {}) do
			Avisos.cancelar(r.id)
		end
		jj.rastros = {}
		barrera(inst, "canal", false)
		inst:avisar("El Campeón Caído vuelve al fondo de su fosa.", true)
	end) then
		return
	end
	if not j.furia and cam:getHealth() <= cam:getMaxHealth() / 2 then
		j.furia = true
		cam:say("\161El juramento est\225 roto!", TALKTYPE_MONSTER_YELL)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Juramento roto: cada carga deja un rastro de ceniza que quema", ms = 3500, jugadores = inst:vivos() })
	end
	local objetivo = cam:getTarget()
	if objetivo and ahora() >= (j.proximo or 0) then
		j.proximo = ahora() + CFG.CARGA_CADA
		local casillas = K.linea(cam:getPosition(), objetivo:getPosition(), CFG.CARGA_LARGO)
		if #casillas > 0 then
			cam:say("\161Aparten!", TALKTYPE_MONSTER_YELL)
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Carga del Campeón", ms = CFG.CARGA_MS, jugadores = inst:vivos() })
			local cid, furia = cam:getId(), j.furia
			K.marcar(inst, casillas, CFG.CARGA_MS, function(v)
				Combate.golpe(Creature(cid) or v, v, CFG.CARGA_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, {})
			end)
			local fin = casillas[#casillas]
			addEvent(function()
				local c = Creature(cid)
				local t = Tile(fin)
				if c and t and not t:getTopCreature() then
					c:teleportTo(fin, true) -- termina la carga al final de la línea
				end
				if furia and c then
					local set = {}
					for _, p in ipairs(casillas) do
						set[p.x .. "," .. p.y .. "," .. p.z] = true
					end
					j.rastros = j.rastros or {}
					j.rastros[#j.rastros + 1] = { casillas = set, fin = ahora() + CFG.RASTRO_MS, golpe = ahora() + 500,
						id = Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = CFG.RASTRO_MS, jugadores = inst:vivos(), casillas = casillas }) }
				end
			end, CFG.CARGA_MS)
		end
	end
	K.procesarMarcas(inst)
end

local function campeonMuere(inst)
	local j = inst.datos.jefes.campeon
	j.estado = "DERROTA"
	DungeonKit.limpiarMarcas(inst)
	for _, r in ipairs(j.rastros or {}) do
		Avisos.cancelar(r.id)
	end
	j.rastros = {}
	Avisos.limpiarEncuentro(inst:encuentro())
	inst.hecho.campeon = true
	barrera(inst, "canal", false)
	barrera(inst, "escalinata", false)
	inst:hoguera("escalinata")
	inst:encender(PL().luces.s3)
	jefeMuerto(inst, "campeon")
	Cine.dialogo(inst:vivos(), "Rey Hueco", REY_LOOK, "El campeón cae… como cayeron todos. Vengan. Alguien tiene que sostenerla…", 4000)
	inst:avisar("El Campeón Caído ha caído. Al norte de la fosa, la escalinata del rey baja a la Cámara del Juramento.")
	botinMenor(inst, "Campeon Caido", { 60, 110 }, 1)
	inst:objetivos()
end

-- J3 · El Rey Hueco: máquina de estados (la de fase2, sin cambios de mecánica) ---------------------------------------
-- rs = inst.datos.rey: estado, turno, proximo, ronda, siervos, cast, barra, presentado, finTransicion
local REY = {
	TRANSICION = 3000,
	FASE_2 = 70, FASE_3 = 35, -- % de vida
	ESPACIO = 5000, ESPACIO_MIN = 2500, FURIA = 400,
	MARCA_BASE = 6, MARCA_TOPE = 14,
}

local function enTrono(inst)
	return inst:en(PL().arenas.rey)
end

local function casillasTrono(inst)
	return DungeonKit.rect(inst, PL().arenas.rey)
end

local function siervosVivos(inst, rs)
	local vivos = inst:vivosDe(rs.siervos)
	rs.siervos = {}
	for _, s in ipairs(vivos) do
		rs.siervos[#rs.siervos + 1] = s:getId()
	end
	return vivos
end

-- marca de daño plano (como la cripta de siempre): golpe = { tipo, min, max, efecto, despues }
local function marcarPlano(inst, rs, origenId, casillas, ms, golpe)
	local zona = Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = ms, casillas = casillas, jugadores = inst:vivos() })
	rs.marcas[#rs.marcas + 1] = { origen = origenId, casillas = casillas, en = ahora() + ms, golpe = golpe, zona = zona }
end

local function golpearPlano(marca)
	Avisos.cancelar(marca.zona)
	local origen = Creature(marca.origen)
	for _, p in ipairs(marca.casillas) do
		p:sendMagicEffect(marca.golpe.efecto)
		local tile = Tile(p)
		for _, c in ipairs(tile and tile:getCreatures() or {}) do
			if c:isPlayer() then
				doTargetCombatHealth(origen or 0, c, marca.golpe.tipo, -marca.golpe.min, -marca.golpe.max, CONST_ME_NONE)
			end
		end
	end
end

local function procesarPlano(inst, rs)
	local quedan = {}
	for _, m in ipairs(rs.marcas) do
		if ahora() >= m.en then
			golpearPlano(m)
		else
			quedan[#quedan + 1] = m
		end
	end
	rs.marcas = quedan
end

local function limpiarPlano(rs)
	for _, m in ipairs(rs.marcas) do
		Avisos.cancelar(m.zona)
	end
	rs.marcas = {}
end

local HAB = {}

HAB.golpe = { -- Golpe del Monarca: cono delante del rey; se evita apartándose del frente
	nombre = "Golpe del Monarca", icono = "golpe", canaliza = 1500,
	inicio = function(inst, rs, rey, j, c)
		marcarPlano(inst, rs, rey:getId(), cono(rey), 1500, { tipo = COMBAT_PHYSICALDAMAGE, min = 70, max = 140, efecto = CONST_ME_HITAREA })
	end,
	fin = function() end,
}

HAB.mazazo = { -- Mazazo del Monarca: al objetivo; ¡DEFIÉNDETE! (Muro de Escudos lo reduce)
	nombre = "Mazazo del Monarca", tipo = "DEFIENDETE", icono = "mazazo", canaliza = 3000,
	inicio = function(inst, rs, rey, j, c)
		local t = rey:getTarget()
		local obj = nil
		for _, p in ipairs(j) do
			if t and p:getId() == t:getId() then obj = p end
		end
		for _, p in ipairs(j) do
			if not obj and Combate.rol(p) == "tanque" then obj = p end
		end
		obj = obj or j[1]
		c.objetivo = obj:getId()
		c.avisos = {
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = { obj } }),
			Avisos.secundario({ encuentro = inst:encuentro(), texto = c.h.nombre .. " sobre " .. obj:getName(), ms = c.h.canaliza, jugadores = menos(j, obj) }),
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "DEFIENDETE", ms = c.h.canaliza, sigue = obj, radio = 1, jugadores = j }),
		}
	end,
	fin = function(inst, rs, rey, j, c)
		local obj = Player(c.objetivo)
		if obj and inst.copia:contiene(obj:getPosition()) and not inst:caido(obj) then
			local usada = Combate.golpe(rey, obj, { 45, 55 }, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, { "muro" })
			aviso(obj, usada and (usada .. " absorbe parte del Mazazo.") or "El Mazazo te golpea de lleno: no te defendiste.")
		end
	end,
}

HAB.grito = { -- Grito Sepulcral: desde el trono; ¡ESCÓNDETE! tras una columna
	nombre = "Grito Sepulcral", tipo = "ESCONDETE", icono = "grito", canaliza = 4000,
	inicio = function(inst, rs, rey, j, c)
		c.origen = inst:pos(PL().P.rey)
		rey:teleportTo(c.origen, true) -- grita desde el trono: el origen no se mueve durante la canalización
		rey:say("\161Silencio! \161Que no se apague!", TALKTYPE_MONSTER_YELL)
		local peligro, seguras = {}, {}
		for _, p in ipairs(casillasTrono(inst)) do
			if LineaVision.expuesto(c.origen, p) then peligro[#peligro + 1] = p else seguras[#seguras + 1] = p end
		end
		c.avisos = {
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "ESCONDETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = j }),
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "PELIGRO", ms = c.h.canaliza, casillas = peligro, jugadores = j }),
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEGURO", ms = c.h.canaliza, casillas = seguras, jugadores = j }),
		}
	end,
	fin = function(inst, rs, rey, j, c)
		c.origen:sendMagicEffect(CONST_ME_MORTAREA)
		for _, p in ipairs(enTrono(inst)) do
			if LineaVision.expuesto(c.origen, p:getPosition()) then
				Combate.golpe(rey, p, { 30, 40 }, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, {})
				aviso(p, "El Grito Sepulcral te alcanzó: no estabas a cubierto.")
			else
				p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			end
		end
	end,
}

HAB.llamado = { -- Llamado de los Muertos: dos siervos; mientras vivan, el rey recibe la mitad de daño
	nombre = "Llamado de los Muertos", icono = "llamado", canaliza = 2000,
	inicio = function(inst, rs, rey, j, c)
		rey:say("\161Lev\225ntense! \161La guardia no termina!", TALKTYPE_MONSTER_YELL)
		c.avisos = { Avisos.secundario({ encuentro = inst:encuentro(), texto = "Llamado de los Muertos: ¡cambia de objetivo a los siervos!", ms = c.h.canaliza, jugadores = j }) }
	end,
	fin = function(inst, rs, rey, j, c)
		rs.ronda = rs.ronda + 1
		local puntos = PL().adds.siervos
		for i = 1, 2 do
			local punto = puntos[((rs.ronda * 2 + i) % #puntos) + 1]
			local s = inst:crear("Siervo Hueco", punto)
			if s then
				rs.siervos[#rs.siervos + 1] = s:getId()
			end
		end
		inst:avisar("El Rey Hueco invoca siervos: mientras vivan, recibe la mitad de daño.")
	end,
}

HAB.maldicion = { -- Maldición del Sepulcro: ¡INTERRUMPE! (Golpe Aturdidor); si no, daña a todos
	nombre = "Maldición del Sepulcro", tipo = "INTERRUMPE", icono = "maldicion", canaliza = 3000,
	inicio = function(inst, rs, rey, j, c)
		local cortan, otros = {}, {}
		for _, p in ipairs(j) do
			local rol = Combate.rol(p)
			if rol == "tanque" or rol == "danio" then cortan[#cortan + 1] = p else otros[#otros + 1] = p end
		end
		if #cortan == 0 then cortan, otros = j, {} end
		c.avisos = {
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = cortan }),
			Avisos.secundario({ encuentro = inst:encuentro(), texto = c.h.nombre .. ": prepara curación", ms = c.h.canaliza, jugadores = otros }),
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", ms = c.h.canaliza, casillas = casillasTrono(inst), jugadores = j }),
		}
		Combate.registrarInterrumpible(rey, function(fuente)
			c.interrumpida = fuente and fuente:getName() or "alguien"
			rs.cast.hasta = ahora() -- se resuelve en el próximo tick
			return true
		end)
	end,
	fin = function(inst, rs, rey, j, c)
		Combate.quitarInterrumpible(rey)
		if c.interrumpida then
			inst:avisar(c.interrumpida .. " interrumpe la Maldición del Sepulcro.")
			return
		end
		for _, p in ipairs(enTrono(inst)) do
			Combate.golpe(rey, p, { 20, 25 }, COMBAT_DEATHDAMAGE, CONST_ME_SMALLCLOUDS, {})
		end
		inst:avisar("Nadie interrumpió la Maldición del Sepulcro: los alcanza a todos.")
	end,
}

HAB.marca = { -- Marca de la Muerte: ¡ALÉJATE DE TUS COMPAÑEROS! Explota en 3x3 alrededor del marcado
	nombre = "Marca de la Muerte", tipo = "SEPARENSE", icono = "marca", canaliza = 5000,
	inicio = function(inst, rs, rey, j, c)
		local candidatos = {}
		for _, p in ipairs(j) do
			if Combate.rol(p) ~= "tanque" then candidatos[#candidatos + 1] = p end
		end
		if #candidatos == 0 then candidatos = j end
		local obj = candidatos[math.random(#candidatos)]
		c.objetivo = obj:getId()
		c.avisos = {
			Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "SEPARENSE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = { obj } }),
			Avisos.secundario({ encuentro = inst:encuentro(), texto = c.h.nombre .. " sobre " .. obj:getName() .. ": ¡aléjate de él!", ms = c.h.canaliza, jugadores = menos(j, obj) }),
			Avisos.zona({ encuentro = inst:encuentro(), tipo = "SEPARENSE", ms = c.h.canaliza, sigue = obj, radio = 1, jugadores = j }),
		}
	end,
	fin = function(inst, rs, rey, j, c)
		local obj = Player(c.objetivo)
		if not obj then return end
		local o = obj:getPosition()
		for dx = -1, 1 do
			for dy = -1, 1 do
				Position(o.x + dx, o.y + dy, o.z):sendMagicEffect(CONST_ME_MORTAREA)
			end
		end
		for _, p in ipairs(enTrono(inst)) do
			local q = p:getPosition()
			if q.z == o.z and math.abs(q.x - o.x) <= 1 and math.abs(q.y - o.y) <= 1 then
				if p:getId() == obj:getId() then
					Combate.golpe(rey, p, { 15, 20 }, COMBAT_DEATHDAMAGE, CONST_ME_NONE, {})
				else
					Combate.golpe(rey, p, { 40, 50 }, COMBAT_DEATHDAMAGE, CONST_ME_NONE, {})
					aviso(p, "Estabas junto al marcado: la Marca de la Muerte te alcanza.")
				end
			end
		end
	end,
}

HAB.estallido = { -- Estallido de la Cripta: ¡SAL DEL ÁREA! Una casilla bajo cada jugador + varias al azar
	nombre = "Estallido de la Cripta", tipo = "MUEVETE", icono = "estallido", canaliza = 2500,
	inicio = function(inst, rs, rey, j, c)
		local n = math.min(REY.MARCA_BASE + 2 * rs.ronda, REY.MARCA_TOPE)
		rs.ronda = rs.ronda + 1
		local casillas, usadas = {}, {}
		local function anadir(p)
			local k = p.x .. ":" .. p.y
			if not usadas[k] and pisable(p) then
				usadas[k] = true
				casillas[#casillas + 1] = p
			end
		end
		for _, p in ipairs(j) do
			anadir(p:getPosition())
		end
		local a = PL().arenas.rey
		local objetivo = #casillas + n
		for _ = 1, n * 3 do
			if #casillas >= objetivo then break end
			anadir(inst:pos(math.random(a.x0, a.x1), math.random(a.y0, a.y1), a.z))
		end
		c.avisos = { Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = c.h.nombre, icono = c.h.icono, ms = c.h.canaliza, jugadores = j }) }
		marcarPlano(inst, rs, rey:getId(), casillas, c.h.canaliza, { tipo = COMBAT_DEATHDAMAGE, min = 100, max = 180, efecto = CONST_ME_MORTAREA })
	end,
	fin = function() end,
}

local ROTACION = {
	FASE_1 = { HAB.golpe, HAB.mazazo, HAB.golpe },
	FASE_2 = { HAB.grito, HAB.llamado, HAB.maldicion, HAB.mazazo },
	FASE_3 = { HAB.marca, HAB.estallido, HAB.golpe, HAB.estallido },
}

local function espacio(rs)
	if rs.estado == "FASE_3" then -- Furia del Rey Hueco: cada vez más seguido
		return math.max(REY.ESPACIO_MIN, REY.ESPACIO - REY.FURIA * rs.ronda)
	end
	return REY.ESPACIO
end

local function programar(inst, rs, ms)
	local lista = ROTACION[rs.estado]
	local h = lista[rs.turno % #lista + 1]
	rs.proximo = ahora() + ms
	Avisos.cancelar(rs.barra)
	rs.barra = Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = h.nombre, tipo = h.tipo, icono = h.icono, ms = ms, jugadores = inst:vivos() })
end

local function cortar(rs, rey)
	if rs.cast then
		for _, id in ipairs(rs.cast.c.avisos or {}) do
			Avisos.cancelar(id)
		end
		rs.cast = nil
	end
	if rey then
		Combate.quitarInterrumpible(rey)
	end
	Avisos.cancelar(rs.barra)
	rs.barra = nil
end

local function tickHabilidades(inst, rs, rey)
	if rs.cast then
		if ahora() >= rs.cast.hasta then
			local cast = rs.cast
			rs.cast = nil
			for _, id in ipairs(cast.c.avisos or {}) do
				Avisos.cancelar(id)
			end
			cast.h.fin(inst, rs, rey, enTrono(inst), cast.c)
			programar(inst, rs, espacio(rs))
		end
		return
	end
	if ahora() < rs.proximo then
		return
	end
	local j = enTrono(inst)
	if #j == 0 then
		return
	end
	local lista = ROTACION[rs.estado]
	local h = lista[rs.turno % #lista + 1]
	rs.turno = rs.turno + 1
	Avisos.cancelar(rs.barra)
	rs.barra = nil
	local c = { h = h }
	rs.cast = { h = h, hasta = ahora() + h.canaliza, c = c }
	h.inicio(inst, rs, rey, j, c)
end

local ESTADOS = {}
ESTADOS.ESPERA = {}

local function fase(siguiente, umbral)
	return {
		entrar = function(inst, rs, rey)
			rs.turno = 0
			programar(inst, rs, 3000)
		end,
		tick = function(inst, rs, rey)
			if umbral and rey:getHealth() * 100 / rey:getMaxHealth() <= umbral then
				return siguiente
			end
			tickHabilidades(inst, rs, rey)
		end,
	}
end

ESTADOS.FASE_1 = fase("TRANSICION_2", REY.FASE_2)
local entrarFase1 = ESTADOS.FASE_1.entrar
ESTADOS.FASE_1.entrar = function(inst, rs, rey)
	rey:say("Nadie pasa. Lo jur\233.", TALKTYPE_MONSTER_YELL)
	barrera(inst, "sello", true)
	Avisos.secundario({ encuentro = inst:encuentro(), texto = "La entrada del trono se ha sellado.", ms = 3000, jugadores = inst:vivos() })
	entrarFase1(inst, rs, rey)
end

ESTADOS.TRANSICION_2 = {
	entrar = function(inst, rs, rey)
		cortar(rs, rey)
		limpiarPlano(rs)
		rs.finTransicion = ahora() + REY.TRANSICION
		rey:say("\161Los que juraron conmigo... responden!", TALKTYPE_MONSTER_YELL)
		rey:teleportTo(inst:pos(PL().P.rey), true)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Fase 2: el Rey Hueco llama a los muertos. Busquen las columnas.", ms = REY.TRANSICION, jugadores = inst:vivos() })
		Cine.dialogo(inst:vivos(), "Rey Hueco", REY_LOOK, "Juramos… todos juramos… ¡Levántense y cumplan!", 3500)
	end,
	tick = function(inst, rs)
		if ahora() >= rs.finTransicion then
			return "FASE_2"
		end
	end,
}

ESTADOS.FASE_2 = fase("TRANSICION_3", REY.FASE_3)

ESTADOS.TRANSICION_3 = {
	entrar = function(inst, rs, rey)
		cortar(rs, rey)
		limpiarPlano(rs)
		rs.finTransicion = ahora() + REY.TRANSICION
		rey:say("Mi nombre... no est\225... \161solo la promesa!", TALKTYPE_MONSTER_YELL)
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Fase 3: Furia del Rey Hueco. ¡Muévanse y sepárense!", ms = REY.TRANSICION, jugadores = inst:vivos() })
		Cine.dialogo(inst:vivos(), "Rey Hueco", REY_LOOK, "No recuerdo quién fui… pero recuerdo lo que juré. ¡No pasarán!", 3500)
		for _, s in ipairs(siervosVivos(inst, rs)) do -- los siervos que quedan revientan
			local o = s:getPosition()
			local area = {}
			for dx = -1, 1 do
				for dy = -1, 1 do
					area[#area + 1] = Position(o.x + dx, o.y + dy, o.z)
				end
			end
			s:remove()
			golpearPlano({ origen = rey:getId(), casillas = area, golpe = { tipo = COMBAT_DEATHDAMAGE, min = 35, max = 70, efecto = CONST_ME_MORTAREA } })
		end
		rs.siervos = {}
		rs.ronda = 0
	end,
	tick = function(inst, rs)
		if ahora() >= rs.finTransicion then
			return "FASE_3"
		end
	end,
}

ESTADOS.FASE_3 = fase()
ESTADOS.DERROTA = {}

local function cambiarEstado(inst, rs, rey, nuevo)
	logger.info("[Cripta] {}: Rey Hueco {} -> {}", inst:encuentro(), rs.estado, nuevo)
	rs.estado = nuevo
	local e = ESTADOS[nuevo]
	if e.entrar then
		e.entrar(inst, rs, rey)
	end
end

local function reiniciarRey(inst, rs, rey)
	for _, s in ipairs(siervosVivos(inst, rs)) do
		s:remove()
	end
	cortar(rs, rey)
	limpiarPlano(rs)
	Avisos.limpiarEncuentro(inst:encuentro())
	barrera(inst, "sello", false) -- la sección ya está limpia: se puede volver a entrar
	rs.siervos, rs.ronda, rs.presentado = {}, 0, false
	rey:addHealth(rey:getMaxHealth() - rey:getHealth())
	rey:teleportTo(inst:pos(PL().P.rey), true)
	cambiarEstado(inst, rs, rey, "ESPERA")
	inst:avisar("El Rey Hueco vuelve a su trono. Reagrúpense y vuelvan a intentarlo.", true)
end

local function presentarRey(inst, rs)
	local rey = Creature(rs.id or 0)
	if rs.presentado or not rey or #enTrono(inst) == 0 then
		return
	end
	rs.presentado = true
	Cine.escena(inst:vivos(), {
		{ en = 0, franjas = true },
		{ en = 100, camara = rey:getPosition(), ms = 900 },
		{ en = 900, titulo = { "Rey Hueco", "Eco de un juramento", 3200 } },
		{ en = 1400, dialogo = { "Rey Hueco", REY_LOOK, "¿Quién… me llama? No recuerdo… el nombre. Solo la promesa.", 3800 } },
		{ en = 5000, camara = false },
		{ en = 5200, franjas = false },
	})
end

local function tickRey(inst)
	local rs = inst.datos.rey
	local rey = Creature(rs.id or 0)
	procesarPlano(inst, rs)
	if not rs.presentado then
		presentarRey(inst, rs)
	end
	if not rey or rs.estado == "ESPERA" or rs.estado == "DERROTA" then
		if rey and rs.estado == "ESPERA" then -- quieto en su trono hasta el primer golpe (jefeDanio → FASE_1)
			Dungeon.vigilarEspera(rey, inst:pos(PL().P.rey))
		end
		return
	end
	if #enTrono(inst) == 0 then -- el grupo cayó o huyó: el jefe se reinicia
		rs.vacio = rs.vacio or ahora()
		if ahora() - rs.vacio > CFG.REINICIO_MS then
			rs.vacio = nil
			reiniciarRey(inst, rs, rey)
		end
		return
	end
	rs.vacio = nil
	local siguiente = ESTADOS[rs.estado].tick and ESTADOS[rs.estado].tick(inst, rs, rey)
	if siguiente then
		cambiarEstado(inst, rs, rey, siguiente)
	end
end

local function reyMuere(inst)
	local rs = inst.datos.rey
	local rey = Creature(rs.id or 0)
	rs.estado = "DERROTA"
	cortar(rs, rey)
	limpiarPlano(rs)
	Avisos.limpiarEncuentro(inst:encuentro())
	barrera(inst, "sello", false)
	for _, s in ipairs(siervosVivos(inst, rs)) do
		s:remove()
	end
	inst.hecho.rey = true
	jefeMuerto(inst, "rey")
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Rey Hueco", REY_LOOK, "La luz… que no se apague… ceniza…", 3000)
	Cine.escena(vivos, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	Cripta.recompensar(inst)
	for _, p in ipairs(inst:dentro()) do
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	local min = math.floor((ahora() - inst.inicio) / 60000)
	inst:avisar(("El Rey Hueco ha caído (%d min, %d caídas). El portal de salida está abierto: la cripta se cierra en 1 minuto."):format(min, inst.muertes), true)
	inst:objetivos()
end

-- Inicio de los encuentros J1 y J2 (el del Rey lo lleva su máquina de estados) -----------------------------------
local INICIO = {
	capitan = function(inst, j)
		barrera(inst, "guardia", true)
		j.proximo = ahora() + 4000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Barrido del Capitán", ms = 4000, jugadores = inst:vivos() })
		inst:avisar("La reja de la sala de la guardia cae detrás de ustedes.")
	end,
	campeon = function(inst, j)
		barrera(inst, "canal", true)
		j.proximo = ahora() + 5000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Carga del Campeón", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("El puente del canal se hunde a sus espaldas.")
	end,
}

-- «ReyHuecoDanio» y «ReyHuecoMuerte»: el tipo del Rey Hueco (cripta/monstruos.lua) ya los declara; al Capitán y al
-- Campeón se los registra cripta.lua al crearlos. Sirven para los tres jefes.
local jefeDanio = CreatureEvent("ReyHuecoDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker and attacker:isPlayer() then
		inst.datos.participantes[attacker:getGuid()] = attacker:getName()
	end
	local rs = inst.datos.rey
	if rs.id == creature:getId() then
		if rs.estado == "ESPERA" then
			cambiarEstado(inst, rs, creature, "FASE_1")
		elseif rs.estado == "TRANSICION_2" or rs.estado == "TRANSICION_3" then
			creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			return 0, primaryType, 0, secondaryType -- inmune durante la transición
		elseif rs.estado == "FASE_2" and #siervosVivos(inst, rs) > 0 then
			local function mitad(v)
				return v >= 0 and math.floor(v / 2) or math.ceil(v / 2)
			end
			return mitad(primaryDamage), primaryType, mitad(secondaryDamage), secondaryType
		end
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	for clave, j in pairs(inst.datos.jefes) do
		if j.id == creature:getId() then
			DungeonKit.empezar(inst, clave, INICIO[clave])
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local MUERTE = { capitan = capitanMuere, campeon = campeonMuere }
local jefeMuerte = CreatureEvent("ReyHuecoMuerte")
function jefeMuerte.onDeath(creature)
	local inst = porJefe[creature:getId()]
	porJefe[creature:getId()] = nil
	if not inst then
		return true
	end
	local ok, err = true, nil
	if inst.datos.rey.id == creature:getId() then
		ok, err = pcall(reyMuere, inst)
	else
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				ok, err = pcall(MUERTE[clave], inst, j)
			end
		end
	end
	if not ok then
		logger.error("[Cripta] muerte de jefe: {}", tostring(err))
	end
	return true
end
jefeMuerte:register()

-- Secciones: barreras que se abren al limpiar (D27); «donde hay luz, no hay ceniza» (D19) --------------------------
local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "guardia", false)
		inst:encender(PL().luces.s1)
		inst:avisar("Las antorchas de la galería prenden solas: la sala de la guardia se abre.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.relicarioAbierto and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("Los guardianes del Relicario han caído: el cofre ya se puede abrir.")
		inst:objetivos()
	end
	if h.capitan and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "canal", false)
		inst:avisar("El osario está en calma: el puente del canal se puede cruzar. En la fosa espera el Campeón.")
		inst:objetivos()
	end
	if h.campeon and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "sello", false)
		inst:encender(PL().luces.trono)
		inst:avisar("El sello de la cámara se apaga: el trono del Rey Hueco está abierto.")
		inst:objetivos()
	end
end

local function tick(inst)
	local K = DungeonKit
	revisar(inst)
	K.vigilarEspera(inst, INICIO)
	K.canalizadores(inst, inst.datos.dolientes, CFG.LAMENTO)
	K.embestidas(inst, inst.datos.guardias, CFG.EMBESTIDA)
	if inst.hecho.s1 and not inst.hecho.capitan then
		tickCapitan(inst)
	end
	if inst.hecho.s2 and not inst.hecho.campeon or (inst.datos.jefes.campeon and #(inst.datos.jefes.campeon.rastros or {}) > 0) then
		tickCampeon(inst)
	end
	if inst.hecho.s3 and not inst.hecho.rey then
		tickRey(inst)
	end
	K.procesarMarcas(inst) -- embestidas del trash
	if ahora() >= (inst.datos.brillo or 0) then -- lo que se puede usar brilla (D20)
		inst.datos.brillo = ahora() + 2500
		if not inst.datos.relicarioAbierto then
			inst:pos(PL().P.palanca):sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
		if inst.hecho.capitan and not inst.hecho.s2 then
			inst:pos(PL().P.agujero):sendMagicEffect(CONST_ME_MORTAREA)
		end
	end
end

local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.participantes = {}, {}, {}
	inst.datos.dolientes, inst.datos.guardias = {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		local ids = inst:pack(k, pl.packs[k])
		for _, id in ipairs(ids) do
			local c = Creature(id)
			if c and c:getName() == "Doliente" then
				inst.datos.dolientes[#inst.datos.dolientes + 1] = { id = id, pack = ids }
			elseif c and c:getName() == "Guardia Hueco" then
				inst.datos.guardias[#inst.datos.guardias + 1] = { id = id }
			end
		end
	end
	inst.datos.jefes = {}
	for clave, nombre in pairs({ capitan = "Capitan Osario", campeon = "Campeon Caido" }) do
		local m = inst:crear(nombre, pl.P[clave], true)
		if m then
			porJefe[m:getId()] = inst
			m:registerEvent("ReyHuecoDanio")
			m:registerEvent("ReyHuecoMuerte")
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", sitio = pl.P[clave], arena = pl.arenas[clave], adds = {}, rastros = {} }
		end
	end
	local rey = inst:crear("Rey Hueco", pl.P.rey, true)
	inst.datos.rey = { id = rey and rey:getId(), estado = "ESPERA", turno = 0, proximo = 0, ronda = 0, siervos = {}, marcas = {} }
	if rey then
		porJefe[rey:getId()] = inst
	end
	for _, b in ipairs({ "guardia", "osario", "canal", "escalinata", "sello" }) do
		barrera(inst, b, true)
	end
	local K = DungeonKit
	K.conAid(inst, pl.P.palanca, CFG.PALANCA, CFG.AID_PALANCA, true)
	K.conAid(inst, pl.P.puertaRelicario, CFG.PUERTA, CFG.AID_PUERTA)
	K.conAid(inst, pl.P.cofreOpcional, CFG.COFRE, CFG.AID_COFRE, true)
	K.conAid(inst, pl.P.pila, CFG.PILA, CFG.AID_PILA, true)
	K.aidCasilla(inst, pl.P.inscripcion, CFG.AID_INSCRIPCION)
	for _, r in ipairs(pl.columnas) do -- cobertura del Grito Sepulcral
		K.conAid(inst, r, CFG.COLUMNA, LineaVision.AID_COBERTURA)
	end
end

local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despierta la Galería de los Juramentos", h.s1 },
		{ "Derrota al Capitán Osario", h.capitan },
		{ "Calma el Osario", h.s2 },
		{ "Derrota al Campeón Caído", h.campeon },
		{ "Abre el sello de la Cámara del Juramento", h.s3 },
		{ "Derrota al Rey Hueco", h.rey },
	}
	if inst.datos.relicarioAbierto then
		l[#l + 1] = { "Opcional: el Relicario", h.opcional }
	end
	return l
end

-- Ficha para la ventana de entrada (sala_dungeon.lua) y el buscador -----------------------------------------------
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 22, 26 }, jugadores = { 2, CFG.MAX_GRUPO }, -- 22-26 desde el 24-oct
	lema = "Bajo el puerto duerme un rey que ya no recuerda quién fue. Tres pisos, tres jefes, 20-25 min. Si caes, vuelves a la última hoguera.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = { { "Esqueleto Errante", { lookType = 33 } }, { "Espectro Juramentado", { lookType = 48 } }, { "Guardia Hueco", { lookType = 298 } }, { "Doliente", { lookType = 78 } } },
	jefe = { "Rey Hueco", { lookType = REY_LOOK }, "Tajo · siervos · Marca de la Muerte" },
	encuentros = { "Capitán Osario (la sala de la guardia)", "Campeón Caído (la fosa del osario)", "El trono del Rey Hueco" },
	botin = {},
	entrar = function(grupo)
		Cripta.entrar(grupo)
	end,
}
for voc, lista in pairs(BOTIN.equipo) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do
		FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 }
	end
	FICHA.botin[voc][#FICHA.botin[voc] + 1] = { BOTIN.material.id, 0 }
end
Cripta.FICHA, Cripta.bloqueado = FICHA, bloqueado -- el buscador de grupo (buscador.lua): entrada y bloqueo diario

function Cripta.entrar(grupo)
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en la Cripta del Rey Hueco. Escribe !salir para volver; el portal te devuelve a la última hoguera.")
		if not (Heroica and Heroica.enCurso == "cripta") and bloqueado(m:getGuid()) then
			aviso(m, "Ya recibiste el botín del Rey Hueco hoy: puedes entrar, pero no habrá botín de jefe para ti.")
		end
	end
	Dungeon.entrar("cripta", grupo)
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local function salidaMundo()
	for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 } }) do
		local p = Position(CFG.PORTAL.x + d[1], CFG.PORTAL.y + d[2], CFG.PORTAL.z)
		local t = Tile(p)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
			return p -- al lado del portal (no encima: pisarlo abriría otra vez la entrada)
		end
	end
end

local arranque = GlobalEvent("CriptaArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_recompensas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`player_id` INT NOT NULL, `instancia` INT NOT NULL, `jefe` VARCHAR(32) NOT NULL,
		`item` INT NOT NULL, `cantidad` INT NOT NULL, `fecha` INT NOT NULL,
		KEY `jugador_jefe_fecha` (`player_id`, `jefe`, `fecha`))]])
	local tile = Tile(CFG.PORTAL)
	if tile and not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	if not PL() then
		logger.error("[Cripta] falta cripta/plano.lua (CriptaPlano): la dungeon no se abre")
		return true
	end
	Dungeon.definir("cripta", {
		plantilla = "cripta.otbm", filas = { 8, 10 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 2, salida = salidaMundo(),
		duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, guardia = PL().P.hoguera2, escalinata = PL().P.hoguera3 }, hoguera = "entrada",
		-- plano sin niebla (dungeon.lua, opcode 123): marcas de la entrada, hogueras, jefes y salida
		ordenHogueras = { "entrada", "guardia", "escalinata" }, salidaRel = PL().P.salida, ordenJefes = { "capitan", "campeon", "rey" },
		jefes = { capitan = { x = PL().P.capitan.x, y = PL().P.capitan.y, z = PL().P.capitan.z, nombre = "Capitán Osario" },
			campeon = { x = PL().P.campeon.x, y = PL().P.campeon.y, z = PL().P.campeon.z, nombre = "Campeón Caído" },
			rey = { x = PL().P.rey.x, y = PL().P.rey.y, z = PL().P.rey.z, nombre = "Rey Hueco" } },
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
	if player and not Dungeon.volver(player, "cripta") then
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

-- !salir: sale de cualquier dungeon instanciada (dungeon.lua; Fortaleza.salir y los enganches de las demás acaban en
-- Dungeon.salir); el portal de la entrada devuelve a la última hoguera.
local salir = TalkAction("!salir")
function salir.onSay(player)
	if not Dungeon.salir(player) then
		aviso(player, "No estás en ningún dungeon.")
	end
	return true
end
salir:groupType("normal")
salir:register()

-- Quien entre al juego dentro de una copia vieja del mapa principal (de antes de instanciar) sale junto al portal.
local login = CreatureEvent("CriptaLogin")
function login.onLogin(player)
	local p, a = player:getPosition(), CFG.ANTIGUAS
	if p.z == a.z and p.x >= a.x0 and p.x <= a.x1 and p.y >= a.y0 and p.y <= a.y1 then
		player:teleportTo(salidaMundo() or player:getTown():getTemplePosition())
	end
	return true
end
login:register()

local function instUsa(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst and inst.tipo == "cripta" and inst.miembros[player:getGuid()] and inst
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local inst = instUsa(player)
	if not inst then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	if aid == CFG.AID_PALANCA then
		if item:getId() == CFG.PALANCA then
			item:transform(CFG.PALANCA_ON)
			local t = Tile(inst:pos(pl.P.puertaRelicario))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then
				puerta:transform(CFG.PUERTA_ABIERTA)
			end
			inst.datos.relicarioAbierto = true
			inst:avisar("Algo cruje bajo el altar: la puerta del Relicario se abre (opcional).")
			inst:objetivos()
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "Los guardianes del Relicario no te dejan acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte del cofre.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(50, 100), inst, "Relicario")
			entregar(player, BOTIN.material.id, math.random(2, 4), inst, "Relicario")
			local raro = math.random(100) <= 25
			if raro then
				entregar(player, HIERRO, 1, inst, "Relicario")
			end
			aviso(player, "El cofre del Relicario: monedas viejas, huesos" .. (raro and " y un trozo de hierro." or "."))
			item:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	elseif aid == CFG.AID_INSCRIPCION then
		if not inst.datos.usado["insc" .. player:getGuid()] then
			inst.datos.usado["insc" .. player:getGuid()] = true
			player:popupFYI(Cine.limpio("Letras gastadas en el altar del Relicario:\n\n«Por los nueve fuegos juro: mientras dure la luz, " ..
				"nadie pasa. El rey lo juró primero; su guardia, después.»\n\nDebajo, alguien raspó un nombre con un cuchillo. " ..
				"Solo se lee la primera letra: una E."))
		end
	elseif aid == CFG.AID_PILA then
		if inst.datos.usado["pila" .. player:getGuid()] then
			aviso(player, "Ya bebiste de la pila.")
		else
			inst.datos.usado["pila" .. player:getGuid()] = true
			DungeonKit.vigor(player, CFG.SUB_PILA, 10, 10 * 60 * 1000)
			aviso(player, "Agua de la pila de la escalinata, fría como la piedra: +10 % de vida máxima durante 10 minutos.")
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_PALANCA, CFG.AID_COFRE, CFG.AID_INSCRIPCION, CFG.AID_PILA }) do
	usar:aid(aid)
end
usar:register()

-- !cripta ...: SOLO PRUEBAS (Prueba Uno/Dos y los «Qa …» del Canary aislado), quitar antes de abrir (sustituye a
-- !trono y !vidarey de la cripta vieja).
--   !cripta limpiar P1|…|Op   mata ese pack   !cripta jefe capitan|campeon|rey N   deja al jefe en N %
--   !cripta ir NOMBRE          a un punto del plano   !cripta estado
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local prueba = TalkAction("!cripta")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) then -- modo_pruebas.lua: cerrado en la apertura (PRUEBA_JUEGO: solo la sonda del Canary aislado)
		return false
	end
	if not PROBADORES[player:getName()] and not player:getName():find("^Qa ") then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "cripta" then
		aviso(player, "Primero entra a la cripta por el portal.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	local idJefe = a == "rey" and inst.datos.rey.id or (inst.datos.jefes[a] and inst.datos.jefes[a].id)
	if que == "limpiar" and inst.packs[a] then
		DungeonKit.quitar(inst, inst.packs[a])
	elseif que == "jefe" and idJefe and tonumber(b) then
		local c = Creature(idJefe)
		if c then
			c:addHealth(math.max(1, math.floor(c:getMaxHealth() * tonumber(b) / 100)) - c:getHealth())
		end
	elseif que == "ir" and PL().P[a] then
		player:teleportTo(inst:pos(PL().P[a]))
	elseif que == "estado" then
		local partes = { "rey=" .. tostring(inst.datos.rey.estado) }
		for k, v in pairs(inst.hecho) do
			partes[#partes + 1] = k .. "=" .. tostring(v)
		end
		for k in pairs(inst.packs) do
			partes[#partes + 1] = k .. ":" .. #inst:vivosDe(inst.packs[k])
		end
		table.sort(partes)
		aviso(player, ("copia %d hueco %d:%d hoguera %s caidas %d | %s"):format(inst.id, inst.copia.fila, inst.copia.col, inst.punto, inst.muertes, table.concat(partes, " ")))
	else
		aviso(player, "Uso: !cripta limpiar P1 | jefe rey 40 | ir capitan | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
