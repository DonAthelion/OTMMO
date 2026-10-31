-- Sonda de PRUEBA de Vigilia por barrios (solo para el Canary aislado de probar-juego.sh; nunca va al servidor real).
-- Necesita VB_RUTAS (zz_vigilia_qa_rutas.lua, generado de rutas_qa.json). Solo personajes «Qa …».
--   !vb templo     posición del templo del pueblo y del jugador
--   !vb rutas      recorre cada ruta (templo → NPC, estación, buzón, puerta de casa) tramo a tramo con el buscador de
--                  caminos de Canary (creature:getPathTo); cada tramo del mismo piso tiene que tener camino
--   !vb buzones    cada buzón de Correo.EN_MAPA tiene el 3501 en su casilla
--   !vb estaciones cada estación de crafteo tiene su objeto con su actionId
--   !vb npcs       los NPC de Vigilia existen y dónde están
local function log(fmt, ...) logger.info("[QA] VB " .. fmt, ...) end
local t = TalkAction("!vb")
function t.onSay(player, words, param)
	if not player:getName():find("^Qa ") then return false end
	local cmd = (param or ""):match("^%s*(%S*)")
	if cmd == "templo" then
		local tw = Town(1); local p = tw:getTemplePosition(); local q = player:getPosition()
		log("templo {} {} {} jugador {} {} {}", p.x, p.y, p.z, q.x, q.y, q.z)
	elseif cmd == "rutas" then
		-- tramo a tramo, con 150 ms entre teletransportes (Canary limita los teletransportes seguidos)
		local lista = {}
		for nombre, pts in pairs(VB_RUTAS or {}) do lista[#lista + 1] = { nombre, pts } end
		local pid, ok, fallo, tramos, puertas = player:getId(), 0, 0, 0, 0
		local function puerta(p) local t = Tile(Position(p[1], p[2], p[3])); if not t then return false end
			for _, it in ipairs(t:getItems() or {}) do if it:getType():isDoor() then return true end end
			return false end
		local function paso(r, i, bien)
			local pl = Player(pid); if not pl then return end
			if r > #lista then log("rutas ok={} fallo={} tramos={} puertas={}", ok, fallo, tramos, puertas); pl:teleportTo(Town(1):getTemplePosition(), true); return end
			local nombre, pts = lista[r][1], lista[r][2]
			if i >= #pts then if bien then ok = ok + 1 else fallo = fallo + 1 end; return addEvent(paso, 10, r + 1, 1, true) end
			local a, b = pts[i], pts[i + 1]
			if a[3] == b[3] then
				if puerta(a) or puerta(b) then puertas = puertas + 1
				else
					pl:teleportTo(Position(a[1], a[2], a[3]), true); tramos = tramos + 1
					if not pl:getPathTo(Position(b[1], b[2], b[3]), 0, 1, true, false, 30) then
						log("FALLO {} tramo {} ({},{},{}) -> ({},{},{})", nombre, i, a[1], a[2], a[3], b[1], b[2], b[3])
						fallo = fallo + 1; return addEvent(paso, 160, r + 1, 1, true)
					end
				end
			end
			addEvent(paso, 160, r, i + 1, bien)
		end
		paso(1, 1, true)
	elseif cmd == "buzones" then
		local ok, mal = 0, 0
		for _, b in ipairs(Correo and Correo.EN_MAPA or {}) do
			local tile = Tile(Position(b[1], b[2], b[3]))
			if tile and tile:getItemById(3501) then ok = ok + 1 else mal = mal + 1; log("buzón sin 3501 en {} {} {}", b[1], b[2], b[3]) end
		end
		log("buzones ok={} mal={} posiciones_correo={}", ok, mal, Correo and Correo.posiciones and #Correo.posiciones or -1)
	elseif cmd == "estaciones" then
		for id, e in pairs(VB_ESTACIONES or {}) do
			local tile = Tile(Position(e[1], e[2], e[3])); local it = tile and tile:getItemById(e[4])
			log("estación {} {} {} {}: {}", id, e[1], e[2], e[3], it and ("aid " .. it:getActionId()) or "SIN OBJETO")
		end
	elseif cmd == "preparar" then   -- !vb preparar oficio: profesión, 2 materiales y junto a la estación
		local of = (param or ""):match("preparar%s+(%a+)")
		local ING = { herreria = 5880, carpinteria = 5901, alquimia = 3736, sastreria = 5878, cocina = 3577 }
		local IDX = { herreria = 1, alquimia = 2, carpinteria = 3, sastreria = 4 }
		local e = VB_ESTACIONES and VB_ESTACIONES[of]
		if not e then log("preparar: oficio desconocido {}", tostring(of)); return true end
		if IDX[of] then player:setStorageValue(47106, IDX[of]) end
		player:addItem(ING[of], 4)
		player:teleportTo(Position(e[1], e[2] + 1, e[3]), true)
		log("preparado {} junto a {} {} {}", of, e[1], e[2], e[3])
	elseif cmd == "tiene" then
		local id = tonumber((param or ""):match("tiene%s+(%d+)"))
		log("tiene {}: {}", id, player:getItemCount(id))
	elseif cmd == "buzon" then   -- !vb buzon n: al lado del buzón n de Correo.EN_MAPA
		local n = tonumber((param or ""):match("buzon%s+(%d+)")) or 1
		local b = Correo.EN_MAPA[n]
		for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 } }) do
			local q = Position(b[1] + d[1], b[2] + d[2], b[3]); local t = Tile(q)
			if t and t:getGround() and not t:hasProperty(CONST_PROP_BLOCKSOLID) then player:teleportTo(q, true); log("junto al buzón {} en {} {} {}", n, q.x, q.y, q.z); break end
		end
	elseif cmd == "npcs" then
		for _, n in ipairs({ "Hermana Lys", "Corvo", "Oren", "Brann", "Maren", "Telmo", "Brunna", "Gaspar", "Dagna", "Anselmo" }) do
			local c = Npc(n); local p = c and c:getPosition()
			log("npc {}: {}", n, p and ("%d %d %d"):format(p.x, p.y, p.z) or "NO EXISTE")
		end
	end
	return true
end
t:separator(" ")
t:groupType("normal")
t:register()

do -- abrir el correo (opcode 150) y la ventana de recetas (103 R) también salen en el log
	local op = Player.sendExtendedOpcode
	function Player.sendExtendedOpcode(self, opcode, buffer, ...)
		if opcode == 150 or (opcode == 103 and tostring(buffer):sub(1, 2) == "R|") then
			log("{} OP{} {}", self:getName(), opcode, tostring(buffer):sub(1, 160))
		end
		return op(self, opcode, buffer, ...)
	end
end
