-- Tablón de contratos del Campamento (como el de Monster Hunter): se elige UN contrato, la dificultad de la
-- expedición queda fijada por su rango (★ Normal, ★★ Peligrosa, ★★★ Mortal), se cumple el objetivo en
-- Las Tierras Grises y se vuelve al tablón a cobrar. Tres desmayos en la región = contrato fallido.
--
-- El servidor manda; el cliente (modules/game_tablon) solo muestra. Opcode extendido 102:
--   servidor -> cliente  "L|activo|progreso|estado|desmayos|c1~c2~..."  lista (al usar el tablón)
--                        "P|id|progreso|cantidad|estado|desmayos|texto|nombre|rango"  seguimiento (id 0 = ninguno)
--                        cada contrato: id^nombre^rango^objetivo^cantidad^recompensa^descripcion^imagen^objetos^exp
--                        imagen: «c:lookType[:cabeza:cuerpo:piernas:pies]» o «i:itemId»; objetos: «id:cant,id:cant» (el oro incluido)
--   cliente -> servidor  "A|id" aceptar · "X" abandonar · "E" entregar
-- estado: 1 en curso, 2 cumplido (falta entregar).

Tablon = {}

local OPCODE = 102
local ITEM = 23548 -- «arena leaderboard»: tablero de pie
local POS = Position(1047, 997, 7) -- en el Campamento
local ST = { ID = 47010, PROGRESO = 47011, ESTADO = 47012, DESMAYOS = 47013, DIFICULTAD = 47001 }
local MAX_DESMAYOS = 3
local ORO = 3031

-- El cliente pinta cp1252 y este archivo es UTF-8: los textos se convierten antes de enviarlos.
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["Ñ"] = "\209",
	["¡"] = "\161", ["¿"] = "\191", ["ü"] = "\252", ["★"] = "*" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

-- tipo: «cazar» (nombre del monstruo), «recolectar» (id del material). Rango = dificultad 1..3.
local CONTRATOS = {
	{ id = 1, nombre = "Huesos en el camino", imagen = "c:33", rango = 1, tipo = "cazar", objetivo = "Esqueleto Ceniciento", texto = "Esqueletos cenicientos", cantidad = 8,
		exp = 300, oro = 50, items = {}, descripcion = "Los esqueletos rondan la salida del campamento. Despeja el borde de las Tierras Grises." },
	{ id = 2, nombre = "Leña para el campamento", imagen = "i:5901", rango = 1, tipo = "recolectar", objetivo = 5901, texto = "Madera", cantidad = 10,
		exp = 250, oro = 40, items = {}, descripcion = "Las noches son frías. Trae madera de los troncos caídos." },
	{ id = 3, nombre = "Manada gris", imagen = "c:27", rango = 2, tipo = "cazar", objetivo = "Lobo Gris", texto = "Lobos grises", cantidad = 10,
		exp = 800, oro = 120, items = { { 5901, 3 } }, descripcion = "Una manada caza a los recolectores. Rómpela antes de que crezca." },
	{ id = 4, nombre = "Hierro para la forja", imagen = "i:5880", rango = 2, tipo = "recolectar", objetivo = 5880, texto = "Mineral de hierro", cantidad = 15,
		exp = 700, oro = 100, items = { { 3736, 3 } }, descripcion = "El herrero de Vigilia necesita mineral. Las vetas del este rinden más." },
	{ id = 5, nombre = "Caminos seguros", imagen = "c:129:78:78:78:78", rango = 2, tipo = "cazar", objetivo = "Bandido Gris", texto = "Bandidos grises", cantidad = 8,
		exp = 900, oro = 150, items = {}, descripcion = "Los bandidos asaltan a quien vuelve con la bolsa llena. Que no vuelvan a hacerlo." },
	{ id = 6, nombre = "El Coloso de Ceniza", imagen = "c:67", rango = 3, tipo = "cazar", objetivo = "Coloso de Ceniza", texto = "Coloso de Ceniza", cantidad = 1,
		exp = 2500, oro = 400, items = { { 5880, 10 }, { 3736, 5 } }, descripcion = "Algo enorme camina en el fondo de las Tierras Grises. Ve en grupo." },
}
local POR_ID = {}
for _, c in ipairs(CONTRATOS) do
	POR_ID[c.id] = c
end
local DIFICULTAD = { "Normal", "Peligrosa", "Mortal" }

local function num(player, st)
	return math.max(0, player:getStorageValue(st))
end

local function recompensaTexto(c)
	local partes = { ("%d exp"):format(c.exp), ("%d oro"):format(c.oro) }
	for _, it in ipairs(c.items) do
		local t = ItemType(it[1])
		partes[#partes + 1] = ("%d %s"):format(it[2], t and t:getName() or "?")
	end
	return table.concat(partes, ", ")
end

local function enviar(player, texto)
	player:sendExtendedOpcode(OPCODE, cp(texto))
end

function Tablon.seguimiento(player)
	local c = POR_ID[num(player, ST.ID)]
	if not c then
		return enviar(player, "P|0")
	end
	enviar(player, ("P|%d|%d|%d|%d|%d|%s|%s|%d"):format(c.id, num(player, ST.PROGRESO), c.cantidad, num(player, ST.ESTADO),
		num(player, ST.DESMAYOS), c.texto, c.nombre, c.rango))
end

local function lista(player)
	local filas = {}
	for _, c in ipairs(CONTRATOS) do
		local objetos = { ORO .. ":" .. c.oro }
		for _, it in ipairs(c.items) do
			objetos[#objetos + 1] = it[1] .. ":" .. it[2]
		end
		filas[#filas + 1] = table.concat({ c.id, c.nombre, c.rango, c.texto, c.cantidad, recompensaTexto(c), c.descripcion,
			c.imagen, table.concat(objetos, ","), c.exp }, "^")
	end
	enviar(player, ("L|%d|%d|%d|%d|%s"):format(num(player, ST.ID), num(player, ST.PROGRESO), num(player, ST.ESTADO),
		num(player, ST.DESMAYOS), table.concat(filas, "~")))
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function limpiar(player)
	for _, st in ipairs({ ST.ID, ST.PROGRESO, ST.ESTADO, ST.DESMAYOS }) do
		player:setStorageValue(st, -1)
	end
end

function Tablon.activo(player)
	return POR_ID[num(player, ST.ID)]
end

local function cercaDelTablon(player)
	return player:getPosition():getDistance(POS) <= 3 and player:getPosition().z == POS.z
end

local function aceptar(player, id)
	local c = POR_ID[id]
	if not c or not cercaDelTablon(player) then
		return
	end
	if Tablon.activo(player) then
		return aviso(player, "Ya tienes un contrato. Entrégalo o abandónalo antes de aceptar otro.")
	end
	limpiar(player)
	player:setStorageValue(ST.ID, c.id)
	player:setStorageValue(ST.ESTADO, 1)
	player:setStorageValue(ST.DIFICULTAD, c.rango) -- el rango fija la dificultad de la expedición
	aviso(player, ("Contrato aceptado: %s. Dificultad %s. Objetivo: %d %s."):format(c.nombre, DIFICULTAD[c.rango], c.cantidad, c.texto))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
end

local function abandonar(player)
	local c = Tablon.activo(player)
	if not c then
		return
	end
	limpiar(player)
	aviso(player, "Abandonas el contrato: " .. c.nombre .. ".")
end

local function entregar(player)
	local c = Tablon.activo(player)
	if not c or num(player, ST.ESTADO) ~= 2 or not cercaDelTablon(player) then
		return
	end
	limpiar(player) -- primero se cierra el contrato, después se paga: no se puede cobrar dos veces
	player:addExperience(c.exp, true)
	player:addItem(ORO, c.oro)
	for _, it in ipairs(c.items) do
		if not player:addItem(it[1], it[2], false) then
			player:getInbox():addItem(it[1], it[2], INDEX_WHEREEVER, FLAG_NOLIMIT)
		end
	end
	player:save()
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	aviso(player, ("¡Contrato cumplido! %s. Recompensa: %s."):format(c.nombre, recompensaTexto(c)))
end

-- Progreso (lo llaman los monstruos al morir y la recolección) ----------------------------------------

local function sumar(player, tipo, objetivo, cantidad)
	local c = Tablon.activo(player)
	if not c or c.tipo ~= tipo or c.objetivo ~= objetivo or num(player, ST.ESTADO) ~= 1 then
		return
	end
	local p = math.min(c.cantidad, num(player, ST.PROGRESO) + cantidad)
	player:setStorageValue(ST.PROGRESO, p)
	if p >= c.cantidad then
		player:setStorageValue(ST.ESTADO, 2)
		aviso(player, "Objetivo cumplido: " .. c.nombre .. ". Vuelve al tablón del campamento a cobrar.")
	end
	Tablon.seguimiento(player)
end

function Tablon.recolectado(player, material, cantidad)
	sumar(player, "recolectar", material, cantidad)
end

-- Al morir un monstruo cuenta para quien lo mató y para su grupo cercano (como una cacería compartida).
local muerte = CreatureEvent("TablonMuerte")
function muerte.onDeath(creature, corpse, killer, mostDamageKiller)
	local nombre = creature:getName()
	local vistos = {}
	for _, k in ipairs({ killer, mostDamageKiller }) do
		local p = k and k:isPlayer() and k:getPlayer()
		if p and not vistos[p:getId()] then
			local lista = { p }
			local party = p:getParty()
			for _, m in ipairs(party and party:getMembers() or {}) do
				lista[#lista + 1] = m
			end
			if party then
				lista[#lista + 1] = party:getLeader()
			end
			for _, j in ipairs(lista) do
				if j and not vistos[j:getId()] and j:getPosition():getDistance(creature:getPosition()) <= 15 then
					vistos[j:getId()] = true
					sumar(j, "cazar", nombre, 1)
				end
			end
		end
	end
	return true
end
muerte:register()

-- Desmayos: morir en la región con un contrato en curso; al tercero, fracasa.
local desmayo = CreatureEvent("TablonDesmayo")
function desmayo.onDeath(creature)
	local player = creature:getPlayer()
	if not player or not Tablon.activo(player) or not Expedicion.enRegion(player:getPosition()) then
		return true
	end
	local d = num(player, ST.DESMAYOS) + 1
	if d >= MAX_DESMAYOS then
		local c = Tablon.activo(player)
		limpiar(player)
		aviso(player, ("Contrato fallido: %s. Te desmayaste %d veces."):format(c.nombre, MAX_DESMAYOS))
	else
		player:setStorageValue(ST.DESMAYOS, d)
		aviso(player, ("Te desmayaste (%d de %d). Al tercero, el contrato fracasa."):format(d, MAX_DESMAYOS))
	end
	return true
end
desmayo:register()

-- Eventos ------------------------------------------------------------------------------------------

local usar = Action()
function usar.onUse(player, item)
	lista(player)
	return true
end
usar:aid(46010)
usar:register()

local opcode = CreatureEvent("TablonOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local orden, arg = buffer:match("^(%a)|?(%d*)")
	if orden == "A" then
		aceptar(player, tonumber(arg))
	elseif orden == "X" then
		abandonar(player)
	elseif orden == "E" then
		entregar(player)
	end
	lista(player)
	Tablon.seguimiento(player)
end
opcode:register()

local login = CreatureEvent("TablonLogin")
function login.onLogin(player)
	player:registerEvent("TablonOpcode")
	player:registerEvent("TablonDesmayo")
	addEvent(function(id)
		local p = Player(id)
		if p then
			Tablon.seguimiento(p)
		end
	end, 2000, player:getId())
	return true
end
login:register()

local arranque = GlobalEvent("TablonArranque")
function arranque.onStartup()
	local tile = Tile(POS)
	if tile and not tile:getItemById(ITEM) then
		local t = Game.createItem(ITEM, 1, POS)
		if t then
			t:setActionId(46010)
		end
	end
	return true
end
arranque:register()
