-- Cola común PvP con emparejamiento (vault OT-MMO/pvp/plan-pvp.md §5 paso 1, pvp/base.md). Una sola cola para arenas y
-- campos de batalla: cada modo se declara con Pvp.registrarModo(id, def) y la cola arma dos equipos de def.tam con
-- jugadores sueltos y grupos (un grupo del juego lo apunta su líder y va siempre al mismo equipo). Empareja por MMR
-- (pvp/pvp.lua) con una ventana que se ensancha con la espera; con dos equipos completos pregunta a todos («Tu partida
-- está lista», 40 s, Entrar / Salir de la cola) y, si todos entran, llama a def.iniciar(modo, equipoA, equipoB).
-- Quien sale de la cola o no responde a tiempo sale de la cola (sin castigo); los demás vuelven con su antigüedad.
-- Desertor (Pvp.desertor): no puede apuntarse.
--
-- Opcode 133 (ventana PvP, cliente modules/game_pvp):
--   servidor → «E|cab|modos|cola|ratings»
--     cab     batalla^ganadoB^topeB^arena^ganadoA^topeA^desertorS^templanza^ferocidad^temporada^semana^semanas^renuevaS^nivel
--     modos   id^nombre^tipo(A arena / C campo)^tam^motivo^enCola~…            (motivo vacío = puede apuntarse)
--     cola    modo^segundos^enGrupo^esLider^ventanaMmr                          (vacío si no está en la cola)
--     ratings modo^rating^jugadas^ganadas^mejor~…
--   servidor → «M|texto»  por qué no se pudo (sale dentro de la ventana)
--   cliente  → «P» pedir estado · «B|modo» apuntarse · «Q» salir de la cola
-- Opcode 134 (aviso «Tu partida está lista»):
--   servidor → «L|nombreModo^segundos^total^yoEntro^listos^jugadores|miembros»  miembros de TU equipo: nombre^voc^A/E~…
--              «X» lo cierra
--   cliente  → «S» entrar · «N» salir de la cola

local P = Pvp
local OP_VENTANA, OP_LISTA = 133, 134
local TICK = 1000
local PLAZO = 40 * 1000
local VENTANA_MMR = { base = 150, paso = 50, cada = 15, max = 1000 } -- ±base, +paso cada «cada» s de espera
local MAX_CANDIDATOS = 10 -- entradas que mira la búsqueda de equipos por modo (3^10 combinaciones como mucho)

P.modos = P.modos or {}
P.ordenModos = P.ordenModos or {}

--- def: nombre, tipo ("A" arena / "C" campo), tam (por equipo), nivel {min, max}, disponible() -> motivo|nil, iniciar(modo, A, B)
function P.registrarModo(id, def)
	def.id = id
	if not P.modos[id] then
		P.ordenModos[#P.ordenModos + 1] = id
	end
	P.modos[id] = def
end

local cola = {} -- entradas por orden de llegada: { desde, modo, guids, nombres, lider, grupo, propuesta }
local porGuid = {}
local propuestas = {} -- { modo, A = {entradas}, B = {entradas}, acepta = {[guid]}, fin }
local ultimo = {}

local limpio, aviso = P.limpio, P.aviso

local function rechazo(player, texto)
	aviso(player, texto)
	player:sendExtendedOpcode(OP_VENTANA, "M|" .. limpio(texto))
end

local function jugadoresDe(e)
	local l = {}
	for _, g in ipairs(e.guids) do
		local p = Player(e.nombres[g])
		if p then
			l[#l + 1] = p
		end
	end
	return l
end

local function enCopia(player)
	return Instancias and Instancias.enRegion(player:getPosition())
end

-- Por qué no puede ir a la cola ni entrar ahora (nil = puede). No mira el nivel del modo.
local function impedimento(player)
	if P.desertor(player) > 0 then
		return ("Eres desertor: %d min sin cola PvP."):format(math.ceil(P.desertor(player) / 60))
	end
	if Abatido and Abatido.es(player) then
		return "Estás abatido."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "No puedes entrar en la cola PvP en combate."
	end
	if enCopia(player) or (Hogar and Hogar.enIsla and not Hogar.enIsla(player:getPosition())) then
		return "Sal primero de la mazmorra, la expedición o la arena."
	end
end
P.impedimento = impedimento

local function motivoModo(player, m)
	local no = m.disponible and m.disponible()
	if no then
		return no
	end
	if player:getLevel() < m.nivel[1] then
		return ("Hace falta nivel %d"):format(m.nivel[1])
	end
	if player:getLevel() > m.nivel[2] then
		return ("Hasta nivel %d"):format(m.nivel[2])
	end
end

local function contarCola(modo)
	local n = 0
	for _, e in ipairs(cola) do
		if e.modo == modo then
			n = n + #e.guids
		end
	end
	for _, pr in ipairs(propuestas) do
		if pr.modo == modo then
			for _, lado in ipairs({ pr.A, pr.B }) do
				for _, e in ipairs(lado) do
					n = n + #e.guids
				end
			end
		end
	end
	return n
end

local function ventanaMmr(e)
	local espera = (systemTime() - e.desde) / 1000
	return math.min(VENTANA_MMR.max, VENTANA_MMR.base + VENTANA_MMR.paso * math.floor(espera / VENTANA_MMR.cada))
end

-- Estado para la ventana -------------------------------------------------------------------------------------------
function P.enviarEstado(player, soloSiCambia)
	local guid = player:getGuid()
	local gb, tb = P.ganado(player, "batalla")
	local ga, ta = P.ganado(player, "arena")
	local tem, fer = P.atributos(player)
	local sem, renueva = P.semanaTemporada()
	local cab = table.concat({ P.saldo(player, "batalla"), gb, tb, P.saldo(player, "arena"), ga, ta, P.desertor(player), tem, fer,
		P.TEMPORADA, sem, P.SEMANAS_TEMPORADA, renueva, player:getLevel() }, "^")
	local modos, ratings = {}, {}
	for _, id in ipairs(P.ordenModos) do
		local m = P.modos[id]
		modos[#modos + 1] = table.concat({ id, limpio(m.nombre), m.tipo, m.tam, limpio(motivoModo(player, m) or ""), contarCola(id) }, "^")
		if m.tipo == "A" then
			local r = P.rating(guid, id)
			ratings[#ratings + 1] = table.concat({ id, r.rating, r.jugadas, r.ganadas, r.mejor }, "^")
		end
	end
	local e, colaTxt = porGuid[guid], ""
	if e then
		colaTxt = table.concat({ e.modo, math.floor((systemTime() - e.desde) / 1000), e.grupo and 1 or 0, e.lider == guid and 1 or 0, ventanaMmr(e) }, "^")
	end
	local cuerpo = table.concat({ table.concat(modos, "~"), colaTxt, table.concat(ratings, "~") }, "|")
	-- al reloj solo le importa si cambió algo más que los segundos (el cliente cuenta solo)
	local firma = cab:gsub("%^%d+%^%d+$", "") .. cuerpo:gsub("^([^|]*|[^%^|]*%^)%d+", "%1")
	if soloSiCambia and ultimo[guid] == firma then
		return
	end
	ultimo[guid] = firma
	player:sendExtendedOpcode(OP_VENTANA, "E|" .. cab .. "|" .. cuerpo)
end

local function enviarATodos(e)
	for _, p in ipairs(jugadoresDe(e)) do
		P.enviarEstado(p)
	end
end

local function quitarDeCola(e)
	for i, x in ipairs(cola) do
		if x == e then
			return table.remove(cola, i)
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

local function sacar(e, texto)
	for _, g in ipairs(e.guids) do
		porGuid[g] = nil
	end
	quitarDeCola(e)
	for _, p in ipairs(jugadoresDe(e)) do
		if texto then
			aviso(p, texto)
		end
		P.enviarEstado(p)
	end
end

-- Emparejamiento -----------------------------------------------------------------------------------------------------
local function mmrDe(e)
	if not e.mmr then
		e.mmr = P.mediaMmr(e.guids, e.modo)
	end
	return e.mmr
end

--- Dos equipos de `tam` con la entrada más antigua dentro, todas en su ventana de MMR. Entre las combinaciones posibles,
--- la de menos diferencia de MMR medio entre equipos. Devuelve A, B (listas de entradas) o nil.
local function emparejar(modo, tam)
	local cands = {}
	for _, e in ipairs(cola) do
		if e.modo == modo and not e.propuesta then
			cands[#cands + 1] = e
		end
	end
	if #cands == 0 then
		return nil
	end
	local ancla = cands[1]
	local v = ventanaMmr(ancla)
	local lista = { ancla }
	for i = 2, #cands do
		local e = cands[i]
		if #lista >= MAX_CANDIDATOS then
			break
		end
		if math.abs(mmrDe(e) - mmrDe(ancla)) <= math.max(v, ventanaMmr(e)) then
			lista[#lista + 1] = e
		end
	end
	local mejor, mejorDif
	local A, B, nA, nB, sA, sB = {}, {}, 0, 0, 0, 0
	local function paso(i)
		if nA == tam and nB == tam then
			local dif = math.abs(sA / tam - sB / tam)
			if not mejorDif or dif < mejorDif then
				mejorDif = dif
				local u = table.unpack or unpack
				mejor = { { u(A) }, { u(B) } }
			end
			return
		end
		if i > #lista then
			return
		end
		local e = lista[i]
		local n, m = #e.guids, mmrDe(e) * #e.guids
		if nA + n <= tam then
			A[#A + 1], nA, sA = e, nA + n, sA + m
			paso(i + 1)
			A[#A], nA, sA = nil, nA - n, sA - m
		end
		if nB + n <= tam and i > 1 then -- el ancla va siempre al equipo A (quita las combinaciones espejo)
			B[#B + 1], nB, sB = e, nB + n, sB + m
			paso(i + 1)
			B[#B], nB, sB = nil, nB - n, sB - m
		end
		if i > 1 then
			paso(i + 1)
		end
	end
	paso(1)
	if mejor then
		return mejor[1], mejor[2]
	end
end

-- Propuestas ---------------------------------------------------------------------------------------------------------
local function entradasProp(pr)
	local l = {}
	for _, e in ipairs(pr.A) do
		l[#l + 1] = e
	end
	for _, e in ipairs(pr.B) do
		l[#l + 1] = e
	end
	return l
end

local function jugadoresLado(lado)
	local l = {}
	for _, e in ipairs(lado) do
		for _, p in ipairs(jugadoresDe(e)) do
			l[#l + 1] = p
		end
	end
	return l
end

local function enviarPropuesta(pr)
	local total, listos = 0, 0
	for _, e in ipairs(entradasProp(pr)) do
		for _, g in ipairs(e.guids) do
			total = total + 1
			if pr.acepta[g] then
				listos = listos + 1
			end
		end
	end
	local m = P.modos[pr.modo]
	local seg = math.max(0, math.ceil((pr.fin - systemTime()) / 1000))
	for _, lado in ipairs({ pr.A, pr.B }) do
		local jug = jugadoresLado(lado)
		local miembros = {}
		for _, p in ipairs(jug) do
			miembros[#miembros + 1] = table.concat({ limpio(p:getName()), p:getVocation():getId(), pr.acepta[p:getGuid()] and "A" or "E" }, "^")
		end
		for _, p in ipairs(jug) do
			p:sendExtendedOpcode(OP_LISTA, ("L|%s^%d^%d^%d^%d^%d|%s"):format(limpio(m.nombre), seg, PLAZO / 1000, pr.acepta[p:getGuid()] and 1 or 0,
				listos, total, table.concat(miembros, "~")))
		end
	end
end

local function quitarPropuesta(pr)
	for i, x in ipairs(propuestas) do
		if x == pr then
			return table.remove(propuestas, i)
		end
	end
end

local function deshacer(pr, fuera, texto, textoFuera)
	quitarPropuesta(pr)
	for _, e in ipairs(entradasProp(pr)) do
		for _, p in ipairs(jugadoresDe(e)) do
			p:sendExtendedOpcode(OP_LISTA, "X")
		end
		if fuera[e] then
			e.propuesta = nil
			sacar(e, textoFuera)
		else
			volverACola(e)
			for _, p in ipairs(jugadoresDe(e)) do
				aviso(p, texto)
				P.enviarEstado(p)
			end
		end
	end
end

local function proponer(modo, A, B)
	local pr = { modo = modo, A = A, B = B, acepta = {}, fin = systemTime() + PLAZO }
	for _, e in ipairs(entradasProp(pr)) do
		e.propuesta = pr
		quitarDeCola(e) -- vuelve con su antigüedad (volverACola) si la propuesta se deshace
	end
	propuestas[#propuestas + 1] = pr
	P.log("partida lista para {}: {} entradas", modo, #A + #B)
	enviarPropuesta(pr)
end

local function empezar(pr)
	for _, p in ipairs(jugadoresLado(entradasProp(pr))) do
		local no = impedimento(p)
		if no then
			pr.acepta[p:getGuid()] = nil
			for _, q in ipairs(jugadoresLado(entradasProp(pr))) do
				aviso(q, ("%s no puede entrar todavía: %s"):format(p:getName(), no))
			end
			return enviarPropuesta(pr)
		end
	end
	quitarPropuesta(pr)
	local A, B = jugadoresLado(pr.A), jugadoresLado(pr.B)
	for _, p in ipairs(A) do
		porGuid[p:getGuid()] = nil
		p:sendExtendedOpcode(OP_LISTA, "X")
	end
	for _, p in ipairs(B) do
		porGuid[p:getGuid()] = nil
		p:sendExtendedOpcode(OP_LISTA, "X")
	end
	for _, p in ipairs(A) do
		P.enviarEstado(p)
	end
	for _, p in ipairs(B) do
		P.enviarEstado(p)
	end
	local m = P.modos[pr.modo]
	P.log("{}: empieza con {} contra {}", pr.modo, #A, #B)
	local ok, err = pcall(m.iniciar, pr.modo, A, B)
	if not ok then
		logger.error("[PvP] iniciar {}: {}", pr.modo, tostring(err))
	end
end

-- Acciones del cliente -----------------------------------------------------------------------------------------------
local function buscar(player, modo)
	local m = P.modos[modo]
	if not m then
		return rechazo(player, "Ese modo no existe.")
	end
	local guid = player:getGuid()
	if porGuid[guid] then
		return rechazo(player, "Ya estás en la cola PvP.")
	end
	if PvpArena and PvpArena.enPartida(player) then
		return rechazo(player, "Ya estás en una partida.")
	end
	local party = player:getParty()
	if party and party:getLeader() ~= player then
		return rechazo(player, "Solo el líder del grupo puede apuntar al grupo.")
	end
	local grupo = { player }
	if party then
		for _, x in ipairs(party:getMembers()) do
			grupo[#grupo + 1] = x
		end
	end
	if #grupo > m.tam then
		return rechazo(player, ("%s es de %d por equipo; tu grupo tiene %d."):format(m.nombre, m.tam, #grupo))
	end
	local e = { desde = systemTime(), modo = modo, guids = {}, nombres = {}, lider = guid, grupo = party ~= nil }
	for _, x in ipairs(grupo) do
		local no = impedimento(x) or motivoModo(x, m)
		if no then
			return rechazo(player, x == player and no or (x:getName() .. ": " .. no))
		end
		if porGuid[x:getGuid()] then
			return rechazo(player, x:getName() .. " ya está en la cola PvP.")
		end
		e.guids[#e.guids + 1], e.nombres[x:getGuid()] = x:getGuid(), x:getName()
	end
	cola[#cola + 1] = e
	for _, g in ipairs(e.guids) do
		porGuid[g] = e
	end
	for _, x in ipairs(jugadoresDe(e)) do
		aviso(x, ("En la cola de %s. Te avisamos cuando la partida esté lista."):format(m.nombre))
		P.enviarEstado(x)
	end
end

local function salir(player)
	local e = porGuid[player:getGuid()]
	if not e then
		return P.enviarEstado(player)
	end
	if e.propuesta then
		return rechazo(player, "Responde primero al aviso de partida lista.")
	end
	sacar(e, e.grupo and (player:getName() .. " sacó al grupo de la cola PvP.") or "Saliste de la cola PvP.")
end

local function responder(player, si)
	local e = porGuid[player:getGuid()]
	local pr = e and e.propuesta
	if not pr then
		return player:sendExtendedOpcode(OP_LISTA, "X")
	end
	if not si then
		return deshacer(pr, { [e] = true }, player:getName() .. " salió de la cola. Vuelves a la cola con tu tiempo de espera.",
			e.grupo and (player:getName() .. " salió: el grupo deja la cola PvP.") or "Saliste de la cola PvP.")
	end
	local no = impedimento(player)
	if no then
		return rechazo(player, no)
	end
	pr.acepta[player:getGuid()] = true
	for _, x in ipairs(entradasProp(pr)) do
		for _, g in ipairs(x.guids) do
			if not pr.acepta[g] then
				return enviarPropuesta(pr)
			end
		end
	end
	empezar(pr)
end

-- Reloj --------------------------------------------------------------------------------------------------------------
local function vigente(e)
	if #jugadoresDe(e) ~= #e.guids then
		return false, "Alguien del grupo se desconectó: salen de la cola PvP."
	end
	local lider = Player(e.nombres[e.lider])
	local party = lider:getParty()
	if not e.grupo then
		return party == nil, "Entraste en un grupo: sales de la cola PvP. Para ir con tu grupo, que lo apunte el líder."
	end
	if not party or party:getLeader() ~= lider or party:getMemberCount() + 1 ~= #e.guids then
		return false, "Tu grupo cambió: salen de la cola PvP."
	end
	return true
end

local function tick()
	local ahora = systemTime()
	for i = #propuestas, 1, -1 do
		local pr = propuestas[i]
		if ahora >= pr.fin then
			local fuera = {}
			for _, e in ipairs(entradasProp(pr)) do
				for _, g in ipairs(e.guids) do
					if not pr.acepta[g] then
						fuera[e] = true
					end
				end
			end
			deshacer(pr, fuera, "Alguien no respondió a tiempo. Vuelves a la cola con tu tiempo de espera.", "No respondiste a tiempo: sales de la cola PvP.")
		end
	end
	for i = #cola, 1, -1 do
		local e = cola[i]
		if not e.propuesta then
			local ok, texto = vigente(e)
			if not ok then
				sacar(e, texto)
			end
		end
	end
	for _, id in ipairs(P.ordenModos) do
		local m = P.modos[id]
		if not (m.disponible and m.disponible()) then
			local A, B = emparejar(id, m.tam)
			local vueltas = 0
			while A and vueltas < 8 do
				proponer(id, A, B)
				A, B = emparejar(id, m.tam)
				vueltas = vueltas + 1
			end
		end
	end
	for _, e in ipairs(cola) do
		for _, p in ipairs(jugadoresDe(e)) do
			P.enviarEstado(p, true)
		end
	end
	addEvent(tick, TICK)
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local opcode = CreatureEvent("PvpColaOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op == OP_VENTANA then
		local t = buffer:sub(1, 1)
		if t == "P" then
			P.enviarEstado(player)
		elseif t == "B" then
			buscar(player, buffer:match("^B|([%w_]+)$") or "")
		elseif t == "Q" then
			salir(player)
		end
	elseif op == OP_LISTA then
		if buffer == "S" or buffer == "N" then
			responder(player, buffer == "S")
		end
	end
end
opcode:register()

local login = CreatureEvent("PvpColaLogin")
function login.onLogin(player)
	player:registerEvent("PvpColaOpcode")
	player:registerEvent("PvpColaLogout")
	return true
end
login:register()

local logout = CreatureEvent("PvpColaLogout")
function logout.onLogout(player)
	local guid = player:getGuid()
	ultimo[guid] = nil
	local e = porGuid[guid]
	if e then
		if e.propuesta then
			deshacer(e.propuesta, { [e] = true }, player:getName() .. " salió del juego. Vuelves a la cola con tu tiempo de espera.")
		else
			sacar(e, player:getName() .. " salió del juego: salen de la cola PvP.")
		end
		porGuid[guid] = nil
	end
	return true
end
logout:register()

-- Campos de batalla: se ven en la ventana (pestaña Campos de batalla) pero aún no se construyen (pasos 3-6 del plan).
local CAMPOS = {
	{ "cb_reliquia", "Capturar la reliquia", 10 }, { "cb_dominacion", "Dominación de 5 bases", 20 },
	{ "cb_escolta", "Escolta del carro de ceniza", 10 }, { "cb_asalto", "Asalto a la fortaleza", 20 },
}

local arranque = GlobalEvent("PvpColaArranque")
function arranque.onStartup()
	for _, c in ipairs(CAMPOS) do
		P.registrarModo(c[1], { nombre = c[2], tipo = "C", tam = c[3], nivel = { 20, 100 }, disponible = function() return "En preparación" end,
			iniciar = function() end })
	end
	addEvent(tick, TICK)
	return true
end
arranque:register()
