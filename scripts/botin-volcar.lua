-- Vuelca a JSON (stdout) de dónde sale cada objeto, cargando los scripts del servidor con un Canary FALSO: todo lo que
-- no existe es un «comodín» que se puede llamar, indexar y operar sin hacer nada. Lo usa scripts/generar-botin.py
-- (auditoría del botín por tramos y página «Botín» del panel). No arranca nada ni toca la base.
-- Uso: lua5.1 scripts/botin-volcar.lua server/scripts > salida.json
local RAIZ = arg[1] or "server/scripts"

-- Comodín ------------------------------------------------------------------------------------------------------------
local Comodin = {}
local function comodin()
	return setmetatable({}, Comodin)
end
local function esComodin(v)
	return type(v) == "table" and getmetatable(v) == Comodin
end
Comodin.__index = function()
	return comodin()
end
Comodin.__newindex = function() end
Comodin.__call = function()
	return comodin()
end
for _, m in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__concat" }) do
	Comodin[m] = function(a, b)
		if m == "__concat" then
			return (esComodin(a) and "" or tostring(a)) .. (esComodin(b) and "" or tostring(b))
		end
		return 0
	end
end
Comodin.__lt = function() return false end
Comodin.__le = function() return true end
Comodin.__len = function() return 0 end

-- Capturas -------------------------------------------------------------------------------------------------------------
local ARCHIVO = "?"
local monstruos = {} -- [nombre] = { archivo, botin = { { id, chance, maxCount } }, exp, vida }

local Game = setmetatable({}, { __index = function() return comodin() end })
function Game.createMonsterType(nombre)
	local reg = { archivo = ARCHIVO }
	local mt = setmetatable({}, { __index = function(_, k)
		if k == "register" then
			return function(_, def)
				reg.exp = def.experience
				reg.vida = def.health
				reg.descripcion = def.description
				reg.botin = {}
				for _, l in ipairs(def.loot or {}) do
					if type(l) == "table" then
						reg.botin[#reg.botin + 1] = { id = l.id or l.itemId, nombre = l.name, chance = l.chance, max = l.maxCount }
					end
				end
				monstruos[nombre] = reg
			end
		end
		return function() return comodin() end
	end })
	return mt
end

local npcs = {} -- [nombre] = { archivo, tienda = { { id, compra } } }
function Game.createNpcType(nombre)
	local reg = { archivo = ARCHIVO }
	return setmetatable({}, { __index = function(_, k)
		if k == "register" then
			return function(_, def)
				reg.tienda = {}
				for _, l in ipairs(type(def) == "table" and def.shop or {}) do
					if type(l) == "table" then
						reg.tienda[#reg.tienda + 1] = { id = l.clientId or l.itemId, compra = l.buy, nombre = l.itemName }
					end
				end
				npcs[nombre] = reg
			end
		end
		return function() return comodin() end
	end })
end

local G = _G
local reales = { "print", "pairs", "ipairs", "type", "tostring", "tonumber", "string", "table", "math", "os", "next",
	"select", "unpack", "pcall", "error", "assert", "setmetatable", "getmetatable", "rawget", "rawset", "loadstring",
	"io", "require", "debug", "xpcall", "coroutine", "_VERSION" }
local entorno = {}
for _, k in ipairs(reales) do entorno[k] = G[k] end
entorno.Game = Game
entorno.Position = function(x, y, z) return { x = x, y = y, z = z } end
entorno.os = { time = os.time, date = os.date, clock = os.clock, getenv = function() return nil end }
entorno.dofile = function() end
entorno.logger = setmetatable({}, { __index = function() return function() end end })
entorno.db = setmetatable({}, { __index = function() return function() return false end end })
entorno.addEvent = function() return 0 end
entorno.table.contains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
-- Un nombre global desconocido se crea como tabla REAL (módulo) con el comportamiento del comodín: así «Bardo = Bardo or {}»
-- y «Bardo.TRAMOS = {...}» guardan lo que se les pone.
local Modulo = {}
for k, v in pairs(Comodin) do Modulo[k] = v end
Modulo.__newindex = nil
setmetatable(entorno, { __index = function(t, k)
	local m = setmetatable({}, Modulo)
	rawset(t, k, m)
	return m
end })
entorno._G = entorno

-- Variables locales del nivel del archivo que interesan (se leen añadiendo un epílogo al trozo).
local LOCALES = { "BOTIN", "RECETAS", "TRAMOS", "PIEZAS", "PIEZAS_RAID", "LISTA", "E13", "E17", "E20", "E24", "E28", "E34", "E38",
	"E44", "E48", "E54", "E58", "E62", "E68", "E72", "E78", "E82", "E88", "E92", "E98", "TIENDA", "VENTA", "PRODUCTOS", "OFERTA",
	"CATALOGO", "PIEZAS_HEROICA", "BOTIN_JEFES", "BOTIN_JEFE", "JEFES", "TROFEOS", "KIT", "KITS", "PROFESIONES", "CFG", "NOMBRE",
	"NIVEL", "TRAMO", "M", "NOMBRE_MAT", "REGION", "Z" }
local capturas = {}

local function cargar(ruta, rel)
	local f = io.open(ruta, "rb")
	local src = f:read("*a")
	f:close()
	local epi = { "\n;__CAPTURA(" .. ("%q"):format(rel) .. ", {" }
	for _, n in ipairs(LOCALES) do
		epi[#epi + 1] = n .. " = " .. n .. ","
	end
	epi[#epi + 1] = "})\n"
	-- un «return» al final del archivo impediría el epílogo: se carga sin él en ese caso
	local trozo = loadstring(src .. table.concat(epi), "@" .. rel) or loadstring(src, "@" .. rel)
	if not trozo then
		local _, err = loadstring(src, "@" .. rel)
		io.stderr:write("NO COMPILA " .. rel .. ": " .. tostring(err) .. "\n")
		return
	end
	setfenv(trozo, entorno)
	ARCHIVO = rel
	local ok, err = pcall(trozo)
	if not ok then
		io.stderr:write("FALLA " .. rel .. ": " .. tostring(err) .. "\n")
	end
end
entorno.__CAPTURA = function(rel, t)
	local limpio = {}
	for k, v in pairs(t) do
		if not esComodin(v) then
			limpio[k] = v
		end
	end
	capturas[rel] = limpio
end

-- Orden: primero las bases que otros usan al cargar
local lista = {}
local p = io.popen('cd "' .. RAIZ .. '" && find . -name "*.lua" | sort')
for l in p:lines() do
	lista[#lista + 1] = l:gsub("^%./", "")
end
p:close()
local primero = { "combate/cine.lua", "equipo/equipo.lua", "misiones/misiones.lua", "clases/bardo.lua", "clases/gunslinger.lua",
	"dungeon.lua", "dungeon_kit.lua", "heroicas/heroicas.lua", "botin_dados.lua" }
local hecho = {}
for _, r in ipairs(primero) do
	cargar(RAIZ .. "/" .. r, r)
	hecho[r] = true
end
for _, r in ipairs(lista) do
	if not hecho[r] then
		cargar(RAIZ .. "/" .. r, r)
	end
end

-- JSON ---------------------------------------------------------------------------------------------------------------
local vistos = {}
local function json(v, prof)
	prof = prof or 0
	local t = type(v)
	if t == "table" then
		if esComodin(v) or vistos[v] or prof > 12 then
			return "null"
		end
		vistos[v] = true
		local n = 0
		for _ in pairs(v) do n = n + 1 end
		local partes = {}
		if n > 0 and #v == n then
			for _, x in ipairs(v) do partes[#partes + 1] = json(x, prof + 1) end
			vistos[v] = nil
			return "[" .. table.concat(partes, ",") .. "]"
		end
		for k, x in pairs(v) do
			if type(k) ~= "table" then
				partes[#partes + 1] = ("%q"):format(tostring(k)) .. ":" .. json(x, prof + 1)
			end
		end
		vistos[v] = nil
		return "{" .. table.concat(partes, ",") .. "}"
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return (v == math.floor(v)) and ("%d"):format(v) or tostring(v)
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			return ({ ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "" })[c] or ""
		end) .. '"'
	elseif t == "boolean" then
		return tostring(v)
	end
	return "null"
end

local fuentes = {}
for _, f in ipairs(rawget(entorno, "EquipoFuentes") or {}) do
	if type(f) == "table" then
		fuentes[#fuentes + 1] = { f[1], f[2] }
	end
end
local misiones = {}
local Mis = rawget(entorno, "Misiones")
for _, m in ipairs(Mis and Mis.LISTA or {}) do
	misiones[#misiones + 1] = { id = m.id, nombre = m.nombre, zona = m.zona, nivel = m.nivel, nivelRec = m.nivelRec,
		repetible = m.repetible, recompensa = m.recompensa }
end
local extras = {}
for _, n in ipairs({ "Heroica", "Raid", "Bardo", "Gunslinger", "Farero" }) do
	local v = rawget(entorno, n)
	if type(v) == "table" then
		local c = {}
		for k, x in pairs(v) do
			if type(x) ~= "function" and not esComodin(x) then c[k] = x end
		end
		extras[n] = c
	end
end
local fichas = {}
for _, n in ipairs({ "Fortaleza", "Gorruk", "Cripta", "Abadia", "Bastion", "Fundicion", "Santuario", "Archivo", "Bateria", "Palacio", "Camara" }) do
	local v = rawget(entorno, n)
	if type(v) == "table" and type(rawget(v, "FICHA")) == "table" then
		local f = rawget(v, "FICHA")
		fichas[n] = { nombre = f.nombre, nivel = f.nivel, jugadores = f.jugadores, dificultad = f.dificultad }
	end
end
io.write(json({ npcs = npcs, monstruos = monstruos, fuentes = fuentes, misiones = misiones, capturas = capturas, globales = extras, fichas = fichas,
	semilla = rawget(entorno, "EquipoSemilla"), migracion = rawget(entorno, "EquipoMigracion"), indice = rawget(entorno, "EquipoIndice") }))
