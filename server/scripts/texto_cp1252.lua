-- Red de seguridad para los acentos: el cliente (OTClient) pinta en cp1252 y estos scripts están en UTF-8. Cada script
-- convierte lo suyo (tablas CP locales, Cine.limpio, escapes «\243»), pero un texto que se escapa sin convertir sale
-- roto en pantalla («BotÃ­n automÃ¡tico»). Aquí se envuelven las funciones que mandan texto al cliente para que
-- conviertan lo que siga en UTF-8: lo que ya viene en cp1252 pasa igual (solo se tocan secuencias UTF-8 válidas).
--
-- Texto.cp1252(s) se puede usar directamente. Mismo criterio que Cine.limpio: guion largo y puntos suspensivos se
-- cambian por «-» y «...» (la fuente del cliente no los tiene); lo que no existe en cp1252 queda como estaba.

Texto = Texto or {}

local TRES = { -- caracteres de 3 bytes que sí tienen sitio (o un equivalente) en cp1252
	["\226\128\148"] = "-", ["\226\128\147"] = "-", ["\226\128\166"] = "...",
	["\226\128\156"] = "\"", ["\226\128\157"] = "\"", ["\226\128\152"] = "'", ["\226\128\153"] = "'",
	["\226\130\172"] = "\128", ["\226\128\162"] = "\183",
}

local function dos(a, b)
	-- U+0080..U+00FF: en cp1252 (Latin-1) es el mismo número; U+0100 y más no caben
	local cp = (a:byte() - 192) * 64 + (b:byte() - 128)
	if cp >= 160 and cp <= 255 then
		return string.char(cp)
	end
	return a .. b
end

function Texto.cp1252(s)
	if type(s) ~= "string" or not s:find("[\194-\226]") then
		return s
	end
	s = s:gsub("\226[\128-\191][\128-\191]", function(c) return TRES[c] or c end)
	return (s:gsub("([\194-\195])([\128-\191])", dos))
end

-- Envolver una sola vez: al recargar los scripts la función ya puede ser una envoltura nuestra (Texto._envolturas).
local envolturas = Texto._envolturas or setmetatable({}, { __mode = "k" })
Texto._envolturas = envolturas
local function envolver(clase, metodo, posiciones)
	local tabla = rawget(_G, clase)
	if type(tabla) ~= "table" then
		return
	end
	local f = tabla[metodo]
	if type(f) ~= "function" or envolturas[f] then
		return
	end
	local nueva = function(...)
		local a = { ... }
		local n = select("#", ...)
		for _, i in ipairs(posiciones) do
			if type(a[i]) == "string" then
				a[i] = Texto.cp1252(a[i])
			end
		end
		return f(unpack(a, 1, n))
	end
	envolturas[nueva] = true
	tabla[metodo] = nueva
end

-- (posición del argumento de texto contando self como 1)
envolver("Player", "sendTextMessage", { 3 })
envolver("Player", "popupFYI", { 2 })
envolver("Player", "sendChannelMessage", { 3, 2 }) -- (author, text, type, channel)
envolver("Player", "sendPrivateMessage", { 3 })
envolver("Player", "showTextDialog", { 3 })
envolver("Player", "sendExtendedOpcode", { 3 })
envolver("Creature", "say", { 2 })
envolver("Npc", "say", { 2 })
envolver("Game", "broadcastMessage", { 1 })
envolver("ModalWindow", "setTitle", { 2 })
envolver("ModalWindow", "setMessage", { 2 })
envolver("ModalWindow", "addButton", { 3 })
envolver("ModalWindow", "addChoice", { 3 })
