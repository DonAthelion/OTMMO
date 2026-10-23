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
-- Canary no carga los scripts en orden: Talentos y los hechizos solo se usan dentro de funciones.

Maestro = Maestro or {}
local OPCODE = 115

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

function Maestro.ensenar(player, e)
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
	return true, ("Hecho: ya sabes %s. \218sala bien."):format(e.nombre)
end

local entrar = CreatureEvent("MaestroLogin")
function entrar.onLogin(player)
	local pid = player:getId()
	addEvent(function() -- tras el login de talentos (que repone la firma y las activas del árbol)
		local p = Player(pid)
		if p then
			Maestro.enviar(p, true)
		end
	end, 1500)
	return true
end
entrar:register()
