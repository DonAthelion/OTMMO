-- Monturas (pedido del 22-oct): las básicas (caballos y burro) se compran en el establo de Vigilia desde nivel 10; las
-- raras se doman desde nivel 30 con un trofeo que sueltan muy poco los jefes (1 %). Se monta con la habilidad «Montar»
-- (1,5 s de carga que se corta al moverse o recibir daño; montado, la misma habilidad baja al instante).
-- Lo que hace el motor (Canary, cambios «OT-MMO»): montado vas un 20 % más rápido que a pie (player.cpp toggleMount /
-- dismount), no puedes fijar objetivo ni lanzar hechizos o runas salvo «Montar» (player.cpp, spells.cpp), la tecla de
-- montar del cliente y la ventana de atuendo ya no montan (game.cpp) y se entra al juego a pie.
-- Ids de montura de data/XML/mounts.xml (velocidad 0 y sin premium: la velocidad la pone el motor).

Monturas = Monturas or {}

Monturas.NIVEL_BASICA, Monturas.NIVEL_RARA = 10, 30
-- Probabilidad (en %) de que el jefe final suelte su montura al morir: UN solo valor para todas. Es una tirada por
-- muerte (no por jugador) y el trofeo entra en la tirada Necesidad/Codicia/Pasar (botin_dados.lua). Valor de juego: 0.2.
Monturas.PROB_BOTIN = 0.2
Monturas.OPCODE_BARRA = 115 -- cliente (game_talentos): «B|palabras» pone esa habilidad en el primer hueco de la barra

-- Establo: palabra clave → montura
Monturas.BASICAS = {
	alquiler = { id = 22, nombre = "caballo de alquiler", precio = 300 },
	tordo = { id = 25, nombre = "caballo tordo", precio = 300 },
	castano = { id = 26, nombre = "caballo castaño", precio = 300 },
	burro = { id = 13, nombre = "burro", precio = 150 },
}

-- Raras: trofeo (objeto renombrado en scripts/generar-items.py) → montura
Monturas.RARAS = {
	[12308] = { id = 17, nombre = "caballo de guerra" }, -- riendas de guerra
	[12307] = { id = 16, nombre = "lobo de cristal" }, -- cincha de lobo de cristal
	[12040] = { id = 5, nombre = "pantera de medianoche" }, -- zarpa de pantera
	[12309] = { id = 6, nombre = "draptor" }, -- escamas de draptor (para el primer jefe de raid)
	-- Cicatriz de Vidrio (25-oct): la mejor que el servidor no daba aún, «Jade Pincer» (49, sin premium en mounts.xml):
	-- un escarabajo de vidrio verde botella, el «Escarabajo de Cristal» del plano
	[16153] = { id = 49, nombre = "escarabajo de vidrio" }, -- élitro de vidrio verde (Maese Urd)
	-- Isla de la Raíz Antigua (25-oct): «Woodland Prince» (54, sin premium en mounts.xml), el ciervo del bosque con
	-- cuernas de ramas (plan B si se veía mal: Emperor Deer, 74; ver RAZAS_SIN_MONTURA más abajo)
	[7397] = { id = 54, nombre = "príncipe del bosque" }, -- asta del príncipe del bosque (Guardián de Corteza)
	-- Bóvedas de Micelio (25-oct): «Mould Shell» (96, sin premium en mounts.xml, clientid 887), el caparazón cubierto de
	-- moho; probado en el cliente con humanos montados (128, 130, 131, 136): se lee bien (plan B, Cave Tarantula 117)
	[36972] = { id = 96, nombre = "caparazón de moho" }, -- caparazón cubierto de moho (El Tasador)
	-- Mesetas del Viento Roto (25-oct): «Tempest» (51, sin premium en mounts.xml, clientid 630), el caballo de tormenta;
	-- probado en el cliente con humanos montados (128, 130, 131, 136): se lee bien (plan B, Steelbeak 34)
	[19369] = { id = 51, nombre = "caballo de tormenta" }, -- ojo de la tempestad (El Mariscal Lorre)
	-- Ruinas de Ardamar (26-oct): «Emperor Deer» (74, sin premium en mounts.xml, clientid 687), el ciervo emperador del Coto
	-- Real; probado en el cliente con humanos montados (128, 130, 131, 136; sur, este, oeste y norte): se lee bien (plan B,
	-- Shadow Hart 72)
	[10297] = { id = 74, nombre = "ciervo emperador" }, -- astas del ciervo emperador (El Regente de los Ecos)
	-- Umbral de Brasa (26-oct): «Cinderhoof» (90, sin premium en mounts.xml, clientid 851), el cascoceniza; probado en el
	-- cliente con humanos montados (128, 130, 131, 136; sur, este, oeste y norte): ver vault region-10/montura-cascoceniza.png
	-- (plan B, Flamesteed 47)
	[12314] = { id = 90, nombre = "cascoceniza" }, -- pezuña de cascoceniza (El Portaascuas)
}

-- Qué trofeo suelta cada jefe FINAL de dungeon (decisión del usuario, 26-oct: escasas y a dados; más adelante saldrán
-- sobre todo en raids, añadir aquí). Lo pide botin_dados.lua al repartir (Monturas.sacarBotin); los jefes de mundo ya
-- no dan monturas.
Monturas.JEFES = {
	["Gorruk Rompehielos"] = 12308,
	["Rey Hueco"] = 12040,
	["Maese Urd"] = 16153, -- Fundición del Sol Roto (fundicion/fundicion.lua)
	["Guardian de Corteza"] = 7397, -- Santuario de los Juramentos (santuario/santuario.lua)
	["El Tasador"] = 36972, -- Archivo de los Nombres (archivo/archivo.lua)
	["El Mariscal Lorre"] = 19369, -- Batería del Cielo (bateria/bateria.lua)
	["El Regente de los Ecos"] = 10297, -- Palacio de las Voces (palacio/palacio.lua)
	["El Portaascuas"] = 12314, -- Cámara del Noveno Sello (camara/camara.lua)
}

-- Razas (prueba en el cliente del 25-oct, capturas en el vault OT-MMO/diseno/razas/monturas/): los looktypes de criatura
-- de Orco, Elfo y Enano no tienen postura de jinete; montados, el cliente pinta la figura de pie en medio del animal y
-- mirando siempre al sur. Decisión del usuario: si una raza no se ve bien montada, las monturas son SOLO para humanos.
-- Se bloquea al montar (habilidad), al domar un trofeo y al comprar en el establo (npcs/vigilia.lua).
Monturas.RAZAS_SIN_MONTURA = { orco = true, elfo = true, enano = true }

-- true si la raza del jugador puede montar; si no, false y el texto para el jugador.
function Monturas.razaPuede(player)
	local r = Razas and Razas.de and Razas.de(player) or "humano"
	if not Monturas.RAZAS_SIN_MONTURA[r] then
		return true
	end
	local nombre = (Razas.DATOS[r] and Razas.DATOS[r].nombre or r):lower()
	return false, ("Por ahora las monturas son solo para humanos: ninguna silla está hecha para un %s."):format(nombre)
end

local ID_HABILIDAD = 212
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\195][\128-\191]", function(c) return CP[c] or c end))
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function cancelar(player, texto)
	player:sendCancelMessage(cp(texto))
	player:getPosition():sendMagicEffect(CONST_ME_POFF)
end

-- Monturas que puede llamar «Montar» (las nuestras), en orden de preferencia si no hay una elegida.
local function propias()
	local l = {}
	for _, m in pairs(Monturas.RARAS) do
		l[#l + 1] = m.id
	end
	for _, m in pairs(Monturas.BASICAS) do
		l[#l + 1] = m.id
	end
	return l
end

local function elegida(player)
	local ultima = player:kv():get("last-mount")
	if ultima and ultima > 0 and player:hasMount(ultima) then
		return ultima
	end
	for _, id in ipairs(propias()) do
		if player:hasMount(id) then
			return id
		end
	end
	return nil
end

-- Da una montura, la deja elegida y pone «Montar» en la barra del cliente.
function Monturas.dar(player, id)
	player:addMount(id)
	player:toggleMount(false, id) -- solo la elige (a pie no hace nada más)
	player:sendExtendedOpcode(Monturas.OPCODE_BARRA, "B|montar")
	if Logros then
		local rara = false
		for _, m in pairs(Monturas.RARAS) do
			rara = rara or m.id == id
		end
		Logros.evento(player, "montura", rara)
	end
end

-- Tirada de montura de un jefe (una por muerte). Devuelve el id del trofeo si cae, o nil.
function Monturas.sacarBotin(jefe)
	local trofeo = Monturas.JEFES[jefe]
	if not trofeo or math.random(100000) > Monturas.PROB_BOTIN * 1000 then
		return nil
	end
	return trofeo
end

-- true si ese jugador puede llevarse el trofeo: su raza monta y aún no tiene esa montura.
function Monturas.puedeLlevar(player, trofeo)
	local r = Monturas.RARAS[trofeo]
	return r ~= nil and Monturas.razaPuede(player) == true and not player:hasMount(r.id)
end

-- Habilidad «Montar» --------------------------------------------------------------------------------------------------
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		local player = creature:getPlayer()
		if not player then
			return false
		end
		if player:isMounted() then
			player:toggleMount(false)
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return true
		end
		local puede, porque = Monturas.razaPuede(player)
		if not puede then
			cancelar(player, porque)
			return false
		end
		if player:getLevel() < Monturas.NIVEL_BASICA then
			cancelar(player, ("Necesitas nivel %d para montar."):format(Monturas.NIVEL_BASICA))
			return false
		end
		local id = elegida(player)
		if not id then
			cancelar(player, "No tienes montura. El caballerizo de la Puerta Oeste de Vigilia las vende.")
			return false
		end
		local tile = Tile(player:getPosition())
		if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
			cancelar(player, "Aquí no puedes montar: sal de la zona protegida.")
			return false
		end
		if Hogar and Hogar.enCombate(player) then
			cancelar(player, "No puedes montar en combate.")
			return false
		end
		return Lanzamiento.iniciar(player, ID_HABILIDAD, 0, "Montar", 1500, function(p)
			if p:toggleMount(true, id) then
				p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			end
		end, { danio = true })
	end
	spell:name("Montar")
	spell:words("montar")
	spell:group("support")
	spell:id(ID_HABILIDAD)
	spell:cooldown(1000)
	spell:groupCooldown(0)
	spell:level(1) -- el nivel 10 lo comprueba la habilidad (mensaje en español)
	spell:mana(0)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:vocation("hechicero;true", "druida;true", "cazador;true", "guardian;true", "brujo;true", "bardo;true", "gunslinger;true")
	spell:register()
end

-- Trofeos de monturas raras: se usan para domarlas desde nivel 30 ---------------------------------------------------
do
	local trofeo = Action()
	function trofeo.onUse(player, item)
		local r = Monturas.RARAS[item:getId()]
		if not r then
			return false
		end
		local puede, porque = Monturas.razaPuede(player)
		if not puede then
			cancelar(player, porque) -- el trofeo no se gasta: se puede guardar o vender
			return true
		end
		if player:getLevel() < Monturas.NIVEL_RARA then
			cancelar(player, ("Necesitas nivel %d para domar esta montura."):format(Monturas.NIVEL_RARA))
			return true
		end
		if player:hasMount(r.id) then
			cancelar(player, "Ya tienes esa montura.")
			return true
		end
		item:remove(1)
		Monturas.dar(player, r.id)
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_RED)
		aviso(player, ("¡Domaste un %s! Llámalo con la habilidad Montar."):format(r.nombre))
		return true
	end
	for id in pairs(Monturas.RARAS) do
		trofeo:id(id)
	end
	trofeo:register()
end

-- Jefes de mundo (sin reparto a dados): una tirada por muerte, aún más rara que la de dungeon (usuario, 26-oct: «deja
-- las de jefes de mundo, con un porcentaje muy bajo»). Si cae, se la lleva al azar uno del grupo a 30 casillas que
-- pueda llevarla (sin esa montura y con raza que monta); si nadie puede, se pierde.
Monturas.PROB_MUNDO = 0.05 -- %
Monturas.JEFES_DE_MUNDO = { ["Garra Blanca"] = 12307 }
do
	local hechos = {} -- [idMonstruo] = true, para tirar una sola vez aunque lo maten varios
	local matar = EventCallback("MonturasJefesMundo")
	function matar.playerOnKill(player, monster)
		local trofeo = monster and monster:isMonster() and Monturas.JEFES_DE_MUNDO[monster:getName()]
		if not trofeo or hechos[monster:getId()] then
			return
		end
		local mid = monster:getId()
		hechos[mid] = true
		addEvent(function() hechos[mid] = nil end, 2000)
		if math.random(100000) > Monturas.PROB_MUNDO * 1000 then
			return
		end
		local pos, candidatos, vistos = monster:getPosition(), {}, {}
		local party = player:getParty()
		local lista = party and party:getMembers() or {}
		lista[#lista + 1] = party and party:getLeader() or player
		lista[#lista + 1] = player
		for _, p in ipairs(lista) do
			local g = p and p:getGuid()
			if g and not vistos[g] and p:getPosition().z == pos.z and p:getPosition():getDistance(pos) <= 30
				and Monturas.puedeLlevar(p, trofeo) then
				vistos[g] = true
				candidatos[#candidatos + 1] = p
			end
		end
		local ganador = candidatos[math.random(math.max(1, #candidatos))]
		if not ganador then
			return
		end
		if not ganador:addItem(trofeo, 1, false) then
			local buzon = ganador:getInbox()
			if buzon then buzon:addItem(trofeo, 1, INDEX_WHEREEVER, FLAG_NOLIMIT) end
		end
		ganador:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
		aviso(ganador, ("¡Entre los restos de %s encuentras %s! Úsalo desde nivel %d para domar una montura.")
			:format(Nombres and Nombres.ver(monster:getName()) or monster:getName(), ItemType(trofeo):getName(), Monturas.NIVEL_RARA))
	end
	matar:register()
end

-- !montura: SOLO PRUEBAS (Prueba Uno/Dos y personajes Kit*), quitar antes de abrir como !fortaleza y !gorruk.
--   !montura trofeo <id>   da un trofeo · !montura quitar   quita todas las monturas de OT-MMO
do
	local cmd = TalkAction("!montura")
	function cmd.onSay(player, words, param)
		if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
			return false
		end
		local nombre = player:getName()
		if not (nombre == "Prueba Uno" or nombre == "Prueba Dos" or nombre:find("^Kit")) then
			return false
		end
		local accion, valor = param:match("^%s*(%a+)%s*(%d*)")
		if accion == "trofeo" and Monturas.RARAS[tonumber(valor) or 0] then
			player:addItem(tonumber(valor), 1)
		elseif accion == "quitar" then
			if player:isMounted() then
				player:toggleMount(false)
			end
			for _, id in ipairs(propias()) do
				player:removeMount(id)
			end
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Uso: !montura trofeo 12308|12307|12040|12309|16153|7397 o !montura quitar")
		end
		return false
	end
	cmd:separator(" ")
	cmd:groupType("normal")
	cmd:register()
end
