-- Admin Panel: el cliente (game_admin) solo enseña el botón del micromenú y la ventana a quien el servidor diga que es
-- admin. El cliente no puede saberlo solo: Canary no manda el paquete de acciones de GM, así que g_game.isGM() siempre
-- da falso. Cada acción del panel que se añada debe volver a comprobar esAdmin() aquí.
-- Admin = grupo con acceso (Gamemaster, CM, Dios) O marcado en otmmo_admins. La marca la pone el panel web
-- (tools/panel, ficha del personaje «Hacer admin») y no cambia el grupo: el personaje sigue jugando normal. Se lee al
-- pedirla el cliente (al entrar), así que un cambio rige desde la próxima entrada.
-- Opcode extendido 140: cliente -> servidor «P» (pedir), «N|<nivel>[|<pct>]» (fijar su propio nivel, 1-100, y el avance
-- hacia el siguiente, 0-99 %) y «S|<id>|<valor>[|<pct>]» (lo mismo con un skill base: 0-6 = SKILL_FIST..SKILL_FISHING,
-- 99 = nivel mágico);
-- «Q|<accion>|<id>|<i>» (misiones del propio personaje: lista, ver, asignar, reiniciar, quitar, avanzar, cumplir,
-- marcar, entregar; las hace misiones/misiones.lua, Misiones.admin*);
-- «A|<pestaña>|<página>|<orden>|<dir>|<sub>|<texto>» (catálogo de objetos, 72 por página; orden: nombre, nivel, ataque,
-- defensa, armadura, vida, mana; dir: asc/desc; sub: subgrupo de Armas / Armaduras / VALDREN, vacío = todos) y
-- «T|<id>|<cantidad>|<calidad>[|<gema,…>]» (dárselos; las gemas, una por hueco) y «U|<id>|<calidad>» (sus huecos y
-- las gemas para elegir; el servidor responde «U|<json>»);
-- «H|lista», «H|1|<nombre>» / «H|0|<nombre>» (desbloquear / bloquear un hechizo aprendible de su clase);
-- «R|estado», «R|rama|<id>», «R|rango|<id>|<n>», «R|vaciar» (talentos sin reglas; los hace talentos.lua, Talentos.admin*);
-- «W|lista», «W|crear|…», «W|cancelar|<id>» (anuncios del servidor; los hace anuncios.lua, responde «W|<json>»);
-- «K|lista», «K|forzar|<región>|<tipo>|<minutos>», «K|soltar|<región>» (clima por región; los hace clima.lua, responde
-- «K|<json>»);
-- «C|estado», «C|<vocación>» (cambiar de clase: borra talentos y hechizos aprendidos, recalcula vida/maná/capacidad y
-- desconecta a los 3 s para que el cliente vea la clase nueva al volver a entrar);
-- servidor -> cliente «G|1» (admin) o «G|0», «C|<vocación base>», «L|<json>» (lista de misiones), «D|<json>» (detalle),
-- «I|<json>» (página del catálogo), «H|<json>» (aprendibles de su clase y si los sabe), «R|<json>» (rama y rangos).

local OPCODE = 140
local NIVEL_MAX = 100 -- tope del juego (canary/data/events/scripts/player.lua)
local MAGICO = 99
local SKILL_MAX = 150 -- mismo tope que el panel del cliente (game_admin)
local NOMBRES = { [0] = "Puños", "Maza", "Espada", "Hacha", "Distancia", "Escudo", "Pesca", [MAGICO] = "Nivel mágico" }

-- Experiencia de inicio de un nivel (fórmula de Tibia; la misma del tope en player.lua).
local function expDeNivel(l)
	return math.floor(50 * l ^ 3 / 3 - 100 * l ^ 2 + 850 * l / 3 - 200)
end

-- Artículos (menú creativo) -------------------------------------------------------------------------------------------
-- Catálogo = todo lo que se puede recoger (items.xml llega a 60 178). Se arma la primera vez que alguien lo abre y se
-- cachea: ponytail: si cambia otmmo_equipo (nombres), hace falta reiniciar para verlo aquí.
local POR_PAGINA = 72
local ID_MAX = 60251 -- hasta la última gema (equipo/gemas.lua)
local catalogo = nil -- { { id, nombre, min, pestana, valdren, nivel, ataque, defensa, armadura, vida, mana } }
local ORDENES = { nombre = true, nivel = true, ataque = true, defensa = true, armadura = true, vida = true, mana = true }

local function pestanaDe(it)
	local w, s = it:getWeaponType(), it:getSlotPosition()
	if w == WEAPON_AMMO then return "municion" end
	if w == WEAPON_SHIELD then return "escudos" end
	if w ~= WEAPON_NONE then return "armas" end
	if bit.band(s, SLOTP_HEAD + SLOTP_ARMOR + SLOTP_LEGS + SLOTP_FEET) ~= 0 then return "armaduras" end
	if bit.band(s, SLOTP_RING + SLOTP_NECKLACE) ~= 0 then return "accesorios" end
	if it:isContainer() then return "contenedores" end
	if it:isRune() or it:isFluidContainer() then return "consumibles" end
	return "otros"
end

-- Subgrupo por tipo: arma (getWeaponType) o pieza de armadura (ranura). En VALDREN manda la ranura de su ficha.
local ARMAS_SUB = { [WEAPON_SWORD] = "espada", [WEAPON_CLUB] = "maza", [WEAPON_AXE] = "hacha",
	[WEAPON_DISTANCE] = "distancia", [WEAPON_MISSILE] = "distancia", [WEAPON_WAND] = "varita" }
local function subDe(it)
	local w = ARMAS_SUB[it:getWeaponType()]
	if w then return w end
	local s = it:getSlotPosition()
	if bit.band(s, SLOTP_HEAD) ~= 0 then return "cabeza" end
	if bit.band(s, SLOTP_ARMOR) ~= 0 then return "cuerpo" end
	if bit.band(s, SLOTP_LEGS) ~= 0 then return "piernas" end
	if bit.band(s, SLOTP_FEET) ~= 0 then return "pies" end
	return ""
end

local function armarCatalogo()
	local equipo = Equipo and Equipo.catalogo and Equipo.catalogo() or {}
	local valdren, resto = {}, {}
	for id = 100, ID_MAX do
		local it = ItemType(id)
		if it and it:getId() == id and it:isPickupable() then
			local f = equipo[id]
			local nombre = f and f.nombre ~= "" and f.nombre or it:getName()
			if nombre and nombre ~= "" then
				nombre = Cine and Cine.limpio(nombre) or nombre
				-- cifras como las ve el jugador: base del objeto + bonus de su fila de equipo (Equipo.ajustarPieza)
				local e = { id = id, nombre = nombre, min = nombre:lower(), pestana = pestanaDe(it), valdren = f ~= nil,
					nivel = f and f.nivel or 0, ataque = it:getAttack() + (f and f.ataque or 0),
					defensa = it:getDefense() + (f and f.defensa or 0), armadura = it:getArmor() + (f and f.armadura or 0),
					vida = f and f.vida or 0, mana = f and f.mana or 0, sub = subDe(it), ranura = f and f.ranura or "" }
				table.insert(f and valdren or resto, e)
			end
		end
	end
	for _, e in ipairs(resto) do
		valdren[#valdren + 1] = e
	end
	logger.info("[Admin] catálogo de artículos: {} objetos", #valdren)
	return valdren
end

local function jsonTexto(t)
	return '"' .. t:gsub('[%c"\\]', function(c) return c == '"' and '\\"' or c == "\\" and "\\\\" or "" end) .. '"'
end

local function paginaCatalogo(pestana, pagina, texto, orden, dir, sub)
	catalogo = catalogo or armarCatalogo()
	texto = (texto or ""):lower()
	local exacto = tonumber(texto)
	local hallados = {}
	for _, e in ipairs(catalogo) do
		if (pestana == "todo" or (pestana == "valdren" and e.valdren) or e.pestana == pestana)
			and (texto == "" or e.id == exacto or e.min:find(texto, 1, true))
			and (not sub or sub == "" or (pestana == "valdren" and e.ranura or e.sub) == sub) then
			hallados[#hallados + 1] = e
		end
	end
	if ORDENES[orden] then -- desempate por nombre; sin orden, el del catálogo (VALDREN primero)
		local desc = dir == "desc"
		table.sort(hallados, function(a, b)
			if a[orden] ~= b[orden] then
				if desc then return a[orden] > b[orden] end
				return a[orden] < b[orden]
			end
			return a.min < b.min
		end)
	end
	local paginas = math.max(1, math.ceil(#hallados / POR_PAGINA))
	pagina = math.max(1, math.min(paginas, pagina))
	local items = {}
	for i = (pagina - 1) * POR_PAGINA + 1, math.min(#hallados, pagina * POR_PAGINA) do
		local e = hallados[i]
		items[#items + 1] = ("[%d,%s,%d,%d,%d,%d,%d,%d,%d]"):format(e.id, jsonTexto(e.nombre), e.valdren and 1 or 0,
			e.nivel, e.ataque, e.defensa, e.armadura, e.vida, e.mana)
	end
	return ('{"pestana":%s,"pagina":%d,"paginas":%d,"total":%d,"items":[%s]}')
		:format(jsonTexto(pestana), pagina, paginas, #hallados, table.concat(items, ","))
end

-- Mete un objeto en la mochila o, si no cabe, en el buzón (mismo patrón que darObjeto de misiones).
local function guardarObjeto(player, item)
	if player:addItemEx(item, false) == RETURNVALUE_NOERROR then
		return true
	end
	local buzon = player:getInbox() -- el buzón solo acepta con FLAG_NOLIMIT (inbox.cpp)
	return buzon ~= nil and buzon:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR
end

local function darArticulo(player, id, cantidad, calidad, gemas)
	local it = ItemType(id)
	if not it or it:getId() ~= id or not it:isPickupable() then
		return
	end
	if Gemas and Gemas.de(id) then -- gemas: con su marco de rareza y su nombre con tildes (Gemas.crear)
		cantidad = math.min(cantidad, 100)
		local dadas = 0
		for _ = 1, cantidad do
			if Gemas.dar(player, id) then dadas = dadas + 1 end
		end
		logger.info("[Admin] {} se dio {} x {} ({})", player:getName(), dadas, Gemas.nombre(id), id)
		return player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(("Recibiste %d x %s."):format(dadas, Gemas.nombre(id))))
	end
	local equipo = Equipo and Equipo.catalogo and Equipo.catalogo()[id]
	local nombre = equipo and equipo.nombre ~= "" and equipo.nombre or it:getName()
	local dados = 0
	if equipo and calidad > 0 then
		cantidad = math.min(cantidad, 20)
		for _ = 1, cantidad do
			local pieza = Equipo.dar(player, id, calidad, nombre)
			if pieza then
				dados = dados + 1
				if gemas and #gemas > 0 and Gemas then Gemas.poner(pieza, gemas) end
			end
		end
	elseif it:isStackable() then
		cantidad = math.min(cantidad, 1000)
		local falta = cantidad
		while falta > 0 do
			local n = math.min(100, falta)
			local item = Game.createItem(id, n)
			if not item or not guardarObjeto(player, item) then break end
			dados, falta = dados + n, falta - n
		end
	else
		cantidad = math.min(cantidad, 100)
		for _ = 1, cantidad do
			local item = Game.createItem(id, 1)
			if not item or not guardarObjeto(player, item) then break end
			dados = dados + 1
		end
	end
	logger.info("[Admin] {} se dio {} x {} ({}), calidad {}, gemas {}", player:getName(), dados, nombre, id, calidad,
		gemas and table.concat(gemas, ",") or "-")
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(("Recibiste %d x %s."):format(dados, nombre)))
end

-- Hechizos -------------------------------------------------------------------------------------------------------------
-- Solo los APRENDIBLES (needLearn): maestro de clase, firmas de las ramas y activas del árbol. Los de nivel los bloquea
-- el motor por nivel (decisión 28-oct: solo se informan en el cliente). Nombres en cp1252, como learnSpell.
-- Las activas desbloqueadas aquí se marcan en el KV para que Talentos.sincronizarActivas no las olvide (ramas_nuevas.lua).
local function aprendibles(player)
	local clase = Talentos and Talentos.clase(player)
	local t = {}
	for _, e in ipairs(Maestro and Maestro.HECHIZOS[clase or ""] or {}) do
		t[e.nombre] = "maestro"
	end
	for _, r in ipairs(Talentos and Talentos.RAMAS[clase or ""] or {}) do
		if r.firma then t[r.firma.nombre] = "firma" end
		for _, ta in ipairs(r.talentos or {}) do
			local n = Talentos.ACTIVAS[ta.id]
			if n then t[n] = "activa" end
		end
	end
	return t
end

local function listaHechizos(player)
	local partes = {}
	for nombre, tipo in pairs(aprendibles(player)) do
		partes[#partes + 1] = ("[%s,%s,%d]"):format(jsonTexto(nombre), jsonTexto(tipo), player:hasLearnedSpell(nombre) and 1 or 0)
	end
	return "H|{\"aprendibles\":[" .. table.concat(partes, ",") .. "]}"
end

local function fijarHechizo(player, si, nombre)
	local tipo = aprendibles(player)[nombre]
	if not tipo then
		return logger.warn("[Admin] {} pidió un hechizo que no es aprendible de su clase: {}", player:getName(), nombre)
	end
	if si then
		player:learnSpell(nombre)
	else
		player:forgetSpell(nombre)
	end
	if tipo == "activa" then
		Talentos.desbloqueadaAdmin(player, nombre, si)
	end
	if Maestro and Maestro.enviar then
		Maestro.enviar(player) -- refresca los aprendidos del libro (P) y de la barra
	end
	logger.info("[Admin] {} {} {}", player:getName(), si and "desbloqueó" or "bloqueó", nombre)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, (si and "Desbloqueado: " or "Bloqueado: ") .. nombre .. ".")
end

-- Talentos ------------------------------------------------------------------------------------------------------------
local function estadoTalentos(player)
	local e = Talentos and Talentos.adminEstado and Talentos.adminEstado(player)
	if not e then
		return 'R|{"espec":null,"rangos":{},"puntos":0,"asignados":0}'
	end
	local r = {}
	for id, n in pairs(e.rangos) do
		r[#r + 1] = ("%s:%d"):format(jsonTexto(id), n)
	end
	return ('R|{"espec":%s,"rangos":{%s},"puntos":%d,"asignados":%d}')
		:format(e.espec and jsonTexto(e.espec) or "null", table.concat(r, ","), e.puntos, e.asignados)
end

-- Cambio de clase -----------------------------------------------------------------------------------------------------
-- Base de cada clase a nivel 1: copia de CLASES en server/cuentas/cuentas.py (si cambia allí, cambiar aquí).
-- (Cazador y Gunslinger también en clases/estadisticas.lua, la migración del 31-oct.)
local BASE_CLASE = {
	[1] = { "Hechicero", vida = 180, mana = 180, cap = 400 }, [2] = { "Druida", vida = 200, mana = 160, cap = 420 },
	[3] = { "Cazador", vida = 210, mana = 120, cap = 440 }, [4] = { "Guardi\225n", vida = 300, mana = 40, cap = 470 },
	[11] = { "Brujo", vida = 180, mana = 180, cap = 400 }, [12] = { "Bardo", vida = 200, mana = 140, cap = 420 },
	[13] = { "Gunslinger", vida = 220, mana = 100, cap = 440 },
}

local function cambiarClase(player, id)
	local b = BASE_CLASE[id]
	local antes = player:getVocation():getBaseId()
	if not b or id == antes then
		return
	end
	-- 1) con la clase VIEJA: fuera sus hechizos aprendidos (y la marca de activas del panel) y sus talentos
	local kv = player:kv():scoped("admin-hechizos")
	for nombre in pairs(aprendibles(player)) do
		player:forgetSpell(nombre)
		kv:remove(nombre)
	end
	if Talentos and Talentos.adminOlvidarTodo then
		Talentos.adminOlvidarTodo(player)
	end
	-- 2) clase nueva y vida/maná/capacidad como si hubiera subido con ella (capacidad en centésimas, como Canary)
	player:setVocation(id)
	-- Canary da los niveles 2 a 8 con la ganancia de «sin clase» (vocación 0) y desde el 9 la de la clase (31-oct: antes
	-- se contaban todos con la de la clase y salía de más)
	local voc, sin = player:getVocation(), Vocation(0)
	local r, n = math.min(player:getLevel() - 1, 7), math.max(player:getLevel() - 8, 0)
	player:setMaxHealth(b.vida + r * sin:getHealthGain() + n * voc:getHealthGain())
	player:addHealth(player:getMaxHealth())
	player:setMaxMana(b.mana + r * sin:getManaGain() + n * voc:getManaGain())
	player:addMana(player:getMaxMana())
	player:setCapacity(b.cap * 100 + r * sin:getCapacityGain() + n * voc:getCapacityGain())
	player:save()
	logger.info("[Admin] {} cambió de clase {} -> {}", player:getName(), antes, id)
	player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Ahora eres %s. Sales del juego en 3 segundos: vuelve a entrar para ver tu clase nueva."):format(b[1]))
	-- 3) el cliente solo recibe la clase al entrar: se le saca para que libro, talentos y HUD la vean
	addEvent(function(pid)
		local p = Player(pid)
		if p then p:remove() end
	end, 3000, player:getId())
end

local function esAdmin(player)
	if player:getGroup():getAccess() then
		return true
	end
	local ok, q = pcall(db.storeQuery, ("SELECT 1 FROM `otmmo_admins` WHERE `player_id` = %d"):format(player:getGuid()))
	if ok and q then
		Result.free(q)
		return true
	end
	return false
end

local inicio = GlobalEvent("AdminTabla")
function inicio.onStartup()
	-- mismo DDL que tools/panel/lib/juego.ts
	pcall(db.query, "CREATE TABLE IF NOT EXISTS `otmmo_admins` (`player_id` INT NOT NULL PRIMARY KEY, `desde` INT NOT NULL, `por` VARCHAR(64) NOT NULL DEFAULT '')")
	return true
end
inicio:register()

local pide = CreatureEvent("AdminOpcode")
function pide.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local admin = esAdmin(player)
	local tipo = buffer:sub(1, 2)
	if tipo == "C|" then
		if not admin then
			return logger.warn("[Admin] {} pidió cambiar de clase sin ser admin ({})", player:getName(), buffer)
		end
		local id = tonumber(buffer:match("^C|(%d+)$"))
		if id then
			cambiarClase(player, id)
		end
		return player:sendExtendedOpcode(OPCODE, "C|" .. player:getVocation():getBaseId())
	end
	if tipo == "R|" then
		if not admin then
			return logger.warn("[Admin] {} pidió talentos sin ser admin ({})", player:getName(), buffer)
		end
		local accion, id, n = buffer:sub(3):match("^(%a+)|?([%w_]*)|?(%d*)$")
		local hecho
		if accion == "rama" then
			hecho = Talentos.adminRama(player, id)
		elseif accion == "rango" then
			hecho = Talentos.adminRango(player, id, tonumber(n) or 0)
		elseif accion == "vaciar" then
			hecho = Talentos.adminVaciar(player)
		end
		if hecho then
			logger.info("[Admin] {} talentos: {} {} {}", player:getName(), accion, id, n)
		end
		return player:sendExtendedOpcode(OPCODE, estadoTalentos(player))
	end
	if tipo == "H|" then
		if not admin then
			return logger.warn("[Admin] {} pidió hechizos sin ser admin ({})", player:getName(), buffer)
		end
		local si, nombre = buffer:match("^H|([01])|(.+)$")
		if si then
			fijarHechizo(player, si == "1", nombre)
		end
		return player:sendExtendedOpcode(OPCODE, listaHechizos(player))
	end
	if tipo == "U|" then -- huecos de una pieza con esa calidad y las gemas para elegir (ventana Artículos)
		if not admin then return end
		local id, calidad = buffer:match("^U|(%d+)|(%d+)$")
		local n, prisma = 0, false
		if id and Gemas then n, prisma = Gemas.huecosDe(tonumber(id), tonumber(calidad)) end
		local tipos = {}
		for i, t in ipairs(Gemas and Gemas.TIPOS or {}) do
			local e = {}
			for r = 1, 4 do e[r] = jsonTexto(Gemas.efecto(Gemas.id(i, r))) end
			tipos[i] = ('{"n":%s,"p":%d,"e":[%s]}'):format(jsonTexto(t.nombre), t.prisma and 1 or 0, table.concat(e, ","))
		end
		return player:sendExtendedOpcode(OPCODE, ('U|{"id":%d,"q":%d,"n":%d,"p":%d,"primera":%d,"t":[%s]}'):format(
			tonumber(id) or 0, tonumber(calidad) or 0, n, prisma and 1 or 0, Gemas and Gemas.PRIMERA or 0, table.concat(tipos, ",")))
	end
	if tipo == "A|" or tipo == "T|" then
		if not admin then
			logger.warn("[Admin] {} pidió artículos sin ser admin ({})", player:getName(), buffer)
			return
		end
		if tipo == "A|" then
			local pestana, pagina, orden, dir, sub, texto = buffer:sub(3):match("^([^|]*)|(%d+)|(%a+)|(%a+)|(%a*)|(.*)$")
			if not pestana then -- sin subgrupo
				pestana, pagina, orden, dir, texto = buffer:sub(3):match("^([^|]*)|(%d+)|(%a+)|(%a+)|(.*)$")
			end
			if not pestana then -- formato viejo, sin orden
				pestana, pagina, texto = buffer:sub(3):match("^([^|]*)|(%d+)|?(.*)$")
			end
			return player:sendExtendedOpcode(OPCODE, "I|" .. paginaCatalogo(pestana or "todo", tonumber(pagina) or 1, texto,
				orden, dir, sub))
		end
		-- «T|id|cantidad|calidad[|gema,gema,…]» (las gemas, una por hueco; 0 = vacío)
		local id, cantidad, calidad, resto = buffer:sub(3):match("^(%d+)|(%d+)|(%d+)|?([%d,]*)$")
		if id then
			local gemas = {}
			for g in (resto or ""):gmatch("%d+") do gemas[#gemas + 1] = tonumber(g) end
			darArticulo(player, tonumber(id), math.max(1, tonumber(cantidad)), math.min(4, tonumber(calidad)), gemas)
		end
		return
	end
	if tipo == "W|" then -- Anuncios (anuncios.lua): lista, crear, cancelar
		if not admin then
			return logger.warn("[Admin] {} pidió anuncios sin ser admin ({})", player:getName(), buffer:sub(1, 40))
		end
		if Anuncios and Anuncios.admin then
			Anuncios.admin(player, buffer:sub(3))
		end
		return
	end
	if tipo == "K|" then -- Clima (clima.lua): lista, forzar, soltar
		if not admin then
			return logger.warn("[Admin] {} pidió el clima sin ser admin ({})", player:getName(), buffer:sub(1, 60))
		end
		if Clima and Clima.admin then
			Clima.admin(player, buffer:sub(3))
		end
		return
	end
	if tipo == "Q|" then
		if not admin then
			logger.warn("[Admin] {} pidió misiones sin ser admin ({})", player:getName(), buffer)
			return
		end
		if not (Misiones and Misiones.adminLista) then
			return player:sendTextMessage(MESSAGE_STATUS, Cine.limpio("Admin: el sistema de misiones no está cargado."))
		end
		local accion, id, i = buffer:sub(3):match("^([^|]*)|?([^|]*)|?(%d*)$")
		if accion == "lista" then
			local l = Misiones.adminLista(player)
			logger.info("[Admin] {} abrió las misiones ({} bytes)", player:getName(), #l)
			return player:sendExtendedOpcode(OPCODE, "L|" .. l)
		end
		local d
		if accion == "ver" then
			d = Misiones.adminDetalle(player, id)
		else
			d = Misiones.adminAccion(player, accion, id, tonumber(i))
			logger.info("[Admin] {} misión {} {}{}", player:getName(), accion, id, i ~= "" and (" etapa " .. i) or "")
		end
		if d then
			player:sendExtendedOpcode(OPCODE, "D|" .. d)
		end
		return
	end
	local sid, valor, pctS = buffer:match("^S|(%d+)|(%d+)|?(%d*)$")
	if sid then
		sid = tonumber(sid)
		if not admin or not NOMBRES[sid] then
			logger.warn("[Admin] {} intentó cambiar un skill ({}) sin ser admin o con id inválido", player:getName(), buffer)
			return
		end
		valor = math.max(sid == MAGICO and 0 or 10, math.min(SKILL_MAX, tonumber(valor)))
		local pct = math.min(99, tonumber(pctS) or 0)
		local voc, antes = player:getVocation(), nil
		-- avance dentro del nivel: los tries / el maná que pide su vocación para el siguiente (el mismo requisito con el
		-- que Canary calcula el %; con 0 quedan a 0)
		if sid == MAGICO then
			antes = player:getBaseMagicLevel()
			player:setMagicLevel(valor, math.floor(pct / 100 * voc:getRequiredManaSpent(valor + 1)))
		else
			antes = player:getSkillLevel(sid)
			player:setSkillLevel(sid, valor, math.floor(pct / 100 * voc:getRequiredSkillTries(sid, valor + 1)))
		end
		logger.info("[Admin] {} cambió {} {} -> {} ({} %)", player:getName(), NOMBRES[sid], antes, valor, pct)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(("%s cambiado a %d (%d %%)."):format(NOMBRES[sid], valor, pct)))
		return
	end
	local nivel, pctN = buffer:match("^N|(%d+)|?(%d*)$")
	if nivel then
		if not admin then
			logger.warn("[Admin] {} intentó cambiar su nivel sin ser admin", player:getName())
			return
		end
		nivel = math.max(1, math.min(NIVEL_MAX, tonumber(nivel)))
		local antes = player:getLevel()
		-- add/removeExperience y no setLevel: recalculan vida y maná máximos y disparan los eventos de nivel. Sin
		-- «target», ni experiencia.lua ni los bonos de stamina tocan la cantidad.
		local pct = nivel < NIVEL_MAX and math.min(99, tonumber(pctN) or 0) or 0 -- en el tope no hay siguiente nivel
		local objetivo = expDeNivel(nivel) + math.floor(pct / 100 * (expDeNivel(nivel + 1) - expDeNivel(nivel)))
		local d = objetivo - player:getExperience()
		if d > 0 then
			player:addExperience(d, false)
		elseif d < 0 then
			player:removeExperience(-d, false)
		end
		logger.info("[Admin] {} cambió su nivel {} -> {} ({} %)", player:getName(), antes, player:getLevel(), pct)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Nivel cambiado a %d (%d %%)."):format(player:getLevel(), pct))
		return
	end
	player:sendExtendedOpcode(OPCODE, "G|" .. (admin and "1" or "0"))
end
pide:register()

local entrar = CreatureEvent("AdminLogin")
function entrar.onLogin(player)
	player:registerEvent("AdminOpcode")
	return true
end
entrar:register()
