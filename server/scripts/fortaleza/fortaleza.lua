-- La Fortaleza de los Bandidos: dungeon del área 1-10 (Bosque del Tuerto). Diseño: vault OT-MMO/area-1-10.
-- Copias del mapa: tools/map-editor/scripts/construir_fortaleza.mts (mismas coordenadas relativas que P).
-- Se entra por la sala de entrada (sala_dungeon.lua): ventana del grupo, «Listo» y cuenta atrás.
--
-- Tres encuentros en orden; cada sala está cerrada con una barrera hasta despejar la anterior:
--   1. El patio de guardia: veteranos, arqueros y el sargento Garra.
--   2. La perrera: dos perros de guerra y el Domador, que cada 15 s canaliza un «Silbido» (¡INTERRUMPE!: el Golpe
--      Aturdidor del Guardián lo corta); si termina, abre dos jaulas y salen dos perros más (hasta 4).
--   3. El salón de Varg el Tuerto: «Hacha giratoria» cada ~13 s (casillas marcadas 5×5 a su alrededor, 2,5 s para
--      salir; el golpe usa las MISMAS casillas que se ven) y al 50 % llama a su jauría (2 perros).
-- Botín sin límite de veces: oro y cuero para cada uno y 2-3 piezas de equipo para el grupo, a dados (botin_dados.lua).
-- Todo lo mueve UN reloj de 500 ms (Fortaleza.tick), como la Cripta.

Fortaleza = {}

local CFG = {
	COPIAS = 4,
	ORIGEN = { x = 1810, y = 1180, z = 7 }, -- construir_fortaleza.mts puso 1590; rehacer_vigilia.mts las movió 220 al este
	PASO_Y = 64,
	ANCHO = 60, ALTO = 30,
	PORTAL = Position(1178, 1400, 7), -- explanada delante del portón de la fortaleza (Bosque del Tuerto)
	AID_PORTAL = 45101,
	AID_SALIDA = 45102,
	ITEM_PORTAL = 1949,
	ITEM_BARRERA = 25798, -- «energy barrier», como el sello de la Cripta
	RADIO_GRUPO = 5,
	MAX_GRUPO = 4,
	DURACION = 40 * 60 * 1000,
	VACIA_MAX = 5 * 60 * 1000,
	ESPERA_FIN = 60 * 1000,
	TICK = 500,
	SILBIDO_CADA = 15000, SILBIDO_MS = 3000,
	HACHA_CADA = 13000, HACHA_MS = 2500, HACHA_PCT = { 30, 40 },
}

local P = {
	entrada = { 3, 15 }, salida = { 56, 10 }, varg = { 54, 15 },
	patio = { veteranos = { { 10, 9 }, { 10, 21 }, { 17, 12 } }, arqueros = { { 19, 20 } }, sargento = { 21, 15 } },
	-- dos perros sueltos; el resto espera en las jaulas y sale de dos en dos con cada Silbido que no se interrumpe
	perrera = { perros = { { 30, 12 }, { 30, 18 } }, jaulas = { { 30, 2 }, { 34, 27 }, { 38, 2 }, { 30, 27 } }, domador = { 36, 15 } },
	jauria = { { 45, 5 }, { 45, 25 } },
	pasos = { patio = 25, salon = 41, y0 = 14, y1 = 16 },
	salon = { x0 = 42, y0 = 3, x1 = 57, y1 = 26 }, -- interior del salón (dentro del muro)
	perreraR = { x0 = 26, y0 = 1, x1 = 40, y1 = 28 },
}
local VARG_LOOK = 129
local NOMBRE = "La Fortaleza de los Bandidos"

local instancias = {} -- [copia] = estado
local porMonstruo = {} -- [id de Varg] = copia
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
	return "fortaleza:" .. inst.id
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
		{ "Despeja el patio de guardia", inst.hecho.patio },
		{ "Calla a la perrera", inst.hecho.perrera },
		{ "Derrota a Varg el Tuerto", inst.hecho.varg },
	})
end

-- Barrera en un paso entre salas (cual = "patio" | "salon"). Al cerrar el salón con la pelea empezada, quien esté
-- en el paso queda DENTRO (al este); en el patio, del lado de la sala de antes.
local function barrera(inst, cual, si)
	for y = P.pasos.y0, P.pasos.y1 do
		local p = pos(inst.copia, { P.pasos[cual], y })
		local t = Tile(p)
		local b = t and t:getItemById(CFG.ITEM_BARRERA)
		if si and t and not b then
			-- quien esté justo en el paso se queda del lado de la sala de antes
			local lado = cual == "salon" and 1 or -1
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
				p:sendMagicEffect(CONST_ME_GROUNDSHAKER)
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

-- Encuentro 2: el Silbido del Domador ----------------------------------------------------------------------
local function tickPerrera(inst)
	local domador = Creature(inst.domadorId or 0)
	if not domador then
		return
	end
	local jugadores = {}
	for _, j in ipairs(dentro(inst)) do
		if enRect(inst.copia, j:getPosition(), P.perreraR) then
			jugadores[#jugadores + 1] = j
		end
	end
	if #jugadores == 0 then
		return
	end
	if inst.silbido then
		if ahora() >= inst.silbido.fin then
			Combate.quitarInterrumpible(domador)
			Avisos.cancelar(inst.silbido.aviso)
			inst.silbido = nil
			inst.proximoSilbido = ahora() + CFG.SILBIDO_CADA
			local sueltos = 0
			for _ = 1, 2 do
				local rel = table.remove(inst.jaulas, 1)
				local perro = rel and Game.createMonster("Perro de Guerra", pos(inst.copia, rel), false, true)
				if perro then
					inst.perros[#inst.perros + 1] = perro:getId()
					perro:getPosition():sendMagicEffect(CONST_ME_POFF)
					sueltos = sueltos + 1
				end
			end
			domador:say("\161A ellos!", TALKTYPE_MONSTER_YELL)
			if sueltos > 0 then
				avisarGrupo(inst, "El Domador terminó su silbido: dos perros más salen de las jaulas.")
			end
		end
		return
	end
	if ahora() < (inst.proximoSilbido or 0) or #inst.jaulas == 0 then
		return
	end
	local id = Avisos.anunciar({ encuentro = encuentro(inst), tipo = "INTERRUMPE", habilidad = "Silbido del Domador", ms = CFG.SILBIDO_MS, jugadores = miembrosEnLinea(inst) })
	inst.silbido = { fin = ahora() + CFG.SILBIDO_MS, aviso = id }
	domador:say("*silba*", TALKTYPE_MONSTER_SAY)
	Combate.registrarInterrumpible(domador, function(fuente)
		if not inst.silbido then
			return false
		end
		Avisos.cancelar(inst.silbido.aviso)
		inst.silbido = nil
		inst.proximoSilbido = ahora() + CFG.SILBIDO_CADA
		domador:getPosition():sendMagicEffect(CONST_ME_STUN)
		avisarGrupo(inst, ("%s interrumpió el silbido del Domador."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

-- Encuentro 3: Varg el Tuerto --------------------------------------------------------------------------------
local function jugadoresEnSalon(inst)
	local lista = {}
	for _, j in ipairs(dentro(inst)) do
		if enRect(inst.copia, j:getPosition(), P.salon) and j:getHealth() > 0 then
			lista[#lista + 1] = j
		end
	end
	return lista
end

local function hacha(inst, varg)
	local c = varg:getPosition()
	local casillas = {}
	for dy = -2, 2 do
		for dx = -2, 2 do
			if dx ~= 0 or dy ~= 0 then
				local p = Position(c.x + dx, c.y + dy, c.z)
				local t = Tile(p)
				if t and t:getGround() then
					casillas[#casillas + 1] = p
				end
			end
		end
	end
	Avisos.anunciar({ encuentro = encuentro(inst), tipo = "MUEVETE", habilidad = "Hacha Giratoria", ms = CFG.HACHA_MS, jugadores = miembrosEnLinea(inst) })
	varg:say("\161Gira, hacha!", TALKTYPE_MONSTER_YELL)
	local vargId = varg:getId()
	marcar(inst, casillas, CFG.HACHA_MS, function(j)
		local v = Creature(vargId)
		Combate.golpe(v or j, j, CFG.HACHA_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_DRAWBLOOD, {})
	end)
end

local function jauria(inst, varg)
	inst.jauriaLlamada = true
	Cine.dialogo(miembrosEnLinea(inst), "Varg el Tuerto", VARG_LOOK, "¡A mí, perros! ¡Destrócenlos!", 3000)
	for _, rel in ipairs(P.jauria) do
		local perro = Game.createMonster("Perro de Guerra", pos(inst.copia, rel), false, true)
		if perro then
			inst.jauria[#inst.jauria + 1] = perro:getId()
			pos(inst.copia, rel):sendMagicEffect(CONST_ME_TELEPORT)
		end
	end
	Avisos.secundario({ encuentro = encuentro(inst), texto = "Varg llama a su jauría", ms = 3000, jugadores = miembrosEnLinea(inst) })
end

local function reiniciarVarg(inst, varg)
	inst.estado = "ESPERA"
	inst.marcas = {}
	Avisos.limpiarEncuentro(encuentro(inst))
	for _, perro in ipairs(vivos(inst.jauria)) do
		perro:remove()
	end
	inst.jauria = {}
	inst.jauriaLlamada = false
	if varg then
		varg:addHealth(varg:getMaxHealth() - varg:getHealth())
		varg:teleportTo(pos(inst.copia, P.varg))
	end
	barrera(inst, "salon", false)
	avisarGrupo(inst, "Varg se ríe de ustedes y vuelve a su trono.")
end

local function tickVarg(inst)
	local varg = Creature(inst.vargId or 0)
	if not varg then
		return
	end
	if inst.estado == "ESPERA" then
		if not inst.presentado and #jugadoresEnSalon(inst) > 0 then
			inst.presentado = true
			Cine.dialogo(miembrosEnLinea(inst), "Varg el Tuerto", VARG_LOOK, "¿Vienen a pagar el peaje? Lo cobro en sangre.", 3500)
		end
		return
	end
	if #jugadoresEnSalon(inst) == 0 then
		inst.vacioSalon = inst.vacioSalon or ahora()
		if ahora() - inst.vacioSalon > 3000 then
			inst.vacioSalon = nil
			return reiniciarVarg(inst, varg)
		end
		return
	end
	inst.vacioSalon = nil
	if not inst.jauriaLlamada and varg:getHealth() <= varg:getMaxHealth() / 2 then
		jauria(inst, varg)
	end
	if ahora() >= (inst.proximaHacha or 0) then
		inst.proximaHacha = ahora() + CFG.HACHA_CADA
		hacha(inst, varg)
	end
	procesarMarcas(inst)
end

local vargDanio = CreatureEvent("VargDanio")
function vargDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = instancias[porMonstruo[creature:getId()] or 0]
	if not inst or primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker and attacker:isPlayer() then
		inst.participantes[attacker:getGuid()] = attacker:getName()
	end
	if inst.estado == "ESPERA" then
		inst.estado = "COMBATE"
		inst.proximaHacha = ahora() + 6000
		barrera(inst, "salon", true)
		Avisos.temporizador({ encuentro = encuentro(inst), habilidad = "Hacha Giratoria", ms = 6000, jugadores = miembrosEnLinea(inst) })
		avisarGrupo(inst, "La puerta del salón se cierra detrás de ustedes.")
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
vargDanio:register()

-- Botín ------------------------------------------------------------------------------------------------------
-- [vocación] = { { objeto, nombre en español } }, respetando el tipo de armadura de cada clase (equipo/equipo.lua).
-- Calidad: la tira Equipo con las probabilidades de otmmo_calidades (panel); los bonus de cada pieza también son del panel.
-- El equipo legendario queda para las raids.
local BOTIN = {
	[4] = { { 3316, "hacha de bandido" }, { 3409, "escudo de acero" }, { 3359, "armadura de latón" }, { 3351, "yelmo de acero" }, { 3372, "grebas de latón" } },
	[2] = { { 3070, "vara de luz de luna" }, { 7991, "túnica de mago" }, { 7992, "sombrero de mago" }, { 3401, "calzas élficas" } },
	[1] = { { 3075, "varita de aliento de dragón" }, { 7991, "túnica de mago" }, { 7992, "sombrero de mago" }, { 3401, "calzas élficas" } },
	[3] = { { 7438, "arco élfico" }, { 3571, "capa de explorador" }, { 3575, "capucha de guardabosques" }, { 8095, "pantalones de explorador" } },
}
BOTIN[11] = BOTIN[1] -- Brujo: viste tela y usa varita, como el Hechicero
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "Fortaleza de los Bandidos", { pieza[1] } })
	end
end
local ORO, CUERO = 3031, 5878

local function entregar(player, id, cantidad, inst)
	local item = player:addItem(id, cantidad, false)
	if not item then
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, 'Varg el Tuerto', %d, %d, %d)")
		:format(player:getGuid(), inst.id, id, cantidad, os.time()))
	return item
end

-- Solo cobran los que siguen vivos dentro de la copia (morir te saca de inst.miembros). Oro y cuero para cada uno; el
-- equipo, 2 o 3 piezas para el grupo, se tira a dados (botin_dados.lua).
function Fortaleza.recompensar(inst)
	local vivos = dentro(inst)
	for _, p in ipairs(vivos) do
		entregar(p, ORO, math.random(60, 140), inst)
		entregar(p, CUERO, math.random(1, 3), inst)
		p:save()
		aviso(p, "Tu botín de Varg el Tuerto: monedas de oro y cuero. El equipo se reparte a dados.")
	end
	BotinDados.repartir({ jefe = "Varg el Tuerto", inst = inst.id, origen = "Botín de Varg el Tuerto", jugadores = vivos,
		pool = BOTIN, piezas = BotinDados.cuantas(inst.tamano) })
end

local vargMuerte = CreatureEvent("VargMuerte")
function vargMuerte.onDeath(creature)
	local copia = porMonstruo[creature:getId()]
	local inst = copia and instancias[copia]
	porMonstruo[creature:getId()] = nil
	if not inst then
		return true
	end
	inst.estado = "DERROTA"
	inst.marcas = {}
	Avisos.limpiarEncuentro(encuentro(inst))
	barrera(inst, "salon", false)
	for _, perro in ipairs(vivos(inst.jauria)) do
		perro:remove()
	end
	inst.hecho.varg = true
	objetivos(inst)
	local j = miembrosEnLinea(inst)
	Cine.dialogo(j, "Varg el Tuerto", VARG_LOOK, "El bosque... ya no... es mío...", 3000)
	Cine.escena(j, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(j, "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	Fortaleza.recompensar(inst)
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, pos(copia, P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	avisarGrupo(inst, "Varg el Tuerto ha caído. El portal de salida está abierto (la fortaleza se cierra en 1 minuto).")
	return true
end
vargMuerte:register()

-- Administrador de instancias ------------------------------------------------------------------------------
local function crear(nombre, rel, copia)
	local m = Game.createMonster(nombre, pos(copia, rel), false, true)
	return m and m:getId()
end

local function poblar(inst)
	local c = inst.copia
	inst.patio, inst.perros = {}, {}
	inst.jaulas = {} -- copia: cada Silbido saca dos (LuaJIT no tiene table.unpack)
	for i, rel in ipairs(P.perrera.jaulas) do
		inst.jaulas[i] = rel
	end
	for _, rel in ipairs(P.patio.veteranos) do
		inst.patio[#inst.patio + 1] = crear("Bandido Veterano", rel, c)
	end
	for _, rel in ipairs(P.patio.arqueros) do
		inst.patio[#inst.patio + 1] = crear("Arquero Bandido", rel, c)
	end
	inst.patio[#inst.patio + 1] = crear("Sargento Garra", P.patio.sargento, c)
	for _, rel in ipairs(P.perrera.perros) do
		inst.perros[#inst.perros + 1] = crear("Perro de Guerra", rel, c)
	end
	inst.domadorId = crear("Domador de Perros", P.perrera.domador, c)
	inst.vargId = crear("Varg el Tuerto", P.varg, c)
	if inst.vargId then
		porMonstruo[inst.vargId] = c
	end
	barrera(inst, "patio", true)
	barrera(inst, "salon", true)
end

-- Saca a los jugadores, borra criaturas y objetos movibles y libera la copia.
-- ponytail: recorre las 1.800 casillas de la copia; basta para 4 copias.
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
		porMonstruo[inst.vargId or 0] = nil
		Avisos.limpiarEncuentro(encuentro(inst))
	end
	instancias[copia] = nil
end

local function abrir(copia, lider)
	local inst = {
		id = siguienteId, copia = copia, lider = lider:getGuid(), miembros = {}, participantes = {},
		inicio = ahora(), estado = "ESPERA", marcas = {}, jauria = {},
		hecho = { patio = false, perrera = false, varg = false },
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
local muerteJugador = CreatureEvent("FortalezaMuerteJugador")
function muerteJugador.onDeath(player)
	local inst = instanciaDe(player)
	if inst then
		inst.miembros[player:getGuid()] = nil
	end
	return true
end
muerteJugador:register()

local registroMuerte = CreatureEvent("FortalezaMuerteLogin")
function registroMuerte.onLogin(player)
	player:registerEvent("FortalezaMuerteJugador")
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

function Fortaleza.entrar(grupo)
	for copia = 1, CFG.COPIAS do
		if not instancias[copia] then
			local inst = abrir(copia, grupo[1])
			inst.tamano = #grupo -- cuántas piezas suelta Varg (BotinDados.cuantas)
			logger.info("[Fortaleza] copia {} abierta por {} ({} jugadores)", copia, grupo[1]:getName(), #grupo)
			for _, m in ipairs(grupo) do
				meter(inst, m)
				aviso(m, "Entras en la Fortaleza de los Bandidos. Escribe !salir para volver a Vigilia.")
			end
			return
		end
	end
	for _, m in ipairs(grupo) do
		aviso(m, "La fortaleza está llena. Prueba en unos minutos.")
	end
end

-- !salir (cripta.lua) pregunta aquí antes de decir que no estás en ningún dungeon.
function Fortaleza.salir(player)
	if copiaDe(player:getPosition()) then
		alTemplo(player)
		return true
	end
	return false
end

local function revisarObjetivos(inst)
	if not inst.hecho.patio and #vivos(inst.patio) == 0 then
		inst.hecho.patio = true
		barrera(inst, "patio", false)
		objetivos(inst)
		avisarGrupo(inst, "El patio está despejado. La empalizada de la perrera se abre.")
	end
	if inst.hecho.patio and not inst.hecho.perrera and #vivos(inst.perros) == 0 and not Creature(inst.domadorId or 0) then
		inst.hecho.perrera = true
		if inst.silbido then
			Avisos.cancelar(inst.silbido.aviso)
			inst.silbido = nil
		end
		barrera(inst, "salon", false)
		objetivos(inst)
		Cine.dialogo(miembrosEnLinea(inst), "Varg el Tuerto", VARG_LOOK, "¿Mis perros? Vengan, entonces. El salón los espera.", 3500)
	end
end

local function tickInstancia(copia, inst)
	if ahora() - inst.inicio > CFG.DURACION then
		return cerrar(copia, "Se acabó el tiempo de la fortaleza.")
	end
	if inst.terminadaEn and ahora() - inst.terminadaEn > CFG.ESPERA_FIN then
		return cerrar(copia, "La fortaleza se cierra.")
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
	if inst.hecho.patio and not inst.hecho.perrera then
		tickPerrera(inst)
	end
	if inst.hecho.perrera then
		tickVarg(inst)
	end
end

function Fortaleza.tick()
	for copia, inst in pairs(instancias) do
		local ok, err = pcall(tickInstancia, copia, inst)
		if not ok then
			logger.error("[Fortaleza] copia {}: {}", copia, err)
		end
	end
	addEvent(Fortaleza.tick, CFG.TICK)
end

-- Ficha para la ventana de entrada (sala_dungeon.lua)
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 8, 12 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Varg el Tuerto cobra peaje en el paso del bosque. Quien no paga, se queda.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Bandido Veterano", { lookType = 129, lookHead = 114, lookBody = 40, lookLegs = 114, lookFeet = 95, lookAddons = 1 } },
		{ "Arquero Bandido", { lookType = 129, lookHead = 60, lookBody = 114, lookLegs = 114, lookFeet = 116, lookAddons = 1 } },
		{ "Perro de Guerra", { lookType = 3 } },
	},
	jefe = { "Varg el Tuerto", { lookType = VARG_LOOK, lookHead = 114, lookBody = 94, lookLegs = 114, lookFeet = 114, lookAddons = 3 }, "Hacha giratoria · llama a su jauría" },
	encuentros = { "El patio de guardia", "La perrera", "El salón de Varg" },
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
	addEvent(Fortaleza.tick, CFG.TICK)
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

local login = CreatureEvent("FortalezaLogin")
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

-- !fortaleza patio | perrera | varg N: SOLO PRUEBAS (Prueba Uno/Dos), quitar antes de abrir como !trono y !vidarey.
-- Mata lo que queda de una sala o deja a Varg en N % de vida, para probar el recorrido sin un grupo real.
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local prueba = TalkAction("!fortaleza")
function prueba.onSay(player, words, param)
	if not PROBADORES[player:getName()] then
		return false
	end
	local inst = instanciaDe(player)
	if not inst then
		aviso(player, "Primero entra a la fortaleza por el portal.")
		return false
	end
	local que, n = param:match("^(%a+)%s*(%d*)$")
	if que == "patio" or que == "perrera" then
		for _, c in ipairs(vivos(que == "patio" and inst.patio or inst.perros)) do
			c:remove()
		end
		if que == "perrera" then
			local d = Creature(inst.domadorId or 0)
			if d then
				d:remove()
			end
		end
	elseif que == "varg" and tonumber(n) then
		local v = Creature(inst.vargId or 0)
		if v then
			v:addHealth(math.max(1, math.floor(v:getMaxHealth() * math.min(100, tonumber(n)) / 100)) - v:getHealth())
			aviso(player, ("Varg: %d / %d."):format(v:getHealth(), v:getMaxHealth()))
		end
	else
		aviso(player, "Uso: !fortaleza patio | perrera | varg 40")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
