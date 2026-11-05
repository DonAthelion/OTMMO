-- Recolección en el mundo (Roadmap 0.6, «Recursos en el mundo»): nodos de veta, hierba, tronco y fibra repartidos por las
-- regiones (los pone el mapa con su actionId; primera región: Bosque del Tuerto, tools/map-editor/scripts/bosque_recursos.mts).
-- Un clic, 3 s quieto, y el material va a la mochila; +1 si es el de tu oficio. Cada nodo vuelve a servirle a cada
-- jugador a los 5 min (los demás no lo «agotan»). Mismo aspecto que los nodos de la expedición de las Tierras Grises.
-- Recoleccion.NODOS (los rellenan los planos generados, p. ej. recoleccion/nodos_bosque.lua) servirá al botón
-- «Buscar recursos» del minimapa.
Recoleccion = Recoleccion or {}
local R = Recoleccion
R.NODOS = R.NODOS or {}
R.TIPOS = {
	[46541] = { clave = "veta", material = 5880, nombre = "mineral de hierro", oficio = "herreria", verbo = "Picando la veta", efecto = CONST_ME_BLOCKHIT },
	[46542] = { clave = "hierba", material = 3736, nombre = "hierba estrella", oficio = "alquimia", verbo = "Recogiendo hierbas", efecto = CONST_ME_SMALLPLANTS },
	[46543] = { clave = "tronco", material = 5901, nombre = "madera", oficio = "carpinteria", verbo = "Cortando leña", efecto = CONST_ME_BLOCKHIT },
	[46544] = { clave = "fibra", material = 5909, nombre = "tela", oficio = "sastreria", verbo = "Arrancando fibra", efecto = CONST_ME_SMALLPLANTS },
}
-- Más cantidad cuanto más alta es la región (5-nov): así a un oficio de nivel alto le conviene recolectar donde caza.
-- Región = la de clima.lua (zonas de prioridad 1 de zonas.lua y la Calzada Vieja).
R.EXTRA = { ["Bosque del Tuerto"] = 0, ["Calzada Vieja"] = 1, ["Tierras Altas"] = 1, ["Marismas de Cenagal"] = 2 }
-- Material propio de la región (5-nov, decisión del usuario): además del material de siempre (las recetas no cambian),
-- 1 de lo que da esa tierra. ponytail: objetos de Tibia con el nombre español en el mensaje y en la subasta; recetas
-- que los usen, cuando el crafteo 20-30 los pida.
R.REGIONAL = { ["Marismas de Cenagal"] = { veta = { 940, "pan de turba" }, hierba = { 3740, "flor de ciénaga" }, fibra = { 3737, "junco" } } }
local function region(x, y, z)
	local ok, r = pcall(function() return Clima and Clima.regionEn and Clima.regionEn(Position(x, y, z)) end)
	return ok and r and r.nombre or nil
end
local function extraRegion(x, y, z)
	return R.EXTRA[region(x, y, z) or ""] or 0
end
local ESPERA, CARGA = 300, 3000
local usados = {}   -- [guid] = { [«x,y,z»] = os.time() }
local cargando = {} -- [cid] = true

local function terminar(cid, k, aid, x, y, z)
	cargando[cid] = nil
	local p = Player(cid)
	if not p then return end
	local pos = p:getPosition()
	if math.max(math.abs(pos.x - x), math.abs(pos.y - y)) > 1 or pos.z ~= z then
		p:sendCancelMessage("Te has movido: lo dejas a medias.")
		return
	end
	local t = R.TIPOS[aid]
	local n = math.random(1, 2) + extraRegion(x, y, z) + ((Crafteo and Crafteo.profesion and Crafteo.profesion(p) == t.oficio) and 1 or 0)
	-- clima.lua: hierba y fibra dan +1 con lluvia o nieve
	local ok, bono = pcall(function() return Clima and Clima.bonoRecoleccion and Clima.bonoRecoleccion(p, t.clave) or 0 end)
	bono = ok and bono or 0
	n = n + bono
	p:addItem(t.material, n)
	local propio = (R.REGIONAL[region(x, y, z) or ""] or {})[t.clave]
	if propio then p:addItem(propio[1], 1) end
	local u = usados[p:getGuid()] or {}
	usados[p:getGuid()] = u
	u[k] = os.time()
	Position(x, y, z):sendMagicEffect(t.efecto)
	p:sendTextMessage(MESSAGE_LOOK, ("Consigues %d de %s%s%s."):format(n, t.nombre, propio and (" y 1 de " .. propio[2]) or "", bono > 0 and " (+1 por el clima)" or ""))
end

for aid in pairs(R.TIPOS) do
	local a = Action()
	function a.onUse(player, item)
		local pos, t = item:getPosition(), R.TIPOS[item:getActionId()]
		if not t then return false end
		local k = ("%d,%d,%d"):format(pos.x, pos.y, pos.z)
		local u = usados[player:getGuid()]
		if u and u[k] and os.time() - u[k] < ESPERA then
			player:sendCancelMessage("Aqui ya no queda nada para ti. Vuelve en unos minutos o busca otro.")
			return true
		end
		if cargando[player:getId()] then return true end
		local yo = player:getPosition()
		if math.max(math.abs(yo.x - pos.x), math.abs(yo.y - pos.y)) > 1 or yo.z ~= pos.z then
			player:sendCancelMessage("Acercate mas.")
			return true
		end
		cargando[player:getId()] = true
		player:sendTextMessage(MESSAGE_LOOK, t.verbo .. "...")
		pos:sendMagicEffect(t.efecto)
		addEvent(terminar, CARGA, player:getId(), k, item:getActionId(), pos.x, pos.y, pos.z)
		return true
	end
	a:aid(aid)
	a:register()
end

-- «Buscar recursos» (botón del minimapa, client/otclient/modules/game_recursos): el cliente manda «B» por el opcode 148 y
-- recibe los nodos a ≤ 60 casillas del material de su oficio (todos si no tiene): «N|clave,x,y,z;clave,x,y,z...».
local OPCODE, RADIO = 148, 60
local CLAVE_DE_OFICIO = { herreria = "veta", alquimia = "hierba", carpinteria = "tronco", sastreria = "fibra" }
local op = CreatureEvent("RecoleccionBuscar")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE or buffer ~= "B" then return end
	local yo = player:getPosition()
	local oficio = Crafteo and Crafteo.profesion and Crafteo.profesion(player)
	local solo = oficio and CLAVE_DE_OFICIO[oficio]
	local partes = {}
	for _, n in ipairs(R.NODOS) do
		if (not solo or n.clave == solo) and math.abs(n.pos.z - yo.z) <= 1 and math.max(math.abs(n.pos.x - yo.x), math.abs(n.pos.y - yo.y)) <= RADIO then
			partes[#partes + 1] = ("%s,%d,%d,%d"):format(n.clave, n.pos.x, n.pos.y, n.pos.z)
			if #partes >= 80 then break end
		end
	end
	player:sendExtendedOpcode(OPCODE, "N|" .. table.concat(partes, ";"))
end
op:register()

local alEntrar = CreatureEvent("RecoleccionBuscarRegistro")
function alEntrar.onLogin(player)
	player:registerEvent("RecoleccionBuscar")
	return true
end
alEntrar:register()
