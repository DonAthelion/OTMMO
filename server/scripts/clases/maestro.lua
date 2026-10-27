-- Maestro de clase: enseña por oro los hechizos de clase de nivel 15-100 (needLearn). Lista y precios en
-- maestro_precios.lua (Maestro.HECHIZOS). Lo usa Corvo, el maestro del templo (npcs/vigilia.lua): «hechizos» lista los
-- de tu clase, «aprender <nombre>» lo ofrece y «sí» lo compra. (El nombre solo no vale si coincide con las palabras del
-- hechizo: Canary lo toma como lanzarlo, también en el canal del NPC.)
-- Versiones «Gran …» (reemplaza = …): la vieja no se puede olvidar (es de nivel 1, no needLearn), así que:
--   * la vieja lanzada por quien ya sabe la Gran hace lo de la Gran (cada clase lo mira con Maestro.mejora) y las dos
--     comparten espera: el hueco de la barra sigue valiendo;
--   * el cliente cambia las palabras de la vieja por las de la Gran en la barra y la esconde del libro
--     (opcode 115 «R|viejas|nuevas»; game_talentos).
-- Opcode 115 (cliente: modules/game_talentos): «B|palabras» pone una habilidad en la barra (monturas.lua),
-- «L|nombre;nombre…» = hechizos aprendidos (el libro pinta en gris los que aún no), «R|viejas|nuevas».
-- Opcode 125 (cliente: modules/game_maestro): ventana de entrenador al estilo WoW. Servidor -> cliente:
--   «A|clase|oro|nivel|fila~fila...» abre o actualiza; fila = nombre^nivel^precio^estado^reemplaza^mision, con
--   estado S (ya lo sabe) · D (disponible) · N (nivel insuficiente) · O (sin oro). «R|1|texto» / «R|0|texto»
--   resultado de una compra. «X» cierra (despedida o alejarse de Corvo).
--   Cliente -> servidor: «C|nombre» compra (el servidor valida clase, nivel, oro, que no lo sepa y estar junto a Corvo).
--   El texto («aprender <nombre>» y «sí») sigue valiendo y refresca la ventana si está abierta.
-- Canary no carga los scripts en orden: Talentos y los hechizos solo se usan dentro de funciones.

Maestro = Maestro or {}
local OPCODE = 115
local OPCODE_VENTANA = 125
local CERCA = 4 -- casillas hasta Corvo para comprar desde la ventana
local abiertas = {} -- [playerId] = posición del maestro que abrió la ventana

local SIN = { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\193"] = "a", ["\201"] = "e",
	["\205"] = "i", ["\211"] = "o", ["\218"] = "u", ["\241"] = "n", ["\209"] = "n" }
local function norm(s)
	return (s:gsub("[\193\201\205\211\218\209\225\233\237\243\250\241]", SIN):lower())
end
Maestro.norm = norm

local function lista(player)
	return Maestro.HECHIZOS[Talentos and Talentos.clase(player) or ""] or {}
end

local function palabrasDe(nombre)
	local s = Spell(nombre)
	return s and s:words() or norm(nombre)
end

-- ¿Sabe la versión «Gran» de este hechizo? (nombre de la vieja)
function Maestro.mejora(player, viejo)
	for _, l in pairs(Maestro.HECHIZOS) do
		for _, e in ipairs(l) do
			if e.reemplaza == viejo then
				return player:hasLearnedSpell(e.nombre) and e.nombre or nil
			end
		end
	end
end

-- Aprendidos (los del maestro, la firma de la rama y las activas del árbol) para el libro del cliente.
-- conReemplazos: también los «R|» de las versiones Gran (al entrar y al aprender una).
function Maestro.enviar(player, conReemplazos)
	local nombres = {}
	for _, e in ipairs(lista(player)) do
		if player:hasLearnedSpell(e.nombre) then
			nombres[#nombres + 1] = e.nombre
		end
	end
	for _, n in pairs(Talentos and Talentos.ACTIVAS or {}) do
		if player:hasLearnedSpell(n) then
			nombres[#nombres + 1] = n
		end
	end
	player:sendExtendedOpcode(OPCODE, "L|" .. table.concat(nombres, ";"))
	if Bardo and Bardo.es(player) then -- el libro de canciones del Bardo marca las que ya sabe (clases/bardo.lua)
		Bardo.libro(player)
	end
	for _, e in ipairs(conReemplazos and lista(player) or {}) do
		if e.reemplaza and player:hasLearnedSpell(e.nombre) then
			player:sendExtendedOpcode(OPCODE, ("R|%s|%s"):format(palabrasDe(e.reemplaza), palabrasDe(e.nombre)))
		end
	end
end

function Maestro.alBarra(player, nombre)
	player:sendExtendedOpcode(OPCODE, "B|" .. palabrasDe(nombre))
end

-- El hechizo de la lista de tu clase que nombra el mensaje (ya sin acentos y en minúsculas). El más largo gana:
-- «gran golpe aturdidor» antes que «golpe aturdidor».
function Maestro.buscar(player, msg)
	local mejor, largo = nil, 0
	for _, e in ipairs(lista(player)) do
		for _, clave in ipairs({ norm(e.nombre), palabrasDe(e.nombre) }) do
			if #clave > largo and msg:find(clave, 1, true) then
				mejor, largo = e, #clave
			end
		end
	end
	return mejor
end

-- Texto de Corvo (cp1252) con lo que enseña a tu clase.
function Maestro.texto(player)
	local l = lista(player)
	if #l == 0 then
		return "A los de tu camino todav\237a no tengo nada que ense\241arles. Vuelve m\225s adelante."
	end
	local partes = {}
	for _, e in ipairs(l) do
		local estado = player:hasLearnedSpell(e.nombre) and "ya la sabes" or ("%d de oro"):format(e.precio)
		partes[#partes + 1] = ("%s (nivel %d, %s)"):format(e.nombre, e.nivel, estado)
	end
	-- sin {} en los nombres: el cliente mandaría el nombre solo, y las palabras de un hechizo solas lo lanzan
	return "Esto te puedo ense\241ar: " .. table.concat(partes, ", ") .. ". Di {aprender} y el nombre, por ejemplo: aprender "
		.. Maestro.norm(l[1].nombre) .. "."
end

-- Ofrece e: devuelve texto y si queda pendiente de un «sí».
function Maestro.ofrecer(player, e)
	if player:hasLearnedSpell(e.nombre) then
		return ("Ya sabes %s."):format(e.nombre), false
	end
	if player:getLevel() < e.nivel then
		return ("%s es para nivel %d. Vuelve cuando lo tengas."):format(e.nombre, e.nivel), false
	end
	local extra = ""
	if e.reemplaza then
		extra = (" Sustituye a %s: el mismo hueco de tu barra lanzar\225 la nueva."):format(e.reemplaza)
	end
	if e.mision then
		extra = extra .. " Alg\250n d\237a esto se ganar\225 con una prueba de tu clase; de momento, basta con el oro."
	end
	return ("Te ense\241o %s por %d de oro (encima o en el banco).%s \191Lo hago? Di {s\237}."):format(e.nombre, e.precio, extra), true
end

function Maestro.ensenar(player, e, sinVentana)
	if player:hasLearnedSpell(e.nombre) then
		return false, ("Ya sabes %s."):format(e.nombre)
	end
	if player:getLevel() < e.nivel then
		return false, ("Necesitas nivel %d."):format(e.nivel)
	end
	if not player:removeMoneyBank(e.precio) then
		return false, ("No te alcanza: son %d de oro."):format(e.precio)
	end
	player:learnSpell(e.nombre)
	logger.info("[Maestro] {} aprende {} por {} de oro", player:getName(), e.nombre, e.precio)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Aprendes %s. Ya est\225 en tu libro de hechizos (P)."):format(e.nombre))
	if not e.reemplaza then
		Maestro.alBarra(player, e.nombre)
	end
	Maestro.enviar(player, e.reemplaza ~= nil)
	if abiertas[player:getId()] and not sinVentana then -- se aprendió por texto: la ventana abierta se actualiza
		Maestro.ventana(player)
	end
	return true, ("Hecho: ya sabes %s. \218sala bien."):format(e.nombre)
end

-- Ventana de entrenador (opcode 125) ----------------------------------------------------------------------------------
local function estado(player, e, oro)
	if player:hasLearnedSpell(e.nombre) then
		return "S"
	elseif player:getLevel() < e.nivel then
		return "N"
	elseif oro < e.precio then
		return "O"
	end
	return "D"
end

-- Abre (con npc: recuerda dónde está el maestro) o actualiza la ventana. Sin hechizos para tu clase no abre nada.
function Maestro.ventana(player, npc)
	local l = lista(player)
	if #l == 0 then
		return false
	end
	if npc then
		abiertas[player:getId()] = npc:getPosition()
	end
	local oro = player:getMoney() + player:getBankBalance()
	local filas = {}
	for _, e in ipairs(l) do
		filas[#filas + 1] = table.concat({ e.nombre, e.nivel, e.precio, estado(player, e, oro), e.reemplaza or "", e.mision and 1 or 0 }, "^")
	end
	player:sendExtendedOpcode(OPCODE_VENTANA, ("A|%s|%d|%d|%s"):format(Talentos and Talentos.clase(player) or "", oro,
		player:getLevel(), table.concat(filas, "~")))
	return true
end

function Maestro.cerrarVentana(player)
	if abiertas[player:getId()] then
		abiertas[player:getId()] = nil
		player:sendExtendedOpcode(OPCODE_VENTANA, "X")
	end
end

local function comprar(player, nombre)
	local function responder(ok, texto)
		player:sendExtendedOpcode(OPCODE_VENTANA, ("R|%d|%s"):format(ok and 1 or 0, texto))
	end
	local donde = abiertas[player:getId()]
	local pp = player:getPosition()
	if not donde or pp.z ~= donde.z or pp:getDistance(donde) > CERCA then
		responder(false, "Ac\233rcate a Corvo para aprender.")
		return Maestro.cerrarVentana(player)
	end
	local e
	for _, x in ipairs(lista(player)) do
		if x.nombre == nombre then
			e = x
		end
	end
	if not e then
		return responder(false, "Ese hechizo no es de tu clase.")
	end
	local ok, texto = Maestro.ensenar(player, e, true) -- valida nivel, oro y que no lo sepa
	responder(ok, texto) -- primero el resultado y después la lista nueva: el cliente pinta el mensaje con ella
	Maestro.ventana(player)
end

local op = CreatureEvent("MaestroOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_VENTANA then
		return
	end
	if buffer:sub(1, 2) == "C|" then
		comprar(player, buffer:sub(3))
	end
end
op:register()

local salir = CreatureEvent("MaestroLogout")
function salir.onLogout(player)
	abiertas[player:getId()] = nil
	return true
end
salir:register()

local entrar = CreatureEvent("MaestroLogin")
function entrar.onLogin(player)
	local pid = player:getId()
	player:registerEvent("MaestroOpcode")
	player:registerEvent("MaestroLogout")
	addEvent(function() -- tras el login de talentos (que repone la firma y las activas del árbol)
		local p = Player(pid)
		if p then
			Maestro.enviar(p, true)
		end
	end, 1500)
	return true
end
entrar:register()
