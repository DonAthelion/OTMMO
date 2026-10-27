-- Cine: escenas de mazmorra estilo FFXIV (título al entrar, presentación del jefe, diálogos, objetivos,
-- «misión cumplida»). Solo presentación: el servidor sigue mandando y nada del combate depende de esto.
-- El cliente (modules/game_cine) pinta. Opcode extendido 107:
--   «B|1» / «B|0»                         franjas de cine (letterbox) sí / no
--   «T|titulo|subtitulo|ms»               cartel de título grande que aparece y se desvanece
--   «D|nombre|lookType|texto|ms»          cuadro de diálogo con retrato (lookType 0 = sin retrato)
--   «K|x|y|z|ms» / «K|0»                  la cámara viaja a una posición / vuelve al jugador
--   «O|titulo|t1^0~t2^1~…»                lista de objetivos (1 = hecho); «O|» la quita
--   «V|texto|ms»                          cartel de victoria
-- La cámara solo puede ir a casillas que el cliente ya conoce (unas 8 alrededor del jugador).

Cine = {}

local OPCODE = 107

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191",
	["Ñ"] = "\209", ["·"] = "\183", ["—"] = "-", ["…"] = "..." }
local function cp(s)
	return (tostring(s):gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local function limpio(s)
	local t = cp(s)
	if Nombres and Nombres.texto then -- nombres.lua: «Capitan Neral» -> «Capitán Neral» (claves de monstruo a nombre visible)
		t = Nombres.texto(t)
	end
	return (t:gsub("[|^~]", ""))
end
Cine.limpio = limpio -- también lo usa la sala de entrada a dungeons (sala_dungeon.lua)

local function enviar(jugadores, texto)
	for _, p in ipairs(jugadores) do
		local pl = Player(p) -- acepta jugador o id
		if pl then
			pl:sendExtendedOpcode(OPCODE, texto)
		end
	end
end

local function ids(jugadores)
	local r = {}
	for _, p in ipairs(jugadores) do
		r[#r + 1] = p:getId()
	end
	return r
end

function Cine.titulo(jugadores, titulo, subtitulo, ms)
	enviar(jugadores, ("T|%s|%s|%d"):format(limpio(titulo), limpio(subtitulo or ""), ms or 4000))
end

function Cine.dialogo(jugadores, nombre, lookType, texto, ms)
	enviar(jugadores, ("D|%s|%d|%s|%d"):format(limpio(nombre), lookType or 0, limpio(texto), ms or 3500))
end

function Cine.objetivos(jugadores, titulo, lista)
	if not lista then
		return enviar(jugadores, "O|")
	end
	local partes = {}
	for _, o in ipairs(lista) do
		partes[#partes + 1] = limpio(o[1]) .. "^" .. (o[2] and 1 or 0)
	end
	enviar(jugadores, ("O|%s|%s"):format(limpio(titulo), table.concat(partes, "~")))
end

function Cine.victoria(jugadores, texto, ms)
	enviar(jugadores, ("V|%s|%d"):format(limpio(texto), ms or 5000))
end

-- Escena: lista de pasos { en = ms desde el inicio, ... } que se mandan con addEvent. Cada paso es una
-- de: { franjas = true|false }, { camara = Position|false, ms }, { dialogo = { nombre, lookType, texto, ms } },
-- { titulo = { titulo, sub, ms } }, { hacer = function() end }.
-- Los jugadores se guardan por id: si alguien se desconecta en medio, simplemente no recibe el resto.
function Cine.escena(jugadores, pasos)
	local lista = ids(jugadores)
	local total = 0
	for _, paso in ipairs(pasos) do
		total = math.max(total, paso.en or 0)
		addEvent(function()
			if paso.franjas ~= nil then
				enviar(lista, paso.franjas and "B|1" or "B|0")
			end
			if paso.camara ~= nil then
				if paso.camara then
					local c = paso.camara
					enviar(lista, ("K|%d|%d|%d|%d"):format(c.x, c.y, c.z, paso.ms or 900))
				else
					enviar(lista, "K|0")
				end
			end
			if paso.dialogo then
				local d = paso.dialogo
				enviar(lista, ("D|%s|%d|%s|%d"):format(limpio(d[1]), d[2] or 0, limpio(d[3]), d[4] or 3500))
			end
			if paso.titulo then
				local t = paso.titulo
				enviar(lista, ("T|%s|%s|%d"):format(limpio(t[1]), limpio(t[2] or ""), t[3] or 4000))
			end
			if paso.hacer then
				paso.hacer()
			end
		end, math.max(1, paso.en or 0))
	end
	return total
end
