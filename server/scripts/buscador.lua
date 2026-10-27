-- Buscador de grupo por rol (como el «Dungeon Finder» de WoW). Cada jugador marca sus roles (Protector, Sanador,
-- Daño, según su clase) y las mazmorras que quiere; el buscador junta 1 Protector + 1 Sanador + 2 Daño por orden de
-- llegada, les pregunta a los cuatro («¡Grupo listo!», 30 s) y, si todos aceptan, forma el grupo del juego (líder: el
-- Protector) y los mete en la mazmorra con su propia función de entrada (Fortaleza.entrar, Cripta.entrar, Gorruk.entrar).
-- Un grupo ya formado se apunta entero (lo apunta el líder) y el buscador completa los huecos.
-- Solo en la isla y fuera de combate (Hogar.enIsla / Hogar.enCombate). El cliente (modules/game_buscador) solo dibuja.
--
-- Opcode extendido 112 (texto con «|», «^», «~» y «,»):
--   servidor → «E|clase^permitidos^sugerido|actividades|cola»
--                 actividades: id^nombre^tipo^nivelMin^nivelMax^motivo~…  (motivo vacío = puede apuntarse)
--                 cola (vacía si no estás): segundos^roles^ids^faltaP^faltaS^faltaD^enGrupo^esLider
--              «L|actividad^segundos^aceptado|miembros»  ¡Grupo listo! miembros: nombre^vocación^nivel^rol^A/E~…
--              «X»  cierra el aviso de grupo listo (se entró, se canceló o venció) · «M|texto» por qué no se pudo
--   cliente  → «P» pedir estado · «B|roles|ids» buscar (roles «PSD», ids «fortaleza,cripta») · «Q» salir de la cola
--              «S» aceptar · «N» rechazar
-- Roles: P = Protector, S = Sanador, D = Daño.

Buscador = {}

local OPCODE = 112
local TICK = 1000
local PLAZO = 30 * 1000
local CUPO = { P = 1, S = 1, D = 2 }
local TAMANO = 4
-- getBaseId de la vocación: 1 Hechicero, 2 Druida, 3 Cazador, 4 Guardián (como Talentos.CLASE)
local PERMITIDOS = { [1] = "D", [2] = "SD", [3] = "D", [4] = "PD", [11] = "D", [12] = "SD", [13] = "D" }
local NOMBRE_CLASE = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }
-- Rol sugerido por rama: el mismo reparto que usan las mecánicas de jefe (Combate.ROL_RAMA en combate/combate.lua).
local LETRA = { tanque = "P", sanador = "S", danio = "D" }
local function porRama(rama)
	local r = Combate and Combate.ROL_RAMA and Combate.ROL_RAMA[rama]
	return r and LETRA[r]
end
-- Rol que el buscador dio a cada uno en el último grupo que formó: [guid] = { rol, party } (vale mientras siga en
-- ese grupo). Combate.rol lo mira primero: el que entró de sanador es el sanador para los jefes.
local rolesDados = {}
local DE_LETRA = { P = "tanque", S = "sanador", D = "danio" }
function Buscador.rolDe(player)
	local d = rolesDados[player:getGuid()]
	local party = player:getParty()
	if d and party and party:getLeader() and party:getLeader():getGuid() == d.lider then
		return DE_LETRA[d.rol]
	end
	rolesDados[player:getGuid()] = nil
end

-- Mazmorras que entran por el buscador. La ficha (nombre, nivel, entrar) la publica cada mazmorra.
local ACTIVIDADES = {
	{ id = "fortaleza", tipo = "Mazmorra", ficha = function() return Fortaleza and Fortaleza.FICHA end },
	{ id = "gorruk", tipo = "Mazmorra", ficha = function() return Gorruk and Gorruk.disponible() and Gorruk.FICHA or nil end }, -- Tierras Altas (gorruk/gorruk.lua)
	{ id = "cripta", tipo = "Mazmorra", ficha = function() return Cripta and Cripta.FICHA end,
		bloqueo = function(p) return Cripta.bloqueado and Cripta.bloqueado(p:getGuid()) and "Ya recibiste su botín hoy" end },
	{ id = "abadia", tipo = "Mazmorra", ficha = function() return Abadia and Abadia.disponible() and Abadia.FICHA or nil end }, -- Marismas de Cenagal (abadia/abadia.lua)
	{ id = "bastion", tipo = "Mazmorra", ficha = function() return Bastion and Bastion.disponible() and Bastion.FICHA or nil end }, -- Costa de las Campanas (bastion/bastion.lua)
	{ id = "fundicion", tipo = "Mazmorra", ficha = function() return Fundicion and Fundicion.disponible() and Fundicion.FICHA or nil end }, -- Cicatriz de Vidrio (fundicion/fundicion.lua)
	{ id = "santuario", tipo = "Mazmorra", ficha = function() return Santuario and Santuario.disponible() and Santuario.FICHA or nil end }, -- Isla de la Raíz Antigua (santuario/santuario.lua)
	{ id = "archivo", tipo = "Mazmorra", ficha = function() return Archivo and Archivo.disponible() and Archivo.FICHA or nil end }, -- Bóvedas de Micelio (archivo/archivo.lua)
	{ id = "bateria", tipo = "Mazmorra", ficha = function() return Bateria and Bateria.disponible() and Bateria.FICHA or nil end }, -- Mesetas del Viento Roto (bateria/bateria.lua)
	{ id = "palacio", tipo = "Mazmorra", ficha = function() return Palacio and Palacio.disponible() and Palacio.FICHA or nil end }, -- Ruinas de Ardamar (palacio/palacio.lua)
	{ id = "camara", tipo = "Mazmorra", ficha = function() return Camara and Camara.disponible() and Camara.FICHA or nil end }, -- Umbral de Brasa (camara/camara.lua)
}
-- Versión heroica de cada mazmorra (heroicas/heroicas.lua): nivel 100, bloqueo de 24 h; misma entrada con Heroica.entrar.
for i = 1, #ACTIVIDADES do
	local a = ACTIVIDADES[i]
	ACTIVIDADES[#ACTIVIDADES + 1] = { id = a.id .. "_heroica", tipo = "Heroica",
		ficha = function() return Heroica and Heroica.ficha(a.id, a.ficha()) or nil end,
		bloqueo = function(p) return Heroica and Heroica.bloqueo(p, a.id) end }
end
local POR_ID = {}
for _, a in ipairs(ACTIVIDADES) do
	POR_ID[a.id] = a
end

local cola = {} -- entradas por orden de llegada: { desde, guids = {…}, nombres = {[guid]}, roles = {[guid] = "PD"}, acts = {[id]}, lider, grupo }
local porGuid = {} -- [guid] = entrada (en la cola o en una propuesta)
local propuestas = {} -- { act, entradas, rol = {[guid] = "P"}, acepta = {[guid] = true}, fin }
local ultimo = {} -- [guid] = último «E» enviado sin los segundos (para no repetir)

local function limpio(s)
	return Cine and Cine.limpio(s) or (tostring(s):gsub("[|^~]", ""))
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, limpio(texto))
end

-- Rechazo: además del aviso en pantalla va a la ventana del buscador (el aviso del centro queda detrás de ella).
local function rechazo(player, texto)
	aviso(player, texto)
	player:sendExtendedOpcode(OPCODE, "M|" .. limpio(texto))
end

local function clase(player)
	return player:getVocation():getBaseId()
end

local function permitidos(player)
	return PERMITIDOS[clase(player)] or "D"
end

local function sugerido(player)
	local rama = Talentos and Talentos.espec and Talentos.espec(player)
	local r = rama and porRama(rama)
	if r and permitidos(player):find(r) then
		return r
	end
	return permitidos(player):sub(1, 1)
end

-- Por qué no puede usarlo ahora mismo (nil = puede).
local function impedimento(player)
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "No puedes usar el buscador en combate."
	end
	if Hogar and Hogar.enIsla and not Hogar.enIsla(player:getPosition()) then
		return "Sal primero de la mazmorra o de la expedición."
	end
end

-- Por qué no puede apuntarse a esa actividad (nil = puede).
local function motivo(player, act)
	local f = act.ficha()
	if not f then
		return "No disponible"
	end
	if DungeonAdmin then
		local abierta, porque = DungeonAdmin.abierta(act.id)
		if not abierta then
			return porque
		end
	end
	if player:getLevel() < f.nivel[1] then
		return ("Hace falta nivel %d"):format(f.nivel[1])
	end
	return act.bloqueo and act.bloqueo(player) or nil
end

-- Reparte roles: m = { { guid, roles = "PD" }, … } (cada «roles» en orden de preferencia). Devuelve {[guid] = rol} y
-- cuántos van de cada rol, o nil si no caben en 1 Protector + 1 Sanador + 2 Daño.
local function asignar(m)
	local usado, rol = { P = 0, S = 0, D = 0 }, {}
	local function paso(i)
		if i > #m then
			return true
		end
		for r in m[i].roles:gmatch(".") do
			if usado[r] < CUPO[r] then
				usado[r], rol[m[i].guid] = usado[r] + 1, r
				if paso(i + 1) then
					return true
				end
				usado[r] = usado[r] - 1
			end
		end
		return false
	end
	if paso(1) then
		return rol, usado
	end
end

local function miembrosDe(e)
	local m = {}
	for _, g in ipairs(e.guids) do
		m[#m + 1] = { guid = g, roles = e.roles[g] }
	end
	return m
end

local function jugadoresDe(e)
	local lista = {}
	for _, g in ipairs(e.guids) do
		local p = Player(e.nombres[g])
		if p then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function sumar(a, b)
	local t = {}
	for _, x in ipairs(a) do
		t[#t + 1] = x
	end
	for _, x in ipairs(b) do
		t[#t + 1] = x
	end
	return t
end

-- Grupo de la cola para una actividad, por orden de llegada; con «primero», empezando por esa entrada.
-- ponytail: voraz por antigüedad (no busca la mejor combinación); con colas largas, probar más órdenes.
local function armar(actId, primero)
	local m, entradas = {}, {}
	if primero then
		m, entradas = miembrosDe(primero), { primero }
	end
	for _, e in ipairs(cola) do
		if #m >= TAMANO then
			break
		end
		if e ~= primero and e.acts[actId] and #m + #e.guids <= TAMANO then
			local prueba = sumar(m, miembrosDe(e))
			if asignar(prueba) then
				m, entradas[#entradas + 1] = prueba, e
			end
		end
	end
	return m, entradas
end

local function quitarDeCola(e)
	for i, x in ipairs(cola) do
		if x == e then
			table.remove(cola, i)
			return
		end
	end
end

local function volverACola(e)
	e.propuesta = nil
	local i = #cola + 1
	for j, x in ipairs(cola) do
		if x.desde > e.desde then
			i = j
			break
		end
	end
	table.insert(cola, i, e)
end

-- Estado para un jugador ----------------------------------------------------------------------------------------------
local function textoCola(e)
	local roles, ids = e.roles[e.lider], {}
	for id in pairs(e.acts) do
		ids[#ids + 1] = id
	end
	table.sort(ids)
	-- lo que le falta al grupo que se le está armando (el más completo de sus actividades)
	local falta
	for _, id in ipairs(ids) do
		local _, usado = asignar(armar(id, e))
		if usado then
			local f = { CUPO.P - usado.P, CUPO.S - usado.S, CUPO.D - usado.D }
			if not falta or f[1] + f[2] + f[3] < falta[1] + falta[2] + falta[3] then
				falta = f
			end
		end
	end
	falta = falta or { CUPO.P, CUPO.S, CUPO.D }
	return roles, table.concat(ids, ","), falta
end

-- «soloSiCambia»: el reloj reenvía a quien espera solo si cambió algo más que el tiempo (el cliente cuenta los segundos).
local function enviarEstado(player, soloSiCambia)
	local guid = player:getGuid()
	local acts = {}
	for _, a in ipairs(ACTIVIDADES) do
		local f = a.ficha()
		if f then
			acts[#acts + 1] = table.concat({ a.id, limpio(f.nombre), limpio(a.tipo), f.nivel[1], f.nivel[2], limpio(motivo(player, a) or "") }, "^")
		end
	end
	local cabeza = table.concat({ limpio(NOMBRE_CLASE[clase(player)] or ""), permitidos(player), sugerido(player) }, "^")
	local e, colaTxt, segundos = porGuid[guid], "", ""
	if e then
		local roles, ids, f = textoCola(e)
		segundos = math.floor((systemTime() - e.desde) / 1000) .. "^"
		colaTxt = table.concat({ roles, ids, f[1], f[2], f[3], e.grupo and 1 or 0, e.lider == guid and 1 or 0 }, "^")
	end
	local base = cabeza .. "|" .. table.concat(acts, "~") .. "|"
	if soloSiCambia and ultimo[guid] == base .. colaTxt then
		return
	end
	ultimo[guid] = base .. colaTxt
	player:sendExtendedOpcode(OPCODE, "E|" .. base .. segundos .. colaTxt)
end

local function enviarATodos(e)
	for _, p in ipairs(jugadoresDe(e)) do
		enviarEstado(p)
	end
end

-- Propuestas («¡Grupo listo!») ----------------------------------------------------------------------------------------
local function jugadoresProp(pr)
	local lista = {}
	for _, e in ipairs(pr.entradas) do
		for _, p in ipairs(jugadoresDe(e)) do
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function enviarPropuesta(pr)
	local miembros = {}
	for _, p in ipairs(jugadoresProp(pr)) do
		local g = p:getGuid()
		miembros[#miembros + 1] = table.concat({ limpio(p:getName()), p:getVocation():getId(), p:getLevel(), pr.rol[g], pr.acepta[g] and "A" or "E" }, "^")
	end
	local segundos = math.max(0, math.ceil((pr.fin - systemTime()) / 1000))
	local nombre = limpio(pr.act.ficha().nombre)
	for _, p in ipairs(jugadoresProp(pr)) do
		p:sendExtendedOpcode(OPCODE, ("L|%s^%d^%d|%s"):format(nombre, segundos, pr.acepta[p:getGuid()] and 1 or 0, table.concat(miembros, "~")))
	end
end

local function quitarPropuesta(pr)
	for i, x in ipairs(propuestas) do
		if x == pr then
			table.remove(propuestas, i)
			return
		end
	end
end

local function sacar(e, texto)
	for _, g in ipairs(e.guids) do
		porGuid[g] = nil
	end
	quitarDeCola(e)
	for _, p in ipairs(jugadoresDe(e)) do
		if texto then
			aviso(p, texto)
		end
		enviarEstado(p)
	end
end

-- Se deshace la propuesta: «fuera» (entradas) salen de la cola; el resto vuelve con su antigüedad.
local function deshacer(pr, fuera, texto, textoFuera)
	quitarPropuesta(pr)
	for _, p in ipairs(jugadoresProp(pr)) do
		p:sendExtendedOpcode(OPCODE, "X")
	end
	for _, e in ipairs(pr.entradas) do
		if fuera[e] then
			e.propuesta = nil
			sacar(e, textoFuera)
		else
			volverACola(e)
			for _, p in ipairs(jugadoresDe(e)) do
				aviso(p, texto)
				enviarEstado(p)
			end
		end
	end
end

local function proponer(act, entradas)
	local m = {}
	for _, e in ipairs(entradas) do
		m = sumar(m, miembrosDe(e))
		quitarDeCola(e)
	end
	local pr = { act = act, entradas = entradas, rol = asignar(m), acepta = {}, fin = systemTime() + PLAZO }
	for _, e in ipairs(entradas) do
		e.propuesta = pr
	end
	propuestas[#propuestas + 1] = pr
	logger.info("[Buscador] grupo para {}: {} jugadores", act.id, #m)
	enviarPropuesta(pr)
end

-- Todos aceptaron: grupo del juego con el Protector de líder y adentro.
local function entrar(pr)
	local jugadores = jugadoresProp(pr)
	for _, p in ipairs(jugadores) do
		if impedimento(p) then
			pr.acepta[p:getGuid()] = nil
			local porque = Hogar.enCombate(p) and "está en combate" or "está fuera de la isla"
			for _, q in ipairs(jugadores) do
				aviso(q, ("%s %s: el grupo espera a que acepte de nuevo."):format(p:getName(), porque))
			end
			return enviarPropuesta(pr)
		end
	end
	local lider = jugadores[1]
	for _, p in ipairs(jugadores) do
		if pr.rol[p:getGuid()] == "P" then
			lider = p
		end
	end
	local party = lider:getParty() or Party(lider)
	for _, p in ipairs(jugadores) do
		local suya = p:getParty()
		if p ~= lider and suya ~= party then
			if suya then
				suya:removeMember(p)
			end
			party:addInvite(p)
			party:addMember(p)
		end
	end
	if party:getLeader() ~= lider then
		party:setLeader(lider)
	end
	quitarPropuesta(pr)
	local grupo = { lider }
	for _, p in ipairs(jugadores) do
		p:sendExtendedOpcode(OPCODE, "X")
		porGuid[p:getGuid()] = nil
		rolesDados[p:getGuid()] = pr.rol[p:getGuid()] and { rol = pr.rol[p:getGuid()], lider = lider:getGuid() } or nil
		if p ~= lider then
			grupo[#grupo + 1] = p
		end
	end
	for _, p in ipairs(jugadores) do
		enviarEstado(p)
	end
	logger.info("[Buscador] {} entra en {} con {} jugadores", lider:getName(), pr.act.id, #grupo)
	pr.act.ficha().entrar(grupo)
	if Logros then
		for _, p in ipairs(grupo) do
			Logros.evento(p, "buscador")
		end
	end
end

-- Acciones del cliente ------------------------------------------------------------------------------------------------
local function buscar(player, roles, ids)
	local guid = player:getGuid()
	if porGuid[guid] then
		return rechazo(player, "Ya estás en la cola.")
	end
	local party = player:getParty()
	if party and party:getLeader() ~= player then
		return rechazo(player, "Solo el líder del grupo puede apuntar al grupo.")
	end
	local grupo = { player }
	if party then
		for _, m in ipairs(party:getMembers()) do
			grupo[#grupo + 1] = m
		end
	end
	if #grupo > TAMANO then
		return rechazo(player, ("El buscador arma grupos de %d; el tuyo tiene %d."):format(TAMANO, #grupo))
	end
	-- roles del que se apunta: los que marcó y su clase permite, con el sugerido primero
	local mios, perm, sug = "", permitidos(player), sugerido(player)
	for _, r in ipairs({ sug, "P", "S", "D" }) do
		if roles:find(r) and perm:find(r) and not mios:find(r) then
			mios = mios .. r
		end
	end
	if mios == "" then
		return rechazo(player, "Marca al menos un rol.")
	end
	local e = { desde = systemTime(), guids = {}, nombres = {}, roles = {}, acts = {}, lider = guid, grupo = party ~= nil }
	for _, m in ipairs(grupo) do
		local no = impedimento(m)
		if no then
			return rechazo(player, m == player and no or (m:getName() .. ": " .. no))
		end
		local g = m:getGuid()
		if porGuid[g] then
			return rechazo(player, m:getName() .. " ya está en la cola.")
		end
		e.guids[#e.guids + 1], e.nombres[g] = g, m:getName()
		-- los demás del grupo van con todos los roles de su clase, el sugerido primero (luego cada uno puede salir)
		e.roles[g] = m == player and mios or (sugerido(m) .. permitidos(m):gsub(sugerido(m), ""))
	end
	local primerMotivo
	for id in ids:gmatch("[%w_]+") do
		local act = POR_ID[id]
		if act then
			local no
			for _, m in ipairs(grupo) do
				local mm = not no and motivo(m, act)
				if mm then
					no = (#grupo > 1 and (m:getName() .. ": ") or "") .. mm
				end
			end
			if no then
				primerMotivo = primerMotivo or no
			else
				e.acts[id] = true
			end
		end
	end
	if not next(e.acts) then
		return rechazo(player, primerMotivo or "Elige al menos una mazmorra.")
	end
	if not asignar(miembrosDe(e)) then
		return rechazo(player, "Tu grupo no cabe en 1 Protector, 1 Sanador y 2 Daño.")
	end
	cola[#cola + 1] = e
	for _, g in ipairs(e.guids) do
		porGuid[g] = e
	end
	for _, p in ipairs(jugadoresDe(e)) do
		aviso(p, "Buscando grupo. Te avisamos cuando esté listo.")
		enviarEstado(p)
	end
end

local function salir(player)
	local e = porGuid[player:getGuid()]
	if not e then
		return enviarEstado(player)
	end
	if e.propuesta then
		return rechazo(player, "Responde primero al aviso de grupo listo.")
	end
	sacar(e, e.grupo and (player:getName() .. " sacó al grupo de la cola.") or "Saliste de la cola.")
end

local function responder(player, si)
	local e = porGuid[player:getGuid()]
	local pr = e and e.propuesta
	if not pr then
		return player:sendExtendedOpcode(OPCODE, "X")
	end
	if not si then
		return deshacer(pr, { [e] = true },
			player:getName() .. " rechazó el grupo. Vuelves a la cola con tu tiempo de espera.",
			e.grupo and (player:getName() .. " rechazó: el grupo sale de la cola.") or "Rechazaste el grupo: sales de la cola.")
	end
	local no = impedimento(player)
	if no then
		return rechazo(player, no)
	end
	pr.acepta[player:getGuid()] = true
	for _, p in ipairs(jugadoresProp(pr)) do
		if not pr.acepta[p:getGuid()] then
			return enviarPropuesta(pr)
		end
	end
	entrar(pr)
end

-- Reloj ---------------------------------------------------------------------------------------------------------------
-- La entrada sigue siendo válida: todos en línea, y el grupo del juego no cambió.
local function vigente(e)
	local lista = jugadoresDe(e)
	if #lista ~= #e.guids then
		return false, "Alguien del grupo se desconectó: salen de la cola."
	end
	local lider = Player(e.nombres[e.lider])
	local party = lider:getParty()
	if not e.grupo then
		return party == nil, "Entraste en un grupo: sales de la cola. Para buscar con tu grupo, que lo apunte el líder."
	end
	if not party or party:getLeader() ~= lider or party:getMemberCount() + 1 ~= #e.guids then
		return false, "Tu grupo cambió: salen de la cola."
	end
	for _, m in ipairs(party:getMembers()) do
		if not e.nombres[m:getGuid()] then
			return false, "Tu grupo cambió: salen de la cola."
		end
	end
	return true
end

local function tick()
	local ahora = systemTime()
	for i = #propuestas, 1, -1 do
		local pr = propuestas[i]
		if ahora >= pr.fin then
			local fuera = {}
			for _, e in ipairs(pr.entradas) do
				for _, g in ipairs(e.guids) do
					if not pr.acepta[g] then
						fuera[e] = true
					end
				end
			end
			deshacer(pr, fuera, "Alguien no respondió a tiempo. Vuelves a la cola con tu tiempo de espera.",
				"No respondiste a tiempo: sales de la cola.")
		end
	end
	for i = #cola, 1, -1 do
		local e = cola[i]
		local ok, texto = vigente(e)
		if not ok then
			sacar(e, texto)
		end
	end
	for _, act in ipairs(ACTIVIDADES) do
		local m, entradas = armar(act.id)
		while #m == TAMANO do
			proponer(act, entradas)
			m, entradas = armar(act.id)
		end
	end
	for _, e in ipairs(cola) do
		for _, p in ipairs(jugadoresDe(e)) do
			enviarEstado(p, true)
		end
	end
	addEvent(tick, TICK)
end

-- Eventos -------------------------------------------------------------------------------------------------------------
local opcode = CreatureEvent("BuscadorOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local tipo = buffer:sub(1, 1)
	if tipo == "P" then
		enviarEstado(player)
	elseif tipo == "B" then
		local roles, ids = buffer:match("^B|([PSD]*)|([%w_,]*)$")
		if roles then
			buscar(player, roles, ids)
		end
	elseif tipo == "Q" then
		salir(player)
	elseif tipo == "S" or tipo == "N" then
		responder(player, tipo == "S")
	end
end
opcode:register()

local login = CreatureEvent("BuscadorLogin")
function login.onLogin(player)
	player:registerEvent("BuscadorOpcode")
	return true
end
login:register()

-- Al salir del juego: fuera de la cola (con su entrada entera) y, si había grupo listo, cuenta como rechazo.
local logout = CreatureEvent("BuscadorLogout")
function logout.onLogout(player)
	local guid = player:getGuid()
	ultimo[guid] = nil
	local e = porGuid[guid]
	if e then
		if e.propuesta then
			deshacer(e.propuesta, { [e] = true }, player:getName() .. " salió del juego. Vuelves a la cola con tu tiempo de espera.")
		else
			sacar(e, player:getName() .. " salió del juego: salen de la cola.")
		end
		porGuid[guid] = nil
	end
	return true
end
logout:register()

local arranque = GlobalEvent("BuscadorArranque")
function arranque.onStartup()
	addEvent(tick, TICK)
	return true
end
arranque:register()
