-- Bola de cristal: PRUEBA TÉCNICA (plan Portador de Luz, parte 6; vault OT-MMO/premium/plan-portador-y-casas.md). 31-oct-2026.
--
-- INTERRUPTOR: BolaCristal.ACTIVO. false = no hace nada. Solo se enciende en el arnés (bola-cristal/arnes): necesita un
-- binario de Canary con los añadidos «OT-MMO (bola de cristal)» de livestream.cpp (setLivestreamOptions,
-- player:createLivestreamTicket); con el binario de producción se apaga sola aunque ACTIVO sea true.
--
-- Cómo funciona: es el «livestream» que ya trae Canary (cast de los OTX: los paquetes que recibe el que transmite se
-- copian a conexiones espectadoras), con tres cambios en C++:
--   · retraso que impone el SERVIDOR (cola por espectador; todo, incluido el mapa inicial, sale RETRASO s después);
--   · solo se entra con una invitación de un solo uso (60 s) que crea ESTE script tras mirar la privacidad;
--   · los espectadores no escriben (ni canal Livestream ni comandos).
-- El espectador sale de su personaje (no puede estar en combate), su cliente se conecta como «@livestream\n<invitación>»
-- con el nombre del que transmite, y al salir (o si el otro deja de transmitir) vuelve a entrar con su personaje.
--
-- !bola transmitir [publica|privada] · !bola parar · !bola permitir Nombre · !bola quitar Nombre · !bola quien
-- !bola ver Nombre · !bola lista
-- Opcode 166 (texto):
--   cliente → servidor  T|publica|privada (transmitir) · P (parar) · W|Nombre (mirar) · H (hola: estado)
--   servidor → cliente  V|nombre^invitación^retraso (sal y conéctate como espectador) · E|1|0^modo^n (estado del que transmite)
--                       A|aviso

BolaCristal = BolaCristal or {}
local B = BolaCristal

B.ACTIVO = false
B.OPCODE = 166
B.RETRASO = 20          -- s; lo impone el servidor
B.MAX_PERMITIDOS = 30

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function log(fmt, ...)
	logger.info("[BolaCristal] " .. fmt, ...)
end

if not B.ACTIVO then
	return
end
if not setLivestreamOptions or not Player.createLivestreamTicket then
	logger.warn("[BolaCristal] el binario no tiene la bola de cristal: apagada")
	return
end

setLivestreamOptions(B.RETRASO, true, false)
B.modo = B.modo or {}        -- guid -> "publica" | "privada"
B.permitidos = B.permitidos or {} -- guid -> { [nombre en minúsculas] = nombre }

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
	player:sendExtendedOpcode(B.OPCODE, "A|" .. cp(texto))
end

local function transmitiendo(p)
	local st = p:getLivestreamViewers()
	return st and st.broadcast, st
end

local function estado(player)
	local on, st = transmitiendo(player)
	player:sendExtendedOpcode(B.OPCODE, ("E|%d^%s^%d"):format(on and 1 or 0, B.modo[player:getGuid()] or "privada", st and #st.names or 0))
end

local function transmitir(player, modo)
	modo = (modo == "publica" or modo == "pública") and "publica" or "privada"
	B.modo[player:getGuid()] = modo
	player:setLivestreamViewers({ broadcast = true, password = "", description = "" })
	log("{} transmite ({})", player:getName(), modo)
	aviso(player, ("Bola de cristal: transmites (%s, %d s de retraso). Los espectadores no pueden escribirte."):format(
		modo == "publica" and "pública" or "solo tu lista", B.RETRASO))
	estado(player)
end

local function parar(player)
	player:setLivestreamViewers({ broadcast = false })
	log("{} deja de transmitir", player:getName())
	aviso(player, "Bola de cristal: ya no transmites.")
	estado(player)
end

local function mirar(player, nombre)
	local t = Player(nombre or "")
	if not t then
		return aviso(player, "No hay nadie con ese nombre en línea.")
	end
	if t:getGuid() == player:getGuid() then
		return aviso(player, "No puedes mirarte a ti mismo.")
	end
	if not transmitiendo(t) then
		return aviso(player, t:getName() .. " no está transmitiendo.")
	end
	local g = t:getGuid()
	if B.modo[g] ~= "publica" and not (B.permitidos[g] or {})[player:getName():lower()] then
		return aviso(player, t:getName() .. " no te ha dado permiso para mirarle.")
	end
	if player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) and not Tile(player:getPosition()):hasFlag(TILESTATE_PROTECTIONZONE) then
		return aviso(player, "No puedes usar la bola de cristal en combate.")
	end
	local ticket = t:createLivestreamTicket(player:getName())
	log("{} mira a {}", player:getName(), t:getName())
	player:sendExtendedOpcode(B.OPCODE, ("V|%s^%s^%d"):format(t:getName(), ticket, B.RETRASO))
end

local function permitir(player, nombre, si)
	nombre = (nombre or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if nombre == "" then
		return aviso(player, "Dime a quién: !bola permitir Nombre")
	end
	local g = player:getGuid()
	B.permitidos[g] = B.permitidos[g] or {}
	local lista = B.permitidos[g]
	if si then
		local n = 0
		for _ in pairs(lista) do n = n + 1 end
		if n >= B.MAX_PERMITIDOS then
			return aviso(player, "Tu lista está llena.")
		end
		lista[nombre:lower()] = nombre
		aviso(player, nombre .. " puede mirar tu bola de cristal.")
	else
		lista[nombre:lower()] = nil
		player:setLivestreamViewers({ kick = { nombre } })
		aviso(player, nombre .. " ya no puede mirar tu bola de cristal.")
	end
end

local function quien(player)
	local on, st = transmitiendo(player)
	if not on then
		return aviso(player, "No estás transmitiendo.")
	end
	local nombres = {}
	for _, n in pairs(B.permitidos[player:getGuid()] or {}) do nombres[#nombres + 1] = n end
	aviso(player, ("Te miran (%d): %s · Lista: %s · Modo: %s"):format(#st.names, #st.names > 0 and table.concat(st.names, ", ") or "nadie",
		#nombres > 0 and table.concat(nombres, ", ") or "vacía", B.modo[player:getGuid()] or "privada"))
end

local function lista(player)
	local filas = {}
	for _, p in ipairs(Game.getPlayers()) do
		if transmitiendo(p) and (B.modo[p:getGuid()] == "publica" or (B.permitidos[p:getGuid()] or {})[player:getName():lower()]) then
			filas[#filas + 1] = p:getName()
		end
	end
	aviso(player, #filas > 0 and ("Puedes mirar a: " .. table.concat(filas, ", ")) or "Nadie que puedas mirar está transmitiendo.")
end

local cmd = TalkAction("!bola")
function cmd.onSay(player, words, param)
	local que, resto = (param or ""):match("^%s*(%S*)%s*(.-)%s*$")
	que = que:lower()
	if que == "transmitir" then
		transmitir(player, resto:lower())
	elseif que == "parar" then
		parar(player)
	elseif que == "permitir" then
		permitir(player, resto, true)
	elseif que == "quitar" then
		permitir(player, resto, false)
	elseif que == "quien" or que == "quién" then
		quien(player)
	elseif que == "ver" then
		mirar(player, resto)
	elseif que == "lista" then
		lista(player)
	else
		aviso(player, "!bola transmitir [publica|privada] · parar · permitir Nombre · quitar Nombre · quien · ver Nombre · lista")
	end
	return true
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()

local op = CreatureEvent("BolaCristalOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= B.OPCODE then
		return
	end
	local c, resto = buffer:match("^(%a)|?(.*)$")
	if c == "T" then
		transmitir(player, resto)
	elseif c == "P" then
		parar(player)
	elseif c == "W" then
		mirar(player, resto)
	elseif c == "H" then
		estado(player)
	end
end
op:register()

local entrar = CreatureEvent("BolaCristalLogin")
function entrar.onLogin(player)
	player:registerEvent("BolaCristalOpcode")
	return true
end
entrar:register()

log("encendida: retraso {} s, solo invitaciones, espectadores mudos", B.RETRASO)
