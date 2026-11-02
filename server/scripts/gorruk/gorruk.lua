-- El salón de Gorruk v2: dungeon INSTANCIADA de las Tierras Altas (nivel 16-20, de 2 a 4). Diseño: vault
-- OT-MMO/dungeons/gorruk-v2.md (reglas D1-D40 de reglas-dungeons.md). Plantilla: server/world/instancias/gorruk.otbm,
-- hecha por tools/map-editor/scripts/construir_gorruk_v2.mts, que también escribe los puntos en gorruk/plano.lua
-- (GorrukPlano). La administración común (huecos, grupo, packs enlazados, barreras, luces, hogueras, caer y reaparecer,
-- cierre, rescate, bono diario) está en dungeon.lua; los trozos de encuentro, en dungeon_kit.lua. Aquí solo lo propio.
-- Se entra por el portal del Salón del Rompehielos (fondo de la mina de Hondahierro, sala_dungeon.lua) o el buscador.
--
-- Recorrido (3 secciones, D2):
--   1. z9 · Las galerías de los esclavistas: P1 (mineros y un berserker) → P2 en las celdas (berserkers y un chamán
--      con el «Ritual de los Colmillos», que hay que INTERRUMPIR) → [el esclavo encadenado abre el almacén de
--      lingotes: opcional, con cofre y una pista] → el patio de carga se abre → J1 Capataz Skarn: «¡Vagonetas!»
--      (carriles de 3 marcados de norte a sur, 2,5 s) y, al 50 %, «¡A picar!» (dos mineros por las bocas de la mina).
--      Al morir: la grieta helada se abre, hoguera del patio, luces del pozo. Botín menor personal (oro y mineral).
--   2. z10 · El Pozo Helado: P3 (trolls y un berserker) → P4 (trolls y un chamán) → el puente de hielo se abre →
--      J2 Rompehielo en la isla: «Aullido helado» (¡INTERRUMPE!; si termina, dos trolls salen de las grietas, hasta 4).
--      Al morir: el puente este a la escalera tallada, hoguera de la escalera, luces de la fragua. Botín: 1 pieza a
--      dados y oro.
--   3. z11 · Las fraguas: P5 (guerreros y un chamán) → P6 (berserkers y un lancero) → el trono se abre → J3 Gorruk
--      Rompehielos: «Pisotón» en cruz, «Estalactitas» bajo los jugadores y, al 50 %, su guardia sale de los cuarteles.
--      Al morir: portal de salida, botín a dados, montura (1 %), pista del faro (registro de envíos), bono diario.
-- Morir dentro NO te saca (decisión del usuario, 23-oct): reapareces en la última hoguera encendida, debilitado.

Gorruk = {}

local CFG = {
	PORTAL = Position(1640, 1121, 10), -- Salón del Rompehielos (construccion.json: tierras_altas.portal_gorruk)
	AID_PORTAL = 45111, AID_SALIDA = 45112, AID_ESCLAVO = 45113, AID_PUERTA = 45114, AID_COFRE = 45115, AID_BARRIL = 45116,
	ITEM_PORTAL = 1949, PUERTA = 6256, PUERTA_ABIERTA = 6257, COFRE = 2472, BARRIL = 2523,
	RADIO_GRUPO = 5, MAX_GRUPO = 4,
	DURACION = 45 * 60 * 1000, VACIA_MAX = 5 * 60 * 1000, ESPERA_FIN = 60 * 1000,
	VAGONETAS_CADA = 11000, VAGONETAS_MS = 2500, VAGONETAS_PCT = { 25, 35 },
	AULLIDO_CADA = 15000, AULLIDO_MS = 3000,
	PISOTON_CADA = 12000, PISOTON_MS = 2500, PISOTON_PCT = { 30, 40 },
	ESTALACTITAS_CADA = 9000, ESTALACTITAS_MS = 2500, ESTALACTITAS_PCT = { 20, 25 },
	RITUAL = { nombre = "Ritual de los Colmillos", cada = 14000, ms = 2500, pct = 25, frase = "*golpea el tambor de hueso*", grito = "\161Los Colmillos no caen!" },
	REINICIO_MS = 3000,
	BONO_STORAGE = 47111, SUB_BARRIL = 47120,
	-- copias viejas en el mapa principal (antes de instanciar): quien entre al juego dentro de ellas sale
	ANTIGUAS = { x0 = 1800, y0 = 960, x1 = 1851, y1 = 1133, z = 10 },
}
local NOMBRE = "El salón de Gorruk"
local GORRUK_LOOK, SKARN_LOOK, ROMPEHIELO_LOOK = 2, 59, 257

local function PL()
	return GorrukPlano -- gorruk/plano.lua (generado); los archivos se cargan en cualquier orden
end

local function ahora()
	return systemTime()
end

local aviso = function(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(t))
end

local porJefe = {} -- [id de criatura] = inst

-- Bono diario (decisión del usuario; mismo cálculo que la Fortaleza, fortaleza-v2.md §4): 0,225 × experiencia por hora
-- del tramo 10-20 (14 900/h) → ≈ 3 350 de nivel 16 a 20; la mitad de 21 a 23; desde 24 nada.
local function bonoXp(nivel)
	local factor = nivel <= 20 and 1 or (nivel <= 23 and 0.5 or 0)
	return math.floor(0.225 * 14900 * factor / 50 + 0.5) * 50
end
Gorruk.bonoXp = bonoXp

-- Botín ------------------------------------------------------------------------------------------------------------
-- [vocación] = { { objeto, nombre } }, respetando el tipo de armadura de cada clase (equipo/equipo.lua). Etapa B
-- (cierre, 23-oct): armaduras de nivel 17 y armas de nivel 19-20. J3 reparte 2-3 a dados; J2 1 a dados; J1 oro y
-- mineral (D29b).
local BOTIN = {
	[4] = { { 3323, "hacha enana" }, { 3317, "hacha bárbara" }, { 7462, "yelmo del norte" }, { 3357, "armadura de placas" }, { 3371, "grebas de caballero" }, { 7460, "escudo del norte" } },
	[2] = { { 3069, "vara necrótica" }, { 829, "máscara glaciar" }, { 8043, "manto del chamán" }, { 823, "faldón glaciar" } },
	[1] = { { 3072, "varita de la decadencia" }, { 829, "máscara glaciar" }, { 8043, "manto del chamán" }, { 823, "faldón glaciar" } },
	[3] = { { 3347, "lanza de caza" }, { 22129, "capucha de lobo" }, { 7463, "capa de mamut" }, { 7464, "calzones de mamut" }, { 7457, "botas de piel" } },
}
BOTIN[11] = BOTIN[1] -- Brujo: viste tela y usa varita, como el Hechicero
-- Pies, collar y anillo: para todas las clases (30-oct, botín por tramos; bonus en scripts/generar-items.py, DUNGEON_NUEVAS)
for _, voc in ipairs({ 1, 2, 3, 4 }) do
	for _, pieza in ipairs({ { 5461, "botas del salón helado" }, { 3015, "collar del Rompehielos" }, { 30279, "garra helada" } }) do
		table.insert(BOTIN[voc], pieza)
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, lista in pairs(BOTIN) do
	for _, pieza in ipairs(lista) do
		table.insert(EquipoFuentes, { "El salón de Gorruk", { pieza[1] } })
	end
end
local ORO, MINERAL, HIERRO = 3031, 5880, 3110

local function entregar(p, id, n, inst, jefe)
	return DungeonKit.entregar(p, id, n, inst, jefe)
end

-- Cobran los vivos dentro de la copia (los caídos en ese momento no: están en la hoguera).
local function botinJefe(inst, jefe, oro, mineral, hierro, piezas)
	local vivos = inst:vivos()
	for _, p in ipairs(vivos) do
		entregar(p, ORO, math.random(oro[1], oro[2]), inst, jefe)
		if mineral then
			entregar(p, MINERAL, math.random(mineral[1], mineral[2]), inst, jefe)
		end
		if hierro then
			entregar(p, HIERRO, math.random(hierro[1], hierro[2]), inst, jefe)
		end
		p:save()
		local cosas = mineral and hierro and "monedas de oro, mineral y hierro" or (mineral and "monedas de oro y mineral" or "monedas de oro")
		aviso(p, ("Tu botín de %s: %s.%s"):format(jefe, cosas, piezas > 0 and " El equipo se reparte a dados." or ""))
	end
	if piezas > 0 and #vivos > 0 then
		BotinDados.repartir({ jefe = jefe, inst = inst.id, origen = "Botín de " .. jefe, jugadores = vivos, pool = BOTIN, piezas = piezas })
	end
	return vivos
end

-- Gorruk: oro, mineral y hierro para cada uno, el equipo a dados (2-3; la montura rara sale del reparto: Monturas.JEFES) y la pista del faro
-- (progreso de misión, no botín: también para quien le pegó y está caído en la hoguera).
function Gorruk.recompensar(inst)
	botinJefe(inst, "Gorruk Rompehielos", { 150, 300 }, { 2, 5 }, { 1, 2 }, BotinDados.cuantas(inst.tamano))
	local pista = {}
	for _, nombre in pairs(inst.datos.participantes) do
		pista[nombre] = true
	end
	for _, p in ipairs(inst:dentro()) do
		pista[p:getName()] = true
	end
	for nombre in pairs(pista) do
		local p = Player(nombre)
		if p and Pistas then -- pista del faro (pistas_faro.lua): registro de envíos, una vez por personaje
			Pistas.dar(p, "registro")
		end
	end
end

-- Utilidades -------------------------------------------------------------------------------------------------------
local EMPUJE = { patio = { 1, 0 }, grieta = { 0, -1 }, puente = { 1, 0 }, escalera = { -1, 0 }, trono = { 1, 0 }, cuartelN = { 0, -1 }, cuartelS = { 0, 1 } }
local function barrera(inst, nombre, si)
	inst:barrera(nombre, PL().barreras[nombre], si, EMPUJE[nombre])
end

local function jefeMuerto(inst, clave)
	if Dungeon.jefeMuerto then -- plano sin niebla (dungeon.lua): tacha la marca del jefe
		pcall(Dungeon.jefeMuerto, inst, clave)
	end
end

-- J1 · Capataz Skarn ------------------------------------------------------------------------------------------------
-- «¡Vagonetas!»: 1 carril (2 con 3-4 jugadores) de 3 casillas de ancho, de punta a punta del patio; el primero, el de
-- un jugador al azar. Se ve todo el carril (D10) y hay 2,5 s para salir (los carriles miden 3: 1-2 pasos).
local function tickSkarn(inst)
	local K = DungeonKit
	local j, skarn = K.jefe(inst, "skarn")
	if not skarn or j.estado ~= "COMBATE" then
		K.presentar(inst, "skarn", "Capataz Skarn", SKARN_LOOK, "¿Quién soltó a estos? ¡A las vagonetas con ellos!")
		return
	end
	if K.vigilarArena(inst, "skarn", CFG.REINICIO_MS, function()
		barrera(inst, "patio", false)
		inst:avisar("Skarn escupe y vuelve a su sitio. El patio vuelve a abrirse.", true)
	end) then
		return
	end
	if not j.mina and skarn:getHealth() <= skarn:getMaxHealth() / 2 then
		j.mina = true
		skarn:say("\161A picar, gusanos! \161Y a estos, tambi\233n!", TALKTYPE_MONSTER_YELL)
		for _, r in ipairs(PL().adds.skarnMina) do
			K.add(inst, "Orco Minero", r, j.adds)
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "Dos mineros salen de las bocas de la mina", ms = 3000, jugadores = inst:vivos() })
	end
	if ahora() >= (j.proxima or 0) then
		j.proxima = ahora() + CFG.VAGONETAS_CADA
		local carriles, elegidos = PL().carriles, {}
		local en = inst:en(j.arena)
		local blanco = en[math.random(math.max(1, #en))]
		if blanco then
			local x = inst:rel(blanco:getPosition())
			for i, c in ipairs(carriles) do
				if x >= c.x0 and x <= c.x1 then
					elegidos[#elegidos + 1] = i
				end
			end
		end
		local n = #inst:vivos() >= 3 and 2 or 1
		local intentos = 0
		while #elegidos < n and intentos < 20 do
			intentos = intentos + 1
			local i = math.random(#carriles)
			local ya = false
			for _, e in ipairs(elegidos) do
				ya = ya or e == i
			end
			if not ya then
				elegidos[#elegidos + 1] = i
			end
		end
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "¡Vagonetas!", ms = CFG.VAGONETAS_MS, jugadores = inst:vivos() })
		skarn:say("\161Vagonetas!", TALKTYPE_MONSTER_YELL)
		local sid = skarn:getId()
		for _, i in ipairs(elegidos) do
			K.marcar(inst, K.rect(inst, carriles[i]), CFG.VAGONETAS_MS, function(v)
				Combate.golpe(Creature(sid) or v, v, CFG.VAGONETAS_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_HITAREA, {})
				aviso(v, "Una vagoneta cargada de mineral te pasa por encima.")
			end, CONST_ME_EXPLOSIONAREA)
		end
	end
	K.procesarMarcas(inst)
end

local function skarnMuere(inst)
	local j = inst.datos.jefes.skarn
	j.estado = "DERROTA"
	DungeonKit.limpiarMarcas(inst)
	Avisos.limpiarEncuentro(inst:encuentro())
	DungeonKit.quitar(inst, j.adds)
	inst.hecho.skarn = true
	barrera(inst, "patio", false)
	barrera(inst, "grieta", false)
	inst:hoguera("patio")
	inst:encender(PL().luces.s2)
	jefeMuerto(inst, "skarn")
	Cine.dialogo(inst:vivos(), "Capataz Skarn", SKARN_LOOK, "Rompehielo... os espera... en el hielo...", 3000)
	inst:avisar("Skarn ha caído. Los tablones de la grieta ceden: el frío sube del Pozo Helado. No hay vuelta atrás por ahí.")
	botinJefe(inst, "Capataz Skarn", { 60, 120 }, { 1, 3 }, nil, 1) -- 30-oct: 1 pieza también (botín por tramos; en la heroica, 0: Heroica.SIN_PIEZAS)
	inst:objetivos()
end

-- J2 · Rompehielo ---------------------------------------------------------------------------------------------------
local function tickRompehielo(inst)
	local K = DungeonKit
	local j, rom = K.jefe(inst, "rompehielo")
	if not rom or j.estado ~= "COMBATE" then
		K.presentar(inst, "rompehielo", "Rompehielo", ROMPEHIELO_LOOK, "¡Rompehielo aplasta! ¡Rompehielo come!")
		return
	end
	if K.vigilarArena(inst, "rompehielo", CFG.REINICIO_MS, function(_, jj)
		jj.grietas, jj.aullido = nil, nil
		barrera(inst, "puente", false)
		inst:avisar("Rompehielo gruñe y vuelve al centro de la isla. Los trolls se hunden en las grietas.", true)
	end) then
		return
	end
	if not j.grietas then
		j.grietas = {}
		for i, r in ipairs(PL().adds.grietas) do
			j.grietas[i] = r
		end
	end
	if j.aullido then
		if ahora() >= j.aullido.fin then
			Combate.quitarInterrumpible(rom)
			Avisos.cancelar(j.aullido.aviso)
			j.aullido = nil
			j.proximo = ahora() + CFG.AULLIDO_CADA
			local salen = 0
			for _ = 1, 2 do
				local r = table.remove(j.grietas, 1)
				if r and K.add(inst, "Troll de Escarcha", r, j.adds) then
					inst:pos(r):sendMagicEffect(CONST_ME_ICEAREA)
					salen = salen + 1
				end
			end
			rom:say("\161AUUUU!", TALKTYPE_MONSTER_YELL)
			if salen > 0 then
				Avisos.secundario({ encuentro = inst:encuentro(), texto = "Dos trolls salen de las grietas", ms = 3000, jugadores = inst:vivos() })
			end
		end
		return
	end
	if ahora() < (j.proximo or 0) or #j.grietas == 0 then
		return
	end
	local id = Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "INTERRUMPE", habilidad = "Aullido helado", ms = CFG.AULLIDO_MS, jugadores = inst:vivos() })
	j.aullido = { fin = ahora() + CFG.AULLIDO_MS, aviso = id }
	rom:say("*toma aire*", TALKTYPE_MONSTER_SAY)
	Combate.registrarInterrumpible(rom, function(fuente)
		if not j.aullido then
			return false
		end
		Avisos.cancelar(j.aullido.aviso)
		j.aullido = nil
		j.proximo = ahora() + CFG.AULLIDO_CADA
		rom:getPosition():sendMagicEffect(CONST_ME_STUN)
		inst:avisar(("%s interrumpió el aullido de Rompehielo."):format(fuente and fuente:getName() or "Alguien"))
		return true
	end)
end

local function rompehieloMuere(inst)
	local j = inst.datos.jefes.rompehielo
	j.estado = "DERROTA"
	Avisos.limpiarEncuentro(inst:encuentro())
	DungeonKit.quitar(inst, j.adds)
	inst.hecho.rompehielo = true
	barrera(inst, "puente", false)
	barrera(inst, "escalera", false)
	inst:hoguera("escalera")
	inst:encender(PL().luces.s3)
	jefeMuerto(inst, "rompehielo")
	Cine.dialogo(inst:vivos(), "Gorruk Rompehielos", GORRUK_LOOK, "¿Rompehielo? Inútil. Bajen, entonces: la fragua los espera.", 3500)
	inst:avisar("Rompehielo ha caído. El hielo del puente este cruje y se asienta: la escalera tallada baja a las fraguas.")
	botinJefe(inst, "Rompehielo", { 80, 150 }, { 1, 3 }, nil, 1)
	inst:objetivos()
end

-- J3 · Gorruk Rompehielos ------------------------------------------------------------------------------------------
local function tickGorruk(inst)
	local K = DungeonKit
	local j, g = K.jefe(inst, "gorruk")
	if not g or j.estado ~= "COMBATE" then
		K.presentar(inst, "gorruk", "Gorruk Rompehielos", GORRUK_LOOK, "¿Vienen a quitarme la montaña? Antes les quito los huesos.")
		return
	end
	if K.vigilarArena(inst, "gorruk", CFG.REINICIO_MS, function(_, jj)
		jj.guardia = false
		barrera(inst, "trono", false)
		barrera(inst, "cuartelN", true)
		barrera(inst, "cuartelS", true)
		inst:avisar("Gorruk escupe al suelo y vuelve a su trono.", true)
	end) then
		return
	end
	if not j.guardia and g:getHealth() <= g:getMaxHealth() / 2 then
		j.guardia = true
		Cine.dialogo(inst:vivos(), "Gorruk Rompehielos", GORRUK_LOOK, "¡Colmillos! ¡A mí!", 3000)
		barrera(inst, "cuartelN", false)
		barrera(inst, "cuartelS", false)
		local por = (inst.tamano or 4) >= 4 and 2 or 1
		for _, lado in ipairs({ "guardiaN", "guardiaS" }) do
			for i = 1, por do
				K.add(inst, "Orco Berserker", PL().adds[lado][i], j.adds)
			end
		end
		Avisos.secundario({ encuentro = inst:encuentro(), texto = "La guardia de Gorruk sale de los cuarteles", ms = 3000, jugadores = inst:vivos() })
	end
	if ahora() >= (j.pisoton or 0) then
		j.pisoton = ahora() + CFG.PISOTON_CADA
		local c, casillas = g:getPosition(), {}
		for d = 1, 3 do -- cruz de 3 casillas por brazo
			for _, v in ipairs({ { d, 0 }, { -d, 0 }, { 0, d }, { 0, -d } }) do
				local p = Position(c.x + v[1], c.y + v[2], c.z)
				local t = Tile(p)
				if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
					casillas[#casillas + 1] = p
				end
			end
		end
		Avisos.anunciar({ encuentro = inst:encuentro(), tipo = "MUEVETE", habilidad = "Pisotón", ms = CFG.PISOTON_MS, jugadores = inst:vivos() })
		g:say("\161Tiembla, enano!", TALKTYPE_MONSTER_YELL)
		local gid = g:getId()
		K.marcar(inst, casillas, CFG.PISOTON_MS, function(v)
			Combate.golpe(Creature(gid) or v, v, CFG.PISOTON_PCT, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, {})
		end)
	elseif ahora() >= (j.estalactitas or 0) then
		j.estalactitas = ahora() + CFG.ESTALACTITAS_CADA
		local casillas = {}
		for i, p in ipairs(inst:en(j.arena)) do
			if i <= 3 then
				casillas[#casillas + 1] = p:getPosition()
			end
		end
		if #casillas > 0 then
			Avisos.secundario({ encuentro = inst:encuentro(), texto = "Estalactitas: sal de la marca", ms = CFG.ESTALACTITAS_MS, jugadores = inst:vivos() })
			local gid = g:getId()
			K.marcar(inst, casillas, CFG.ESTALACTITAS_MS, function(v)
				Combate.golpe(Creature(gid) or v, v, CFG.ESTALACTITAS_PCT, COMBAT_ICEDAMAGE, CONST_ME_ICEATTACK, {})
			end, CONST_ME_ICEAREA)
		end
	end
	K.procesarMarcas(inst)
end

local function gorrukMuere(inst)
	local j = inst.datos.jefes.gorruk
	j.estado = "DERROTA"
	DungeonKit.limpiarMarcas(inst)
	Avisos.limpiarEncuentro(inst:encuentro())
	DungeonKit.quitar(inst, j.adds)
	inst.hecho.gorruk = true
	barrera(inst, "trono", false)
	jefeMuerto(inst, "gorruk")
	local vivos = inst:vivos()
	Cine.dialogo(vivos, "Gorruk Rompehielos", GORRUK_LOOK, "La montaña... recordará... a los Colmillos...", 3000)
	Cine.escena(vivos, { { en = 2500, franjas = true }, { en = 2700, hacer = function()
		Cine.victoria(inst:vivos(), "MISIÓN CUMPLIDA", 5500)
	end }, { en = 6500, franjas = false } })
	Gorruk.recompensar(inst)
	for _, p in ipairs(inst:dentro()) do -- el bono es por completarla: también para quien está caído en la hoguera
		Dungeon.bonoDiario(inst, p)
	end
	local salida = Game.createItem(CFG.ITEM_PORTAL, 1, inst:pos(PL().P.salida))
	if salida then
		salida:setActionId(CFG.AID_SALIDA)
	end
	inst.terminadaEn = ahora()
	local min = math.floor((ahora() - inst.inicio) / 60000)
	inst:avisar(("Gorruk Rompehielos ha caído (%d min, %d caídas). El portal de salida está abierto: el salón se cierra en 1 minuto."):format(min, inst.muertes), true)
	inst:objetivos()
end

-- Inicio de cada encuentro (primer golpe o el jefe eligió objetivo): se cierra la arena -------------------------------
local INICIO = {
	skarn = function(inst, j)
		barrera(inst, "patio", true)
		j.proxima = ahora() + 5000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "¡Vagonetas!", ms = 5000, jugadores = inst:vivos() })
		inst:avisar("Las rejas del patio de carga bajan detrás de ustedes.")
	end,
	rompehielo = function(inst, j)
		barrera(inst, "puente", true)
		j.proximo = ahora() + 6000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Aullido helado", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("El hielo del puente se levanta detrás de ustedes.")
	end,
	gorruk = function(inst, j)
		barrera(inst, "trono", true)
		j.pisoton = ahora() + 6000
		j.estalactitas = ahora() + 9000
		Avisos.temporizador({ encuentro = inst:encuentro(), habilidad = "Pisotón", ms = 6000, jugadores = inst:vivos() })
		inst:avisar("Las rocas caen y cierran el paso del trono detrás de ustedes.")
	end,
}
local MUERTE = { skarn = skarnMuere, rompehielo = rompehieloMuere, gorruk = gorrukMuere }

-- «GorrukDanio» y «GorrukMuerte»: el tipo de Gorruk Rompehielos (monstruos/tierras_altas.lua) ya los declara; a Skarn y a
-- Rompehielo se los registra gorruk.lua al crearlos. Sirven para los tres jefes.
local jefeDanio = CreatureEvent("GorrukDanio")
function jefeDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local inst = porJefe[creature:getId()]
	if inst and primaryType ~= COMBAT_HEALING then
		if attacker and attacker:isPlayer() then
			inst.datos.participantes[attacker:getGuid()] = attacker:getName()
		end
		for clave, j in pairs(inst.datos.jefes) do
			if j.id == creature:getId() then
				DungeonKit.empezar(inst, clave, INICIO[clave])
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
jefeDanio:register()

local jefeMuerte = CreatureEvent("GorrukMuerte")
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
				logger.error("[Gorruk] muerte de {}: {}", clave, tostring(err))
			end
		end
	end
	return true
end
jefeMuerte:register()

-- Secciones: barreras que se abren al limpiar (D27) ---------------------------------------------------------------
local function revisar(inst)
	local h = inst.hecho
	if not h.s1 and inst:packMuerto("P1") and inst:packMuerto("P2") then
		h.s1 = true
		barrera(inst, "patio", false)
		inst:avisar("Las galerías están despejadas: las rejas del patio de carga suben.")
		inst:objetivos()
	end
	if not h.opcional and inst.datos.almacenAbierto and inst:packMuerto("Op") then
		h.opcional = true
		inst:avisar("La guardia del almacén ha caído: el cofre de los lingotes se puede abrir.")
		inst:objetivos()
	end
	if h.skarn and not h.s2 and inst:packMuerto("P3") and inst:packMuerto("P4") then
		h.s2 = true
		barrera(inst, "puente", false)
		inst:avisar("El pozo está despejado: el hielo del puente se asienta. Al otro lado, en la isla, Rompehielo.")
		inst:objetivos()
	end
	if h.rompehielo and not h.s3 and inst:packMuerto("P5") and inst:packMuerto("P6") then
		h.s3 = true
		barrera(inst, "trono", false)
		inst:encender(PL().luces.trono)
		inst:avisar("Las fraguas son suyas: el paso al trono de Gorruk se abre.")
		inst:objetivos()
	end
end

local function tick(inst)
	local K = DungeonKit
	revisar(inst)
	K.vigilarEspera(inst, INICIO)
	K.canalizadores(inst, inst.datos.chamanes, CFG.RITUAL)
	if inst.hecho.s1 and not inst.hecho.skarn then
		tickSkarn(inst)
	end
	if inst.hecho.s2 and not inst.hecho.rompehielo then
		tickRompehielo(inst)
	end
	if inst.hecho.s3 and not inst.hecho.gorruk then
		tickGorruk(inst)
	end
	-- lo que se puede usar brilla (D20): el esclavo, la grieta y el barril
	if ahora() >= (inst.datos.brillo or 0) then
		inst.datos.brillo = ahora() + 2500
		if not inst.datos.almacenAbierto and inst:packMuerto("P2") then
			inst:pos(PL().P.esclavo):sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
		if inst.hecho.skarn and not inst.hecho.s2 then
			inst:pos(PL().P.agujero):sendMagicEffect(CONST_ME_ICEAREA)
		end
	end
end

local function poblar(inst)
	local pl = PL()
	inst.datos.marcas, inst.datos.usado, inst.datos.chamanes, inst.datos.participantes = {}, {}, {}, {}
	for _, k in ipairs({ "P1", "P2", "P3", "P4", "P5", "P6", "Op" }) do
		local ids = inst:pack(k, pl.packs[k])
		for _, id in ipairs(ids) do
			local c = Creature(id)
			if c and c:getName() == "Chaman Orco" then
				inst.datos.chamanes[#inst.datos.chamanes + 1] = { id = id, pack = ids }
			end
		end
	end
	inst.datos.jefes = {}
	for clave, d in pairs({ skarn = { "Capataz Skarn", "skarn" }, rompehielo = { "Rompehielo", "rompehielo" }, gorruk = { "Gorruk Rompehielos", "gorruk" } }) do
		local m = inst:crear(d[1], pl.P[clave], true) -- radio corto también: quieto hasta que entras en la arena (D16)
		if m then
			porJefe[m:getId()] = inst
			if clave ~= "gorruk" then -- Gorruk ya los trae de su tipo
				m:registerEvent("GorrukDanio")
				m:registerEvent("GorrukMuerte")
			end
			inst.datos.jefes[clave] = { id = m:getId(), estado = "ESPERA", sitio = pl.P[clave], arena = pl.arenas[clave], adds = {} }
		end
	end
	for _, b in ipairs({ "patio", "grieta", "puente", "escalera", "trono", "cuartelN", "cuartelS" }) do
		barrera(inst, b, true)
	end
	-- actionid y objetos usables (D40: la plantilla no los trae)
	local K = DungeonKit
	K.aidCasilla(inst, pl.P.esclavo, CFG.AID_ESCLAVO)
	K.conAid(inst, pl.P.puertaAlmacen, CFG.PUERTA, CFG.AID_PUERTA)
	K.conAid(inst, pl.P.cofreOpcional, CFG.COFRE, CFG.AID_COFRE, true)
	K.conAid(inst, pl.P.barrilEscarcha, CFG.BARRIL, CFG.AID_BARRIL, true)
end

local function objetivos(inst)
	local h = inst.hecho
	local l = {
		{ "Despeja las galerías de los esclavistas", h.s1 },
		{ "Derrota al capataz Skarn", h.skarn },
		{ "Limpia el Pozo Helado", h.s2 },
		{ "Derrota a Rompehielo en la isla", h.rompehielo },
		{ "Toma las fraguas de los Colmillos", h.s3 },
		{ "Derrota a Gorruk Rompehielos", h.gorruk },
	}
	if inst.datos.almacenAbierto then
		l[#l + 1] = { "Opcional: el almacén de lingotes", h.opcional }
	end
	return l
end

-- Ficha para la ventana de entrada (sala_dungeon.lua) y el buscador ------------------------------------------------
local FICHA = {
	nombre = NOMBRE, dificultad = "Normal", nivel = { 16, 20 }, jugadores = { 2, CFG.MAX_GRUPO },
	lema = "Gorruk Rompehielos se sentó en el fondo de Hondahierro como si la montaña fuera suya. Tres pisos, tres jefes, 18-22 min. Si caes, vuelves a la última hoguera.",
	portal = CFG.PORTAL, radio = CFG.RADIO_GRUPO,
	enemigos = {
		{ "Orco Berserker", { lookType = 8 } },
		{ "Chaman Orco", { lookType = 6 } },
		{ "Troll de Escarcha", { lookType = 53 } },
		{ "Capataz Skarn", { lookType = SKARN_LOOK } },
	},
	jefe = { "Gorruk Rompehielos", { lookType = GORRUK_LOOK }, "Pisotón en cruz · estalactitas · su guardia sale de los cuarteles" },
	encuentros = { "Capataz Skarn (el patio de carga)", "Rompehielo (el Pozo Helado)", "Gorruk Rompehielos (el trono tallado)" },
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

-- El buscador solo la ofrece cuando el mapa de las Tierras Altas está publicado (existe el salón con el portal).
function Gorruk.disponible()
	local t = Tile(CFG.PORTAL)
	return t ~= nil and t:getGround() ~= nil and PL() ~= nil
end

function Gorruk.entrar(grupo)
	if not Gorruk.disponible() then
		for _, m in ipairs(grupo) do
			aviso(m, "El salón de Gorruk todavía no está abierto.")
		end
		return
	end
	for _, m in ipairs(grupo) do
		aviso(m, "Entras en el salón de Gorruk. Escribe !salir para volver; el portal te devuelve a la última hoguera.")
	end
	Dungeon.entrar("gorruk", grupo)
end

-- !salir (cripta.lua) pregunta aquí antes de decir que no estás en ningún dungeon.
function Gorruk.salir(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst ~= nil and inst.tipo == "gorruk" and Dungeon.salir(player)
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local function salidaMundo()
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 } }) do
		local p = Position(CFG.PORTAL.x + d[1], CFG.PORTAL.y + d[2], CFG.PORTAL.z)
		local t = Tile(p)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) then
			return p -- al lado del portal (no encima: pisarlo abriría otra vez la entrada)
		end
	end
end

local arranque = GlobalEvent("GorrukArranque")
function arranque.onStartup()
	local tile = Tile(CFG.PORTAL)
	if tile and tile:getGround() and not tile:getItemById(CFG.ITEM_PORTAL) then
		local portal = Game.createItem(CFG.ITEM_PORTAL, 1, CFG.PORTAL)
		if portal then
			portal:setActionId(CFG.AID_PORTAL)
		end
	end
	if not PL() then
		logger.error("[Gorruk] falta gorruk/plano.lua (GorrukPlano): la dungeon no se abre")
		return true
	end
	Dungeon.definir("gorruk", {
		plantilla = "gorruk.otbm", filas = { 4, 6 }, cada = 2, lado = PL().lado, pisos = PL().pisos, llegada = PL().llegada,
		precargar = 2, salida = salidaMundo(),
		duracion = CFG.DURACION, vaciaMax = CFG.VACIA_MAX, esperaFin = CFG.ESPERA_FIN,
		hogueras = { entrada = PL().P.hoguera1, patio = PL().P.hoguera2, escalera = PL().P.hoguera3 }, hoguera = "entrada",
		-- plano sin niebla (dungeon.lua, opcode 123): marcas de la entrada, hogueras, jefes y salida
		ordenHogueras = { "entrada", "patio", "escalera" }, salidaRel = PL().P.salida, ordenJefes = { "skarn", "rompehielo", "gorruk" },
		jefes = { skarn = { x = PL().P.skarn.x, y = PL().P.skarn.y, z = PL().P.skarn.z, nombre = "Capataz Skarn" },
			rompehielo = { x = PL().P.rompehielo.x, y = PL().P.rompehielo.y, z = PL().P.rompehielo.z, nombre = "Rompehielo" },
			gorruk = { x = PL().P.gorruk.x, y = PL().P.gorruk.y, z = PL().P.gorruk.z, nombre = "Gorruk Rompehielos" } },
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
	if player and not Dungeon.volver(player, "gorruk") then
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

-- Quien entre al juego dentro de una copia vieja del mapa principal (de antes de instanciar) sale junto al portal.
local login = CreatureEvent("GorrukLogin")
function login.onLogin(player)
	local p, a = player:getPosition(), CFG.ANTIGUAS
	if p.z == a.z and p.x >= a.x0 and p.x <= a.x1 and p.y >= a.y0 and p.y <= a.y1 then
		local destino = salidaMundo() or player:getTown():getTemplePosition()
		player:teleportTo(destino)
	end
	return true
end
login:register()

local function instUsa(player)
	local inst = Dungeon.instEn(player:getPosition())
	return inst and inst.tipo == "gorruk" and inst.miembros[player:getGuid()] and inst
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local inst = instUsa(player)
	if not inst then
		return true
	end
	local aid, pl = item:getActionId(), PL()
	if aid == CFG.AID_ESCLAVO then
		if not inst:packMuerto("P2") then
			aviso(player, "Los esclavistas no te dejan acercarte a las cadenas.")
		elseif not inst.datos.almacenAbierto then
			local t = Tile(inst:pos(pl.P.puertaAlmacen))
			local puerta = t and t:getItemById(CFG.PUERTA)
			if puerta then
				puerta:transform(CFG.PUERTA_ABIERTA)
			end
			inst.datos.almacenAbierto = true
			inst:pos(pl.P.esclavo):sendMagicEffect(CONST_ME_MAGIC_GREEN)
			player:popupFYI(Cine.limpio("El esclavo, flaco y con la barba blanca de escarcha, te agarra la muñeca:\n\n«La llave del almacén " ..
				"la tiene Skarn, pero la puerta no cierra bien: empújala. Ahí guardan los lingotes que fundimos. Todos llevan una " ..
				"marca: nueve rayos alrededor de una llama. Los compran hombres de fuera, que pagan en armas. Gorruk cobra; nosotros, " ..
				"a las celdas.»"))
			inst:avisar(player:getName() .. " suelta al esclavo: la puerta del almacén de lingotes se abre (opcional).", true)
			inst:objetivos()
		else
			aviso(player, "El esclavo se frota las muñecas. «Tened cuidado con el capataz.»")
		end
	elseif aid == CFG.AID_COFRE then
		if not inst:packMuerto("Op") then
			aviso(player, "La guardia del almacén no te deja acercarte al cofre.")
		elseif inst.datos.usado["cofre" .. player:getGuid()] then
			aviso(player, "Ya tomaste tu parte del cofre.")
		else
			inst.datos.usado["cofre" .. player:getGuid()] = true
			entregar(player, ORO, math.random(50, 90), inst, "Almacén de lingotes")
			entregar(player, MINERAL, math.random(2, 4), inst, "Almacén de lingotes")
			entregar(player, HIERRO, math.random(1, 2), inst, "Almacén de lingotes")
			aviso(player, "El cofre de los lingotes: monedas de oro, mineral y hierro marcado con nueve rayos.")
			item:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	elseif aid == CFG.AID_BARRIL then
		if inst.datos.usado["barril" .. player:getGuid()] then
			aviso(player, "Ya bebiste de este barril.")
		else
			inst.datos.usado["barril" .. player:getGuid()] = true
			DungeonKit.vigor(player, CFG.SUB_BARRIL, 10, 10 * 60 * 1000)
			aviso(player, "Aguamiel helada de los Colmillos: +10 % de vida máxima durante 10 minutos.")
		end
	end
	return true
end
for _, aid in ipairs({ CFG.AID_ESCLAVO, CFG.AID_COFRE, CFG.AID_BARRIL }) do
	usar:aid(aid)
end
usar:register()

-- !gorruk ...: SOLO PRUEBAS (Prueba Uno/Dos y los «Qa …» del Canary aislado), quitar antes de abrir.
--   !gorruk limpiar P1|…|Op   mata ese pack      !gorruk jefe skarn|rompehielo|gorruk N   deja al jefe en N %
--   !gorruk ir NOMBRE          a un punto del plano (p. ej. skarn, P5, hoguera2)    !gorruk estado
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local prueba = TalkAction("!gorruk")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) then -- modo_pruebas.lua: cerrado en la apertura (PRUEBA_JUEGO: solo la sonda del Canary aislado)
		return false
	end
	if not PROBADORES[player:getName()] and not player:getName():find("^Qa ") then
		return false
	end
	local inst = Dungeon.instDe(player)
	if not inst or inst.tipo ~= "gorruk" then
		aviso(player, "Primero entra al salón de Gorruk por el portal.")
		return false
	end
	local que, a, b = param:match("^(%a+)%s*(%S*)%s*(%d*)$")
	if que == "limpiar" and inst.packs[a] then
		DungeonKit.quitar(inst, inst.packs[a])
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
		aviso(player, "Uso: !gorruk limpiar P1 | jefe gorruk 40 | ir skarn | estado")
	end
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
