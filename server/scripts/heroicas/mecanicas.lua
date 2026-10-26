-- Mecánicas NUEVAS de los jefes heroicos (encargo del usuario del 26-oct: «no solo números»). Se suman a las de cada jefe,
-- solo en copias heroicas (heroicas.lua registra a cada jefe heroico aquí al crearlo). Todas se avisan en pantalla con el
-- sistema de avisos de jefe (combate/avisos.lua: aviso grande con cuenta atrás, zona roja en el suelo, barra de tiempo)
-- y con una línea de texto. Tabla por jefe y números: vault OT-MMO/dungeons/heroicas.md §Mecánicas.
--
-- Tipos (H.MEC_TIPOS):
--   zonas   cada N s marca 3 × 3 casillas bajo 1-2 jugadores (zona roja, «¡MUÉVETE!» a los marcados); al terminar, golpe
--           del pct % de la vida máxima a quien siga dentro.
--   pulso   cada N s, onda alrededor del jefe (radio 3, sigue al jefe): quien esté a ≤ 3 al terminar recibe pct %. Hasta el
--           tanque tiene que salir.
--   adds    al 70 % y al 40 % de vida llegan 2 refuerzos (1 con 2 jugadores) de la propia dungeon, ya reescalados.
--   escudo  al 50 % se cubre con un escudo que absorbe pct % de su vida máxima; si no lo rompen en 20 s, se cura un 10 %.
--   frenesi al 30 % pega × 1,3 el resto del combate.
--   furia   enfurecimiento por tiempo: a los N s de combate pega × 2 (barra de tiempo visible desde el primer golpe).
-- El combate empieza con el primer daño de un jugador (los jefes siguen en ESPERA hasta entonces) y se da por reiniciado
-- cuando el jefe vuelve a tener la vida llena sin recibir daño en 8 s (los módulos lo curan al reiniciar tras un wipe).

Heroica = Heroica or {}
local H = Heroica

local TICK = 1000
local REINICIO_MS = 8000
local RANGO = 14 -- casillas alrededor del jefe que cuentan como «en la pelea»

-- Comunes que traen los refuerzos de cada dungeon.
local REFUERZO = {
	fortaleza = "Perro de Guerra", gorruk = "Orco Berserker", cripta = "Siervo Hueco", abadia = "Penitente de la Abadia",
	bastion = "Raquero del Bastion", fundicion = "Guardia Colmillo de la Fundicion", santuario = "Zarcillo Errante del Santuario",
	archivo = "Fantasma de Moho del Archivo", bateria = "Elemental de la Bateria", palacio = "Eco del Palacio", camara = "Igneo de la Camara",
}

-- Valores por tipo (editables aquí).
H.MEC_TIPOS = {
	zonas = { cada = 16000, ms = 2500, pct = 25, objetivos = 2 },
	pulso = { cada = 20000, ms = 3000, pct = 30, radio = 3 },
	adds = { umbrales = { 70, 40 }, n = 2 },
	escudo = { umbral = 50, pct = 8, ms = 20000, cura = 10 },
	frenesi = { umbral = 30, danio = 1.3 },
	furia = { s = 360, danio = 2 },
}

-- Por jefe: { tipo, nombre que se ve en pantalla }. Primer jefe: zonas + frenesí; segundo: refuerzos + onda;
-- final: escudo + zonas + furia a los 6 min.
local function primero(z, f) return { { "zonas", z }, { "frenesi", f } } end
local function segundo(a, p) return { { "adds", a }, { "pulso", p } } end
local function final(e, z, f) return { { "escudo", e }, { "zonas", z }, { "furia", f } } end
H.MECANICAS = {
	["Sargento Garra"] = primero("Lluvia de flechas", "Garra se enfurece"),
	["Domador de Perros"] = segundo("Suelta la jauría", "Látigo en círculo"),
	["Varg el Tuerto"] = final("Pellejo de hierro", "Hachazo al suelo", "Varg pierde la cabeza"),
	["Capataz Skarn"] = primero("Vagonetas desbocadas", "Skarn se enfurece"),
	["Rompehielo"] = primero("Estalactitas", "Rompehielo se enfurece"),
	["Gorruk Rompehielos"] = { { "adds", "Llama a su guardia" }, { "escudo", "Escudo de hielo" }, { "zonas", "Grietas en el hielo" }, { "furia", "Furia del caudillo" } },
	["Capitan Osario"] = primero("Huesos que estallan", "El Capitán se enfurece"),
	["Campeon Caido"] = segundo("Siervos del osario", "Barrido del Campeón"),
	["Rey Hueco"] = final("Corona de ceniza", "Ceniza que cae", "El Rey olvida la piedad"),
	["El Sacristan"] = primero("Agua hirviendo", "El Sacristán se enfurece"),
	["El Campanero"] = segundo("Penitentes", "Tañido"),
	["Madre Sorda"] = final("Silencio", "Marea negra", "La Madre grita"),
	["Brea"] = primero("Charcos de brea", "Brea se enfurece"),
	["El Archivero"] = segundo("Raqueros", "Onda de tinta"),
	["Capitan Neral"] = final("Coraza de coral", "Cañonazos", "Neral hunde el barco"),
	["Hurgon"] = primero("Escoria fundida", "Hurgón se enfurece"),
	["Vitra"] = segundo("Guardias Colmillo", "Estallido de vidrio"),
	["Maese Urd"] = final("Vidrio templado", "Colada", "Urd abre el horno"),
	["Cardo el Podador"] = primero("Espinas", "Cardo se enfurece"),
	["Mirra la Tejedora"] = segundo("Zarcillos", "Red tensa"),
	["Guardian de Corteza"] = final("Corteza", "Raíces", "El bosque despierta"),
	["Hifa la Archivera"] = primero("Esporas", "Hifa se enfurece"),
	["El Fiel de la Balanza"] = segundo("Fantasmas de moho", "Golpe de balanza"),
	["El Tasador"] = final("Sello del Tasador", "Tasación", "El Tasador cobra todo"),
	["La Veleta"] = primero("Rayos", "La Veleta se enfurece"),
	["El Condensador"] = segundo("Elementales", "Descarga"),
	["El Mariscal Lorre"] = final("Pararrayos", "Tormenta", "Lorre desata el cielo"),
	["El Heraldo de la Regencia"] = primero("Decretos", "El Heraldo se enfurece"),
	["La Jurada Mayor"] = segundo("Ecos del jurado", "Veredicto"),
	["El Regente de los Ecos"] = final("Voz del trono", "Pendones", "El Regente ordena"),
	["El Carcelero de Ascuas"] = primero("Brasas", "El Carcelero se enfurece"),
	["La Lectora de Cadencias"] = segundo("Ígneos", "Cadencia rota"),
	["El Portaascuas"] = final("Brasero", "Ascuas que caen", "El Precio entero"),
}

local activos = {} -- [id del jefe] = estado del combate heroico
H.extraDanio = H.extraDanio or {} -- [id del jefe] = multiplicador extra (frenesí, furia); lo mira heroicas.lua

local function ahora()
	return systemTime()
end

local function log(fmt, ...)
	logger.info("[Heroica] " .. fmt, ...)
end

local function delJugador(c)
	if not c then
		return false
	end
	if c:isPlayer() then
		return true
	end
	local amo = c:getMaster()
	return amo ~= nil and amo:isPlayer()
end

--- heroicas.lua lo llama al crear un jefe heroico.
function H.registrarJefe(m, dungeon)
	local lista = H.MECANICAS[m:getName()]
	if not lista then
		return
	end
	activos[m:getId()] = { id = dungeon, nombre = m:getName(), lista = lista, enCombate = false, mid = m:getId() }
	m:registerEvent("HeroicaJefeDanio")
	m:registerEvent("HeroicaJefeMecMuerte")
end

local function jugadores(e, jefe)
	local inst = H.instEn(jefe:getPosition())
	local l = {}
	if not inst then
		return l
	end
	local jp = jefe:getPosition()
	for _, p in ipairs(H.dentro(inst, e.id)) do
		local pp = p:getPosition()
		if pp.z == jp.z and pp:getDistance(jp) <= RANGO and p:getHealth() > 0 and not (Abatido and Abatido.es(p)) then
			l[#l + 1] = p
		end
	end
	return l
end

local function enc(e)
	return "heroica:" .. e.mid
end

local function avisar(e, jugs, tipo, texto, ms)
	if #jugs == 0 then
		return
	end
	local ok, id = pcall(Avisos.anunciar, { encuentro = enc(e), tipo = tipo, habilidad = texto, ms = ms, jugadores = jugs })
	for _, p in ipairs(jugs) do
		H.aviso(p, "[Heroica] " .. texto)
	end
	return ok and id or nil
end

local function golpe(jefe, p, pct, efecto)
	local n = math.max(1, math.floor(p:getMaxHealth() * pct / 100))
	doTargetCombatHealth(jefe:getId(), p, COMBAT_PHYSICALDAMAGE, -n, -n, efecto or CONST_ME_HITAREA, ORIGIN_SPELL)
end

local function reiniciar(e, motivo)
	for _, id in ipairs(e.adds or {}) do
		local a = Creature(id)
		if a then
			a:remove()
		end
	end
	Avisos.limpiarEncuentro(enc(e))
	H.extraDanio[e.mid] = nil
	e.enCombate, e.adds, e.hecho, e.escudo, e.proximo = false, {}, {}, nil, {}
	if motivo then
		log("{} {}: mecánicas heroicas reiniciadas ({})", e.id, e.nombre, motivo)
	end
end

local function empezar(e, jefe)
	reiniciar(e)
	e.enCombate, e.desde, e.ultimo = true, ahora(), ahora()
	local t = ahora()
	for i, m in ipairs(e.lista) do
		local c = H.MEC_TIPOS[m[1]]
		e.proximo[i] = c.cada and (t + c.cada) or nil
		if m[1] == "furia" then
			pcall(Avisos.temporizador, { encuentro = enc(e), habilidad = m[2] .. " (furia)", ms = c.s * 1000, jugadores = jugadores(e, jefe) })
		end
	end
	log("{} {}: empieza el combate heroico", e.id, e.nombre)
end

local function zonas(e, jefe, nombre, c)
	local jugs = jugadores(e, jefe)
	if #jugs == 0 then
		return
	end
	local n = math.min(#jugs <= 2 and 1 or c.objetivos, #jugs)
	local elegidos, resto = {}, { (table.unpack or unpack)(jugs) }
	for _ = 1, n do
		elegidos[#elegidos + 1] = table.remove(resto, math.random(#resto))
	end
	local casillas, clave = {}, {}
	for _, p in ipairs(elegidos) do
		local q = p:getPosition()
		for dx = -1, 1 do
			for dy = -1, 1 do
				local k = (q.x + dx) .. "," .. (q.y + dy)
				if not clave[k] then
					clave[k] = true
					casillas[#casillas + 1] = Position(q.x + dx, q.y + dy, q.z)
				end
			end
		end
	end
	pcall(Avisos.zona, { encuentro = enc(e), tipo = "PELIGRO", ms = c.ms, jugadores = jugs, casillas = casillas })
	avisar(e, elegidos, "MUEVETE", nombre .. ": sal de la zona roja", c.ms)
	local jid, z = jefe:getId(), casillas[1].z
	addEvent(function()
		local j = Creature(jid)
		if not j or not e.enCombate then
			return
		end
		for _, p in ipairs(jugadores(e, j)) do
			local q = p:getPosition()
			if q.z == z and clave[q.x .. "," .. q.y] then
				golpe(j, p, c.pct, CONST_ME_FIREAREA)
			end
		end
		for _, q in ipairs(casillas) do
			q:sendMagicEffect(CONST_ME_FIREAREA)
		end
	end, c.ms)
end

local function pulso(e, jefe, nombre, c)
	local jugs = jugadores(e, jefe)
	if #jugs == 0 then
		return
	end
	pcall(Avisos.zona, { encuentro = enc(e), tipo = "PELIGRO", ms = c.ms, jugadores = jugs, sigue = jefe, radio = c.radio })
	avisar(e, jugs, "MUEVETE", nombre .. ": aléjate del jefe", c.ms)
	local jid = jefe:getId()
	addEvent(function()
		local j = Creature(jid)
		if not j or not e.enCombate then
			return
		end
		local jp = j:getPosition()
		jp:sendMagicEffect(CONST_ME_GROUNDSHAKER)
		for _, p in ipairs(jugadores(e, j)) do
			if p:getPosition():getDistance(jp) <= c.radio then
				golpe(j, p, c.pct, CONST_ME_EXPLOSIONAREA)
			end
		end
	end, c.ms)
end

local function adds(e, jefe, nombre, c)
	local jugs = jugadores(e, jefe)
	local n = #jugs <= 2 and 1 or c.n
	local jp = jefe:getPosition()
	for i = 1, n do
		local m = Game.createMonster(REFUERZO[e.id], Position(jp.x + (i == 1 and 2 or -2), jp.y + 1, jp.z), true, true)
		if m then
			DungeonBalance.aplicar(m, e.id) -- balance normal + reescalado heroico
			e.adds[#e.adds + 1] = m:getId()
			local t = #jugs > 0 and jugs[math.random(#jugs)]
			if t then
				if Amenaza then Amenaza.sumar(m, t, 1) end
				m:selectTarget(t)
			end
		end
	end
	avisar(e, jugs, "DEFIENDETE", nombre .. ": llegan refuerzos, mátenlos", 4000)
end

local function escudo(e, jefe, nombre, c)
	local jugs = jugadores(e, jefe)
	e.escudo = { resta = math.floor(jefe:getMaxHealth() * c.pct / 100), fin = ahora() + c.ms, nombre = nombre }
	e.escudo.total = e.escudo.resta
	jefe:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	e.escudo.aviso = avisar(e, jugs, "INTERRUMPE", ("%s: rompan el escudo (%d de vida) o se curará"):format(nombre, e.escudo.resta), c.ms)
end

local function tickEscudo(e, jefe, c)
	local s = e.escudo
	if not s then
		return
	end
	if s.resta <= 0 then
		e.escudo = nil
		Avisos.cancelar(s.aviso)
		jefe:getPosition():sendMagicEffect(CONST_ME_ENERGYAREA)
		for _, p in ipairs(jugadores(e, jefe)) do
			H.aviso(p, "[Heroica] " .. s.nombre .. ": ¡escudo roto!")
		end
	elseif ahora() >= s.fin then
		e.escudo = nil
		jefe:addHealth(math.floor(jefe:getMaxHealth() * c.cura / 100))
		jefe:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		for _, p in ipairs(jugadores(e, jefe)) do
			H.aviso(p, ("[Heroica] %s: no lo rompieron; el jefe se cura un %d %%."):format(s.nombre, c.cura))
		end
	else
		jefe:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	end
end

local function multiplicar(e, f)
	H.extraDanio[e.mid] = (H.extraDanio[e.mid] or 1) * f
end

local function tickJefe(mid, e)
	local jefe = Creature(mid)
	if not jefe then
		reiniciar(e)
		activos[mid] = nil
		return
	end
	if not e.enCombate then
		return
	end
	local t = ahora()
	if jefe:getHealth() >= jefe:getMaxHealth() and t - e.ultimo > REINICIO_MS then
		return reiniciar(e, "vida llena")
	end
	local pct = jefe:getHealth() * 100 / jefe:getMaxHealth()
	for i, m in ipairs(e.lista) do
		local tipo, nombre, c = m[1], m[2], H.MEC_TIPOS[m[1]]
		if tipo == "zonas" or tipo == "pulso" then
			if e.proximo[i] and t >= e.proximo[i] then
				e.proximo[i] = t + c.cada
				if tipo == "zonas" then zonas(e, jefe, nombre, c) else pulso(e, jefe, nombre, c) end
			end
		elseif tipo == "adds" then
			for k, u in ipairs(c.umbrales) do
				if pct <= u and not e.hecho["adds" .. k] then
					e.hecho["adds" .. k] = true
					adds(e, jefe, nombre, c)
				end
			end
		elseif tipo == "escudo" then
			if pct <= c.umbral and not e.hecho.escudo then
				e.hecho.escudo = true
				escudo(e, jefe, nombre, c)
			end
			tickEscudo(e, jefe, c)
		elseif tipo == "frenesi" then
			if pct <= c.umbral and not e.hecho.frenesi then
				e.hecho.frenesi = true
				multiplicar(e, c.danio)
				jefe:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
				avisar(e, jugadores(e, jefe), "DEFIENDETE", nombre .. ": pega más fuerte hasta el final", 4000)
			end
		elseif tipo == "furia" then
			if t - e.desde >= c.s * 1000 and not e.hecho.furia then
				e.hecho.furia = true
				multiplicar(e, c.danio)
				jefe:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
				avisar(e, jugadores(e, jefe), "DEFIENDETE", nombre .. ": FURIA, pega el doble. ¡Mátenlo ya!", 5000)
			end
		end
	end
end

local function tick()
	for mid, e in pairs(activos) do
		e.mid = mid
		local ok, err = pcall(tickJefe, mid, e)
		if not ok then
			logger.error("[Heroica] mecánicas de {}: {}", e.nombre, tostring(err))
		end
	end
	addEvent(tick, TICK)
end

-- Primer daño de un jugador: empieza el combate. Escudo: absorbe el daño hasta romperse.
local danio = CreatureEvent("HeroicaJefeDanio")
function danio.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	local e = activos[creature:getId()]
	-- aquí el daño llega en negativo (game.cpp le quita el signo después de los eventos)
	if not e or ptipo == COMBAT_HEALING or primary == 0 or not delJugador(attacker) then
		return primary, ptipo, secondary, stipo
	end
	e.mid = creature:getId()
	if not e.enCombate then
		empezar(e, creature)
	end
	e.ultimo = ahora()
	local s = e.escudo
	if s and s.resta > 0 then
		local total = math.abs(primary) + (stipo ~= COMBAT_HEALING and math.abs(secondary) or 0)
		s.resta = s.resta - total
		creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		return 0, ptipo, 0, stipo
	end
	return primary, ptipo, secondary, stipo
end
danio:register()

local muerte = CreatureEvent("HeroicaJefeMecMuerte")
function muerte.onDeath(creature)
	local e = activos[creature:getId()]
	if e then
		e.mid = creature:getId()
		reiniciar(e)
		activos[creature:getId()] = nil
	end
	return true
end
muerte:register()

local arranque = GlobalEvent("HeroicaMecanicasArranque")
function arranque.onStartup()
	addEvent(tick, TICK)
	return true
end
arranque:register()

H.mecActivos = activos -- para pruebas
