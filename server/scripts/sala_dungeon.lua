-- Sala de entrada a los dungeons: el líder usa el portal, a todo el grupo le aparece una ventana con el
-- dungeon (enemigos, jefe, botín, encuentros) y los personajes del grupo; cada uno pulsa «Listo», y con
-- todos listos y junto al portal empieza una cuenta atrás de 10 s y el dungeon los mete dentro.
-- Diseño: vault OT-MMO/area-1-10/area-1-10.md. El cliente (modules/game_dungeon) solo dibuja y pide.
--
-- Cada dungeon pasa su ficha a Sala.pedir(lider, ficha). Ficha:
--   { nombre, dificultad, nivel = { min, max }, jugadores = { min, max }, lema, portal = Position, radio,
--     enemigos = { { nombre, outfit } }, jefe = { nombre, outfit, mecanicas }, encuentros = { ... },
--     botin = { [vocacion] = { { itemId, rareza 0-3 } } }, entrar = function(jugadores) }
--
-- Opcode extendido 108:
--   «A|ficha|miembros|plazo»  abre o actualiza la ventana; plazo = segundos para responder
--      ficha:    nombre^dificultad^nivelMin^nivelMax^jMin^jMax^lema^enemigos^jefe^botin^encuentros
--                enemigos «nombre:look,…» · jefe «nombre:look:mecánicas» · botín «voc=id.rareza,…;voc=…»
--                encuentros «a;b;c» · look «tipo.cabeza.cuerpo.piernas.pies.accesorios»
--      miembros: nombre^vocación^nivel^look^estado^líder~…   estado: L listo · E esperando · F lejos · R listo pero lejos
--   «C|segundos|nombre»       todos listos: cierra la ventana y muestra la cuenta atrás
--   «X»                       cierra todo (cancelado o ya dentro); el motivo llega como mensaje
-- El cliente envía «L» (listo), «N» (no / salir) o «H» (el líder cambia entre normal y heroica; heroicas/heroicas.lua).

Sala = {}

local OPCODE = 108
local PLAZO = 30 * 1000
local CONTEO = 10 * 1000
local TICK = 500

local salas = {} -- [guid del líder] = { ficha, guids = { guid… }, listos = { [guid] = true }, fin, conteoFin, ultimo }

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(texto))
end

local function look(o)
	return table.concat({ o.lookType or 0, o.lookHead or 0, o.lookBody or 0, o.lookLegs or 0, o.lookFeet or 0, o.lookAddons or 0 }, ".")
end

local function grupoDe(player)
	local party = player:getParty()
	if not party then
		return nil
	end
	local lista = { party:getLeader() }
	for _, m in ipairs(party:getMembers()) do
		lista[#lista + 1] = m
	end
	return lista, party:getLeader()
end

local function cerca(ficha, p)
	local pp = p:getPosition()
	return pp.z == ficha.portal.z and pp:getDistance(ficha.portal) <= ficha.radio
end

local function textoFicha(f)
	local l = Cine.limpio -- acentos a cp1252 y fuera los separadores del protocolo
	local enemigos = {}
	for _, e in ipairs(f.enemigos) do
		enemigos[#enemigos + 1] = l(e[1]) .. ":" .. look(e[2])
	end
	local botin = {}
	for voc, items in pairs(f.botin) do
		local lista = {}
		for _, it in ipairs(items) do
			lista[#lista + 1] = it[1] .. "." .. it[2]
		end
		botin[#botin + 1] = voc .. "=" .. table.concat(lista, ",")
	end
	local encuentros = {}
	for _, e in ipairs(f.encuentros) do
		encuentros[#encuentros + 1] = l(e)
	end
	return table.concat({
		l(f.nombre), l(f.dificultad), f.nivel[1], f.nivel[2], f.jugadores[1], f.jugadores[2], l(f.lema),
		table.concat(enemigos, ","), table.concat({ l(f.jefe[1]), look(f.jefe[2]), l(f.jefe[3]) }, ":"),
		table.concat(botin, ";"), table.concat(encuentros, ";"),
	}, "^")
end

local function jugadores(s)
	local lista = {}
	for _, guid in ipairs(s.guids) do
		local p = Player(s.nombres[guid])
		if p then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function enviar(s, texto)
	for _, p in ipairs(jugadores(s)) do
		p:sendExtendedOpcode(OPCODE, texto)
	end
end

local function estado(s, p)
	local listo = s.listos[p:getGuid()]
	if not cerca(s.ficha, p) then
		return listo and "R" or "F"
	end
	return listo and "L" or "E"
end

local function texto(s)
	local miembros = {}
	for _, p in ipairs(jugadores(s)) do
		miembros[#miembros + 1] = table.concat({ p:getName(), p:getVocation():getId(), p:getLevel(), look(p:getOutfit()),
			estado(s, p), p:getGuid() == s.lider and 1 or 0 }, "^")
	end
	local plazo = math.max(0, math.ceil((s.fin - systemTime()) / 1000))
	return "A|" .. s.textoFicha .. "|" .. table.concat(miembros, "~") .. "|" .. plazo
end

local function cerrar(s, motivo)
	enviar(s, "X")
	if motivo then
		for _, p in ipairs(jugadores(s)) do
			aviso(p, motivo)
		end
	end
	salas[s.lider] = nil
end

local function salaDe(player)
	local guid = player:getGuid()
	for _, s in pairs(salas) do
		if s.nombres[guid] then
			return s
		end
	end
end

-- El grupo de la sala sigue siendo el mismo grupo del juego (nadie entró, salió ni se desconectó).
local function mismoGrupo(s)
	local lider = Player(s.nombres[s.lider])
	if not lider then
		return false
	end
	local grupo, jefe = grupoDe(lider)
	if not grupo or jefe:getGuid() ~= s.lider or #grupo ~= #s.guids then
		return false
	end
	for _, m in ipairs(grupo) do
		if not s.nombres[m:getGuid()] then
			return false
		end
	end
	return true
end

function Sala.pedir(player, ficha)
	local normal = ficha
	if Heroica and Heroica.fichaSala then -- heroicas/heroicas.lua: el líder eligió la heroica (botón o «!heroica si»);
		ficha = Heroica.fichaSala(player, ficha) or ficha -- si no se puede (nivel, bloqueo), ya avisó: abre la normal
	end
	if DungeonAdmin then
		local abierta, porque = DungeonAdmin.abiertaFicha(ficha)
		if not abierta then
			aviso(player, ("%s: %s. Vuelve más tarde."):format(ficha.nombre, porque))
			return
		end
	end
	local grupo, lider = grupoDe(player)
	if not grupo then
		aviso(player, ("Necesitas un grupo de %d a %d jugadores para entrar."):format(ficha.jugadores[1], ficha.jugadores[2]))
		return
	end
	if lider:getGuid() ~= player:getGuid() then
		aviso(player, "Solo el líder del grupo puede abrir la entrada.")
		return
	end
	local abierta = salas[player:getGuid()]
	if abierta then
		player:sendExtendedOpcode(OPCODE, texto(abierta))
		return
	end
	if #grupo < ficha.jugadores[1] or #grupo > ficha.jugadores[2] then
		aviso(player, ("Este dungeon es para grupos de %d a %d jugadores (el tuyo tiene %d)."):format(ficha.jugadores[1], ficha.jugadores[2], #grupo))
		return
	end
	local bajos = {}
	for _, m in ipairs(grupo) do
		if m:getLevel() < ficha.nivel[1] then
			bajos[#bajos + 1] = m:getName()
		end
	end
	if #bajos > 0 then
		aviso(player, ("Hace falta nivel %d. No llegan: %s."):format(ficha.nivel[1], table.concat(bajos, ", ")))
		return
	end
	local s = { ficha = ficha, normal = normal, textoFicha = textoFicha(ficha), lider = player:getGuid(), guids = {}, nombres = {},
		listos = { [player:getGuid()] = true }, fin = systemTime() + PLAZO }
	for _, m in ipairs(grupo) do
		s.guids[#s.guids + 1] = m:getGuid()
		s.nombres[m:getGuid()] = m:getName()
	end
	salas[s.lider] = s
	s.ultimo = texto(s)
	enviar(s, s.ultimo)
end

local function tickSala(s)
	if not mismoGrupo(s) then
		return cerrar(s, "El grupo cambió: la entrada se cancela.")
	end
	local ahora = systemTime()
	if s.conteoFin then
		if ahora < s.conteoFin then
			return
		end
		local lista = jugadores(s)
		if #lista ~= #s.guids then -- alguien murió o se desconectó durante la cuenta atrás
			return cerrar(s, "Falta alguien del grupo: la entrada se cancela.")
		end
		for _, p in ipairs(lista) do
			if not cerca(s.ficha, p) then
				return cerrar(s, p:getName() .. " se alejó de la entrada: se cancela.")
			end
		end
		cerrar(s)
		s.ficha.entrar(lista)
		return
	end
	if ahora >= s.fin then
		return cerrar(s, "Se acabó el tiempo: no todos están listos junto al portal.")
	end
	local todos = true
	for _, p in ipairs(jugadores(s)) do
		if estado(s, p) ~= "L" then
			todos = false
		end
	end
	if todos then
		s.conteoFin = ahora + CONTEO
		enviar(s, ("C|%d|%s"):format(CONTEO / 1000, Cine.limpio(s.ficha.nombre)))
		return
	end
	local t = texto(s)
	if t:gsub("|%d+$", "") ~= s.ultimo:gsub("|%d+$", "") then -- el plazo solo lo cuenta el cliente
		s.ultimo = t
		enviar(s, t)
	end
end

local function tick()
	for lider, s in pairs(salas) do
		local ok, err = pcall(tickSala, s)
		if not ok then
			logger.error("[Sala] {}: {}", s.ficha.nombre, err)
			pcall(cerrar, s, "La entrada falló; prueba otra vez.")
			salas[lider] = nil
		end
	end
	addEvent(tick, TICK)
end

local arranque = GlobalEvent("SalaArranque")
function arranque.onStartup()
	addEvent(tick, TICK)
	return true
end
arranque:register()

local opcode = CreatureEvent("SalaOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local s = salaDe(player)
	if not s or s.conteoFin then
		return
	end
	if buffer == "L" then
		s.listos[player:getGuid()] = true
	elseif buffer == "H" then -- botón HEROICA de la ventana (heroicas/heroicas.lua): solo el líder cambia normal ↔ heroica
		if not Heroica or not s.normal then
			return
		end
		if player:getGuid() ~= s.lider then
			return aviso(player, "Solo el líder elige entre la normal y la heroica.")
		end
		local nueva
		if s.ficha.heroica then
			Heroica.modo[s.lider] = nil
			nueva = s.normal
		else
			Heroica.modo[s.lider] = true
			nueva = Heroica.fichaSala(player, s.normal)
			if not nueva then
				Heroica.modo[s.lider] = nil
				return
			end
		end
		s.ficha, s.textoFicha = nueva, textoFicha(nueva)
		s.listos, s.fin = { [s.lider] = true }, systemTime() + PLAZO -- cambió lo que se acepta: todos vuelven a decir «Listo»
		s.ultimo = texto(s)
		enviar(s, s.ultimo)
		for _, p in ipairs(jugadores(s)) do
			aviso(p, nueva.heroica and ("El líder eligió la HEROICA de %s: nivel 100, una vez cada 24 h."):format(s.normal.nombre)
				or ("El líder volvió a la versión normal de %s."):format(s.normal.nombre))
		end
	elseif buffer == "N" then
		cerrar(s, player:getName() .. " no está listo: la entrada se cancela.")
	end
end
opcode:register()

local login = CreatureEvent("SalaLogin")
function login.onLogin(player)
	player:registerEvent("SalaOpcode")
	return true
end
login:register()
