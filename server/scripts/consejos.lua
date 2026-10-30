-- Consejos del tutorial (vault OT-MMO/diseno/tutorial.md). Ventanitas que salen la PRIMERA vez que pasa algo (atacar,
-- lootear, misiones, viaje...). El texto y el arte viven en el cliente (modules/game_consejos); el servidor solo guarda
-- que consejos vio cada personaje y la preferencia de apagarlos, y avisa de lo que solo el sabe.
--   - Vistos: kv del PERSONAJE (scope "otmmo-consejos", clave "vistos": ids separados por comas). Asi no se repiten al
--     cambiar de equipo o de navegador.
--   - Apagados: kv global por CUENTA ("otmmo-consejos-cuentas", clave "c<id>"). Quien los apaga ya conoce el juego: no
--     tiene sentido que se los vuelva a encontrar con cada personaje nuevo. "Volver a ver" solo borra los del personaje.
--   - El servidor no manda nada hasta que el cliente se presenta ("H"): un cliente sin el modulo no recibe nada.
-- Opcode 171 (cliente modules/game_consejos):
--   cliente  -> "H" hola, pide el estado - "V|id" visto - "A|1" / "A|0" encender o apagar - "R" volver a verlos
--   servidor -> "E|1^id,id,..." estado (1 encendidos, 0 apagados) - "T|id" sale el consejo id (evento del servidor)
-- Eventos del servidor: primer monstruo muerto (botin), destino de la Liga descubierto (viaje), cerca de un portal de
-- dungeon (dungeon), en Las Tierras Grises (recoleccion), abatido (abatido), primera montura (montura), carta nueva
-- (correo, lo pide correo/correo.lua), invitacion de gremio (gremio, gremios/gremios.lua) y puesto de mercader libre
-- (tienda, tiendas/tiendas.lua). El resto los detecta el
-- cliente (nivel, monstruo cerca, NPC con mision, ventanas abiertas...).
-- Este archivo es ASCII a proposito: no hay textos para el jugador.

Consejos = Consejos or {}
local C = Consejos

C.OPCODE = 171
C.MAX_VISTOS = 80
C.RADIO_PORTAL = 7

local saludados = {} -- [id de criatura] = { cuantos = destinos conocidos al entrar, enviados = { [id] = true } }

local function kvPj(player)
	return player:kv():scoped("otmmo-consejos")
end

local function kvCuentas()
	return kv and kv.scoped and kv.scoped("otmmo-consejos-cuentas")
end

local function vistos(player)
	local t, n = {}, 0
	for id in tostring(kvPj(player):get("vistos") or ""):gmatch("[%w_]+") do
		if not t[id] then
			t[id] = true
			n = n + 1
		end
	end
	return t, n
end

local function guardarVistos(player, t)
	local l = {}
	for id in pairs(t) do l[#l + 1] = id end
	table.sort(l)
	kvPj(player):set("vistos", table.concat(l, ","))
end

function C.encendidos(player)
	local k = kvCuentas()
	return not (k and tonumber(k:get("c" .. player:getAccountId())) == 1)
end

local function enviar(player, texto)
	player:sendExtendedOpcode(C.OPCODE, texto)
end

function C.enviarEstado(player)
	local t = vistos(player)
	local l = {}
	for id in pairs(t) do l[#l + 1] = id end
	enviar(player, "E|" .. (C.encendidos(player) and "1" or "0") .. "^" .. table.concat(l, ","))
end

-- Pide al cliente que ensene el consejo id, si este personaje aun no lo vio. Seguro de llamar desde cualquier sitio.
function C.aviso(player, id)
	if not player or not player:isPlayer() then return end
	local s = saludados[player:getId()]
	if not s or s.enviados[id] or not C.encendidos(player) then return end
	if vistos(player)[id] then return end
	s.enviados[id] = true
	enviar(player, "T|" .. id)
end

local function seguro(f, ...)
	local ok, err = pcall(f, ...)
	if not ok then logger.warn("[Consejos] " .. tostring(err)) end
end

-- Enganches a otros sistemas sin tocar sus archivos: se envuelve la funcion publica y siempre se llama a la original.
local enganchado = {}
local function enganchar()
	if Abatido and Abatido.abatir and not enganchado.abatido then
		enganchado.abatido = true
		local orig = Abatido.abatir
		Abatido.abatir = function(p, ...)
			local a, b, c = orig(p, ...)
			seguro(C.aviso, p, "abatido")
			return a, b, c
		end
	end
	if Logros and Logros.evento and not enganchado.logros then
		enganchado.logros = true
		local orig = Logros.evento
		Logros.evento = function(p, tipo, ...)
			local a, b, c = orig(p, tipo, ...)
			if tipo == "montura" then seguro(C.aviso, p, "montura") end
			return a, b, c
		end
	end
end

local function cercaDePortal(pos)
	if not (Viaje and Viaje.PORTALES) then return false end
	for _, q in ipairs(Viaje.PORTALES) do
		if q[4] == pos.z and math.abs(q[2] - pos.x) <= C.RADIO_PORTAL and math.abs(q[3] - pos.y) <= C.RADIO_PORTAL then
			return true
		end
	end
	return false
end

-- Repaso cada 2 s, solo de los jugadores con el modulo: destinos nuevos, portales y Tierras Grises.
local ronda = GlobalEvent("ConsejosRonda")
function ronda.onThink(interval)
	for cid, s in pairs(saludados) do
		local p = Player(cid)
		if not p then
			saludados[cid] = nil
		else
			seguro(function()
				if Viaje and Viaje.cuantos and not s.enviados.viaje then
					local n = Viaje.cuantos(p)
					if s.cuantos and n > s.cuantos then C.aviso(p, "viaje") end
					s.cuantos = n
				end
				local pos = p:getPosition()
				if not s.enviados.dungeon and cercaDePortal(pos) then C.aviso(p, "dungeon") end
				if not s.enviados.recoleccion and Expedicion and Expedicion.enRegion and Expedicion.enRegion(p) then
					C.aviso(p, "recoleccion")
				end
			end)
		end
	end
	return true
end
ronda:interval(2000)
ronda:register()

local matar = EventCallback("ConsejosAlMatar")
function matar.playerOnKill(player, target)
	if player and target and target:isMonster() and not target:getMaster() and saludados[player:getId()] then
		seguro(C.aviso, player, "botin")
	end
	return true
end
matar:register()

local op = CreatureEvent("ConsejosOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= C.OPCODE then return end
	local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
	if tipo == "H" then
		enganchar()
		saludados[player:getId()] = { cuantos = Viaje and Viaje.cuantos and Viaje.cuantos(player), enviados = {} }
		C.enviarEstado(player)
	elseif tipo == "V" then
		local id = resto:match("^[%w_]+$")
		if not id or #id > 24 then return end
		local t, n = vistos(player)
		if not t[id] and n < C.MAX_VISTOS then
			t[id] = true
			guardarVistos(player, t)
		end
		local s = saludados[player:getId()]
		if s then s.enviados[id] = true end
	elseif tipo == "A" then
		local k = kvCuentas()
		if k then k:set("c" .. player:getAccountId(), resto == "0" and 1 or 0) end
		C.enviarEstado(player)
	elseif tipo == "R" then
		kvPj(player):set("vistos", "")
		local s = saludados[player:getId()]
		if s then s.enviados = {} end
		C.enviarEstado(player)
	end
end
op:register()

local entrar = CreatureEvent("ConsejosLogin")
function entrar.onLogin(player)
	player:registerEvent("ConsejosOpcode")
	return true
end
entrar:register()

local salir = CreatureEvent("ConsejosLogout")
function salir.onLogout(player)
	saludados[player:getId()] = nil
	return true
end
salir:register()
