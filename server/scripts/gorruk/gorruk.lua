-- El salón de Gorruk: dungeon del área 10-20 (Mina de Hondahierro). Copias del mapa en el piso 10:
-- tools/map-editor/scripts/construir_tierras_altas.mts (mismas coordenadas relativas que P). Se entra por el portal del
-- Salón del Rompehielos (fondo de la mina) con la sala de entrada (sala_dungeon.lua), o con el buscador de grupo.
-- Mismo esquema que la Fortaleza (fortaleza.lua): tres encuentros en orden, cada sala cerrada con una barrera hasta
-- despejar la anterior, y UN reloj de 500 ms.
--   1. La galería de los esclavistas: berserkers y un chamán.
--   2. El pozo helado: Rompehielo y dos trolls. Cada 15 s canaliza el «Aullido helado» (¡INTERRUMPE!); si termina,
--      salen dos trolls de escarcha de las grietas (hasta 4).
--   3. El trono de Gorruk Rompehielos: «Pisotón» cada ~12 s (cruz marcada alrededor de él, 2,5 s para salir),
--      «Estalactitas» cada ~9 s (una casilla marcada bajo cada jugador, hasta 3) y al 50 % llama a dos berserkers.
-- Botín: materiales para cada uno y 2-3 piezas por clase (armas de nivel 15-20, equipo de nivel 8) para el grupo, a
-- dados con la calidad que tire Equipo (botin_dados.lua).
-- Antes de publicar el mapa no hay casillas: el portal no se crea y nada se puede abrir.

Gorruk = {}

local CFG = {
	COPIAS = 4,
	ORIGEN = { x = 1800, y = 960, z = 10 },
	PASO_Y = 48,
	ANCHO = 52, ALTO = 30,
	PORTAL = Position(1640, 1121, 10), -- Salón del Rompehielos (construccion.json: tierras_altas.portal_gorruk)
	AID_PORTAL = 45111,
	AID_SALIDA = 45112,
	ITEM_PORTAL = 1949,
	ITEM_BARRERA = 25798,
	RADIO_GRUPO = 5,
	MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000,
	VACIA_MAX = 5 * 60 * 1000,
	ESPERA_FIN = 60 * 1000,
	TICK = 500,
	AULLIDO_CADA = 15000, AULLIDO_MS = 3000,
	PISOTON_CADA = 12000, PISOTON_MS = 2500, PISOTON_PCT = { 30, 40 },
	ESTALACTITAS_CADA = 9000, ESTALACTITAS_MS = 2500, ESTALACTITAS_PCT = { 20, 25 },
}

local P = {
	entrada = { 3, 15 }, salida = { 48, 6 }, gorruk = { 46, 15 },
	galeria = { berserkers = { { 8, 8 }, { 8, 22 }, { 12, 12 }, { 12, 18 } }, chamanes = { { 14, 15 } } },
	pozo = { rompehielo = { 27, 15 }, trolls = { { 22, 8 }, { 22, 22 } }, grietas = { { 20, 3 }, { 31, 3 }, { 20, 26 }, { 31, 26 } } },
	guardia = { { 38, 5 }, { 38, 25 } },
	pasos = { galeria = 17, trono = 34, y0 = 13, y1 = 16 },
	pozoR = { x0 = 18, y0 = 1, x1 = 33, y1 = 28 },
	salon = { x0 = 35, y0 = 1, x1 = 50, y1 = 28 },
}
local GORRUK_LOOK = 2
local NOMBRE = "El salón de Gorruk"

local instancias = {} -- [copia] = estado
local porMonstruo = {} -- [id de Gorruk] = copia
local siguienteId = 1

local function ahora()
	return systemTime()
end

local function pos(copia, rel)
	return Position(CFG.ORIGEN.x + rel[1], CFG.ORIGEN.y + (copia - 1) * CFG.PASO_Y + rel[2], CFG.ORIGEN.z)
end

local function relativa(copia, p)
	return p.x - CFG.ORIGEN.x, p.y - (CFG.ORIGEN.y + (copia - 1) * CFG.PASO_Y)
end

local function copiaDe(p)
	if p.z ~= CFG.ORIGEN.z then
		return nil
	end
	for c = 1, CFG.COPIAS do
		local x, y = relativa(c, p)
		if x >= 0 and x < CFG.ANCHO and y >= 0 and y < CFG.ALTO then
			return c
		end
	end
	return nil
end

local function enRect(copia, p, r)
	local x, y = relativa(copia, p)
	return p.z == CFG.ORIGEN.z and x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end

local function alTemplo(player)
	local town = player:getTown()
	local destino = town and town:getTemplePosition() or Position(1512, 1397, 7)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_TELEPORT)
end

local function miembrosEnLinea(inst)
	local lista = {}
	for _, nombre in pairs(inst.miembros) do
		local p = Player(nombre)
		if p then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function dentro(inst)
	local lista = {}
	for _, p in ipairs(miembrosEnLinea(inst)) do
		if copiaDe(p:getPosition()) == inst.copia then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function avisarGrupo(inst, texto)
	for _, p in ipairs(miembrosEnLinea(inst)) do
		aviso(p, texto)
	end
end

local function encuentro(inst)
	return "gorruk:" .. inst.id
end

local function vivos(ids)
	local lista = {}
	for _, id in ipairs(ids) do
		local c = Creature(id)
		if c then
			lista[#lista + 1] = c
		end
	end
	return lista
end

local function objetivos(inst)
	Cine.objetivos(miembrosEnLinea(inst), NOMBRE, {
		{ "Despeja la galería de los esclavistas", inst.hecho.galeria },
		{ "Derrota a Rompehielo en el pozo helado", inst.hecho.pozo },
		{ "Derrota a Gorruk Rompehielos", inst.hecho.gorruk },
	})
end

-- Barrera en un paso entre salas (cual = "galeria" | "trono"). Al cerrar el trono con la pelea empezada, quien esté
-- en el paso queda DENTRO (al este); en la galería, del lado de la sala de antes.
local function barrera(inst, cual, si)
	for y = P.pasos.y0, P.pasos.y1 do
		local p = pos(inst.copia, { P.pasos[cual], y })
		local t = Tile(p)
		local b = t and t:getItemById(CFG.ITEM_BARRERA)
		if si and t and not b then
			local lado = cual == "trono" and 1 or -1
			for _, c in ipairs(t:getCreatures() or {}) do
				c:teleportTo(Position(p.x + lado, p.y, p.z), true)
			end
			Game.createItem(CFG.ITEM_BARRERA, 1, p)
		elseif not si and b then
			b:remove()
			p:sendMagicEffect(CONST_ME_POFF)
		end
	end
end

-- Marcas en el suelo: lo que se ve (Avisos.zona) es exactamente lo que golpea.
local function marcar(inst, casillas, ms, golpe)
	local id = Avisos.zona({ encuentro = encuentro(inst), tipo = "PELIGRO", ms = ms, jugadores = miembrosEnLinea(inst), casillas = casillas })
	inst.marcas[#inst.marcas + 1] = { id = id, fin = ahora() + ms, casillas = casillas, golpe = golpe }
end

local function procesarMarcas(inst)
	local quedan = {}
	for _, m in ipairs(inst.marcas) do
		if ahora() >= m.fin then
			Avisos.cancelar(m.id)
			local tocadas = {}
			for _, p in ipairs(m.casillas) do
				tocadas[p.x .. "," .. p.y] = true
				p:sendMagicEffect(m.efecto or CONST_ME_ICEAREA)
			end
			for _, j in ipairs(dentro(inst)) do
				local q = j:getPosition()
				if tocadas[q.x .. "," .. q.y] then
					m.golpe(j)
				end
			end
		else
			quedan[#quedan + 1] = m
		end
	end
	inst.marcas = quedan
end

-- Encuentro 2: el Aullido helado de Rompehielo -----------------------------------------------------------------
local function tickPozo(inst)
	local jefe = Creature(inst.rompehieloId or 0)
	if not jefe then
		return
	end
	local jugadores = 0
	for _, j in ipairs(dentro(inst)) do
		if enRect(inst.copia, j:getPosition(), P.pozoR) then
			jugadores = jugadores + 1
		end
	end
	if jugadores == 0 then
		return
	end
	if inst.aullido then
		if ahora() >= inst.aullido.fin then
			Combate.quitarInterrumpible(jefe)
			Avisos.cancelar(inst.aullido.aviso)
			inst.aullido = nil
			inst.proximoAullido = ahora() + CFG.AULLIDO_CADA
			local salen = 0
			for _ = 1, 2 do
				local rel = table.remove(inst.grietas, 1)
				local troll = rel and DungeonBalance.crear("gorruk", "Troll de Escarcha", pos(inst.copia, rel), false, true)
				if troll then
					inst.trolls[#inst.trolls + 1] = troll:getId()
					troll:getPosition():sendMagicEffect(CONST_ME_ICEAREA)
					salen = salen + 1
				end
			end
			jefe:say("\161AUUUU!", TALKTYPE_MONSTER_YELL)
			if salen > 0 then
				avisarGrupo(inst, "Rompehielo terminó su aullido: dos trolls salen de las grietas.")
			end
		end
		return
	end
	if ahora() < (inst.proximoAullido or 0) or #inst.grietas == 0 then
		return
	end
	local id = Avisos.anunciar({ encuentro = encuentro(inst), tipo = "INTERRUMPE", habilidad = "Aullido helado", ms = CFG.AULLIDO_MS, jugadores = miembrosEnLinea(inst) })
	inst.aullido = { fin = ahora() + CFG.AULLIDO_MS, aviso = id }
	jefe:say("*toma aire*", TALKTYPE_MONSTER_SAY)
	Combate.registrarInterrumpible(jefe, function(fuente)
		if not inst.aullido then
			return false
		end
		Avisos.cancelar(inst.aullido.aviso)
		inst.aullido = nil
		inst.proximoAullido = ahora() + CFG.AULLIDO_CADA
		jefe:getPosition():sendMagicEffect(CONST_ME_STUN)
		avisarGrupo(inst, ("%s interrumpió el aullido de Rompehielo."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

-- Encuentro 3: Gorruk Rompehielos ----------------------------------------------------------------------------------
local function jugadoresEnSalon(inst)
	local lista = {}
	for _, j in ipairs(dentro(inst)) do
		if enRect(inst.copia, j:getPosition(), P.salon) and j:getHealth() > 0 then
			lista[#lista + 1] = j
		end
	end
	return lista
end

local function suelo(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasProperty(CONST_PROP_BLOCKSOLID)
end

local function pisoton(inst, gorruk)
	local c = gorruk:getPosition()
	local casillas = {}
	for d = 1, 3 do -- cruz de 3 casillas por brazo
		for _, v in ipairs({ { d, 0 }, { -d, 0 }, { 0, d }, { 0, -d } }) do
			local p = Position(c.x + v[1], c.y + v[2], c.z)
			if suelo(p) then
				casillas[#casillas + 1] = p
			end
		end
	end
	Avisos.anunciar({ encuentro = encuentro(inst), tipo = "MUEVETE", habilidad = "Pisotón", ms = CFG.PISOTON_MS, jugadores = miembrosEnLinea(inst) })
	gorruk:say("\161Tiembla, enano!", TALKTYPE_MONSTER_YELL)
	local gid = gorruk:getId()
	marcar(inst, casillas, CFG.PISOTON_MS, function(j)
		local g = Creature(gid)
		Combate.golpe(g or j, j, CFG.PISOTON_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, {})
	end)
end

local function estalactitas(inst, gorruk)
	local casillas = {}
	for i, j in ipairs(jugadoresEnSalon(inst)) do
		if i > 3 then
			break
		end
		casillas[#casillas + 1] = j:getPosition()
	end
	if #casillas == 0 then
		return
	end
	Avisos.secundario({ encuentro = encuentro(inst), texto = "Estalactitas: sal de la marca", ms = CFG.ESTALACTITAS_MS, jugadores = miembrosEnLinea(inst) })
	local gid = gorruk:getId()
	marcar(inst, casillas, CFG.ESTALACTITAS_MS, function(j)
		local g = Creature(gid)
		Combate.golpe(g or j, j, CFG.ESTALACTITAS_PCT, COMBAT_ICEDAMAGE, CONST_ME_ICEATTACK, {})
	end)
end

local function guardia(inst)
	inst.guardiaLlamada = true
	Cine.dialogo(miembrosEnLinea(inst), "Gorruk Rompehielos", GORRUK_LOOK, "¡Colmillos! ¡A mí!", 3000)
	for _, rel in ipairs(P.guardia) do
		local orco = DungeonBalance.crear("gorruk", "Orco Berserker", pos(inst.copia, rel), false, true)
		if orco then
			inst.guardia[#inst.guardia + 1] = orco:getId()
			pos(inst.copia, rel):sendMagicEffect(CONST_ME_TELEPORT)
		end
	end
	Avisos.secundario({ encuentro = encuentro(inst), texto = "Gorruk llama a su guardia", ms = 3000, jugadores = miembrosEnLinea(inst) })
end

local function despertarGorruk(inst)
	inst.estado = "COMBATE"
	inst.proximoPisoton = ahora() + 6000
	inst.proximasEstalactitas = ahora() + 9000
	barrera(inst, "trono", true)
	Avisos.temporizador({ encuentro = encuentro(inst), habilidad = "Pisotón", ms = 6000, jugadores = miembrosEnLinea(inst) })
	avisarGrupo(inst, "Las rocas caen y cierran el paso del trono detrás de ustedes.")
end

local function reiniciarGorruk(inst, gorruk)
	inst.estado = "ESPERA"
	inst.marcas = {}
	Avisos.limpiarEncuentro(encuentro(inst))
	for _, o in ipairs(vivos(inst.guardia)) do
		o:remove()
	end
	inst.guardia = {}
	inst.guardiaLlamada = false
	if gorruk then
		gorruk:addHealth(gorruk:getMaxHealth() - gorruk:getHealth())
		gorruk:teleportTo(pos(inst.copia, P.gorruk))
	end
	barrera(inst, "trono", false)
	avisarGrupo(inst, "Gorruk escupe al suelo y vuelve a su trono.")
end

local function tickGorruk(inst)
	local gorruk = Creature(inst.gorrukId or 0)
	if not gorruk then
		return
	end
	if inst.estado == "ESPERA" then
		if not inst.presentado and #jugadoresEnSalon(inst) > 0 then
			inst.presentado = true
			Cine.dialogo(miembrosEnLinea(inst), "Gorruk Rompehielos", GORRUK_LOOK, "¿Vienen a quitarme la montaña? Antes les quito los huesos.", 3500)
		end
		Dungeon.vigilarEspera(gorruk, pos(inst.copia, P.gorruk), function()
			despertarGorruk(inst)
		end)
		return
	end
	if #jugadoresEnSalon(inst) == 0 then
		inst.vacioSalon = inst.vacioSalon or ahora()
		if ahora() - inst.vacioSalon > 3000 then
			inst.vacioSalon = nil
			return reiniciarGorruk(inst, gorruk)
		end
		return
	end
	inst.vacioSalon = nil
	if not inst.guardiaLlamada and gorruk:getHealth() <= gorruk:getMaxHealth() / 2 then
		guardia(inst)
	end
	if ahora() >= (inst.proximoPisoton or 0) then
		inst.proximoPisoton = ahora() + CFG.PISOTON_CADA
		pisoton(inst, gorruk)
	elseif ahora() >= (inst.proximasEstalactitas or 0) then
		inst.proximasEstalactitas = ahora() + CFG.ESTALACTITAS_CADA
		estalactitas(inst, gorruk)
	end
	procesarMarcas(inst)
end

local danio = CreatureEvent("GorrukDanio")
function danio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = instancias[porMonstruo[creature:getId()] or 0]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker and attacker:isPlayer() then
		inst.participantes[attacker:getGuid()] = attacker:getName()
	end
	if inst.estado == "ESPERA" then
		despertarGorruk(inst)
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
danio:register()

-- Botín --------------------------------------------------------------------------------------------------------------
-- [vocación] = { { objeto, nombre en español } }, respetando el tipo de armadura de cada clase (equipo/equipo.lua).
-- Etapa B (cierre, 23-oct): las armaduras son las de nivel 17 (antes, las de nivel 8 de la Fortaleza); las armas de
-- nivel 19-20 se quedan. Niveles y bonus: scripts/generar-items.py (AJUSTES_ETAPA_B) → otmmo_equipo.
local BOTIN = {
	[4] = { { 3323, "hacha enana" }, { 3317, "hacha bárbara" }, { 7462, "yelmo del norte" }, { 3357, "armadura de placas" }, { 3371, "grebas de caballero" }, { 7460, "escudo del norte" } },
	[2] = { { 3069, "vara necrótica" }, { 829, "máscara glaciar" }, { 8043, "manto del chamán" }, { 823, "faldón glaciar" } },
	[1] = { { 3072, "varita de la decadencia" }, { 829, "máscara glaciar" }, { 8043, "manto del chamán" }, { 823, "faldón glaciar" } },
	[3] = { { 3347, "lanza de caza" }, { 22129, "capucha de lobo" }, { 7463, "capa de mamut" }, { 7464, "calzones de mamut" }, { 7457, "botas de piel" } },
}
BOTIN[11] = BOTIN[1] -- Brujo: viste tela y usa varita, como el Hechicero
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "El salón de Gorruk", { pieza[1] } })
	end
end
local ORO, MINERAL, HIERRO = 3031, 5880, 3110

local function entregar(player, id, cantidad, inst)
	local item = player:addItem(id, cantidad, false)
	if not item then
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, 'Gorruk Rompehielos', %d, %d, %d)")
		:format(player:getGuid(), inst.id, id, cantidad, os.time()))
	return item
end

-- Solo cobran los que siguen vivos dentro de la copia (morir te saca de inst.miembros). Oro, mineral y hierro para cada
-- uno y su tirada personal de montura (1 %); el equipo, 2 o 3 piezas para el grupo, se tira a dados (botin_dados.lua).
function Gorruk.recompensar(inst)
	local vivos = dentro(inst)
	for _, p in ipairs(vivos) do
		entregar(p, ORO, math.random(150, 300), inst)
		entregar(p, MINERAL, math.random(2, 5), inst)
		entregar(p, HIERRO, math.random(1, 2), inst)
		p:save()
		aviso(p, "Tu botín de Gorruk Rompehielos: monedas de oro, mineral y hierro. El equipo se reparte a dados.")
		if Monturas then -- trofeo de montura rara (1 %, cada uno tira la suya; monturas/monturas.lua)
			Monturas.tirar(p, "Gorruk Rompehielos")
		end
	end
	-- la pista del faro es progreso de misión, no botín: también para quien golpeó al jefe y murió
	local pista = {}
	for _, nombre in pairs(inst.participantes) do
		pista[nombre] = true
	end
	for _, p in ipairs(vivos) do
		pista[p:getName()] = true
	end
	for nombre in pairs(pista) do
		local p = Player(nombre)
		if p and Pistas then -- pista del faro (pistas_faro.lua): registro de envíos, una vez por personaje
			Pistas.dar(p, "registro")
		end
	end
	BotinDados.repartir({ jefe = "Gorruk Rompehielos", inst = inst.id, origen = "Botín de Gorruk Rompehielos", jugadores = vivos,
		pool = BOTIN, piezas = BotinDados.cuantas(inst.tamano) })
end

local muerte = CreatureEvent("GorrukMuerte")
function muerte.onDeath(creature)
	local copia = porMonstruo[creature:getId()]
	local inst = copia and instancias[copia]
	porMonstruo[creature:getId()] = nil
	if not inst then
		return true
	end
	inst.estado = "DERROTA"
	inst.marcas = {}
	Avisos.limpiarEncuentro(encuentro(inst))
	barrera(inst, "trono", false)
	for _, o in ipairs(vivos(inst.guardia)) do
		o:remove()
	end
	inst.hecho.gorruk = true
	objetivos(inst)
	local j = miembrosEnLinea(inst)
	Cine.dialogo(j, "Gorruk Rompehielos", GORRUK_LOOK, "La montaña... recordará... a los Colmillos...", 3000)
	Cine.escena(j, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(j, "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	Gorruk.recompensar(inst)
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, pos(copia, P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	if DungeonAdmin then DungeonAdmin.completada("gorruk", inst) end
	avisarGrupo(inst, "Gorruk Rompehielos ha caído. El portal de salida está abierto (el salón se cierra en 1 minuto).")
	return true
end
muerte:register()

-- Administrador de instancias ----------------------------------------------------------------------------------------
local function crear(nombre, rel, copia)
	local m = DungeonBalance.crear("gorruk", nombre, pos(copia, rel), false, true)
	return m and m:getId()
end

local function poblar(inst)
	local c = inst.copia
	inst.galeria, inst.trolls = {}, {}
	inst.grietas = {}
	for i, rel in ipairs(P.pozo.grietas) do
		inst.grietas[i] = rel
	end
	for _, rel in ipairs(P.galeria.berserkers) do
		inst.galeria[#inst.galeria + 1] = crear("Orco Berserker", rel, c)
	end
	for _, rel in ipairs(P.galeria.chamanes) do
		inst.galeria[#inst.galeria + 1] = crear("Chaman Orco", rel, c)
	end
	for _, rel in ipairs(P.pozo.trolls) do
		inst.trolls[#inst.trolls + 1] = crear("Troll de Escarcha", rel, c)
	end
	inst.rompehieloId = crear("Rompehielo", P.pozo.rompehielo, c)
	inst.gorrukId = crear("Gorruk Rompehielos", P.gorruk, c)
	if inst.gorrukId then
		porMonstruo[inst.gorrukId] = c
	end
	barrera(inst, "galeria", true)
	barrera(inst, "trono", true)
end

-- Saca a los jugadores, borra criaturas y objetos movibles y libera la copia.
-- ponytail: recorre las 1.560 casillas de la copia; basta para 4 copias.
local function cerrar(copia, motivo)
	local inst = instancias[copia]
	for dy = 0, CFG.ALTO - 1 do
		for dx = 0, CFG.ANCHO - 1 do
			local tile = Tile(pos(copia, { dx, dy }))
			if tile then
				for _, c in ipairs(tile:getCreatures() or {}) do
					if c:isPlayer() then
						if motivo then
							aviso(c, motivo)
						end
						alTemplo(c)
					else
						c:remove()
					end
				end
				for _, item in ipairs(tile:getItems() or {}) do
					local id = item:getId()
					if item:getType():isMovable() or item:getActionId() == CFG.AID_SALIDA or id == CFG.ITEM_BARRERA then
						item:remove()
					end
				end
			end
		end
	end
	if inst then
		porMonstruo[inst.gorrukId or 0] = nil
		Avisos.limpiarEncuentro(encuentro(inst))
	end
	instancias[copia] = nil
end

local function abrir(copia, lider)
	local inst = {
		id = siguienteId, copia = copia, lider = lider:getGuid(), miembros = {}, participantes = {},
		inicio = ahora(), estado = "ESPERA", marcas = {}, guardia = {},
		hecho = { galeria = false, pozo = false, gorruk = false },
	}
	siguienteId = siguienteId + 1
	cerrar(copia)
	instancias[copia] = inst
	poblar(inst)
	return inst
end

local function instanciaDe(player)
	for _, inst in pairs(instancias) do
		if inst.miembros[player:getGuid()] then
			return inst
		end
	end
	return nil
end

-- Morir te saca del dungeon para siempre (decisión del usuario, 23-oct): el jugador deja de ser miembro, así que ya no
-- recibe cinemáticas ni avisos de la copia y el portal no lo devuelve a ella.
local muerteJugador = CreatureEvent("GorrukMuerteJugador")
function muerteJugador.onDeath(player)
	local inst = instanciaDe(player)
	if inst then
		inst.miembros[player:getGuid()] = nil
	end
	return true
end
muerteJugador:register()

local registroMuerte = CreatureEvent("GorrukMuerteLogin")
function registroMuerte.onLogin(player)
	player:registerEvent("GorrukMuerteJugador")
	return true
end
registroMuerte:register()

local function meter(inst, player)
	inst.miembros[player:getGuid()] = player:getName()
	player:teleportTo(pos(inst.copia, P.entrada))
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	local yo = player:getId()
	addEvent(function()
		local p = Player(yo)
		if p then
			Cine.escena({ p }, { { en = 0, franjas = true }, { en = 300, titulo = { NOMBRE, "Mazmorra · de 2 a 4 aventureros", 4200 } }, { en = 4600, franjas = false } })
			objetivos(inst)
		end
	end, 600)
end

local function mapaListo()
	local t = Tile(pos(1, P.entrada))
	return t and t:getGround() ~= nil
end

-- El buscador solo la ofrece cuando el mapa de las Tierras Altas está publicado.
function Gorruk.disponible()
	return mapaListo()
end

function Gorruk.copiasActivas()
	local n = 0
	for _ in pairs(instancias) do
		n = n + 1
	end
	return n
end

function Gorruk.entrar(grupo)
	if DungeonAdmin then DungeonAdmin.entrada("gorruk") end
	if not mapaListo() then
		for _, m in ipairs(grupo) do
			aviso(m, "El salón de Gorruk todavía no está abierto.")
		end
		return
	end
	for copia = 1, CFG.COPIAS do
		if not instancias[copia] then
			local inst = abrir(copia, grupo[1])
			inst.tamano = #grupo -- cuántas piezas suelta Gorruk (BotinDados.cuantas)
			logger.info("[Gorruk] copia {} abierta por {} ({} jugadores)", copia, grupo[1]:getName(), #grupo)
			for _, m in ipairs(grupo) do
				meter(inst, m)
				aviso(m, "Entras en el salón de Gorruk. Escribe !salir para volver a Vigilia.")
			end
			return
		end
	end
	for _, m in ipairs(grupo) do
		aviso(m, "El salón de Gorruk está lleno. Prueba en unos minutos.")
	end
end

-- !salir (cripta.lua) pregunta aquí antes de decir que no estás en ningún dungeon.
function Gorruk.salir(player)
	if copiaDe(player:getPosition()) then
		alTemplo(player)
		return true
	end
	return false
end

local function revisarObjetivos(inst)
	if not inst.hecho.galeria and #vivos(inst.galeria) == 0 then
		inst.hecho.galeria = true
		barrera(inst, "galeria", false)
		objetivos(inst)
		avisarGrupo(inst, "La galería está despejada. El paso al pozo helado se abre.")
	end
	if inst.hecho.galeria and not inst.hecho.pozo and #vivos(inst.trolls) == 0 and not Creature(inst.rompehieloId or 0) then
		inst.hecho.pozo = true
		if inst.aullido then
			Avisos.cancelar(inst.aullido.aviso)
			inst.aullido = nil
		end
		barrera(inst, "trono", false)
		objetivos(inst)
		Cine.dialogo(miembrosEnLinea(inst), "Gorruk Rompehielos", GORRUK_LOOK, "¿Rompehielo? Inútil. Vengan, entonces. El trono los espera.", 3500)
	end
end

local function tickInstancia(copia, inst)
	if ahora() - inst.inicio > CFG.DURACION then
		return cerrar(copia, "Se acabó el tiempo del salón de Gorruk.")
	end
	if inst.terminadaEn and ahora() - inst.terminadaEn > CFG.ESPERA_FIN then
		return cerrar(copia, "El salón se cierra.")
	end
	if #dentro(inst) == 0 then
		inst.vaciaDesde = inst.vaciaDesde or ahora()
		if ahora() - inst.vaciaDesde > CFG.VACIA_MAX then
			return cerrar(copia)
		end
	else
		inst.vaciaDesde = nil
	end
	revisarObjetivos(inst)
	if inst.hecho.galeria and not inst.hecho.pozo then
		tickPozo(inst)
	end
	if inst.hecho.pozo then
		tickGorruk(inst)
	end
end

function Gorruk.tick()
	for copia, inst in pairs(instancias) do
		local ok, err = pcall(tickInstancia, copia, inst)
		if not ok then
			logger.error("[Gorruk] copia {}: {}", copia, err)
		end
	end
	addEvent(Gorruk.tick, CFG.TICK)
end

-- Ficha para la ventana de entrada (sala_dungeon.lua) y el buscador de grupo (buscador.lua)
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 16, 20 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Gorruk Rompehielos se sentó en el fondo de Hondahierro como si la montaña fuera suya.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Orco Berserker", { lookType = 8 } },
		{ "Chaman Orco", { lookType = 6 } },
		{ "Rompehielo", { lookType = 257 } },
	},
	jefe = { "Gorruk Rompehielos", { lookType = GORRUK_LOOK }, "Pisotón en cruz · estalactitas · llama a su guardia" },
	encuentros = { "La galería de los esclavistas", "El pozo helado", "El trono de Gorruk" },
	botin = {},
	entrar = function(grupo)
		Gorruk.entrar(grupo)
	end,
}
for voc, lista in pairs(BOTIN) do
	FICHA.botin[voc] = {}
	for _, pieza in ipairs(lista) do
		FICHA.botin[voc][#FICHA.botin[voc] + 1] = { pieza[1], 1 }
	end
end
Gorruk.FICHA = FICHA

-- Eventos -------------------------------------------------------------------------------------------------------------
local arranque = GlobalEvent("GorrukArranque")
function arranque.onStartup()
	local tile = Tile(CFG.PORTAL)
	if tile and tile:getGround() and not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	addEvent(Gorruk.tick, CFG.TICK)
	return true
end
arranque:register()

local portal = MoveEvent()
function portal.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		local propia = instanciaDe(player)
		if propia then -- vuelve a su instancia (tras !salir o la salida; quien muere ya no es miembro)
			meter(propia, player)
		else
			Sala.pedir(player, FICHA)
		end
	end
	return true
end
portal:type("stepin")
portal:aid(CFG.AID_PORTAL)
portal:register()

local salida = MoveEvent()
function salida.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		alTemplo(player)
	end
	return true
end
salida:type("stepin")
salida:aid(CFG.AID_SALIDA)
salida:register()

local login = CreatureEvent("GorrukLogin")
function login.onLogin(player)
	local copia = copiaDe(player:getPosition())
	if copia then
		local inst = instancias[copia]
		if not inst or not inst.miembros[player:getGuid()] then
			alTemplo(player)
		end
	end
	return true
end
login:register()

-- !gorruk galeria | pozo | gorruk N: SOLO PRUEBAS (Prueba Uno/Dos), quitar antes de abrir como !fortaleza y !trono.
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local prueba = TalkAction("!gorruk")
function prueba.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] then
		return false
	end
	local inst = instanciaDe(player)
	if not inst then
		aviso(player, "Primero entra al salón de Gorruk por el portal.")
		return false
	end
	local que, n = param:match("^(%a+)%s*(%d*)$")
	if que == "galeria" then
		for _, c in ipairs(vivos(inst.galeria)) do
			c:remove()
		end
	elseif que == "pozo" then
		for _, c in ipairs(vivos(inst.trolls)) do
			c:remove()
		end
		local r = Creature(inst.rompehieloId or 0)
		if r then
			r:remove()
		end
	elseif que == "gorruk" and tonumber(n) then
		local g = Creature(inst.gorrukId or 0)
		if g then
			g:addHealth(math.max(1, math.floor(g:getMaxHealth() * math.min(100, tonumber(n)) / 100)) - g:getHealth())
			aviso(player, ("Gorruk: %d / %d."):format(g:getHealth(), g:getMaxHealth()))
		end
	else
		aviso(player, "Uso: !gorruk galeria | pozo | gorruk 40")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
