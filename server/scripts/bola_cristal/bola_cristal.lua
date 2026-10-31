-- Bola de cristal: mirar a otro jugador mientras juega (plan Portador de Luz, parte 6; vault
-- OT-MMO/premium/plan-portador-y-casas.md). 31-oct-2026.
--
-- INTERRUPTOR: BolaCristal.ACTIVO. false = no hace nada (ni opcode, ni «!bola», ni receta, ni tabla). Necesita el binario
-- de Canary con los añadidos «OT-MMO (bola de cristal)» (livestream.cpp: setLivestreamOptions con límites,
-- caster:createLivestreamTicket(nombre, cuenta)); con un binario sin ellos se apaga sola aunque ACTIVO sea true.
--
-- Cómo funciona: es el «livestream» que trae Canary (el *cast* de los OTX: los paquetes que recibe quien transmite se
-- copian a conexiones espectadoras), con estos cambios en C++:
--   · RETRASO que impone el servidor (cola por espectador; todo, incluido el mapa inicial, sale B.RETRASO s después);
--   · solo se entra con una invitación de un solo uso (60 s) que crea ESTE script tras mirar la privacidad;
--   · los espectadores no escriben (ni canal, ni comandos, ni mensajes al que transmite);
--   · límites: B.MAX_ESPECTADORES por transmisión y B.MAX_POR_CUENTA conexiones espectadoras por cuenta (tras
--     websockify todos los jugadores web tienen la misma IP: el límite por IP de upstream no sirve).
-- El camino de serie de upstream («!livestream», canal «Livestream», «X joined», lista pública por el login 7171) queda
-- cerrado: el binario nuevo arranca ya en modo «solo invitaciones» y el talkaction de upstream se anula con
-- server/anulados/livestream_system.lua (montado encima en deploy/docker-compose.yml).
--
-- El objeto: la «crystal ball» 3076 de Tibia. La fabrica la Alquimia (crafteo.lua, receta «Bola de cristal»). Solo se
-- coloca en el SUELO de una casa donde el jugador es dueño o subinquilino (canEditAccessList(GUEST_LIST), como el
-- tocadiscos y el marco) y solo ellos la mueven. La usa cualquiera con permiso de la casa (dueño, subinquilino o
-- invitado: house:isInvited). No hace falta atributo propio: CUALQUIER 3076 es una bola (el correo pierde los
-- atributos; al usarla en una casa recupera el nombre en español).
--
-- Mirar: usar la bola abre la lista de transmisiones que puedes ver (públicas + privadas en las que estás permitido):
-- nombre, nivel, clase, dónde está (zona, mazmorra, heroica, raid o arena; «de caza» si está en combate; con el MISMO
-- retraso que la imagen) y espectadores. «Mirar» (con la bola a 2 casillas o menos): el cliente sale del personaje
-- (no en combate), entra como espectador («@livestream\n<invitación>» como sesión, con el nombre del que transmite) y
-- vuelve con «Volver» o si el otro deja de transmitir. Al volver, los avisos de bienvenida no se repiten (B.vuelve).
--
-- Transmitir: «Más › Bola de cristal» en el cliente o «!bola transmitir publica|privada». Pública = cualquiera con una
-- bola; privada = solo tu lista de permitidos (tabla otmmo_bola_permitidos, por personaje). Quitar a alguien de la
-- lista (o pasar a privada) le echa si estaba mirando. Mientras transmites el cliente enseña «Te están mirando: N».
--
-- !bola transmitir [publica|privada] · parar · permitir Nombre · quitar Nombre · lista · quien · ver Nombre (junto a una bola)
-- Opcode 166 (texto; campos con ^, filas con ~):
--   cliente → servidor  H (hola) · T|publica|privada · P (parar) · W|Nombre (mirar) · R (lista, junto a una bola)
--                       Z (estado y permitidos) · A|Nombre (permitir) · Q|Nombre (quitar)
--   servidor → cliente  I|retraso^max^maxPermitidos (el módulo se enciende)
--                       L|fila~fila (ventana de la bola) fila = nombre^nivel^clase^dónde^espectadores^max^modo
--                       V|nombre^invitación^retraso (sal y conéctate como espectador)
--                       E|1|0^modo^n^max^nombres (estado del que transmite; nombres separados por «, »)
--                       K|n1~n2 (permitidos) · A|aviso (error) · O|aviso (hecho)

BolaCristal = BolaCristal or {}
local B = BolaCristal

B.ACTIVO = true -- 31-oct: publicada
B.OPCODE = 166
B.ITEM = 3076
B.RETRASO = 25          -- s; igual para todos, lo impone el servidor
B.MAX_ESPECTADORES = 0 -- por transmisión; 0 = sin límite (decisión del usuario, 31-oct)
B.MAX_POR_CUENTA = 1    -- conexiones espectadoras a la vez por cuenta
B.MAX_PERMITIDOS = 30
B.RADIO = 2             -- casillas hasta la bola para mirar o refrescar la lista
B.VUELTA_S = 3 * 3600   -- quien pidió una invitación y vuelve antes de esto entra sin los avisos de bienvenida

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function log(fmt, ...)
	logger.info("[BolaCristal] " .. fmt, ...)
end

B.volviendo = B.volviendo or {} -- guid -> os.time() de la última invitación
B.silencio = B.silencio or {}   -- id de criatura (de este login) -> true

--- ¿Este login es la vuelta de mirar por la bola? Lo preguntan los avisos de bienvenida (login.lua de Canary,
--- portador, correo, gremios, bardo) para no repetirse. La primera pregunta del login decide; las demás repiten.
function B.vuelve(player)
	if not B.ACTIVO or not player then
		return false
	end
	local cid = player:getId()
	if B.silencio[cid] == nil then
		local t = B.volviendo[player:getGuid()]
		B.silencio[cid] = t ~= nil and os.time() - t < B.VUELTA_S
		B.volviendo[player:getGuid()] = nil
	end
	return B.silencio[cid]
end

function B.esBola(item)
	return item ~= nil and item.getId ~= nil and item:getId() == B.ITEM
end

--- Nombre y descripción en español (al fabricarla; y al usarla, si llegó por correo sin ellos).
function B.marcar(item)
	if not B.esBola(item) then
		return
	end
	item:setAttribute(ITEM_ATTRIBUTE_NAME, cp("bola de cristal"))
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Colócala en el suelo de tu casa y úsala para mirar a quien transmite."))
end

if not B.ACTIVO then
	return
end
if not setLivestreamOptions or not Player.createLivestreamTicket then
	logger.warn("[BolaCristal] el binario no tiene la bola de cristal: apagada")
	B.ACTIVO = false
	return
end

setLivestreamOptions(B.RETRASO, true, false, B.MAX_ESPECTADORES, B.MAX_POR_CUENTA)

local CLASE = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }

B.tx = B.tx or {}         -- guid -> { modo, desde, n, nombres, hist = { {t, x, y, z, combate} } }
B.permitidos = B.permitidos or {} -- guid del que transmite -> { [guid permitido] = nombre }

-- ── Tabla ─────────────────────────────────────────────────────────────────────────────────────────────────────────
db.query([[CREATE TABLE IF NOT EXISTS `otmmo_bola_permitidos` (
	`caster_id` INT NOT NULL, `permitido_id` INT NOT NULL, `fecha` INT NOT NULL DEFAULT 0,
	PRIMARY KEY (`caster_id`, `permitido_id`), KEY `permitido` (`permitido_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])

local function permitidosDe(guid)
	local lista = B.permitidos[guid]
	if lista then
		return lista
	end
	lista = {}
	local r = db.storeQuery(("SELECT b.`permitido_id`, p.`name` FROM `otmmo_bola_permitidos` b JOIN `players` p ON p.`id` = b.`permitido_id` WHERE b.`caster_id` = %d"):format(guid))
	if r then
		repeat
			lista[Result.getNumber(r, "permitido_id")] = Result.getString(r, "name")
		until not Result.next(r)
		Result.free(r)
	end
	B.permitidos[guid] = lista
	return lista
end

local function cuantos(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

-- ── Mensajes ──────────────────────────────────────────────────────────────────────────────────────────────────────
local function limpio(s)
	return (cp(tostring(s or "")):gsub("[%^~|\r\n]", " "))
end

local function aviso(player, texto)
	player:sendExtendedOpcode(B.OPCODE, "A|" .. limpio(texto))
	player:sendTextMessage(MESSAGE_FAILURE, cp(texto))
end

local function hecho(player, texto)
	player:sendExtendedOpcode(B.OPCODE, "O|" .. limpio(texto))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function transmitiendo(p)
	local st = p and p:getLivestreamViewers()
	return st and st.broadcast, st
end

local function modoDe(player)
	local v = player:kv():scoped("bola-cristal"):get("modo")
	return v == "publica" and "publica" or "privada"
end

local function estado(player)
	local on, st = transmitiendo(player)
	local nombres = (on and st and st.names) or {}
	player:sendExtendedOpcode(B.OPCODE, ("E|%d^%s^%d^%d^%s"):format(on and 1 or 0, modoDe(player), #nombres, B.MAX_ESPECTADORES,
		limpio(table.concat(nombres, ", "))))
	local tx = B.tx[player:getGuid()]
	if tx then
		tx.n = #nombres
	end
end

local function enviarPermitidos(player)
	local nombres = {}
	for _, n in pairs(permitidosDe(player:getGuid())) do
		nombres[#nombres + 1] = limpio(n)
	end
	table.sort(nombres, function(a, b) return a:lower() < b:lower() end)
	player:sendExtendedOpcode(B.OPCODE, "K|" .. table.concat(nombres, "~"))
end

-- ── Dónde está (con el mismo retraso que la imagen) ───────────────────────────────────────────────────────────────
local function enCombate(p)
	local t = Tile(p:getPosition())
	return p:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) ~= nil and not (t and t:hasFlag(TILESTATE_PROTECTIONZONE))
end

local function lugar(pos, combate)
	local inst = Dungeon and Dungeon.instEn and Dungeon.instEn(pos)
	if inst then
		local titulo = (inst.def and inst.def.titulo) or inst.tipo or "una mazmorra"
		local clase = inst.heroica and "heroica" or ((tostring(inst.tipo or ""):find("^raid") and "raid") or "mazmorra")
		return ("%s · %s"):format(titulo, clase)
	end
	local copia = Instancias and Instancias.copiaEn and Instancias.copiaEn(pos)
	if copia and ArenasPlano and ArenasPlano[copia.tipo] then
		return ArenasPlano[copia.tipo].nombre .. " · arena"
	end
	local nombre, sub = Zonas and Zonas.en and Zonas.en(pos)
	nombre = nombre or "Valdren"
	if combate then
		return nombre .. " · de caza"
	end
	if sub and sub ~= "" and not sub:find("^Niveles") and sub ~= nombre then
		return nombre .. " · " .. sub
	end
	return nombre
end

local function dondeCon(tx)
	-- la muestra más nueva que ya tenga B.RETRASO s; si la transmisión es más joven, la primera
	local limite = os.time() - B.RETRASO
	local elegida = tx.hist[1]
	for _, h in ipairs(tx.hist) do
		if h[1] <= limite then
			elegida = h
		end
	end
	if not elegida then
		return "Valdren"
	end
	return lugar(Position(elegida[2], elegida[3], elegida[4]), elegida[5])
end

-- ── Transmitir ────────────────────────────────────────────────────────────────────────────────────────────────────
local function puedeVer(guidCaster, viewer)
	local tx = B.tx[guidCaster]
	if not tx then
		return false
	end
	return tx.modo == "publica" or permitidosDe(guidCaster)[viewer:getGuid()] ~= nil
end

-- Echa a los que miran y ya no pueden (pasó a privada o se les quitó el permiso).
local function depurar(player)
	local on, st = transmitiendo(player)
	if not on or not st then
		return
	end
	local tx = B.tx[player:getGuid()]
	local fuera = {}
	for _, nombre in ipairs(st.names or {}) do
		local ok = tx and tx.modo == "publica"
		if not ok then
			for _, n in pairs(permitidosDe(player:getGuid())) do
				if n:lower() == nombre:lower() then
					ok = true
					break
				end
			end
		end
		if not ok then
			fuera[#fuera + 1] = nombre
		end
	end
	if #fuera > 0 then
		player:setLivestreamViewers({ kick = fuera })
		log("{} echa a {}", player:getName(), table.concat(fuera, ", "))
	end
end

local function transmitir(player, modo)
	modo = (modo == "publica" or modo == "pública") and "publica" or ((modo == "privada") and "privada" or modoDe(player))
	player:kv():scoped("bola-cristal"):set("modo", modo)
	local guid = player:getGuid()
	local ya = transmitiendo(player)
	local tx = B.tx[guid] or { desde = os.time(), n = 0, hist = {} }
	tx.modo = modo
	B.tx[guid] = tx
	if not ya then
		permitidosDe(guid)
		player:setLivestreamViewers({ broadcast = true, password = "", description = "" })
		log("{} transmite ({})", player:getName(), modo)
		hecho(player, ("Transmites por la bola de cristal (%s, %d s de retraso). Nadie que mire puede escribirte."):format(
			modo == "publica" and "pública" or "solo tu lista", B.RETRASO))
	else
		depurar(player)
		hecho(player, modo == "publica" and "Tu transmisión ahora es pública." or "Tu transmisión ahora es solo para tu lista.")
	end
	estado(player)
end

local function parar(player)
	if transmitiendo(player) then
		player:setLivestreamViewers({ broadcast = false })
		log("{} deja de transmitir", player:getName())
		hecho(player, "Ya no transmites.")
	end
	B.tx[player:getGuid()] = nil
	estado(player)
end

local function permitir(player, nombre, si)
	nombre = (nombre or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if nombre == "" or #nombre > 30 then
		return aviso(player, "Escribe el nombre de un personaje.")
	end
	local guid = player:getGuid()
	local lista = permitidosDe(guid)
	local r = db.storeQuery("SELECT `id`, `name` FROM `players` WHERE `name` = " .. db.escapeString(nombre))
	local pid, real
	if r then
		pid, real = Result.getNumber(r, "id"), Result.getString(r, "name")
		Result.free(r)
	end
	if si then
		if not pid then
			return aviso(player, "No hay ningún personaje con ese nombre.")
		end
		if pid == guid then
			return aviso(player, "Tú siempre te ves.")
		end
		if lista[pid] then
			return aviso(player, real .. " ya está en tu lista.")
		end
		if cuantos(lista) >= B.MAX_PERMITIDOS then
			return aviso(player, ("Tu lista está llena (%d)."):format(B.MAX_PERMITIDOS))
		end
		db.query(("INSERT IGNORE INTO `otmmo_bola_permitidos` (`caster_id`, `permitido_id`, `fecha`) VALUES (%d, %d, %d)"):format(guid, pid, os.time()))
		lista[pid] = real
		hecho(player, real .. " puede mirar tu bola de cristal.")
	else
		local quitado
		for id, n in pairs(lista) do
			if id == pid or n:lower() == nombre:lower() then
				quitado = n
				lista[id] = nil
				db.query(("DELETE FROM `otmmo_bola_permitidos` WHERE `caster_id` = %d AND `permitido_id` = %d"):format(guid, id))
			end
		end
		if not quitado then
			return aviso(player, "Ese nombre no está en tu lista.")
		end
		depurar(player)
		hecho(player, quitado .. " ya no puede mirar tu bola de cristal.")
	end
	enviarPermitidos(player)
end

-- ── La bola ───────────────────────────────────────────────────────────────────────────────────────────────────────
local function casaDe(pos)
	local t = Tile(pos)
	return t and t:getHouse() or nil
end

local function puedeEditar(player, pos)
	local h = casaDe(pos)
	return h ~= nil and h:canEditAccessList(GUEST_LIST, player)
end

local function puedeUsar(player, pos)
	local h = casaDe(pos)
	return h ~= nil and h:isInvited(player)
end

--- Una bola en el suelo de una casa con permiso a B.RADIO casillas o menos (para mirar y refrescar la lista).
local function bolaCerca(player)
	local p = player:getPosition()
	for dx = -B.RADIO, B.RADIO do
		for dy = -B.RADIO, B.RADIO do
			local pos = Position(p.x + dx, p.y + dy, p.z)
			local t = Tile(pos)
			if t and t:getItemById(B.ITEM) and puedeUsar(player, pos) then
				return pos
			end
		end
	end
end

local function lista(player)
	local filas = {}
	local yo = player:getGuid()
	for guid, tx in pairs(B.tx) do
		local p = Player(guid)
		if not p or not transmitiendo(p) then
			B.tx[guid] = nil
		elseif guid ~= yo and puedeVer(guid, player) then
			local base = p:getVocation():getBaseId()
			filas[#filas + 1] = { p:getName(), ("%s^%d^%s^%s^%d^%d^%s"):format(limpio(p:getName()), p:getLevel(), limpio(CLASE[base] or ""),
				limpio(dondeCon(tx)), p:getLivestreamViewersCount(), B.MAX_ESPECTADORES, tx.modo) }
		end
	end
	table.sort(filas, function(a, b) return a[1]:lower() < b[1]:lower() end)
	local partes = {}
	for i, f in ipairs(filas) do
		partes[i] = f[2]
	end
	player:sendExtendedOpcode(B.OPCODE, "L|" .. table.concat(partes, "~"))
end

local function mirar(player, nombre)
	if not bolaCerca(player) then
		return aviso(player, "Necesitas estar junto a una bola de cristal de una casa en la que tengas permiso.")
	end
	local t = Player(nombre or "")
	if not t or not transmitiendo(t) or not B.tx[t:getGuid()] then
		return aviso(player, "Esa transmisión ya no está.")
	end
	if t:getGuid() == player:getGuid() then
		return aviso(player, "No puedes mirarte a ti mismo.")
	end
	if not puedeVer(t:getGuid(), player) then
		return aviso(player, t:getName() .. " no te ha dado permiso para mirarle.")
	end
	if enCombate(player) then
		return aviso(player, "No puedes usar la bola de cristal en combate.")
	end
	if B.MAX_ESPECTADORES > 0 and t:getLivestreamViewersCount() >= B.MAX_ESPECTADORES then
		return aviso(player, "Esa transmisión está llena. Prueba más tarde.")
	end
	local ticket = t:createLivestreamTicket(player:getName(), player:getAccountId())
	if not ticket or ticket == "" then
		return aviso(player, "La bola de cristal no responde. Prueba otra vez.")
	end
	B.volviendo[player:getGuid()] = os.time()
	log("{} mira a {}", player:getName(), t:getName())
	player:sendExtendedOpcode(B.OPCODE, ("V|%s^%s^%d"):format(limpio(t:getName()), ticket, B.RETRASO))
end

local usar = Action()
function usar.onUse(player, item, fromPosition)
	local pos = item:getPosition()
	if pos.x == CONTAINER_POSITION or item:getTopParent() == player then
		hecho(player, "Coloca la bola de cristal en el suelo de tu casa y úsala para mirar a quien transmite.")
		return true
	end
	if not casaDe(pos) then
		hecho(player, "La bola de cristal solo funciona dentro de una casa.")
		return true
	end
	if not puedeUsar(player, pos) then
		aviso(player, "Solo el dueño de la casa y sus invitados pueden usar esta bola de cristal.")
		return true
	end
	if item:getName() ~= cp("bola de cristal") and puedeEditar(player, pos) then
		B.marcar(item) -- llegó por correo (sin atributos) o es una de Tibia
	end
	lista(player)
	return true
end
usar:id(B.ITEM)
usar:register()

-- Solo en el suelo de una casa (dueño o subinquilino) y solo ellos la mueven.
local cbMover = EventCallback("BolaCristalMover")
function cbMover.playerOnMoveItem(player, item, count, fromPos, toPos, fromCylinder, toCylinder)
	if not B.esBola(item) then
		return true
	end
	if fromPos.x ~= CONTAINER_POSITION and casaDe(fromPos) and not puedeEditar(player, fromPos) then
		player:sendCancelMessage(cp("Solo el dueño de la casa o sus subinquilinos pueden mover la bola de cristal."))
		return false
	end
	if toPos.x ~= CONTAINER_POSITION and not puedeEditar(player, toPos) then
		player:sendCancelMessage(cp("La bola de cristal solo se coloca dentro de tu casa (dueño o subinquilino)."))
		return false
	end
	return true
end
cbMover:register()

-- ── Ronda: «te están mirando», historial de posiciones y limpieza ─────────────────────────────────────────────────
local ronda = GlobalEvent("BolaCristalRonda")
function ronda.onThink(interval)
	local ahora = os.time()
	for guid, tx in pairs(B.tx) do
		local p = Player(guid)
		if not p or not transmitiendo(p) then
			B.tx[guid] = nil
		else
			local pos = p:getPosition()
			tx.hist[#tx.hist + 1] = { ahora, pos.x, pos.y, pos.z, enCombate(p) }
			while #tx.hist > 2 and tx.hist[2][1] <= ahora - B.RETRASO - 2 do
				table.remove(tx.hist, 1)
			end
			local n = p:getLivestreamViewersCount()
			if n ~= tx.n then
				estado(p)
			end
		end
	end
	return true
end
ronda:interval(1000)
ronda:register()

-- ── Comando y opcode ──────────────────────────────────────────────────────────────────────────────────────────────
local function quien(player)
	local on, st = transmitiendo(player)
	local nombres = {}
	for _, n in pairs(permitidosDe(player:getGuid())) do
		nombres[#nombres + 1] = n
	end
	if not on then
		return hecho(player, ("No transmites. Tu lista: %s."):format(#nombres > 0 and table.concat(nombres, ", ") or "vacía"))
	end
	hecho(player, ("Te miran (%d): %s · Modo: %s · Tu lista: %s"):format(#st.names, #st.names > 0 and table.concat(st.names, ", ") or "nadie",
		modoDe(player) == "publica" and "pública" or "solo tu lista", #nombres > 0 and table.concat(nombres, ", ") or "vacía"))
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
	elseif que == "quien" or que == "quién" or que == "lista" then
		quien(player)
	elseif que == "ver" then
		mirar(player, resto)
	else
		hecho(player, "!bola transmitir [publica|privada] · parar · permitir Nombre · quitar Nombre · quien · ver Nombre (junto a una bola)")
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
	resto = (resto or ""):sub(1, 40)
	if c == "H" then
		player:sendExtendedOpcode(B.OPCODE, ("I|%d^%d^%d"):format(B.RETRASO, B.MAX_ESPECTADORES, B.MAX_PERMITIDOS))
		if transmitiendo(player) then
			estado(player)
		end
	elseif c == "T" then
		transmitir(player, resto)
	elseif c == "P" then
		parar(player)
	elseif c == "W" then
		mirar(player, resto)
	elseif c == "R" then
		if bolaCerca(player) then
			lista(player)
		end
	elseif c == "Z" then
		estado(player)
		enviarPermitidos(player)
	elseif c == "A" then
		permitir(player, resto, true)
	elseif c == "Q" then
		permitir(player, resto, false)
	end
end
op:register()

local entrar = CreatureEvent("BolaCristalLogin")
function entrar.onLogin(player)
	player:registerEvent("BolaCristalOpcode")
	player:registerEvent("BolaCristalLogout")
	player:sendExtendedOpcode(B.OPCODE, ("I|%d^%d^%d"):format(B.RETRASO, B.MAX_ESPECTADORES, B.MAX_PERMITIDOS))
	return true
end
entrar:register()

local salir = CreatureEvent("BolaCristalLogout")
function salir.onLogout(player)
	B.tx[player:getGuid()] = nil -- Canary corta la transmisión al soltar la conexión (ProtocolGame::release)
	B.silencio[player:getId()] = nil
	return true
end
salir:register()

log("encendida: {} s de retraso, solo invitaciones, espectadores mudos, {} por transmisión y {} por cuenta", B.RETRASO,
	B.MAX_ESPECTADORES, B.MAX_POR_CUENTA)
