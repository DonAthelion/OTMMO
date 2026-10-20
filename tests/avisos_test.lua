-- Prueba de server/scripts/combate/avisos.lua con un motor simulado (reloj, jugadores y eventos falsos).
-- Uso, desde la raíz del repo:
--   docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/avisos_test.lua
local reloj = 100000
function systemTime() return reloj end

local enviados = {} -- [guid] = { mensajes }
local conectados = {}
local function jugador(guid)
	local p = { guid = guid }
	function p:getGuid() return self.guid end
	function p:sendExtendedOpcode(op, texto)
		assert(op == 106)
		enviados[self.guid] = enviados[self.guid] or {}
		table.insert(enviados[self.guid], texto)
	end
	conectados[guid] = p
	return p
end
function Player(guid) return conectados[guid] end

local eventos = {}
function CreatureEvent(nombre)
	local e = { nombre = nombre }
	function e:register() eventos[self.nombre] = self end
	return e
end

dofile("server/scripts/combate/avisos.lua")

local function ultimo(guid) local l = enviados[guid] or {} return l[#l] end

local a, b = jugador(1), jugador(2)
local id = Avisos.anunciar({ encuentro = "e1", tipo = "ESCONDETE", habilidad = "Grito Sepulcral", ms = 4000, jugadores = { a, b } })
assert(ultimo(1) == "A|" .. id .. "|ESCONDETE|Grito Sepulcral|4000", ultimo(1))
assert(ultimo(2) == ultimo(1), "los dos reciben el mismo aviso")

-- Reconexión a mitad: el jugador 1 «sale» y vuelve 1,5 s después; recibe el aviso con lo que falta.
conectados[1] = nil
reloj = reloj + 1500
local a2 = jugador(1)
eventos.AvisosLogin.onLogin(a2)
assert(ultimo(1) == "A|" .. id .. "|ESCONDETE|Grito Sepulcral|2500", "al reconectar: ms restantes, " .. ultimo(1))

-- Barra de próxima habilidad y limpieza del encuentro.
local barra = Avisos.temporizador({ encuentro = "e1", habilidad = "Mazazo del Monarca", ms = 12000, jugadores = { b } })
assert(ultimo(2) == "T|" .. barra .. "|Mazazo del Monarca|12000", ultimo(2))
Avisos.cancelar(id)
assert(ultimo(1) == "C|" .. id and ultimo(2) == "C|" .. id, "cancelar avisa a todos")
Avisos.limpiarEncuentro("e1")
assert(ultimo(2) == "C|" .. barra, "limpiar el encuentro quita la barra")
local n = #enviados[2]
Avisos.cancelar(barra) -- ya no existe: no reenvía nada
assert(#enviados[2] == n, "cancelar dos veces no duplica mensajes")

-- Tipo desconocido: error, no aviso silencioso.
assert(not pcall(Avisos.anunciar, { encuentro = "e2", tipo = "BAILA", habilidad = "x", ms = 1, jugadores = { a2 } }))

-- Acentos: el cliente pinta cp1252.
local id2 = Avisos.anunciar({ encuentro = "e3", tipo = "MUEVETE", habilidad = "Estallido de la Cripta ¡ya!", ms = 2000, jugadores = { a2 } })
assert(ultimo(1) == "A|" .. id2 .. "|MUEVETE|Estallido de la Cripta \161ya!|2000", "cp1252")

-- Vencido y pasada la gracia: no se reenvía al reconectar.
reloj = reloj + 10000
local antes = #enviados[1]
eventos.AvisosLogin.onLogin(a2)
assert(#enviados[1] == antes, "un aviso vencido no se reenvía")
print("avisos: todas las pruebas pasan")
