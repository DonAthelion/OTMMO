-- La niebla de las Rocas de la Campana (Costa de las Campanas; vault OT-MMO/mapas/costa-campanas/plano.md §2 y la
-- decisión 3 del usuario): las Rocas tienen estado «niebla». Los Ecos de la Guarnición solo existen dentro de la niebla
-- (aquí se crean en los puntos CostaPlano.niebla, no en el XML de spawns). Cada campana de boya (CostaPlano.campanas,
-- actionid 45323) se toca con una barra de 2 s: durante 2 minutos despeja un radio de 8 casillas, los Ecos de dentro se
-- deshacen y no vuelven allí. «Donde suena la campana, se abre la niebla.» La niebla se ve como nubecillas cada pocos
-- segundos junto a los jugadores que están en las Rocas (sin sprite nuevo). Las misiones cuentan las campanas con
-- Misiones.recogerExterno (claves «campana_boya» y, la del sur, «campana_sur»).
-- Base de las Noches de niebla (plano §11.2): el estado es una tabla con fecha de fin por campana; no sobrevive a un
-- reinicio (dura 2 min). Inerte hasta que exista el mapa de la Costa (la casilla de la primera campana).

Niebla = Niebla or {}
local AID_CAMPANA, BOYA = 45323, 220
local DESPEJE_MS, RADIO, REAPARECE_MS = 2 * 60 * 1000, 8, 60 * 1000
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["¡"] = "\161" }
local function cp(s)
	return (s:gsub("[\194-\195][\128-\191]", function(c) return CP[c] or c end))
end

local despejada = {}   -- [i campana] = systemTime() de fin
local ecos = {}        -- [i punto] = { id, muerto = systemTime() }
local activa = false

local function P(t)
	return Position(t[1], t[2], t[3])
end
local function enRocas(p)
	local a = CostaPlano.rocas
	return p.z == a[5] and p.x >= a[1] and p.x <= a[3] and p.y >= a[2] and p.y <= a[4]
end
-- ¿hay niebla en esta casilla? (en las Rocas y lejos de toda campana que esté sonando)
function Niebla.hay(p)
	if not activa or not enRocas(p) then
		return false
	end
	local t = systemTime()
	for i, c in ipairs(CostaPlano.campanas) do
		if (despejada[i] or 0) > t and math.max(math.abs(p.x - c[1]), math.abs(p.y - c[2])) <= RADIO then
			return false
		end
	end
	return true
end

local function despejar(i)
	despejada[i] = systemTime() + DESPEJE_MS
	local c = P(CostaPlano.campanas[i])
	c:sendMagicEffect(CONST_ME_SOUND_WHITE)
	for _, cr in ipairs(Game.getSpectators(c, false, false, RADIO, RADIO, RADIO, RADIO)) do
		if cr:isMonster() and cr:getName() == "Eco de la Guarnicion" then
			cr:getPosition():sendMagicEffect(CONST_ME_POFF)
			cr:remove()
		elseif cr:isPlayer() then
			cr:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("¡DONG! La campana de boya suena y la niebla se abre a su alrededor."))
		end
	end
end
Niebla.despejar = despejar

local arranque = GlobalEvent("NieblaArranque")
function arranque.onStartup()
	local c = CostaPlano and CostaPlano.campanas and CostaPlano.campanas[1]
	local t = c and Tile(P(c))
	if not (t and t:getGround()) then
		return true -- mapa de la Costa sin publicar
	end
	local n = 0
	for _, cc in ipairs(CostaPlano.campanas) do
		local tile = Tile(P(cc))
		local it = tile and (tile:getItemById(BOYA) or Game.createItem(BOYA, 1, P(cc)))
		if it then
			it:setActionId(AID_CAMPANA)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "campana de boya")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Una boya con una campana. Úsala para tocarla: donde suena, se abre la niebla."))
			n = n + 1
		end
	end
	activa = true
	logger.info("[Niebla] Rocas de la Campana: {} campanas de boya, {} puntos de Ecos", n, #CostaPlano.niebla)
	return true
end
arranque:register()

-- cada 3 s: los Ecos que faltan (solo donde hay niebla) y la niebla junto a los jugadores de las Rocas
local reloj = GlobalEvent("NieblaReloj")
function reloj.onThink(interval)
	if not activa then
		return true
	end
	local t = systemTime()
	for i, pt in ipairs(CostaPlano.niebla) do
		local e = ecos[i] or {}
		ecos[i] = e
		local vivo = e.id and Creature(e.id)
		if not vivo then
			if e.id then e.id, e.muerto = nil, t end
			local p = P(pt)
			if t - (e.muerto or 0) >= REAPARECE_MS and Niebla.hay(p) then
				local m = Game.createMonster("Eco de la Guarnicion", p, false, true)
				if m then
					e.id = m:getId()
					p:sendMagicEffect(CONST_ME_POFF)
				end
			end
		elseif not Niebla.hay(vivo:getPosition()) then
			vivo:getPosition():sendMagicEffect(CONST_ME_POFF)
			vivo:remove()
			e.id, e.muerto = nil, t
		end
	end
	local a = CostaPlano.rocas
	local centro = Position(math.floor((a[1] + a[3]) / 2), math.floor((a[2] + a[4]) / 2), a[5])
	for _, p in ipairs(Game.getSpectators(centro, false, true, 70, 70, 50, 50)) do
		local q = p:getPosition()
		if enRocas(q) then
			for _ = 1, 3 do
				local r = Position(q.x + math.random(-6, 6), q.y + math.random(-5, 5), q.z)
				if Niebla.hay(r) then r:sendMagicEffect(CONST_ME_SMALLCLOUDS) end
			end
		end
	end
	return true
end
reloj:interval(3000)
reloj:register()

local campana = Action()
function campana.onUse(player, item)
	local pos = item:getPosition()
	if player:getPosition():getDistance(pos) > 1 then
		player:sendCancelMessage("Acercate a la campana.")
		return true
	end
	local i
	for k, c in ipairs(CostaPlano.campanas) do
		if c[1] == pos.x and c[2] == pos.y and c[3] == pos.z then i = k end
	end
	if not i then return true end
	Lanzamiento.iniciar(player, nil, 0, "Tocando la campana de boya", 2000, function(p)
		despejar(i)
		if Misiones and Misiones.recogerExterno then
			local lugar = ("%d,%d,%d"):format(pos.x, pos.y, pos.z)
			Misiones.recogerExterno(p, "campana_boya", lugar, 600)
			if i == #CostaPlano.campanas then Misiones.recogerExterno(p, "campana_sur", lugar, 600) end
		end
	end, { danio = true })
	return true
end
campana:aid(AID_CAMPANA)
campana:register()
