-- «La Voz del Regente»: la regla de las Ruinas de Ardamar (región 9; vault OT-MMO/mapas/region-9/plano.md §2.1). La Voz
-- dicta decretos desde el Palacio de las Voces y la Guardia de la Puerta los hace cumplir fuera de la muralla: es una LEY,
-- no un pacto (región 6), una deuda (región 7) ni el clima (región 8). Obligatoria pero esquivable.
--   · Reloj: cada 5 min, un Decreto de 30 s, con aviso 15 s antes a quien está al raso en la región. Nunca el mismo dos
--     veces seguidas. KV del servidor: la hora del próximo (tras un reinicio el reloj sigue donde iba).
--   · Al raso: pisos 6-7, dentro de la caja, fuera de Puerta Vieja (y su puerto) y de zona protegida. En las Catacumbas y en
--     el Palacio no se oye.
--   · Quietud: quien se aleja más de 1 casilla de donde estaba al empezar comete falta.
--   · Séquito: cada 4 s, quien no tiene a otro jugador a ≤ 3 ni un Pendón de la Regencia a ≤ 3 comete falta.
--   · Luto: quien hace daño a un monstruo de Ardamar comete falta (monstruos/ardamar.lua, evento «ArdamarLey»).
--   · Falta: quedas Señalado (una vez por decreto): sale un Alguacil de la Voz a tu lado y ese decreto ya no cuenta.
--   · Cumplir el decreto entero sin falta y al raso: 1 sello de cera (22723) y Amparado 5 min: los monstruos de Ardamar
--     te hacen un 20 % menos de daño (evento «ArdamarAmparo» en el jugador).
-- Misiones (Misiones.recogerExterno): «decreto_cumplido», «quietud», «luto», «sequito_compartido», «pendones_distintos»,
-- «alguacil» (matar a un Alguacil) y «amparado_mata» (monstruos de la región muertos estando Amparado).
-- Inerte hasta que exista el mapa (las casillas de ArdamarPlano.pendones).

Ardamar = Ardamar or {}
Ardamar.DECRETO_CADA, Ardamar.DECRETO_DURA, Ardamar.DECRETO_AVISO = 5 * 60, 30, 15
Ardamar.SEQUITO_CADA, Ardamar.SEQUITO_RADIO, Ardamar.QUIETUD_HOLGURA = 4, 3, 1
Ardamar.AMPARADO_S, Ardamar.AMPARADO_PCT = 5 * 60, 20
Ardamar.SELLO = 22723
local ITEM_PENDON = 2019

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function aviso(p, t)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(t))
end

local DECRETOS = {
	quietud = { nombre = "Quietud", texto = "Que nadie se mueva mientras habla la Voz.", ayuda = "no te muevas de tu casilla", tipo = "INTERRUMPE" },
	sequito = { nombre = "Séquito", texto = "Nadie camina solo por la capital.", ayuda = "quédate a tres pasos de otro viajero o de un pendón", tipo = "AGRUPENSE" },
	luto = { nombre = "Luto", texto = "Ni una espada se alza ante la Voz.", ayuda = "no golpees a nadie", tipo = "DEFIENDETE" },
}
local ORDEN = { "quietud", "sequito", "luto" }

local activa = false
local estado = { proxima = nil, fin = nil, avisada = false, decreto = nil, anterior = nil, sequito = 0 }
local presentes = {} -- [guid] = { pos = Position al empezar, falta = bool, compartido = bool, pendon = i }
local amparados = {} -- [guid] = os.time() de fin
local function almacen()
	return kv and kv.scoped and kv.scoped("otmmo-ardamar")
end
local function pendonPos(i)
	local p = ArdamarPlano.pendones[i]
	return Position(p[1], p[2], p[3])
end
-- ¿al raso en la región? (pisos 6-7, dentro de la caja, fuera de Puerta Vieja y de zona protegida)
local function alRasoEn(pos)
	local c, u = ArdamarPlano.caja, ArdamarPlano.ciudad
	if pos.z < 6 or pos.z > 7 or pos.x < c[1] or pos.x > c[3] or pos.y < c[2] or pos.y > c[4] then return false end
	if pos.x >= u[1] and pos.x <= u[3] and pos.y >= u[2] and pos.y <= u[4] then return false end
	local t = Tile(pos)
	return t ~= nil and not t:hasFlag(TILESTATE_PROTECTIONZONE)
end
Ardamar.alRasoEn = alRasoEn
local function enLaRegion()
	local l = {}
	for _, p in ipairs(Game.getPlayers()) do
		if alRasoEn(p:getPosition()) then l[#l + 1] = p end
	end
	return l
end

function Ardamar.decreto()
	return estado.fin ~= nil and os.time() < estado.fin and estado.decreto or nil
end
function Ardamar.amparado(player)
	return player and player:isPlayer() and (amparados[player:getGuid()] or 0) > os.time() or false
end

-- una falta: Señalado y un Alguacil a su lado (una vez por decreto)
local function falta(p, motivo)
	local e = presentes[p:getGuid()]
	if not e or e.falta then return end
	e.falta = true
	local pos = p:getPosition()
	local m
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 } }) do
		local q = Position(pos.x + d[1], pos.y + d[2], pos.z)
		local t = Tile(q)
		if t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature() then
			m = Game.createMonster("Alguacil de la Voz", q, false, true)
			if m then break end
		end
	end
	if m then
		m:setTarget(p)
		if Amenaza and Amenaza.sumar then Amenaza.sumar(m, p, 300) end
		m:say(cp("*en nombre de la Voz*"), TALKTYPE_MONSTER_YELL)
	end
	pos:sendMagicEffect(CONST_ME_MAGIC_RED)
	aviso(p, ("Has roto el decreto de %s (%s): quedas Señalado. Un Alguacil de la Voz viene a por ti."):format(DECRETOS[estado.decreto].nombre, motivo))
end
Ardamar.falta = function(p, motivo)
	if Ardamar.decreto() and presentes[p:getGuid()] then falta(p, motivo or "lo prohibido") end
end

local function elegir()
	local l = {}
	for _, d in ipairs(ORDEN) do if d ~= estado.anterior then l[#l + 1] = d end end
	return l[math.random(#l)]
end
local function empezar(forzado)
	estado.decreto = forzado or elegir()
	estado.fin, estado.avisada, estado.sequito = os.time() + Ardamar.DECRETO_DURA, false, os.time() + Ardamar.SEQUITO_CADA
	presentes = {}
	local d = DECRETOS[estado.decreto]
	local l = enLaRegion()
	for _, p in ipairs(l) do
		presentes[p:getGuid()] = { pos = p:getPosition(), falta = false }
		aviso(p, ("La Voz dicta el decreto de %s: «%s» Durante %d s, %s."):format(d.nombre, d.texto, Ardamar.DECRETO_DURA, d.ayuda))
	end
	if Avisos and Avisos.anunciar then
		Avisos.anunciar({ encuentro = "decreto-ardamar", tipo = d.tipo, habilidad = "Decreto: " .. d.nombre, ms = Ardamar.DECRETO_DURA * 1000, jugadores = l })
	end
end
local function pendonCerca(pos)
	for i = 1, #ArdamarPlano.pendones do
		local q = pendonPos(i)
		if q.z == pos.z and q:getDistance(pos) <= Ardamar.SEQUITO_RADIO then return i end
	end
end
local function acompanado(p)
	local pos = p:getPosition()
	for _, o in ipairs(Game.getSpectators(pos, false, true, Ardamar.SEQUITO_RADIO, Ardamar.SEQUITO_RADIO, Ardamar.SEQUITO_RADIO, Ardamar.SEQUITO_RADIO)) do
		if o:getId() ~= p:getId() and o:getPosition().z == pos.z then return true end
	end
	return false
end
-- vigilar durante el decreto (cada segundo)
local function vigilar()
	local d = estado.decreto
	local revisarSequito = d == "sequito" and os.time() >= estado.sequito
	if revisarSequito then estado.sequito = os.time() + Ardamar.SEQUITO_CADA end
	for g, e in pairs(presentes) do
		local p = Player(g)
		if p and not e.falta then
			local pos = p:getPosition()
			if not alRasoEn(pos) then
				e.fuera = true
			elseif d == "quietud" and (pos.z ~= e.pos.z or pos:getDistance(e.pos) > Ardamar.QUIETUD_HOLGURA) then
				falta(p, "te moviste")
			elseif revisarSequito then
				local i = pendonCerca(pos)
				local con = acompanado(p)
				if not i and not con then
					falta(p, "ibas solo")
				else
					if con then e.compartido = true end
					if i then e.pendon = i end
				end
			end
		end
	end
end
local function terminar()
	local d = estado.decreto
	estado.fin = nil
	for g, e in pairs(presentes) do
		local p = Player(g)
		if p and not e.falta and not e.fuera and alRasoEn(p:getPosition()) then
			p:addItem(Ardamar.SELLO, 1)
			amparados[g] = os.time() + Ardamar.AMPARADO_S
			p:getPosition():sendMagicEffect(CONST_ME_HOLYDAMAGE)
			aviso(p, ("La Voz calla. Cumpliste el decreto de %s: un sello de cera para ti y quedas Amparado %d minutos (los monstruos de Ardamar te hacen un %d %% menos)."):format(
				DECRETOS[d].nombre, math.floor(Ardamar.AMPARADO_S / 60), Ardamar.AMPARADO_PCT))
			if Misiones and Misiones.recogerExterno then
				local lugar = tostring(estado.proxima or os.time())
				Misiones.recogerExterno(p, "decreto_cumplido", lugar, 60)
				if d == "quietud" or d == "luto" then Misiones.recogerExterno(p, d, lugar, 60) end
				if d == "sequito" and e.compartido then Misiones.recogerExterno(p, "sequito_compartido", lugar, 60) end
				if d == "sequito" and e.pendon then Misiones.recogerExterno(p, "pendones_distintos", tostring(e.pendon), 86400) end
			end
		end
	end
	presentes = {}
	estado.anterior = d
	estado.decreto = nil
	estado.proxima = (estado.proxima or os.time()) + Ardamar.DECRETO_CADA
	while estado.proxima <= os.time() do estado.proxima = estado.proxima + Ardamar.DECRETO_CADA end
	local a = almacen(); if a then a:set("proxima", estado.proxima) end
end

local reloj = GlobalEvent("ArdamarDecretos")
function reloj.onThink(interval)
	if not activa then return true end
	local ahora = os.time()
	if not estado.proxima then
		local a = almacen()
		local v = a and tonumber(a:get("proxima"))
		estado.proxima = v and v > ahora and v or ahora + Ardamar.DECRETO_CADA
		if a then a:set("proxima", estado.proxima) end
	end
	if estado.fin then
		if ahora >= estado.fin then terminar() else vigilar() end
		return true
	end
	if not estado.avisada and ahora >= estado.proxima - Ardamar.DECRETO_AVISO then
		estado.avisada = true
		for _, p in ipairs(enLaRegion()) do aviso(p, "La Voz va a hablar desde el Palacio: en 15 segundos, un decreto. Fuera de la muralla, obedece o escóndete.") end
	end
	if ahora >= estado.proxima then empezar() end
	return true
end
reloj:interval(1000)
reloj:register()

-- Amparado: los monstruos de Ardamar le hacen un 20 % menos
local DE_LA_REGION = {
	["Jabali de los Vinedos"] = true, ["Salteador del Camino Real"] = true, ["Lobo del Coto"] = true, ["Penitente del Conclave"] = true, ["Astado del Ocaso"] = true,
	["Eco de Cortesano"] = true, ["Anima de Jurado"] = true, ["Estatua de la Avenida"] = true, ["Guardian de las Catacumbas"] = true, ["Caballero de la Regencia"] = true,
	["Alguacil de la Voz"] = true,
}
Ardamar.DE_LA_REGION = DE_LA_REGION
local amparo = CreatureEvent("ArdamarAmparo")
function amparo.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isMonster() and DE_LA_REGION[attacker:getName()] and Ardamar.amparado(creature) then
		local f = 1 - Ardamar.AMPARADO_PCT / 100
		return math.floor(primaryDamage * f), primaryType, math.floor(secondaryDamage * f), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
amparo:register()
local entrar = CreatureEvent("ArdamarLogin")
function entrar.onLogin(player)
	player:registerEvent("ArdamarAmparo")
	return true
end
entrar:register()

-- Matar estando Amparado (D2) y matar Alguaciles (S8 no, misión «alguacil»)
local matar = EventCallback("ArdamarDecretosMatar")
function matar.playerOnKill(player, monster)
	if not activa or not player or not monster or not monster:isMonster() or not DE_LA_REGION[monster:getName()] then return end
	if not (Misiones and Misiones.recogerExterno) then return end
	if monster:getName() == "Alguacil de la Voz" then Misiones.recogerExterno(player, "alguacil", tostring(monster:getId()), 3600) end
	if Ardamar.amparado(player) then Misiones.recogerExterno(player, "amparado_mata", tostring(monster:getId()), 3600) end
end
matar:register()

local arranque = GlobalEvent("ArdamarDecretosArranque")
function arranque.onStartup()
	if not ArdamarPlano then return true end
	local n = 0
	for i = 1, #ArdamarPlano.pendones do
		local t = Tile(pendonPos(i))
		local it = t and t:getItemById(ITEM_PENDON)
		if it then
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "pendón de la Regencia")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Un pendón con la corona partida. Cuando la Voz dicte Séquito, quien está a tres pasos de él no va solo."))
			n = n + 1
		end
	end
	if n == 0 then return true end -- mapa de Ardamar sin publicar
	activa = true
	logger.info("[Ardamar] {} pendones listos (la Voz del Regente)", n)
	return true
end
arranque:register()

-- !decreto: SOLO PRUEBAS. Sin nada: estado. «quietud|sequito|luto»: ese decreto empieza ahora. «fin»: termina ahora.
local cmd = TalkAction("!decreto")
function cmd.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not activa then return false end
	local qa = player:getName():find("^Qa ") or player:getName():find("^Prueba ")
	if qa and DECRETOS[param] then
		estado.proxima = os.time()
		empezar(param)
	elseif qa and param == "fin" and estado.fin then
		terminar()
	end
	local e = presentes[player:getGuid()]
	aviso(player, ("Decreto: %s; próximo en %d s; presente: %s; falta: %s; amparado: %s; al raso: %s"):format(
		Ardamar.decreto() and (DECRETOS[estado.decreto].nombre .. ", quedan " .. (estado.fin - os.time()) .. " s") or "no", math.max(0, (estado.proxima or 0) - os.time()),
		e and "sí" or "no", e and tostring(e.falta) or "-", Ardamar.amparado(player) and ((amparados[player:getGuid()] - os.time()) .. " s") or "no",
		alRasoEn(player:getPosition()) and "sí" or "no"))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
