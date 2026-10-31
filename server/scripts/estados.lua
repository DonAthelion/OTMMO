-- Panel de estados (beneficios y perjuicios) estilo WoW: el cliente (client/otclient/modules/game_estados) los pinta
-- arriba a la izquierda con el tiempo que les queda. Tibia solo manda «tienes veneno» (bits de estado), sin duración
-- ni de dónde viene; aquí se mira cada condición del jugador y se manda su tiempo restante.
--
-- Opcode extendido 121, texto:
--   servidor -> cliente  «E|clave^c^ms^total^extra~clave^c^ms^total^extra~...»   («E|» = ninguno)
--     clave: qué estado es (el cliente le pone nombre, ícono y descripción)
--     c:     b = beneficio, p = perjuicio, n = neutro (en combate)
--     ms:    milisegundos que le quedan (-1 = permanente mientras dure la causa)
--     total: lo que duraba al empezar (para el barrido del ícono; -1 si es permanente)
--     extra: número opcional (daño que aún absorbe un escudo, cargas...)
--   cliente -> servidor  «P»: pide la lista ya (al entrar)
-- Se revisa cada 500 ms y solo se manda si algo cambió (entra, sale, se renueva) o cada 5 s para corregir la deriva
-- de la cuenta atrás que hace el cliente.
-- Canary no carga los scripts en orden: Talentos, AttrSubId_* y los CONDITION_* opcionales solo se leen en funciones.

Estados = {}

local OPCODE = 121
local LATIDO = 5000 -- ms: reenvío aunque no cambie nada, si hay estados con tiempo
local SALTO = 1200 -- ms: si el tiempo restante se aparta más que esto de lo previsto, se renovó

-- { tipo de condición, id (nil = combate y por defecto), subid, clave, categoría }
-- Los tipos de Tibia se buscan con subid 0; los nuestros, con el subid que les pone su script.
local function lista()
	local C, D = CONDITIONID_COMBAT, CONDITIONID_DEFAULT
	local l = {
		-- Tibia
		{ CONDITION_POISON, nil, 0, "veneno", "p" },
		{ CONDITION_FIRE, nil, 0, "fuego", "p" },
		{ CONDITION_FIRE, C, 4910, "fuego", "p" }, -- Bola de Fuego (en PvP)
		{ CONDITION_ENERGY, nil, 0, "energia", "p" },
		{ CONDITION_BLEEDING, nil, 0, "sangrado", "p" },
		{ CONDITION_BLEEDING, C, 4920, "sangrado", "p" }, -- Tajo Sangriento / Hemorragia (en PvP)
		{ CONDITION_DROWN, nil, 0, "ahogo", "p" },
		{ CONDITION_FREEZING, nil, 0, "congelacion", "p" },
		{ CONDITION_DAZZLED, nil, 0, "deslumbrado", "p" },
		{ CONDITION_CURSED, nil, 0, "maldicion", "p" },
		{ CONDITION_PARALYZE, nil, 0, "lentitud", "p" }, -- lentitud, raíces y aturdido de los hechizos
		{ CONDITION_ROOTED, nil, 0, "inmovil", "p" },
		{ CONDITION_FEARED, nil, 0, "miedo", "p" },
		{ CONDITION_DRUNK, nil, 0, "borracho", "p" },
		{ CONDITION_HASTE, nil, 0, "prisa", "b" },
		{ CONDITION_MANASHIELD, nil, 0, "escudo_arcano", "b" }, -- Escudo Arcano (clases/hechicero.lua)
		{ CONDITION_INVISIBLE, nil, 0, "invisible", "b" },
		-- OT-MMO
		{ CONDITION_HASTE, C, 4921, "corteza_ligera", "b" }, -- talento Corteza Ligera (talentos/firmas.lua)
		{ CONDITION_REGENERATION, C, 1, "regeneracion", "b" }, -- Regeneración (clases/druida.lua)
		{ CONDITION_REGENERATION, C, 2, "floracion", "b" }, -- Floración (talentos/firmas.lua)
		{ CONDITION_REGENERATION, D, 46302, "comida_regen", "b" }, -- platos de la Cocina (crafteo/comida.lua)
		{ CONDITION_ATTRIBUTES, D, 46303, "comida_vigor", "b" },
		{ CONDITION_ATTRIBUTES, C, AttrSubId_BloodRageProtector, "muro_escudos", "b" }, -- clases/guardian.lua
	}
	local buenas = {}
	for _, e in ipairs(l) do
		if e[1] and e[3] then -- el tipo existe en esta versión de Canary
			buenas[#buenas + 1] = e
		end
	end
	return buenas
end
local LISTA = nil

local function poner(items, clave, c, ms, extra)
	local ya = items[clave]
	if ya then -- dos condiciones con la misma clave (fuego de Tibia y de Bola de Fuego): la que más dure
		if ms == -1 or (ya.ms ~= -1 and ms > ya.ms) then
			ya.ms = ms
		end
		return
	end
	items[clave] = { c = c, ms = ms, extra = extra }
end

local function leer(p)
	LISTA = LISTA or lista()
	local items = {}
	for _, e in ipairs(LISTA) do
		local ids = e[2] and { e[2] } or { CONDITIONID_COMBAT, CONDITIONID_DEFAULT }
		for _, id in ipairs(ids) do
			local cond = p:getCondition(e[1], id, e[3])
			if cond then
				local t = cond:getTicks()
				if t == -1 or t > 0 then
					poner(items, e[4], e[5], t)
				end
			end
		end
	end

	-- En combate: Canary lo marca 60 s tras cada golpe, pero el juego (piedra de hogar, pociones, regeneración) lo da
	-- por terminado a los 10 s sin pelear (Hogar.enCombate). Se muestra ese tiempo, no el de Canary.
	local pelea = p:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT)
	if p:isPzLocked() and pelea then
		poner(items, "pz_bloqueado", "p", pelea:getTicks())
	elseif pelea then
		local resta = pelea:getTicks() - (configManager.getNumber(configKeys.PZ_LOCKED) - 10000)
		if resta > 0 then
			poner(items, "en_combate", "n", resta)
		end
	end

	local tile = p:getTile()
	if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
		poner(items, "zona_segura", "b", -1)
	end
	if p.isMounted and p:isMounted() then
		poner(items, "montado", "b", -1)
	end

	-- Escudos de talentos (Golpe de Escudo, Corteza Protectora): viven en una tabla Lua, no en una condición.
	local esc = Talentos and Talentos.escudoDe and Talentos.escudoDe(p)
	if esc then
		poner(items, esc.clave, "b", math.max(1, esc.hasta - systemTime()), esc.resto)
		items[esc.clave].total = esc.ms
	end
	-- Cargas Arcanas (rama Arcano del Hechicero)
	local n, hasta = nil, nil
	if Talentos and Talentos.cargasArcanasInfo then
		n, hasta = Talentos.cargasArcanasInfo(p)
	end
	if n and n > 0 then
		poner(items, "cargas_arcanas", "b", math.max(1, (hasta - os.time()) * 1000), n)
		items.cargas_arcanas.total = 15000
	end
	-- Bono de experiencia del Portador de Luz (portador/portador.lua; apagado con MOSTRAR_ESTADO = false)
	local luz, luzTotal = nil, nil
	if Portador and Portador.estado then
		luz, luzTotal = Portador.estado(p)
	end
	if luz then
		poner(items, "luz_portador", "b", luz)
		items.luz_portador.total = luzTotal
	end
	return items
end

local previo = {} -- [playerId] = { t = systemTime(), items = { [clave] = { ms, total, extra } } }

local function mensaje(items)
	local claves = {}
	for clave in pairs(items) do
		claves[#claves + 1] = clave
	end
	table.sort(claves)
	local partes = {}
	for _, clave in ipairs(claves) do
		local it = items[clave]
		partes[#partes + 1] = ("%s^%s^%d^%d^%s"):format(clave, it.c, it.ms, it.total or -1, it.extra and tostring(math.floor(it.extra)) or "")
	end
	return "E|" .. table.concat(partes, "~")
end

-- Compara con lo último enviado; calcula los totales. Devuelve true si hay que mandar.
local function cambio(pid, items, ahora, forzar)
	local ant = previo[pid]
	local pasado = ant and (ahora - ant.t) or 0
	local hay = forzar or not ant
	local conTiempo = false
	for clave, it in pairs(items) do
		local a = ant and ant.items[clave]
		if it.ms == -1 then
			it.total = -1
		else
			conTiempo = true
			local previsto = a and a.ms ~= -1 and (a.ms - pasado) or nil
			if not previsto or it.ms > previsto + SALTO then
				it.total = math.max(it.total or 0, it.ms) -- nuevo o renovado: empieza de nuevo
				hay = true
			else
				it.total = math.max(it.total or 0, a.total or it.ms)
				if math.abs(previsto - it.ms) > SALTO then
					hay = true
				end
			end
		end
		if not a or a.extra ~= it.extra or a.c ~= it.c then
			hay = true
		end
	end
	if ant then
		for clave in pairs(ant.items) do
			if not items[clave] then
				hay = true -- se acabó
			end
		end
	end
	if not hay and conTiempo and pasado >= LATIDO then
		hay = true
	end
	return hay
end

local function enviar(p, forzar)
	local pid = p:getId()
	local items = leer(p)
	local ahora = systemTime()
	if cambio(pid, items, ahora, forzar) then
		previo[pid] = { t = ahora, items = items }
		p:sendExtendedOpcode(OPCODE, mensaje(items))
	end
end
Estados.enviar = enviar

local repaso = GlobalEvent("EstadosRepaso")
function repaso.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		enviar(p, false)
	end
	return true
end
repaso:interval(500)
repaso:register()

local pide = CreatureEvent("EstadosOpcode")
function pide.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "P" then
		enviar(player, true)
	end
end
pide:register()

local entrar = CreatureEvent("EstadosLogin")
function entrar.onLogin(player)
	previo[player:getId()] = nil
	player:registerEvent("EstadosOpcode")
	player:registerEvent("EstadosLogout")
	return true
end
entrar:register()

local salir = CreatureEvent("EstadosLogout")
function salir.onLogout(player)
	previo[player:getId()] = nil
	return true
end
salir:register()
