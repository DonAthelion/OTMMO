-- Avisos (BossWarningManager): advertencias de habilidades peligrosas y temporizadores de jefe.
-- El servidor manda; el cliente (modules/game_avisos) solo pinta. Opcode extendido 106:
--   «A|id|tipo|habilidad|msRestantes[|icono]»  aviso principal (¡ESCÓNDETE!, ¡DEFIÉNDETE!...) con cuenta atrás
--                                      icono: clave del dibujo de la habilidad (arte/iconos-jefe), opcional
--   «A|id|tipo|habilidad|ms|icono|lanza» lo mismo con el id de la criatura que lo lanza (def.lanza; icono puede ir vacío)
--   «T|id|habilidad|msRestantes»       barra de «próximas habilidades» (el cliente las ordena por tiempo)
--   «S|id|texto|msRestantes»           alerta secundaria: una línea pequeña para quien no es el afectado
--                                      (p. ej. «Mazazo del Monarca sobre Prueba Uno»)
--   «Z|id|tipo|ms|z|x,y;x,y…»          telegrafiado en el suelo: casillas que se llenan hasta el impacto
--   «Z|id|tipo|ms|@idCriatura|radio»   telegrafiado que sigue a una criatura (golpe dirigido a alguien)
--   «C|id»                             quita un aviso, una barra, una alerta o una zona
-- Se envían milisegundos RESTANTES, nunca una hora: el reloj del navegador no decide nada, y el error por
-- latencia es solo el retardo de un mensaje. El impacto lo resuelve siempre el servidor con su reloj.
-- La fuente de verdad del tiempo es el encuentro: quien llama a anunciar() usa el mismo `ms` para
-- programar el golpe (no hay un segundo temporizador del jefe).
-- Al reconectar, el jugador recibe otra vez los avisos y barras activos que le tocan (por guid).

Avisos = {}

local OPCODE = 106
local GRACIA = 2000 -- ms que se guarda un aviso vencido antes de olvidarlo

-- Tipos del prompt (§18). El cliente tiene los títulos con acentos; aquí solo la clave.
Avisos.TIPOS = { ESCONDETE = true, DEFIENDETE = true, INTERRUMPE = true, MUEVETE = true, SEPARENSE = true, AGRUPENSE = true }

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	s = s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end)
	return Nombres and Nombres.texto and Nombres.texto(s) or s -- nombres.lua: claves de monstruo a nombre visible
end

local activos = {} -- [id] = { clase = "A"|"T", tipo, habilidad, fin, encuentro, guids = { [guid] = true } }
local siguienteId = 0

local function ahora()
	return systemTime()
end

local function mensaje(id, a)
	local resta = math.max(0, a.fin - ahora())
	if a.clase == "A" then
		-- «|icono|lanza»: id de la criatura que lo lanza (def.lanza, opcional; game_objetivo lo pinta en su marco)
		local cola = a.lanza and ("|%s|%d"):format(a.icono or "", a.lanza) or (a.icono and ("|" .. a.icono) or "")
		return ("A|%d|%s|%s|%d%s"):format(id, a.tipo, cp(a.habilidad), resta, cola)
	elseif a.clase == "S" then
		return ("S|%d|%s|%d"):format(id, cp(a.habilidad), resta)
	elseif a.clase == "Z" then
		if a.sigue then
			return ("Z|%d|%s|%d|@%d|%d"):format(id, a.tipo, resta, a.sigue, a.radio or 1)
		end
		return ("Z|%d|%s|%d|%d|%s"):format(id, a.tipo, resta, a.z, a.casillas)
	end
	local extra = (a.tipo or a.icono) and ("|" .. (a.tipo or "") .. (a.icono and ("|" .. a.icono) or "")) or ""
	return ("T|%d|%s|%d%s"):format(id, cp(a.habilidad), resta, extra)
end

local function enviar(guids, texto)
	for guid in pairs(guids) do
		local p = Player(guid)
		if p then
			p:sendExtendedOpcode(OPCODE, texto)
		end
	end
end

local function purgar()
	local t = ahora()
	for id, a in pairs(activos) do
		if t > a.fin + GRACIA then
			activos[id] = nil
		end
	end
end

local function registrar(clase, def)
	purgar()
	siguienteId = siguienteId + 1
	local guids = {}
	for _, p in ipairs(def.jugadores) do
		guids[p:getGuid()] = true
	end
	local a = { clase = clase, tipo = def.tipo, habilidad = def.habilidad, fin = ahora() + def.ms, encuentro = def.encuentro, guids = guids,
		sigue = def.sigue, radio = def.radio, z = def.z, casillas = def.casillas, icono = def.icono, lanza = def.lanza }
	activos[siguienteId] = a
	enviar(guids, mensaje(siguienteId, a))
	return siguienteId
end

-- def = { encuentro = "clave", tipo = "ESCONDETE", habilidad = "Grito Sepulcral", ms = 4000, jugadores = { Player... } }
function Avisos.anunciar(def)
	assert(Avisos.TIPOS[def.tipo], "tipo de aviso desconocido: " .. tostring(def.tipo))
	return registrar("A", def)
end

-- def = { encuentro, habilidad, ms, jugadores }: barra de «próxima habilidad». No usar para habilidades
-- que el servidor todavía no ha programado (no se muestran tiempos inventados).
function Avisos.temporizador(def)
	return registrar("T", def)
end

-- def = { encuentro, texto, ms, jugadores }: alerta secundaria (los que no son el objetivo principal).
function Avisos.secundario(def)
	return registrar("S", { encuentro = def.encuentro, habilidad = def.texto, ms = def.ms, jugadores = def.jugadores })
end

-- Colores de zona que entiende el cliente: PELIGRO (rojo), SEGURO (verde) y los tipos de aviso.
Avisos.ZONAS = { PELIGRO = true, SEGURO = true, DEFIENDETE = true, INTERRUMPE = true, MUEVETE = true, SEPARENSE = true, AGRUPENSE = true }

-- def = { encuentro, tipo, ms, jugadores, casillas = { Position... } } o { ..., sigue = criatura, radio = 1 }.
-- Es solo el dibujo: quien llama resuelve el golpe con las MISMAS casillas, para que lo visto y lo que cuenta
-- no puedan diferir.
function Avisos.zona(def)
	assert(Avisos.ZONAS[def.tipo], "tipo de zona desconocido: " .. tostring(def.tipo))
	local d = { encuentro = def.encuentro, tipo = def.tipo, ms = def.ms, jugadores = def.jugadores, radio = def.radio }
	if def.sigue then
		d.sigue = def.sigue:getId()
	else
		local partes = {}
		for _, p in ipairs(def.casillas) do
			d.z = p.z
			partes[#partes + 1] = p.x .. "," .. p.y
		end
		d.casillas = table.concat(partes, ";")
		d.z = d.z or 7
	end
	return registrar("Z", d)
end

function Avisos.cancelar(id)
	local a = id and activos[id]
	if a then
		activos[id] = nil
		enviar(a.guids, "C|" .. id)
	end
end

-- Quita todo lo de un encuentro (reinicio, derrota, victoria).
function Avisos.limpiarEncuentro(encuentro)
	for id, a in pairs(activos) do
		if a.encuentro == encuentro then
			Avisos.cancelar(id)
		end
	end
end

local login = CreatureEvent("AvisosLogin")
function login.onLogin(player)
	purgar()
	local ids = {}
	for id, a in pairs(activos) do
		if a.guids[player:getGuid()] and a.fin > ahora() then
			ids[#ids + 1] = id
		end
	end
	table.sort(ids) -- en el orden en que se crearon, como los vio el jugador
	for _, id in ipairs(ids) do
		player:sendExtendedOpcode(OPCODE, mensaje(id, activos[id]))
	end
	return true
end
login:register()
