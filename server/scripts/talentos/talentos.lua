-- Talentos (decisiones del usuario, 22-oct; vault OT-MMO/talentos/talentos.md):
--   * A nivel 10 eliges UNA rama de tu clase (rol + su habilidad propia) y repartes puntos en su árbol.
--   * 1 punto a nivel 10 y 1 más cada 2 niveles (46 a nivel 100). La fila f se abre con 5*(f-1) puntos en el árbol;
--     un requisito debe estar al máximo.
--   * Reiniciar (y cambiar de rama) cuesta oro con el maestro de clase: sube con cada reinicio, baja con el tiempo.
-- Datos: datos.lua (generado). Efectos: efectos.lua y firmas.lua. Ventana: client/otclient/modules/game_talentos.
-- Opcode extendido 109: el cliente manda «P» (pedir), «S|rama» (elegir), «A|id:n,id:n» (aplicar el plan);
-- el servidor responde «D|<json>» (datos y estado) o «M|texto» (aviso). Guardado: tabla otmmo_talentos.

Talentos = Talentos or {}

local OPCODE = 109
Talentos.NIVEL_ESPEC = 10
local CLASE = { [1] = "hechicero", [2] = "druida", [3] = "cazador", [4] = "guardian", [11] = "brujo", [12] = "bardo", [13] = "gunslinger" }
local NOMBRE_CLASE = { hechicero = "Hechicero", druida = "Druida", cazador = "Cazador", guardian = "Guardi\225n", brujo = "Brujo", bardo = "Bardo", gunslinger = "Gunslinger" }
-- ponytail: precio fijo por escalones; si la economía lo pide, moverlo al panel.
local REINICIO = { base = 50, paso = 50, tope = 500, baja = 7 * 24 * 3600 } -- 50, 100, 150... 500; un escalón menos por semana

local estado = {} -- [guid] = { espec = id|nil, rangos = { [id] = n }, reinicios = n, fecha = os.time() }

function Talentos.clase(player)
	return CLASE[player:getVocation():getBaseId()]
end

local function puntosNivel(nivel)
	return nivel >= Talentos.NIVEL_ESPEC and math.floor((nivel - Talentos.NIVEL_ESPEC) / 2) + 1 or 0
end

function Talentos.puntos(player)
	return puntosNivel(player:getLevel())
end

local function ramas(player)
	return Talentos.RAMAS[Talentos.clase(player) or ""] or {}
end

local function rama(player, id)
	for _, r in ipairs(ramas(player)) do
		if r.id == id then
			return r
		end
	end
end

local function est(player)
	return estado[player:getGuid()]
end

function Talentos.espec(player)
	local e = est(player)
	return e and e.espec
end

-- Rango del talento id (0 si no lo tiene). Es lo que consultan los efectos.
function Talentos.rango(player, id)
	local e = player and player:isPlayer() and est(player)
	return e and e.rangos[id] or 0
end

-- (1 + rango * paso): multiplicador típico de «{3/6/9} % más».
function Talentos.mult(player, id, paso)
	return 1 + Talentos.rango(player, id) * paso
end

-- Devuelve maná tras lanzar (el motor cobra el coste fijo al terminar onCastSpell, por eso va en el siguiente ciclo).
function Talentos.devolverMana(player, cantidad)
	cantidad = math.floor(cantidad + 0.5)
	if cantidad > 0 then
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				p:addMana(cantidad)
			end
		end, 0, player:getId())
	end
end

-- Deja la espera del hechizo spellId en «total» ms (el motor la pone al terminar onCastSpell).
function Talentos.acortarEspera(player, spellId, total)
	addEvent(function(pid)
		local p = Player(pid)
		if not p then
			return
		end
		p:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, spellId)
		if total > 0 then
			local c = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, spellId)
			c:setParameter(CONDITION_PARAM_TICKS, total)
			p:addCondition(c)
		end
	end, 0, player:getId())
end

local function gastados(e)
	local n = 0
	for _, v in pairs(e.rangos) do
		n = n + v
	end
	return n
end

-- Precio del próximo reinicio: los reinicios «cuentan» menos cuanto más tiempo pasó desde el último.
function Talentos.precioReinicio(player)
	local e = est(player)
	local n = e and e.reinicios or 0
	if e and e.fecha > 0 then
		n = math.max(0, n - math.floor((os.time() - e.fecha) / REINICIO.baja))
	end
	return math.min(REINICIO.tope, REINICIO.base + n * REINICIO.paso), n
end

-- Guardado --------------------------------------------------------------------------------------------------------
local function texto(rangos)
	local t = {}
	for id, n in pairs(rangos) do
		if n > 0 then
			table.insert(t, id .. ":" .. n)
		end
	end
	table.sort(t)
	return table.concat(t, ",")
end

local function guardar(player)
	local e = est(player)
	db.query(("INSERT INTO `otmmo_talentos` (`player_id`, `espec`, `rangos`, `reinicios`, `fecha`) VALUES (%d, %s, %s, %d, %d) "
		.. "ON DUPLICATE KEY UPDATE `espec` = VALUES(`espec`), `rangos` = VALUES(`rangos`), `reinicios` = VALUES(`reinicios`), `fecha` = VALUES(`fecha`)")
		:format(player:getGuid(), db.escapeString(e.espec or ""), db.escapeString(texto(e.rangos)), e.reinicios, e.fecha))
end

local function cargar(player)
	local e = { espec = nil, rangos = {}, reinicios = 0, fecha = 0 }
	local q = db.storeQuery(("SELECT `espec`, `rangos`, `reinicios`, `fecha` FROM `otmmo_talentos` WHERE `player_id` = %d"):format(player:getGuid()))
	if q then
		local espec = Result.getString(q, "espec")
		e.espec = espec ~= "" and espec or nil
		for id, n in Result.getString(q, "rangos"):gmatch("([%w_]+):(%d+)") do
			e.rangos[id] = tonumber(n)
		end
		e.reinicios, e.fecha = Result.getNumber(q, "reinicios"), Result.getNumber(q, "fecha")
		Result.free(q)
	end
	-- la rama tiene que seguir existiendo en datos.lua (si se renombra, el personaje vuelve a elegir sin coste)
	if e.espec and not rama(player, e.espec) then
		e.espec, e.rangos = nil, {}
	end
	estado[player:getGuid()] = e
end

-- Cliente ------------------------------------------------------------------------------------------------------------
local function enviar(player, msg)
	player:sendExtendedOpcode(OPCODE, msg)
end

local function aviso(player, txt)
	enviar(player, "M|" .. txt)
end

function Talentos.enviarDatos(player, abrir)
	local clase = Talentos.clase(player)
	local e = est(player)
	if not clase or not e then
		return
	end
	local r = {}
	for id, n in pairs(e.rangos) do
		table.insert(r, ('"%s":%d'):format(id, n))
	end
	local precio = Talentos.precioReinicio(player)
	enviar(player, ('D|{"claseNombre":"%s","nivel":%d,"puntos":%d,"nivelEspec":%d,"espec":%s,"rangos":{%s},'
		.. '"reinicio":{"precio":%d,"donde":"el maestro de clase del templo"},"abrir":%s,"ramas":%s}')
		:format(NOMBRE_CLASE[clase], player:getLevel(), Talentos.puntos(player), Talentos.NIVEL_ESPEC,
			e.espec and ('"' .. e.espec .. '"') or "null", table.concat(r, ","), precio, abrir and "true" or "false",
			Talentos.JSON[clase]))
end

-- Efectos pasivos y habilidades: efectos.lua y firmas.lua definen Talentos.aplicar y Talentos.alCambiar.
local function refrescar(player)
	if Talentos.aplicar then
		Talentos.aplicar(player)
	end
	if Talentos.sincronizarActivas then -- activas del árbol con hechizo (ramas_nuevas.lua): se aprenden con el punto
		Talentos.sincronizarActivas(player)
	end
	if Bardo and Bardo.es(player) then -- libro de canciones (firma y activas cambian con la rama: clases/bardo.lua)
		Bardo.libro(player)
	end
end

local function elegir(player, id)
	local e, r = est(player), rama(player, id)
	if not r then
		return aviso(player, "Esa rama no es de tu clase.")
	end
	if e.espec then
		return aviso(player, "Ya tienes rama. Para cambiarla, reinicia con el maestro de clase del templo.")
	end
	if player:getLevel() < Talentos.NIVEL_ESPEC then
		return aviso(player, ("Eliges tu camino a nivel %d."):format(Talentos.NIVEL_ESPEC))
	end
	e.espec, e.rangos = r.id, {}
	player:learnSpell(r.firma.nombre)
	guardar(player)
	if Logros then Logros.evento(player, "rama") end
	refrescar(player)
	player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Eliges el camino de %s. Aprendes %s; ya est\225 en tu lista de hechizos.")
		:format(r.nombre, r.firma.nombre))
	Talentos.enviarDatos(player, true)
end

-- plan = "id:n,id:n" (rangos a SUMAR). Se valida todo contra el estado del servidor antes de tocar nada.
local function aplicarPlan(player, plan)
	local e = est(player)
	local r = e.espec and rama(player, e.espec)
	if not r then
		return aviso(player, "Primero elige tu rama.")
	end
	local nuevo, porId = {}, {}
	for id, n in pairs(e.rangos) do
		nuevo[id] = n
	end
	for _, t in ipairs(r.talentos) do
		porId[t.id] = t
	end
	local suma = 0
	for id, n in plan:gmatch("([%w_]+):(%d+)") do
		n = tonumber(n)
		if not porId[id] or n < 1 or n > 5 then
			return aviso(player, "Plan de talentos no v\225lido.")
		end
		nuevo[id] = (nuevo[id] or 0) + n
		suma = suma + n
	end
	if suma == 0 then
		return
	end
	if gastados(e) + suma > Talentos.puntos(player) then
		return aviso(player, "No tienes tantos puntos libres.")
	end
	-- reglas del árbol: por fila (puntos en filas anteriores) y requisitos al máximo
	for id, n in pairs(nuevo) do
		local t = porId[id]
		if n > t.rangos then
			return aviso(player, t.nombre .. " no tiene tantos rangos.")
		end
		local antes = 0
		for oid, on in pairs(nuevo) do
			if porId[oid].fila < t.fila then
				antes = antes + on
			end
		end
		if n > 0 and antes < 5 * (t.fila - 1) then
			return aviso(player, ("%s necesita %d puntos en filas anteriores."):format(t.nombre, 5 * (t.fila - 1)))
		end
		if n > 0 and t.requiere and (nuevo[t.requiere] or 0) < porId[t.requiere].rangos then
			return aviso(player, ("%s necesita %s al m\225ximo."):format(t.nombre, porId[t.requiere].nombre))
		end
	end
	e.rangos = nuevo
	guardar(player)
	if Logros and gastados(e) >= Talentos.puntos(player) then Logros.evento(player, "talentos") end
	refrescar(player)
	if Talentos.alCambiar then
		Talentos.alCambiar(player)
	end
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	Talentos.enviarDatos(player)
end

-- SOLO el arnés aislado (tools/map-editor/probar-juego.sh pone PRUEBA_JUEGO): fija rama y rangos sin las reglas del
-- árbol ni el tope de puntos, para medir cada talento. En el servidor real PRUEBA_JUEGO no existe y no hace nada.
function Talentos.fijarPrueba(player, espec, rangos)
	if not PRUEBA_JUEGO then
		return false
	end
	local e = est(player)
	if not e or not rama(player, espec) then
		return false
	end
	if e.espec and e.espec ~= espec then
		local r = rama(player, e.espec)
		if r then player:forgetSpell(r.firma.nombre) end
	end
	e.espec, e.rangos = espec, rangos
	player:learnSpell(rama(player, espec).firma.nombre)
	refrescar(player)
	if Talentos.alCambiar then
		Talentos.alCambiar(player)
	end
	return true
end

-- Maestro de clase (npcs/vigilia.lua): borra rama y puntos; el jugador vuelve a elegir.
function Talentos.reiniciar(player)
	local e = est(player)
	if not e or not e.espec then
		return false, "No tienes rama que olvidar."
	end
	local precio, n = Talentos.precioReinicio(player)
	if not player:removeMoneyBank(precio) then
		return false, ("Cuesta %d de oro (encima o en el banco)."):format(precio)
	end
	local r = rama(player, e.espec)
	if r then
		player:forgetSpell(r.firma.nombre)
	end
	e.espec, e.rangos, e.reinicios, e.fecha = nil, {}, n + 1, os.time()
	guardar(player)
	refrescar(player)
	Talentos.enviarDatos(player, true)
	return true, precio
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local opcode = CreatureEvent("TalentosOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE or not est(player) then
		return
	end
	local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
	if tipo == "P" then
		Talentos.enviarDatos(player)
	elseif tipo == "S" then
		elegir(player, resto)
	elseif tipo == "A" then
		aplicarPlan(player, resto)
	end
end
opcode:register()

local avance = CreatureEvent("TalentosAvance")
function avance.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL or newLevel <= oldLevel or not est(player) then
		return true
	end
	if not Talentos.espec(player) and newLevel >= Talentos.NIVEL_ESPEC and oldLevel < Talentos.NIVEL_ESPEC then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Tu clase se divide: elige tu camino en la ventana de talentos (N).")
		Talentos.enviarDatos(player, true)
	elseif Talentos.espec(player) and puntosNivel(newLevel) > puntosNivel(oldLevel) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Tienes un punto de talento nuevo (N).")
	end
	return true
end
avance:register()

local entrar = CreatureEvent("TalentosLogin")
function entrar.onLogin(player)
	cargar(player)
	-- La firma de la rama se aprende al elegirla (elegir) y se guarda en player_spells por NOMBRE. Si ese guardado
	-- se perdió (23-10: «Floración»/«Erupción del Pozo» llevan un byte cp1252 que la columna UTF-8 rechazaba y se
	-- revertía todo el guardado), el personaje quedaba con rama pero sin la habilidad: needLearn la bloquea y no sale
	-- en su lista de hechizos ni en la barra. Se repone al entrar; learnSpell no duplica.
	local e = est(player)
	local r = e and e.espec and rama(player, e.espec)
	if r and not player:hasLearnedSpell(r.firma.nombre) then
		player:learnSpell(r.firma.nombre)
	end
	player:registerEvent("TalentosOpcode")
	player:registerEvent("TalentosAvance")
	refrescar(player)
	return true
end
entrar:register()

local salir = CreatureEvent("TalentosLogout")
function salir.onLogout(player)
	estado[player:getGuid()] = nil
	return true
end
salir:register()

local arranque = GlobalEvent("TalentosArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_talentos` (
		`player_id` INT NOT NULL PRIMARY KEY,
		`espec` VARCHAR(16) NOT NULL DEFAULT '',
		`rangos` VARCHAR(1024) NOT NULL DEFAULT '',
		`reinicios` INT NOT NULL DEFAULT 0,
		`fecha` INT NOT NULL DEFAULT 0)]])
	return true
end
arranque:register()

-- Administración (Admin Panel del cliente, game_admin; la llama server/scripts/admin.lua, que ya comprobó que el jugador
-- es admin: aquí NO se comprueban permisos). Decisiones 28-oct: rangos SIN reglas (ni puntos, ni filas, ni requisitos),
-- solo en la rama activa; cambiar de rama es gratis y borra los rangos. Todo se guarda como un cambio normal.
local function cerrarAdmin(player)
	guardar(player)
	refrescar(player)
	if Talentos.alCambiar then
		Talentos.alCambiar(player)
	end
	Talentos.enviarDatos(player) -- la ventana normal (N) ve el cambio
end

function Talentos.adminEstado(player)
	local e = est(player)
	if not e then
		return nil
	end
	return { espec = e.espec, rangos = e.rangos, puntos = Talentos.puntos(player), asignados = gastados(e) }
end

function Talentos.adminRama(player, id)
	local e, r = est(player), rama(player, id)
	if not e or not r then
		return false
	end
	if e.espec and e.espec ~= id then
		local vieja = rama(player, e.espec)
		if vieja then player:forgetSpell(vieja.firma.nombre) end
	end
	e.espec, e.rangos = id, {}
	player:learnSpell(r.firma.nombre)
	cerrarAdmin(player)
	return true
end

function Talentos.adminRango(player, id, n)
	local e = est(player)
	local r = e and e.espec and rama(player, e.espec)
	if not r then
		return false
	end
	for _, t in ipairs(r.talentos) do
		if t.id == id then
			e.rangos[id] = math.max(0, math.min(t.rangos, n))
			if e.rangos[id] == 0 then e.rangos[id] = nil end
			cerrarAdmin(player)
			return true
		end
	end
	return false
end

function Talentos.adminVaciar(player)
	local e = est(player)
	if not e then
		return false
	end
	e.rangos = {}
	cerrarAdmin(player)
	return true
end

-- Cambio de clase desde el Admin Panel (admin.lua, «C|»): sin rama ni rangos y sin la firma de la rama, sin cobrar ni
-- sumar reinicios. Se llama con la clase VIEJA todavía puesta (para olvidar su firma).
function Talentos.adminOlvidarTodo(player)
	local e = est(player)
	if not e then
		return
	end
	local r = e.espec and rama(player, e.espec)
	if r then player:forgetSpell(r.firma.nombre) end
	e.espec, e.rangos = nil, {}
	guardar(player)
end
