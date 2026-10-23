-- Sonda de la PRUEBA TÉCNICA de instancias (vault OT-MMO/dungeons/instancias.md §5 paso 1). Solo para el Canary
-- aislado (proyecto «otmmo-instancias»): se copia junto a server/scripts en la carpeta temporal. Todo sale al log con
-- «[INST]». Órdenes (solo personajes «Qa …»):
--   !inst registrar            tipos «prueba» (fila 0, ~1 000 casillas) y «grande» (filas 1-8, ~3 300 casillas)
--   !inst abrir [tipo]         abre una copia y mete al jugador en su llegada (mide la espera)
--   !inst montar               en la copia del jugador: puerta, monstruo, oro tirado, escalera (prepara el «reinicio»)
--   !inst comprobar            qué hay ahora en esas casillas (puerta, monstruos, oro)
--   !inst combate              monstruo al lado: el jugador le pega y se mira si el monstruo devuelve
--   !inst cerrar               cierra la copia del jugador (lo saca a la ciudad) y la recarga
--   !inst reabrir              vuelve a meter al jugador en la última copia que tuvo (ya recargada)
--   !inst recargas n           n recargas seguidas del mismo hueco (fila 0); RSS antes/después
--   !inst copias n [tipo]      abre n copias a la vez; RSS cada 10
--   !inst repartir             mete a todos los «Qa …» conectados en copias abiertas (uno por copia, en bucle)
--   !inst aggro                prueba del radio de aviso (Monster:setAggroRange), si el binario lo tiene
--   !inst rss                  memoria del proceso
--   !inst donde                posición y copia

local function log(fmt, ...)
	logger.info("[INST] " .. fmt, ...)
end

local function rss()
	local f = io.open("/proc/self/status", "r")
	if not f then
		return -1, -1
	end
	local txt = f:read("*a")
	f:close()
	return tonumber(txt:match("VmRSS:%s*(%d+)")) or -1, tonumber(txt:match("VmHWM:%s*(%d+)")) or -1
end

local function logRss(tag)
	local r, h = rss()
	log("RSS {} = {} MB (pico {} MB) | {}", tag, string.format("%.1f", r / 1024), string.format("%.1f", h / 1024), Instancias.resumen())
	return r
end

local REL = {
	llegada = { x = 3, y = 3, z = 7 },
	puerta = { x = 15, y = 10, z = 7 },
	oro = { x = 6, y = 6, z = 7 },
	monstruo = { x = 10, y = 6, z = 7 },
	escalera = { x = 5, y = 20, z = 7 },
}
local MONSTRUO = "Bandido Veterano"
local ultimaCopia = {} -- guid -> copia
local CIUDAD = Position(1512, 1396, 7)

local function copiaDe(player)
	return Instancias.copiaEn(player:getPosition()) or ultimaCopia[player:getGuid()]
end

local function fuerte(player)
	player:setMaxHealth(20000)
	player:addHealth(20000)
end

local function registrar()
	if not Instancias.tipos.prueba then
		Instancias.registrar("prueba", { plantilla = "prueba.otbm", filas = { 0 }, ancho = 30, alto = 30, pisos = { 7, 8 }, llegada = REL.llegada })
		Instancias.registrar("grande", { plantilla = "prueba-3000.otbm", filas = { 1, 2, 3, 4, 5, 6, 7, 8 }, ancho = 56, alto = 56, pisos = { 7, 8 }, llegada = REL.llegada })
		Instancias.registrar("recarga", { plantilla = "prueba.otbm", filas = { 9 }, ancho = 30, alto = 30, pisos = { 7, 8 }, llegada = REL.llegada })
		Instancias.registrar("recargaG", { plantilla = "prueba-3000.otbm", filas = { 10 }, ancho = 56, alto = 56, pisos = { 7, 8 }, llegada = REL.llegada })
	end
end

local function contarEn(pos, id)
	local t = Tile(pos)
	if not t then
		return "sin casilla"
	end
	local n = 0
	for _, it in ipairs(t:getItems() or {}) do
		if it:getId() == id then
			n = n + it:getCount()
		end
	end
	return n
end

local function estadoCopia(copia)
	local pt = Tile(copia:pos(REL.puerta))
	local puerta = pt and (pt:getItemById(1629) and "cerrada(1629)" or pt:getItemById(1630) and "abierta(1630)" or "?") or "sin casilla"
	local mons = #copia:monstruos()
	return string.format("puerta=%s monstruos=%d oro=%s", puerta, mons, tostring(contarEn(copia:pos(REL.oro), 3031)))
end

local function aggro(player, copia)
	if not Monster.setAggroRange then
		log("aggro: este binario NO tiene Monster:setAggroRange")
		return
	end
	fuerte(player)
	-- jugador quieto en (20,20); casos: desplazamiento del monstruo y radio
	local P = copia:pos(20, 20, 7)
	player:teleportTo(P)
	local casos = {
		{ "dx=8 dy=0 radio 6x4", 8, 0, 6 },
		{ "dx=5 dy=0 radio 6x4", 5, 0, 6 },
		{ "dx=0 dy=5 radio 6x4", 0, 5, 6 },
		{ "dx=3 dy=4 radio 6x4", 3, 4, 6 },
		{ "dx=8 dy=0 sin radio (vista 11)", 8, 0, -1 },
		{ "dx=8 dy=0 radio 6x4 + el jugador le pega", 8, 0, 6, true },
	}
	local pid = player:getId()
	local i = 0
	local function siguiente()
		i = i + 1
		local c = casos[i]
		local p = Player(pid)
		if not c or not p then
			log("aggro: fin")
			return
		end
		-- la copia en (20,20) tiene tabique en x=15: los monstruos van al este (x 21-28)
		local mpos = Position(P.x + c[2], P.y + c[3], 7)
		local m = Game.createMonster(MONSTRUO, mpos, false, true)
		if not m then
			log("aggro {}: no se pudo crear el monstruo en {}", c[1], mpos:toString())
			return addEvent(siguiente, 100)
		end
		if c[4] >= 0 then
			m:setAggroRange(c[4], 4)
		end
		local ax, ay = m:getAggroRange()
		if c[5] then
			doTargetCombatHealth(pid, m, COMBAT_PHYSICALDAMAGE, -1, -1, CONST_ME_NONE)
		end
		local mid = m:getId()
		addEvent(function()
			local mm = Monster(mid)
			local t = mm and mm:getTarget()
			log("aggro {} (radio efectivo {}x{}): objetivo = {}", c[1], ax, ay, t and t:getName() or "NINGUNO")
			if mm then
				mm:remove()
			end
			local pp = Player(pid)
			if pp then
				pp:teleportTo(P)
				pp:addHealth(20000)
			end
			addEvent(siguiente, 500)
		end, 3500)
	end
	siguiente()
end

local inst = TalkAction("!inst")
function inst.onSay(player, words, param)
	if not player:getName():find("^Qa ") then
		return true
	end
	local a = {}
	for w in param:gmatch("%S+") do
		a[#a + 1] = w
	end
	local c = a[1]
	local pid = player:getId()
	registrar()
	if c == "registrar" then
		logRss("tras registrar")
	elseif c == "rss" then
		logRss("pedido")
	elseif c == "donde" then
		local cp = Instancias.copiaEn(player:getPosition())
		log("{} en {} copia={}", player:getName(), player:getPosition():toString(), cp and (cp.tipo .. "#" .. cp.fila .. ":" .. cp.col) or "ninguna")
	elseif c == "abrir" then
		local tipo = a[2] or "prueba"
		local t0 = systemTime()
		Instancias.abrir(tipo, function(copia, err)
			local p = Player(pid)
			if not copia then
				log("abrir {}: FALLO {}", tipo, tostring(err))
				return
			end
			local destino = copia:pos(REL.llegada)
			local ok = p and p:teleportTo(destino)
			if p then
				ultimaCopia[p:getGuid()] = copia
				fuerte(p)
			end
			log("abrir {}: copia {}#{}:{} origen {} lista en {} ms; teleporte a {} -> {} ({})", tipo, copia.tipo, copia.fila, copia.col, copia.origen:toString(), systemTime() - t0,
				destino:toString(), p and p:getPosition():toString() or "?", tostring(ok))
		end)
	elseif c == "montar" then
		local copia = copiaDe(player)
		if not copia then
			return false
		end
		Game.createItem(3031, 37, copia:pos(REL.oro))
		local m = Game.createMonster(MONSTRUO, copia:pos(REL.monstruo), false, true)
		local pt = Tile(copia:pos(REL.puerta))
		local d = pt and pt:getItemById(1629)
		if d then
			d:transform(1630) -- abrir la puerta (además de la prueba por el protocolo, por si el jugador no llega)
		end
		log("montar: oro en {}, monstruo {} en {}; {}", copia:pos(REL.oro):toString(), m and "sí" or "NO", copia:pos(REL.monstruo):toString(), estadoCopia(copia))
	elseif c == "comprobar" then
		local copia = copiaDe(player)
		if copia then
			log("comprobar {}#{}:{}: {} | jugador en {}", copia.tipo, copia.fila, copia.col, estadoCopia(copia), player:getPosition():toString())
		end
	elseif c == "puerta" then
		local copia = copiaDe(player)
		local pt = copia and Tile(copia:pos(REL.puerta))
		log("puerta {}: {}", copia and copia:pos(REL.puerta):toString() or "?", pt and (pt:getItemById(1629) and "cerrada" or pt:getItemById(1630) and "ABIERTA" or "?") or "sin casilla")
	elseif c == "combate" then
		if a[2] == "mundo" then
			player:teleportTo(Position(1300, 1405, 7)) -- control: lo mismo en el mapa principal
		elseif not copiaDe(player) then
			return false
		end
		fuerte(player)
		local p0 = player:getPosition()
		local m = Game.createMonster(MONSTRUO, Position(p0.x + 1, p0.y, p0.z), false, true)
		if not m then
			log("combate: no se pudo crear el monstruo")
			return false
		end
		local vm = m:getHealth()
		doTargetCombatHealth(pid, m, COMBAT_PHYSICALDAMAGE, -50, -50, CONST_ME_HITAREA)
		local vm2 = m:getHealth()
		local vp = player:getHealth()
		local mid = m:getId()
		addEvent(function()
			local p, mm = Player(pid), Monster(mid)
			log("combate en {}: jugador pegó {} -> {}; monstruo objetivo={} ; vida jugador {} -> {} (el monstruo le pegó: {})", p0:toString(), vm, vm2,
				mm and mm:getTarget() and mm:getTarget():getName() or "ninguno", vp, p and p:getHealth() or -1, tostring(p and p:getHealth() < vp))
			if mm then
				mm:remove()
			end
		end, 10000)
	elseif c == "cerrar" then
		local copia = copiaDe(player)
		if not copia then
			log("cerrar: sin copia")
			return false
		end
		local t0 = systemTime()
		Instancias.cerrar(copia, CIUDAD, function(ok)
			log("cerrar {}#{}:{}: recargada ok={} en {} ms; {}", copia.tipo, copia.fila, copia.col, tostring(ok), systemTime() - t0, Instancias.resumen())
		end)
		log("cerrar: jugador ahora en {}", player:getPosition():toString())
	elseif c == "reabrir" then
		local vieja = ultimaCopia[player:getGuid()]
		Instancias.abrir(vieja and vieja.tipo or "prueba", function(copia, err)
			local p = Player(pid)
			if not copia or not p then
				log("reabrir: FALLO {}", tostring(err))
				return
			end
			ultimaCopia[p:getGuid()] = copia
			p:teleportTo(copia:pos(REL.llegada))
			log("reabrir: copia {}#{}:{} (la misma: {}); {}", copia.tipo, copia.fila, copia.col, tostring(vieja and vieja.fila == copia.fila and vieja.col == copia.col), estadoCopia(copia))
		end)
	elseif c == "recargas" then
		-- tipo propio en la fila 9: abrir siempre devuelve el hueco 9:0 (el primero «listo»), cerrar lo recarga
		local n = tonumber(a[2]) or 1000
		local tipo = a[3] == "grande" and "recargaG" or "recarga"
		local antes = logRss("antes de " .. n .. " recargas (" .. tipo .. ")")
		local hechas, t0, c0 = 0, systemTime(), os.clock()
		local function una()
			if hechas >= n then
				log("recargas: CPU del proceso {} ms por recarga (os.clock, todos los hilos)", string.format("%.2f", (os.clock() - c0) * 1000 / n))
				local despues = logRss("después de " .. n .. " recargas")
				log("recargas: {} de {} en {} ms ({} ms de media, con la espera del despachador); RSS {} KB ({} B por recarga)", n, tipo, systemTime() - t0,
					string.format("%.2f", (systemTime() - t0) / n), despues - antes, string.format("%.0f", (despues - antes) * 1024 / n))
				return
			end
			Instancias.abrir(tipo, function(copia, err)
				if not copia then
					log("recargas: FALLO {}", tostring(err))
					return
				end
				if hechas == 0 then
					log("recargas: hueco {}:{}", copia.fila, copia.col)
				end
				Instancias.cerrar(copia, CIUDAD, function()
					hechas = hechas + 1
					if hechas % 250 == 0 then
						logRss("recarga " .. hechas)
					end
					addEvent(una, 0)
				end)
			end)
		end
		una()
	elseif c == "copias" then
		local n = tonumber(a[2]) or 100
		local tipo = a[3] or "grande"
		local antes = logRss("antes de abrir " .. n .. " copias de " .. tipo)
		local hechas, t0, c0 = 0, systemTime(), os.clock()
		for k = 1, n do
			Instancias.abrir(tipo, function(copia, err)
				hechas = hechas + 1
				if not copia then
					log("copias: la {} falló: {}", k, tostring(err))
				end
				if hechas % 10 == 0 or hechas == n then
					logRss(hechas .. " copias de " .. tipo .. " abiertas")
				end
				if hechas == n then
					log("copias: CPU del proceso {} ms por copia (os.clock)", string.format("%.2f", (os.clock() - c0) * 1000 / n))
					local d = logRss("fin")
					log("copias: {} copias de {} en {} ms; RSS +{} MB ({} KB por copia)", n, tipo, systemTime() - t0, string.format("%.1f", (d - antes) / 1024),
						string.format("%.0f", (d - antes) / n))
				end
			end)
		end
	elseif c == "repartir" then
		local abiertas = {}
		for _, h in pairs(Instancias.huecos) do
			if h.copia then
				abiertas[#abiertas + 1] = h.copia
			end
		end
		local i = 0
		for _, p in ipairs(Game.getPlayers()) do
			if p:getName():find("^Qa ") and #abiertas > 0 and p:getId() ~= pid then
				i = i + 1
				local cp = abiertas[(i - 1) % #abiertas + 1]
				p:teleportTo(cp:pos(4 + (i % 5), 4 + math.floor(i / 5) % 5, 7))
				fuerte(p)
			end
		end
		log("repartir: {} jugadores en {} copias", i, #abiertas)
	elseif c == "aggro" then
		local copia = copiaDe(player)
		if copia then
			aggro(player, copia)
		end
	elseif c == "mover" then
		-- moverse con la misma función que el protocolo (Game::internalMoveCreature): dirección n veces
		local dir = ({ n = DIRECTION_NORTH, s = DIRECTION_SOUTH, e = DIRECTION_EAST, o = DIRECTION_WEST })[a[2] or "e"]
		local p0 = player:getPosition()
		local r = player:move(dir)
		log("mover {}: {} -> {} (ret {})", a[2], p0:toString(), player:getPosition():toString(), tostring(r))
	elseif c == "ir" then
		local copia = copiaDe(player)
		if copia then
			local p = copia:pos(tonumber(a[2]), tonumber(a[3]), tonumber(a[4]))
			player:teleportTo(p)
			log("ir {} -> {}", p:toString(), player:getPosition():toString())
		end
	end
	return false
end
inst:separator(" ")
inst:groupType("normal")
inst:register()

local arranque = GlobalEvent("InstPruebaArranque")
function arranque.onStartup()
	logRss("al arrancar")
end
arranque:register()

-- daño recibido por los «Qa …» (para ver si el monstruo pega dentro de la copia igual que en el mundo)
local danio = CreatureEvent("InstPruebaDanio")
function danio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if creature:isPlayer() and attacker and attacker:isMonster() then
		log("daño a {} de {} en {}: {} ({})", creature:getName(), attacker:getName(), creature:getPosition():toString(), primaryDamage, primaryType)
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
danio:register()
local alEntrar = CreatureEvent("InstPruebaLogin")
function alEntrar.onLogin(player)
	if player:getName():find("^Qa ") then
		player:registerEvent("InstPruebaDanio")
	end
	return true
end
alEntrar:register()
