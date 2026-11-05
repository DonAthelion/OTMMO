-- Sonda de JUEGO para el Canary aislado de tools/map-editor/probar-juego.sh. NUNCA va al servidor real: el script la
-- copia junto a server/scripts solo en la carpeta temporal de la prueba.
-- 1. Registra en el log («[QA] …») todo lo que el servidor manda a los jugadores: mensajes de texto, avisos y los
--    opcodes extendidos de misiones (111) y botín a dados (122). Así la prueba se lee en el log, sin cliente gráfico.
-- 2. «!qa …» (solo personajes «Qa …»): atajos para la prueba. Lo de verdad (aceptar y entregar misiones, hablar con
--    los NPC, usar objetos, pedir botín) lo hace el cliente de prueba por el protocolo, igual que el cliente web.
--      !qa ir x y z             teletransporte
--      !qa nivel n              sube al nivel n
--      !qa matar Nombre [n]     crea n monstruos al lado y los mata con este jugador como autor (cuenta para misiones)
--      !qa cazar Nombre [n] [r] mata los n más cercanos que ya existan (spawns del mapa) a r casillas
--      !qa limpiar [r]          mata todo monstruo a r casillas (dungeons)
--      !qa estado id            progreso de una misión
--      !qa inventario           lista lo que lleva (con calidad y nivel)
--      !qa tile x y z           si hay suelo en esas coordenadas absolutas
--      !qa grupo                mete a todos los «Qa …» en línea en un grupo (líder: quien lo escribe)
--      !qa dungeon fortaleza|gorruk|cripta|abadia|bastion|fundicion   mete a todos los «Qa …» en línea en una copia del dungeon
--      !qa contar Nombre [r]    cuántos monstruos de ese nombre hay a r casillas (por piso)
--      !qa donde                posición actual
--      !qa rel x y z            a (x, y, z) relativos a la esquina de la copia de dungeon en la que se está
--      !qa npc Nombre           posición del NPC
--   Para probar hechizos (23-oct, tanda Guardián/Cazador):
--      !qa oro n                suma n de oro al banco
--      !qa crear Nombre n [dx dy]  crea n monstruos vivos a (dx, dy) del jugador (por defecto 2, 0)
--      !qa vida Nombre n        los de ese nombre a 10 casillas pasan a n de vida máxima y llena
--      !qa objetivo Nombre      el jugador ataca al más cercano de ese nombre (los hechizos con objetivo lo usan)
--      !qa ver [r]              registra los monstruos a r casillas: vida, posición, velocidad, inmóvil, a quién atacan
--      !qa yo                   vida, maná, posición, nivel y los hechizos que sabe de una lista
--      !qa mirar n|s|e|o        cambia hacia dónde mira
--      !qa empujar Nombre dx dy lleva al más cercano de ese nombre a (dx, dy) del jugador
--      !qa golpe Nombre n       el más cercano de ese nombre le pega n al jugador (con !qa mortal se nota)
--      !qa mortal               el jugador deja de ser inmortal (para Interponerse / Último Bastión)
--      !qa inmortal             vuelve a serlo
--      !qa sinespera            quita las esperas de todos los hechizos del jugador y le llena el maná
--      !qa quitar [r]           borra los monstruos a r casillas (sin matarlos)
--      !qa paso dx dy           teletransporte relativo
--      !qa esperas id id …      ms que le quedan a la espera de esos hechizos
--      !qa casilla dx dy        objetos de esa casilla y si bloquea el paso
--      !qa marcas Nombre        multiplicador de daño de las marcas (Control.multMarcas) del más cercano de ese nombre
--   Tanda 2 (23-oct, Druida/Brujo/Hechicero/Prisa):
--      !qa bajar n              quita n de vida al jugador sin combate (para probar curas)
--      !qa veneno n             envenena al jugador como un monstruo (CONDITION_POISON, 5 golpes de n)
--      !qa estados              venenos, fuego, parálisis, prisa, escudo de maná, luz, velocidad del jugador
--      !qa siervos              invocaciones del jugador: nombre, vida, posición
--      !qa bono                 multiplicador de daño del jugador (Magia.multAtacante)
--      !qa aljaba n             n flechas en la aljaba
--      !qa reiniciar            olvida la rama (Talentos.reiniciar)
--      !qa quieto Nombre [s]    los de ese nombre, inmóviles s segundos (para medir áreas en el suelo)
--      !qa soltar               el jugador deja de atacar
--      !qa mana n               deja el maná en n
--   PvP (26-oct): !qa pegar Nombre_Jugador n [fuego] · !qa curar Nombre_Jugador n
--   Bardo (27-oct): !qa aprender Nombre_del_Hechizo (cp1252 con _ por espacio; «todo» = las canciones del maestro)
--      !qa canciones            qué canciones sabe el bardo y su espera
--      !qa arma id              pone ese objeto en la mano (instrumentos 60100-60138) y dice su familia
--      !qa bardo                diagnóstico de clase: atuendos, equipo de cuero e instrumentos (Equipo.info), escalera de botín
--   Clima (5-nov, clima.lua):
--      !qa clima                el clima de la región en la que está, velocidad, vida y si está al abrigo
--      !qa clima REGION TIPO [min]  fuerza el clima de una región (ids de Clima.REGIONES; «soltar» como TIPO)
--      !qa rayo [aqui]          marca un rayo ahora en la región en la que está (Clima.rayo) o en su casilla
--      !qa fogata [dx dy]       pone una fogata encendida (1998) a (dx, dy) del jugador (por defecto 1, 0)
--      !qa nodo hierba|fibra|veta [dx dy]  pone un nodo de recolección (actionId de recoleccion.lua) a (dx, dy)
--      !qa techo                pone suelo en el piso de arriba del jugador (techo de prueba)
--      !qa senal                Clima.terminar("Tierras Altas"), como la señal del Rompehielo (tierras_altas/senal.lua)
--   Gunslinger (27-oct): !qa gs        diagnóstico: atuendos, cuero y armas (Equipo.info), escalera de botín, recámara
--      !qa balas                recámara de la familia que empuña (balas, capacidad, dorada, recargando, encasquillada)
--      !qa recargaen D|B|F|T|N  empieza a recargar y pulsa como lo haría el cliente: en medio de la zona dorada (D), de la
--                               blanca fuera de la dorada (B), antes de la blanca (F), antes de la blanca diciendo que fue en
--                               la dorada (T: tiempo «del futuro») o
--                               sin pulsar (N, acaba sola)
--      !qa vaciar               deja la recámara a 0 · !qa llenar: la llena

local function log(fmt, ...)
	logger.info("[QA] " .. fmt, ...)
end

do
	local txt, op, cancel = Player.sendTextMessage, Player.sendExtendedOpcode, Player.sendCancelMessage
	function Player.sendTextMessage(self, tipo, texto, ...)
		log("{} TXT {}", self:getName(), tostring(texto))
		return txt(self, tipo, texto, ...)
	end
	function Player.sendCancelMessage(self, texto, ...)
		log("{} CANCEL {}", self:getName(), tostring(texto))
		return cancel(self, texto, ...)
	end
	function Player.sendExtendedOpcode(self, opcode, buffer, ...)
		if opcode == 111 or opcode == 122 or opcode == 115 or opcode == 125 or opcode == 131 or opcode == 132 or (opcode >= 133 and opcode <= 138) or (opcode == 109 and tostring(buffer):sub(1, 1) == "M")
			or (opcode == 141 and tostring(buffer):sub(1, 2) == "D|")
			or opcode == 147 or (opcode == 140 and tostring(buffer):sub(1, 2) == "W|") -- 147: anuncios (anuncios.lua); 140 W: su sección del Admin Panel
			or opcode == 151 or (opcode == 140 and tostring(buffer):sub(1, 2) == "K|") -- 151: clima (clima.lua); 140 K: su sección del Admin Panel
			or (opcode == 103 and tostring(buffer):sub(1, 2) == "P|")
			or (opcode == 107 and tostring(buffer):sub(1, 2) == "I|") -- 107 I: cinematica con ilustraciones (cinematica.lua)
			or opcode == 104 then -- 104: casa de subastas (subastas/subastas.lua) -- 103 P: ventana de profesión (crafteo.lua) -- 141 D: stats y puntuación del equipo (Equipo.puntuacion)
			log("{} OP{} {}", self:getName(), opcode, tostring(buffer):sub(1, 900))
		end
		return op(self, opcode, buffer, ...)
	end
end

do -- lo que dicen los NPC (Npc:say), para leer los diálogos en el log
	local nsay = Npc.say
	function Npc.say(self, texto, ...)
		log("NPC {} dice: {}", self:getName(), tostring(texto):sub(1, 600))
		return nsay(self, texto, ...)
	end
end

local function matarCon(player, m)
	local vida = m:getHealth()
	local ok = doTargetCombatHealth(player:getId(), m, COMBAT_PHYSICALDAMAGE, -(vida + 100000), -(vida + 100000), CONST_ME_NONE)
	local c = Creature(m:getId())
	local muerto = not c or c:getHealth() <= 0
	if not muerto then
		local t = Tile(player:getPosition())
		log("{} no pudo matar a {} (ok={}, vida {} -> {}, pz={}, pos {})", player:getName(), m:getName(), tostring(ok), vida, c:getHealth(),
			tostring(t and t:hasFlag(TILESTATE_PROTECTIONZONE)), player:getPosition():toString())
	end
	return muerto
end

local function cerca(player, r, filtro)
	local l = {}
	for _, c in ipairs(Game.getSpectators(player:getPosition(), false, false, r, r, r, r)) do
		if c:isMonster() and (filtro or not c:getMaster()) and (not filtro or filtro(c)) then
			l[#l + 1] = c
		end
	end
	table.sort(l, function(a, b) return a:getPosition():getDistance(player:getPosition()) < b:getPosition():getDistance(player:getPosition()) end)
	return l
end

local MATADERO = Position(1300, 1405, 7) -- linde del bosque, sin zona protegida
PRUEBA_JUEGO = true -- los comandos de prueba de las dungeons nuevas (!bastion) miran esto además de MODO_PRUEBAS
local DUNGEONS = { fortaleza = function() return Fortaleza end, gorruk = function() return Gorruk end, cripta = function() return Cripta end, abadia = function() return Abadia end, bastion = function() return Bastion end, fundicion = function() return Fundicion end, santuario = function() return Santuario end, archivo = function() return Archivo end, bateria = function() return Bateria end, palacio = function() return Palacio end, camara = function() return Camara end }

local qa = TalkAction("!qa")
function qa.onSay(player, words, param)
	-- «Qa …» o el personaje que graba los clips de Ulric (tools/clips: storage 89001 = 1, con nombre normal en pantalla)
	if not player:getName():find("^Qa ") and player:getStorageValue(89001) ~= 1 then
		return true
	end
	local a = {}
	for w in param:gmatch("%S+") do
		a[#a + 1] = w
	end
	local c = a[1]
	if c == "ir" then
		local p = Position(tonumber(a[2]), tonumber(a[3]), tonumber(a[4]))
		local ok = player:teleportTo(p, false)
		log("{} ir {} -> {}", player:getName(), p:toString(), tostring(ok ~= false) .. " " .. player:getPosition():toString())
	elseif c == "nivel" then
		local n = tonumber(a[2])
		local falta = Game.getExperienceForLevel(n) - player:getExperience()
		if falta > 0 then
			player:addExperience(falta, false)
		end
		player:addHealth(player:getMaxHealth())
		player:addMana(player:getMaxMana())
		log("{} nivel {} (vida {}/{})", player:getName(), player:getLevel(), player:getHealth(), player:getMaxHealth())
	elseif c == "matar" or c == "cazar" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local n, hechos = tonumber(a[3]) or 1, 0
		if c == "matar" then
			-- fuera de toda zona protegida (desde una PZ no se puede atacar) y lejos de los NPC; después, de vuelta
			local antes = player:getPosition()
			player:teleportTo(MATADERO, false)
			for _ = 1, n do
				local m = Game.createMonster(nombre, MATADERO, true, true)
				if m and matarCon(player, m) then
					hechos = hechos + 1
				elseif m then
					m:remove()
				end
			end
			-- la muerte se procesa al siguiente ciclo: si se vuelve ya, la misión no la cuenta (pide estar a 30 casillas)
			local pid = player:getId()
			addEvent(function()
				local p = Player(pid)
				if p then
					p:teleportTo(antes, false)
				end
			end, 600)
		else
			for _, m in ipairs(cerca(player, tonumber(a[4]) or 12, function(x) return x:getName() == nombre end)) do
				if hechos >= n then
					break
				end
				if matarCon(player, m) then
					hechos = hechos + 1
				end
			end
		end
		log("{} {} {} x{}: {}", player:getName(), c, nombre, n, hechos)
	elseif c == "limpiar" then
		-- al lado de cada uno antes de matarlo: las misiones solo cuentan muertes a 30 casillas o menos
		local n = 0
		for _, m in ipairs(cerca(player, tonumber(a[2]) or 20)) do
			if Creature(m:getId()) and m:getHealth() > 0 then
				player:teleportTo(m:getPosition(), true)
				if matarCon(player, m) then
					n = n + 1
				end
			end
		end
		log("{} limpiar: {}", player:getName(), n)
	elseif c == "herir" then -- !qa herir Nombre: daño sin autor (como un golpe de área) al más cercano, invocaciones incluidas
		local nombre = (a[2] or ""):gsub("_", " ")
		local m = cerca(player, 10, function(x) return x:getName() == nombre end)[1]
		if m then
			doTargetCombatHealth(0, m, COMBAT_PHYSICALDAMAGE, -100000, -100000, CONST_ME_DRAWBLOOD)
		end
		log("{} herir {}: {}", player:getName(), nombre, m and "hecho" or "no está")
	elseif c == "contar" then
		local nombre = (a[2] or ""):gsub("_", " ")
		log("{} contar {}: {}", player:getName(), nombre, #cerca(player, tonumber(a[3]) or 20, function(x) return x:getName() == nombre end))
	elseif c == "estado" then
		local id = a[2]
		log("{} estado {}: en curso {} · obj1 {} obj2 {} obj3 {}", player:getName(), id, tostring(Misiones.enCurso(player, id)),
			Misiones.progreso(player, id, 1), Misiones.progreso(player, id, 2), Misiones.progreso(player, id, 3))
	elseif c == "inventario" then
		local l = {}
		local function recorrer(cont)
			for i = 0, cont:getSize() - 1 do
				local it = cont:getItem(i)
				if it then
					local n = it:getAttribute(ITEM_ATTRIBUTE_NAME)
					l[#l + 1] = ("%d:%s%s"):format(it:getId(), (n and n ~= "") and n or it:getName(), it:getCount() > 1 and (" x" .. it:getCount()) or "")
					if it:isContainer() then
						recorrer(it)
					end
				end
			end
		end
		for s = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
			local it = player:getSlotItem(s)
			if it then
				if it:isContainer() then
					recorrer(it)
				else
					l[#l + 1] = ("[%d]%d:%s"):format(s, it:getId(), it:getName())
				end
			end
		end
		local buzon = player:getInbox()
		if buzon then
			for i = 0, buzon:getSize() - 1 do
				local it = buzon:getItem(i)
				if it then
					local n = it:getAttribute(ITEM_ATTRIBUTE_NAME)
					l[#l + 1] = ("buzon %d:%s"):format(it:getId(), (n and n ~= "") and n or it:getName())
				end
			end
		end
		log("{} inventario: {}", player:getName(), table.concat(l, " | "))
	elseif c == "grupo" then -- !qa grupo : todos los «Qa …» en línea en un grupo del juego (líder: quien escribe)
		local party = player:getParty() or Party(player)
		for _, p in ipairs(Game.getPlayers()) do
			if p ~= player and p:getName():find("^Qa ") and p:getParty() ~= party then
				party:addInvite(p)
				party:addMember(p)
			end
		end
		log("{} grupo de {}", player:getName(), #party:getMembers() + 1)
	elseif c == "dungeon" then
		local d = DUNGEONS[a[2] or ""] and DUNGEONS[a[2]]()
		local grupo = {}
		for _, p in ipairs(Game.getPlayers()) do
			if p:getName():find("^Qa ") or p:getStorageValue(89001) == 1 then
				grupo[#grupo + 1] = p
			end
		end
		table.sort(grupo, function(x, y) return x:getId() == player:getId() end)
		log("{} dungeon {} con {} jugadores", player:getName(), a[2], #grupo)
		if d then
			d.entrar(grupo)
		end
	elseif c == "heroica" then -- !qa heroica id: los «Qa …» en línea entran a la versión heroica (Heroica.entrar)
		local grupo = {}
		for _, p in ipairs(Game.getPlayers()) do
			if p:getName():find("^Qa ") or p:getStorageValue(89001) == 1 then
				grupo[#grupo + 1] = p
			end
		end
		table.sort(grupo, function(x, y) return x:getId() == player:getId() end)
		log("{} heroica {} con {} jugadores", player:getName(), a[2], #grupo)
		Heroica.entrar(a[2] or "", grupo)
	elseif c == "rel" then -- !qa rel x y z : a (x, y, z) relativos a la esquina de la copia de dungeon en la que estás
		local inst = Dungeon and Dungeon.instEn and Dungeon.instEn(player:getPosition())
		if inst and inst.copia and inst.copia.origen then
			local o = inst.copia.origen
			player:teleportTo(Position(o.x + tonumber(a[2]), o.y + tonumber(a[3]), tonumber(a[4])))
		end
		log("{} rel {} {} {}: {} {}", player:getName(), a[2], a[3], a[4], tostring(inst ~= nil), player:getPosition():toString())
	elseif c == "junto" then -- !qa junto Nombre_NPC | !qa junto x y z : a una casilla libre al lado (como quien llega andando)
		local destino
		if tonumber(a[2]) then
			destino = Position(tonumber(a[2]), tonumber(a[3]), tonumber(a[4]))
		else
			local n = Npc((a[2] or ""):gsub("_", " "))
			destino = n and n:getPosition()
		end
		local hecho = false
		if destino then
			for r = 1, 3 do
				for dy = -r, r do
					for dx = -r, r do
						if not hecho and math.max(math.abs(dx), math.abs(dy)) == r then
							local p = Position(destino.x + dx, destino.y + dy, destino.z)
							local t = Tile(p)
							if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature() and not t:hasFlag(TILESTATE_FLOORCHANGE) then
								player:teleportTo(p, false)
								hecho = player:getPosition() == p
							end
						end
					end
				end
			end
		end
		log("{} junto {}: {} {}", player:getName(), a[2], tostring(hecho), player:getPosition():toString())
	elseif c == "donde" then
		log("{} donde {}", player:getName(), player:getPosition():toString())
	elseif c == "cancion" then -- !qa cancion id : el efecto de esa canción del Bardo, sin flechas
		log("{} cancion {}: {}", player:getName(), a[2], tostring(Bardo.CANCIONES[tonumber(a[2])].f(player, {}, 1)))
	elseif c == "mision" then -- !qa mision marcar|asignar|quitar|entregar id : como el Admin Panel (Misiones.adminAccion)
		log("{} mision {} {}: {}", player:getName(), a[2], a[3], tostring(Misiones.adminAccion(player, a[2], a[3])))
	elseif c == "dar" then -- !qa dar id n : objetos a la mochila
		log("{} dar {} x{}: {}", player:getName(), a[2], a[3] or 1, tostring(player:addItem(tonumber(a[2]), tonumber(a[3]) or 1) ~= nil))
	elseif c == "girar" then -- !qa girar n|e|s|o : mirar hacia ahí sin andar (Torbellino)
		player:setDirection(({ n = DIRECTION_NORTH, e = DIRECTION_EAST, s = DIRECTION_SOUTH, o = DIRECTION_WEST })[a[2]])
	elseif c == "luz" then
		local c2 = player:getCondition(CONDITION_LIGHT)
		local nivel, color = player:getLight()
		log("{} luz nivel {} color {} quedan {} s", player:getName(), nivel, color, c2 and math.floor(c2:getTicks() / 1000) or 0)
	elseif c == "npc" then
		local n = Npc((a[2] or ""):gsub("_", " "))
		log("{} npc {}: {}", player:getName(), a[2], n and n:getPosition():toString() or "NO EXISTE")
	elseif c == "oro" then
		player:setBankBalance(player:getBankBalance() + (tonumber(a[2]) or 0))
		log("{} oro: banco {}", player:getName(), player:getBankBalance())
	elseif c == "crear" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local pos, ids = player:getPosition(), {}
		local p = Position(pos.x + (tonumber(a[4]) or 2), pos.y + (tonumber(a[5]) or 0), pos.z)
		for _ = 1, tonumber(a[3]) or 1 do
			local m = Game.createMonster(nombre, p, true, true)
			if m then
				ids[#ids + 1] = m:getId() .. "@" .. m:getPosition():toString()
			end
		end
		log("{} crear {}: {}", player:getName(), nombre, table.concat(ids, " "))
	elseif c == "vida" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local n, k = tonumber(a[3]) or 1000, 0
		for _, m in ipairs(cerca(player, 10, function(x) return x:getName() == nombre end)) do
			m:setMaxHealth(n)
			m:addHealth(n)
			k = k + 1
		end
		log("{} vida {} {}: {}", player:getName(), nombre, n, k)
	elseif c == "objetivo" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local m = cerca(player, 10, function(x) return x:getName() == nombre end)[1]
		if m then
			player:setTarget(m)
		end
		log("{} objetivo {}: {}", player:getName(), nombre, m and (m:getId() .. " a " .. m:getPosition():getDistance(player:getPosition())) or "no está")
	elseif c == "ver" then
		local l = {}
		for _, m in ipairs(cerca(player, tonumber(a[2]) or 8, function() return true end)) do
			local t = m:getTarget()
			local fuego = m:hasCondition(CONDITION_FIRE) or m:hasCondition(CONDITION_FIRE, 4910) or m:hasCondition(CONDITION_FIRE, 4975)
			local extra = (fuego and " FUEGO" or "") .. (m:getOutfit().lookType == 14 and " OVEJA" or "")
				.. (Magia and Magia.silenciado(m) and " MUDO" or "") .. (Magia and Magia.factorAtaque(m) ~= 1 and (" ATK" .. Magia.factorAtaque(m)) or "")
			l[#l + 1] = ("%s#%d %d/%d %d,%d vel %d%s%s%s" .. extra .. " -> %s"):format(m:getName(), m:getId(), m:getHealth(), m:getMaxHealth(),
				m:getPosition().x - player:getPosition().x, m:getPosition().y - player:getPosition().y, m:getSpeed(),
				((m:hasCondition(CONDITION_PARALYZE) or m:hasCondition(CONDITION_PARALYZE, 4960) or m:hasCondition(CONDITION_PARALYZE, 4961)) and " PARAL" or "")
					.. ((m:hasCondition(CONDITION_ROOTED) or m:hasCondition(CONDITION_ROOTED, 4960)) and " RAIZ" or ""), (m:hasCondition(CONDITION_POISON) or m:hasCondition(CONDITION_POISON, 4962)) and " VENENO" or "",
				(m:hasCondition(CONDITION_BLEEDING) or m:hasCondition(CONDITION_BLEEDING, 4963)) and " SANGRA" or "", t and t:getName() or "-")
		end
		log("{} ver: {}", player:getName(), table.concat(l, " | "))
	elseif c == "yo" then
		local sabe = {}
		for _, n in ipairs(a) do
			if n ~= "yo" then
				local nn = n:gsub("_", " ")
				sabe[#sabe + 1] = nn .. "=" .. tostring(player:hasLearnedSpell(nn))
			end
		end
		log("{} yo: nv {} vida {}/{} mana {}/{} vel {} pos {} banco {} exp {} {}", player:getName(), player:getLevel(), player:getHealth(), player:getMaxHealth(),
			player:getMana(), player:getMaxMana(), player:getSpeed(), player:getPosition():toString(), player:getBankBalance(), player:getExperience(), table.concat(sabe, " "))
	elseif c == "mirar" then
		local d = ({ n = DIRECTION_NORTH, s = DIRECTION_SOUTH, e = DIRECTION_EAST, o = DIRECTION_WEST })[a[2] or "n"]
		player:setDirection(d)
		log("{} mirar {}", player:getName(), a[2])
	elseif c == "empujar" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local m = cerca(player, 10, function(x) return x:getName() == nombre end)[1]
		local pos = player:getPosition()
		if m then
			m:teleportTo(Position(pos.x + tonumber(a[3]), pos.y + tonumber(a[4]), pos.z), true)
		end
		log("{} empujar {}: {}", player:getName(), nombre, m and m:getPosition():toString() or "no está")
	elseif c == "golpe" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local m = cerca(player, 10, function(x) return x:getName() == nombre end)[1]
		local antes = player:getHealth()
		local n = tonumber(a[3]) or math.floor(player:getMaxHealth() * (tonumber((a[3] or ""):match("^p(%d+)$")) or 0) / 100) -- «p70» = 70 % de la vida máxima
		if m then -- «melee» como 4.º: el golpe cuenta como cuerpo a cuerpo (Espinas, Represalia)
			doTargetCombatHealth(m, player, COMBAT_PHYSICALDAMAGE, -n, -n, CONST_ME_DRAWBLOOD, a[4] == "melee" and ORIGIN_MELEE or ORIGIN_SPELL)
		end
		log("{} golpe {} {}: vida {} -> {}", player:getName(), nombre, a[3], antes, player:getHealth())
	elseif c == "clima" and a[2] and a[3] then
		local ok = a[3] == "soltar" and Clima.soltar(a[2]) or Clima.forzar(a[2], a[3], tonumber(a[4]) or 30, "qa")
		log("{} clima {} {} -> {}", player:getName(), a[2], a[3], tostring(ok))
	elseif c == "clima" then
		local tipo, r = Clima.tipoEn(player:getPosition())
		local n, aviso = 0, "-"
		for _ in pairs(Clima.nieblas) do n = n + 1 end
		local m = cerca(player, 8)[1]
		if m then
			local x, y = m:getAggroRange()
			aviso = ("%s %d,%d"):format(m:getName(), x, y)
		end
		log("{} clima: region {} tipo {} abrigo {} vel {} base {} vida {}/{} nieblas {} aviso {}", player:getName(), r and r.id or "-", tipo,
			tostring(Clima.alAbrigo(player:getPosition())), player:getSpeed(), player:getBaseSpeed(), player:getHealth(), player:getMaxHealth(), n, aviso)
	elseif c == "senal" then
		local antes = Clima.actual("Tierras Altas")
		local ok = Clima.terminar("Tierras Altas") -- como lo llama tierras_altas/senal.lua
		log("{} senal del Rompehielo: {} -> terminar {} -> {}", player:getName(), tostring(antes), tostring(ok), tostring(Clima.actual("Tierras Altas")))
	elseif c == "rayo" then
		local _, r = Clima.tipoEn(player:getPosition())
		local q
		if a[2] == "aqui" then q = Clima.marcarRayo(player:getPosition()) else q = r and Clima.rayo(r.id) end
		log("{} rayo en {} -> {}", player:getName(), r and r.id or "-", q and q:toString() or "nada")
	elseif c == "fogata" or c == "nodo" or c == "techo" then
		local pos = player:getPosition()
		local dx, dy = tonumber(a[c == "nodo" and 3 or 2]) or 1, tonumber(a[c == "nodo" and 4 or 3]) or 0
		local q = Position(pos.x + dx, pos.y + dy, pos.z)
		if c == "techo" then
			q = Position(pos.x, pos.y, pos.z - 1)
			local ok = Game.createTile(q) ~= nil
			local suelo = Game.createItem(106, 1, q)
			log("{} techo en {} -> {} {}", player:getName(), q:toString(), tostring(ok), tostring(suelo ~= nil))
		else
			local AID = { veta = 46541, hierba = 46542, tronco = 46543, fibra = 46544 }
			local it = Game.createItem(c == "fogata" and 1998 or 3681, 1, q)
			if it and c == "nodo" then it:setActionId(AID[a[2] or "hierba"] or 46542) end
			log("{} {} en {} -> {} id {}", player:getName(), c, q:toString(), tostring(it ~= nil), it and it:getId() or 0)
		end
	elseif c == "mortal" then
		player:unregisterEvent("QaInmortal")
		log("{} mortal", player:getName())
	elseif c == "inmortal" then
		player:registerEvent("QaInmortal")
		log("{} inmortal", player:getName())
	elseif c == "sinespera" then
		for id = 1, 400 do
			player:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, id)
		end
		for g = 1, 4 do
			player:removeCondition(CONDITION_SPELLGROUPCOOLDOWN, CONDITIONID_DEFAULT, g)
		end
		player:addMana(player:getMaxMana())
		player:addHealth(player:getMaxHealth())
		log("{} sinespera", player:getName())
	elseif c == "quitar" then
		local n = 0
		for _, m in ipairs(cerca(player, tonumber(a[2]) or 10)) do
			m:remove()
			n = n + 1
		end
		log("{} quitar: {}", player:getName(), n)
	elseif c == "esperas" then
		local l = {}
		for i = 2, #a do
			local cd = player:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, tonumber(a[i]))
			l[#l + 1] = a[i] .. "=" .. (cd and cd:getTicks() or 0)
		end
		log("{} esperas: {}", player:getName(), table.concat(l, " "))
	elseif c == "paso" then
		local pos = player:getPosition()
		player:teleportTo(Position(pos.x + tonumber(a[2]), pos.y + tonumber(a[3]), pos.z), false)
		log("{} paso -> {}", player:getName(), player:getPosition():toString())
	elseif c == "casilla" then
		local pos = player:getPosition()
		local p = Position(pos.x + tonumber(a[2]), pos.y + tonumber(a[3]), pos.z)
		local t, l = Tile(p), {}
		for _, it in ipairs(t and t:getItems() or {}) do
			l[#l + 1] = it:getId() .. (it:getActionId() > 0 and ("(aid " .. it:getActionId() .. ")") or "")
		end
		log("{} casilla {} {}: objetos [{}] bloquea {}", player:getName(), a[2], a[3], table.concat(l, ","), tostring(t and t:hasFlag(TILESTATE_BLOCKSOLID)))
	elseif c == "tile" then -- !qa tile x y z : ¿hay casilla (suelo) en esas coordenadas absolutas? (copias viejas quitadas del mapa)
		local t = Tile(Position(tonumber(a[2]), tonumber(a[3]), tonumber(a[4])))
		log("{} tile {} {} {}: {}", player:getName(), a[2], a[3], a[4], t and (t:getGround() and "CON SUELO" or "existe sin suelo") or "VACIA")
	elseif c == "marcas" then
		local nombre = (a[2] or ""):gsub("_", " ")
		local m = cerca(player, 10, function(x) return x:getName() == nombre end)[1]
		log("{} marcas {}: {}", player:getName(), nombre, m and Control and Control.multMarcas(player, m) or "no está")
	elseif c == "reiniciar" then -- olvida la rama (Talentos.reiniciar, con el oro del banco)
		local ok, r = Talentos.reiniciar(player)
		log("{} reiniciar: {} {}", player:getName(), tostring(ok), tostring(r))
	elseif c == "bono" then -- multiplicador de daño del jugador (Magia.multAtacante: Pacto de Sangre, Despertar del Pozo)
		log("{} bono: {}", player:getName(), Magia and Magia.multAtacante(player) or "sin Magia")
	elseif c == "aljaba" then -- n flechas (3447) en la aljaba
		local q0 = player:getSlotItem(CONST_SLOT_AMMO)
		if q0 then
			q0:remove()
		end
		local r = "-"
		if (tonumber(a[2]) or 50) > 0 then
			r = player:addItemEx(Game.createItem(3447, tonumber(a[2]) or 50), false, CONST_SLOT_AMMO)
		end
		log("{} aljaba addItemEx -> {}", player:getName(), tostring(r))
		local q = player:getSlotItem(CONST_SLOT_AMMO)
		log("{} aljaba: {}", player:getName(), q and (q:getId() .. "x" .. q:getCount()) or "vacia")
	elseif c == "quieto" then -- los de ese nombre a 10 casillas, inmóviles n s (Control.inmovil), para medir áreas en el suelo
		local nombre = (a[2] or ""):gsub("_", " ")
		local k = 0
		for _, m in ipairs(cerca(player, 10, function(x) return x:getName() == nombre end)) do
			Control.inmovil(m, (tonumber(a[3]) or 10) * 1000)
			k = k + 1
		end
		log("{} quieto {}: {}", player:getName(), nombre, k)
	elseif c == "soltar" then
		player:setTarget(nil)
		log("{} soltar", player:getName())
	elseif c == "aprender" then -- Bardo: aprende un hechizo por nombre («todo»: los del maestro de su clase)
		local nombres = {}
		if a[2] == "todo" then
			for _, e in ipairs(Maestro.HECHIZOS[Talentos.clase(player) or ""] or {}) do nombres[#nombres + 1] = e.nombre end
		else
			nombres[1] = (a[2] or ""):gsub("_", " ")
		end
		for _, n in ipairs(nombres) do player:learnSpell(n) end
		if Bardo and Bardo.es(player) then Bardo.libro(player) end
		log("{} aprender: {}", player:getName(), table.concat(nombres, ", "))
	elseif c == "canciones" then
		local l = {}
		for id, d in pairs(Bardo.CANCIONES) do
			if Bardo.sabe(player, d) then
				local e = player:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, id)
				l[#l + 1] = ("%d %s %s%s"):format(id, d.nombre, d.seq, e and (" espera " .. e:getTicks()) or "")
			end
		end
		table.sort(l)
		log("{} canciones: {}", player:getName(), table.concat(l, " | "))
	elseif c == "arma" then
		local viejo = player:getSlotItem(CONST_SLOT_LEFT)
		if viejo then viejo:remove() end
		local r = player:addItemEx(Game.createItem(tonumber(a[2]) or 60113, 1), false, CONST_SLOT_LEFT)
		local it = player:getSlotItem(CONST_SLOT_LEFT)
		log("{} arma {}: {} familia {} {}", player:getName(), a[2], it and it:getName() or ("no (" .. tostring(r) .. ")"), tostring((Bardo.familia(player))), tostring((Gunslinger and Gunslinger.familia(player))))
	elseif c == "bardo" then
		local v = player:getVocation():getBaseId()
		local t = {}
		for _, lt in ipairs({ 128, 273, 2100, 136, 270, 2101 }) do t[#t + 1] = lt .. "=" .. tostring(player:hasOutfit(lt)) end
		log("{} bardo: voc {} atuendos {}", player:getName(), v, table.concat(t, " "))
		local e = {}
		for _, id in ipairs({ 3361, 34094, 7991, 60100, 60113, 60126, 60112, 3350, 3074 }) do
			local i = Equipo.info(id, v)
			e[#e + 1] = ("%d %s %s nv%d %s"):format(id, ItemType(id):getName(), i.tipo, i.nivel, i.deClase and "SI" or "no")
		end
		log("{} bardo equipo: {}", player:getName(), table.concat(e, " | "))
		local l = {}
		for _, n in ipairs({ 1, 9, 20, 45, 98, 100 }) do l[#l + 1] = n .. ":" .. Bardo.instrumento(n, Bardo.familiaRama(player) or "guerra") end
		log("{} bardo botin: rama {} -> {}", player:getName(), tostring(Bardo.familiaRama(player)), table.concat(l, " "))
	elseif c == "gs" then
		local v = player:getVocation():getBaseId()
		local t = {}
		for _, lt in ipairs({ 128, 151, 2102, 136, 155, 2103 }) do t[#t + 1] = lt .. "=" .. tostring(player:hasOutfit(lt)) end
		log("{} gs: voc {} atuendos {}", player:getName(), v, table.concat(t, " "))
		local e = {}
		for _, id in ipairs({ 3361, 34094, 7991, 60140, 60153, 60166, 60152, 60165, 60178, 3350, 3074, 60113 }) do
			local i = Equipo.info(id, v)
			e[#e + 1] = ("%d %s %s nv%d %s"):format(id, ItemType(id):getName(), i.tipo, i.nivel, i.deClase and "SI" or "no")
		end
		log("{} gs equipo: {}", player:getName(), table.concat(e, " | "))
		local l = {}
		for _, n in ipairs({ 1, 9, 20, 45, 98, 100 }) do l[#l + 1] = n .. ":" .. Gunslinger.arma(n, Gunslinger.familiaRama(player) or "pistolas") end
		log("{} gs botin: rama {} -> {}", player:getName(), tostring(Gunslinger.familiaRama(player)), table.concat(l, " "))
	elseif c == "balas" then
		local _, fam = Gunslinger.empunada(player)
		local e = Gunslinger.estado(player)
		log("{} balas: {} {}/{} dorada {} recargando {} encasquillada {} danio {}-{}", player:getName(), tostring(fam),
			fam and Gunslinger.balas(player, fam) or 0, fam and Gunslinger.capacidad(player, fam) or 0, tostring(fam and e.dorada[fam]),
			tostring(e.recarga ~= nil), tostring(e.atasco and systemTime() < e.atasco), Gunslinger.danio(player))
	elseif c == "llenar" then
		local _, fam = Gunslinger.empunada(player)
		if fam then Gunslinger.estado(player).balas[fam] = Gunslinger.capacidad(player, fam) Gunslinger.enviarEstado(player) end
		log("{} llenar {}", player:getName(), tostring(fam))
	elseif c == "vaciar" then
		local _, fam = Gunslinger.empunada(player)
		if fam then Gunslinger.balas(player, fam) Gunslinger.estado(player).balas[fam] = 0 Gunslinger.enviarEstado(player) end
		log("{} vaciar {}", player:getName(), tostring(fam))
	elseif c == "recargaen" then
		local modo = a[2] or "D"
		local ok = Gunslinger.empezarRecarga(player)
		local r = Gunslinger.estado(player).recarga
		log("{} recargaen {}: empieza {} zonas {}", player:getName(), modo, tostring(ok),
			r and ("dur %d blanca %d-%d dorada %d-%d"):format(r.dur, r.ba, r.bb, r.da, r.db) or "-")
		if r and modo ~= "N" then
			local ms = modo == "D" and math.floor((r.da + r.db) / 2) + math.random(-3, 3) * 2
				or modo == "B" and (r.db + 10 <= r.bb and r.db + 10 or r.ba + 2)
				or modo == "F" and math.floor(r.ba / 2) or math.floor(r.ba / 2)
			local pid = player:getId()
			addEvent(function()
				local p = Player(pid)
				if p then
					local dice = modo == "T" and math.floor((r.da + r.db) / 2) or ms -- T: dice que pulsó en la dorada
					Gunslinger.pulsar(p, dice)
					log("{} recargaen {}: pulsado a {} ms (cliente {})", p:getName(), modo, ms, dice)
				end
			end, ms)
		end
	elseif c == "mana" then
		player:addMana((tonumber(a[2]) or 0) - player:getMana())
		log("{} mana: {}/{}", player:getName(), player:getMana(), player:getMaxMana())
	elseif c == "bajar" then
		player:addHealth(-math.min(tonumber(a[2]) or 0, player:getHealth() - 1))
		log("{} bajar: vida {}/{}", player:getName(), player:getHealth(), player:getMaxHealth())
	elseif c == "veneno" then
		local v = Condition(CONDITION_POISON, CONDITIONID_COMBAT)
		v:setParameter(CONDITION_PARAM_DELAYED, true)
		v:addDamage(5, 2000, -(tonumber(a[2]) or 5))
		player:addCondition(v)
		log("{} veneno: {}", player:getName(), tostring(player:hasCondition(CONDITION_POISON)))
	elseif c == "estados" then
		local function h(t, ...)
			for _, sub in ipairs({ 0, ... }) do
				if player:getCondition(t, CONDITIONID_COMBAT, sub) or player:getCondition(t, CONDITIONID_DEFAULT, sub) then
					return true
				end
			end
			return false
		end
		log("{} estados: veneno {} fuego {} paral {} prisa {} escudoMana {} luz {} atributos {} vel {} base {}", player:getName(),
			tostring(h(CONDITION_POISON, 4962)), tostring(h(CONDITION_FIRE)), tostring(h(CONDITION_PARALYZE, 4960, 4961)), tostring(h(CONDITION_HASTE, 4977)),
			tostring(h(CONDITION_MANASHIELD)), tostring(h(CONDITION_LIGHT)), tostring(h(CONDITION_ATTRIBUTES, 4971, 4972, 4973, 4976)),
			player:getSpeed(), player:getBaseSpeed())
	elseif c == "siervos" then
		local l = {}
		for _, s in ipairs(player:getSummons()) do
			l[#l + 1] = ("%s %d/%d %s"):format(s:getName(), s:getHealth(), s:getMaxHealth(), s:getPosition():toString())
		end
		log("{} siervos: {}", player:getName(), table.concat(l, " | "))
	elseif c == "pegar" then -- !qa pegar Nombre_Jugador n [fuego]: golpe de este jugador a otro por el combate normal (PvP)
		local t = Player(((a[2] or ""):gsub("_", " ")))
		local n = tonumber(a[3]) or 100
		if t then
			local antes = t:getHealth()
			doTargetCombatHealth(player:getId(), t, a[4] == "fuego" and COMBAT_FIREDAMAGE or COMBAT_PHYSICALDAMAGE, -n, -n, CONST_ME_HITAREA)
			local d = Player(t:getId())
			log("{} pega {} a {}: vida {} -> {}", player:getName(), n, t:getName(), antes, d and d:getHealth() or -1)
		end
	elseif c == "equipar" then -- !qa equipar id: se pone el objeto en la ranura del cuerpo (CONST_SLOT_ARMOR)
		local it = player:addItem(tonumber(a[2]) or 0, 1, false, 1, CONST_SLOT_ARMOR)
		log("{} equipa {}: {}", player:getName(), a[2], tostring(it ~= nil))
	elseif c == "mira" then -- !qa mira: descripción de la pieza del cuerpo como al mirarla (Equipo.describir)
		for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
			local it = player:getSlotItem(slot)
			if it then
				log("{} mira ranura {} ({}): {}", player:getName(), slot, it:getId(), Equipo.describir(it, player))
			end
		end
	elseif c == "curar" then -- !qa curar Nombre_Jugador n: cura de este jugador a otro
		local t = Player(((a[2] or ""):gsub("_", " ")))
		local n = tonumber(a[3]) or 100
		if t then
			local antes = t:getHealth()
			doTargetCombatHealth(player:getId(), t, COMBAT_HEALING, n, n, CONST_ME_MAGIC_BLUE)
			log("{} cura {} a {}: vida {} -> {}", player:getName(), n, t:getName(), antes, t:getHealth())
		end
	elseif c == "dar" then -- !qa dar id n: n objetos a la mochila (materiales de crafteo)
		local it = player:addItem(tonumber(a[2]) or 0, tonumber(a[3]) or 1, false)
		log("{} dar {} x{}: {} (tiene {})", player:getName(), a[2], a[3] or 1, tostring(it ~= nil), player:getItemCount(tonumber(a[2]) or 0))
	elseif c == "storage" then -- !qa storage clave valor (oficios 47100-47104, emblemas 47912)
		player:setStorageValue(tonumber(a[2]), tonumber(a[3]))
		log("{} storage {} = {}", player:getName(), a[2], player:getStorageValue(tonumber(a[2])))
	elseif c == "semilla" then -- !qa semilla n: fija la semilla del minijuego de crafteo (0 = al azar otra vez)
		Crafteo.semillaPrueba = (tonumber(a[2]) or 0) > 0 and tonumber(a[2]) or nil
		log("{} semilla minijuego {}", player:getName(), tostring(Crafteo.semillaPrueba))
	elseif c == "calidades" then -- !qa calidades oficio minimo puntuacion|saltar veces: reparto real de Crafteo.tirarCalidad
		local n, minimo, veces = tonumber(a[2]) or 1, tonumber(a[3]) or 1, tonumber(a[5]) or 10000
		local p = a[4] ~= "saltar" and tonumber(a[4]) or nil
		local orden, cuenta = { ["común"] = 1, ["poco común"] = 2, ["rara"] = 3, ["épica"] = 4 }, { 0, 0, 0, 0 }
		for _ = 1, veces do
			local q = orden[Crafteo.tirarCalidad(n, minimo, p).nombre]
			cuenta[q] = cuenta[q] + 1
		end
		for i = 1, 4 do cuenta[i] = ("%.1f"):format(100 * cuenta[i] / veces) end
		log("calidades oficio {} minimo {} puntuacion {} ({} tiradas): {}", n, minimo, a[4] or "saltar", veces, table.concat(cuenta, " / "))
	elseif c == "cuenta" then -- !qa cuenta id [storage]: cuántos hay en mochila + buzón (y el valor de un storage: xp de oficio)
		local id, st = tonumber(a[2]) or 0, tonumber(a[3])
		local b, enBuzon = player:getInbox(), 0
		for _, it in ipairs(b and b:getItems(true) or {}) do
			if it:getId() == id then enBuzon = enBuzon + it:getCount() end
		end
		log("{} cuenta {}: mochila {} buzon {}{}", player:getName(), id, player:getItemCount(id), enBuzon,
			st and (" storage " .. st .. " = " .. player:getStorageValue(st)) or "")
	elseif c == "obra" then -- !qa obra id: nombre, descripción, calidad y «obra» de cada objeto con ese id en la mochila y el buzón
		local m, b, l = player:getSlotItem(CONST_SLOT_BACKPACK), player:getInbox(), {}
		for _, it in ipairs(m and m:getItems(true) or {}) do l[#l + 1] = it end
		for _, it in ipairs(b and b:getItems(true) or {}) do l[#l + 1] = it end
		for _, it in ipairs(l) do
			if it:getId() == tonumber(a[2]) then
				log("{} obra {}: nombre={} calidad={} obra={} desc={}", player:getName(), a[2], tostring(it:getAttribute(ITEM_ATTRIBUTE_NAME)),
					tostring(it:getCustomAttribute("calidad")), tostring(it:getCustomAttribute("obra")), tostring(it:getAttribute(ITEM_ATTRIBUTE_DESCRIPTION)))
			end
		end
	elseif c == "ponerse" then -- !qa ponerse id: de la mochila a su ranura si Equipo.permite lo deja (como al arrastrarlo)
		local id = tonumber(a[2]) or 0
		local it = player:getItemById(id, true)
		local tipo = ItemType(id)
		local sp = tipo:getSlotPosition()
		local destino = (bit.band(sp, SLOTP_HEAD) ~= 0 and CONST_SLOT_HEAD) or (bit.band(sp, SLOTP_ARMOR) ~= 0 and CONST_SLOT_ARMOR)
			or (bit.band(sp, SLOTP_LEGS) ~= 0 and CONST_SLOT_LEGS) or (bit.band(sp, SLOTP_FEET) ~= 0 and CONST_SLOT_FEET)
			or (tipo:getWeaponType() == WEAPON_SHIELD and CONST_SLOT_RIGHT) or CONST_SLOT_LEFT
		local ok, motivo = Equipo.permite(player, id)
		if it and ok then
			local viejo = player:getSlotItem(destino)
			if viejo then viejo:remove() end
			local copia = it:clone()
			it:remove()
			player:addItemEx(copia, false, destino)
		end
		local puesto = player:getSlotItem(destino)
		log("{} ponerse {}: permite {} {} -> ranura {} = {}", player:getName(), id, tostring(ok), tostring(motivo or ""), destino,
			puesto and (puesto:getId() .. " " .. (puesto:getAttribute(ITEM_ATTRIBUTE_NAME) or puesto:getName())) or "vacía")
	elseif c == "pieza" then -- !qa pieza id calidad [gemas]: pieza con calidad (Equipo.dar) y gemas engarzadas («60200,0»)
		local it = Equipo.dar(player, tonumber(a[2]) or 0, tonumber(a[3]) or 0)
		if it and a[4] then it:setCustomAttribute("gemas", a[4]) end
		log("{} pieza {} calidad {} gemas {}: {}", player:getName(), a[2], a[3] or 0, a[4] or "", tostring(it ~= nil))
	elseif c == "attrs" then -- !qa attrs id: calidad, tier y gemas de cada objeto con ese id en la mochila
		local l = {}
		local m = player:getSlotItem(CONST_SLOT_BACKPACK)
		for _, it in ipairs(m and m:getItems(true) or {}) do
			if it:getId() == tonumber(a[2]) then
				l[#l + 1] = ("x%d calidad=%s tier=%s gemas=%s"):format(it:getCount(), tostring(it:getCustomAttribute("calidad")),
					tostring(it.getTier and it:getTier() or 0), tostring(it:getCustomAttribute("gemas")))
			end
		end
		log("{} attrs {}: {}", player:getName(), a[2], #l > 0 and table.concat(l, " | ") or "ninguno")
	elseif c == "subasta" then -- !qa subasta vencer id | migrar | resolver | oro: ganchos de prueba de subastas/subastas.lua
		if a[2] == "vencer" then
			db.query(("UPDATE `otmmo_subastas` SET `vence` = %d WHERE `id` = %d"):format(os.time() - 1, tonumber(a[3]) or 0))
			log("{} subasta vencer {}: {} cerradas", player:getName(), a[3], Subastas.cerrarVencidas())
		elseif a[2] == "migrar" then
			log("{} subasta migrar: {}", player:getName(), Subastas.migrar())
		elseif a[2] == "resolver" then
			Subastas.resolver(false)
		elseif a[2] == "oro" then
			log("{} oro: mochila {} banco {}", player:getName(), player:getMoney(), player:getBankBalance())
		end
	elseif c == "vocacion" then
		player:setVocation(Vocation(tonumber(a[2])))
		log("{} vocacion {}", player:getName(), player:getVocation():getName())
	end
	return false
end
qa:separator(" ")
qa:groupType("normal")
qa:register()

local arranque = GlobalEvent("QaArranque")
function arranque.onStartup()
	log("sonda de juego cargada")
	return true
end
arranque:register()

-- Los «Qa …» no reciben daño (los teletransportes los dejan entre monstruos; morir cortaría el escenario).
local inmortal = CreatureEvent("QaInmortal")
function inmortal.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING then
		return 0, primaryType, 0, secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
inmortal:register()
local qaLogin = CreatureEvent("QaLogin")
function qaLogin.onLogin(player)
	if player:getName():find("^Qa ") then
		player:registerEvent("QaInmortal")
	end
	return true
end
qaLogin:register()
