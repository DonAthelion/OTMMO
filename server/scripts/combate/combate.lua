-- Combate: piezas comunes a los encuentros. Roles por clase, defensas activas que una habilidad enemiga
-- declara como válidas, y el gancho de interrupción que llaman los hechizos de los jugadores.
-- Lo usan los encuentros (combate/sala_prueba.lua) y los hechizos (clases/guardian.lua: Golpe Aturdidor).

Combate = {}

-- Rol por vocación BASE (server/xml/vocations.xml): 4 Guardián, 2 Druida, 1 Hechicero, 3 Cazador.
Combate.ROL = { [4] = "tanque", [2] = "sanador", [1] = "danio", [3] = "danio", [11] = "danio", [12] = "danio", [13] = "danio" } -- el Bardo de Himno cura, pero su rol base es daño (buscador.lua lo fija por rama)

-- Rol por RAMA (talentos.lua): manda sobre la vocación. Es el mismo reparto que sugiere el buscador (buscador.lua lo
-- lee de aquí): el Bardo de Himno y el Druida de Amparo curan, el Druida de Tormenta y el Guardián Verdugo no.
Combate.ROL_RAMA = { protector = "tanque", centinela = "tanque", verdugo = "danio", sanacion = "sanador", amparo = "sanador",
	tormenta = "danio", himno = "sanador", cancion_guerra = "danio", disonancia = "danio",
	pistolero = "danio", tirador = "danio", rafaga = "danio" } -- Gunslinger: daño en sus tres ramas

-- Rol de un jugador: el que le dio el buscador en su grupo actual (si entró por él), si no el de su rama, si no el
-- de su vocación base. Lo usan las mecánicas de jefe que buscan al sanador o al tanque (dungeons: no comprobar
-- getBaseId() == 2 a mano, que deja fuera al Bardo de Himno).
function Combate.rol(player)
	if not player or not player:isPlayer() then
		return "danio"
	end
	local b = Buscador and Buscador.rolDe and Buscador.rolDe(player)
	if b then
		return b
	end
	local rama = Talentos and Talentos.espec and Talentos.espec(player)
	if rama and Combate.ROL_RAMA[rama] then
		return Combate.ROL_RAMA[rama]
	end
	local v = player:getVocation()
	return v and Combate.ROL[v:getBaseId()] or "danio"
end

function Combate.esSanador(player)
	return Combate.rol(player) == "sanador"
end

function Combate.esTanque(player)
	return Combate.rol(player) == "tanque"
end

-- El primer sanador de la lista (inst:vivos()), o nil.
function Combate.sanadorDe(lista)
	for _, p in ipairs(lista or {}) do
		if Combate.esSanador(p) then
			return p
		end
	end
end

-- Defensas activas. `reduccion` es lo que ya aplica el motor por sí solo (Muro de Escudos: buff de daño
-- recibido al 50 %); se usa para DESHACERLA cuando el ataque no admite esa defensa.
Combate.DEFENSAS = {
	muro = {
		nombre = "Muro de Escudos",
		reduccion = 0.5,
		activa = function(player)
			return player:getCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, AttrSubId_BloodRageProtector) ~= nil
		end,
	},
}

-- Factor de daño y defensa usada para un objetivo, según las defensas que el ataque admite
-- (`defensas = { "muro" }`, o {} = imparable). Parte pura: se prueba en tests/combate_test.lua.
function Combate.factor(objetivo, defensas)
	local valen = {}
	for _, d in ipairs(defensas or {}) do
		valen[d] = true
	end
	local factor, usada = 1, nil
	for clave, d in pairs(Combate.DEFENSAS) do
		if d.activa(objetivo) then
			if valen[clave] then
				usada = d.nombre
			else
				factor = factor / d.reduccion -- no sirve contra este ataque: se anula lo que ya restó el motor
			end
		end
	end
	return factor, usada
end

-- Golpe de una habilidad enemiga: pct = { min, max } en % de la vida máxima del objetivo.
-- Devuelve el nombre de la defensa que funcionó, o nil.
function Combate.golpe(origen, objetivo, pct, tipo, efecto, defensas)
	local factor, usada = Combate.factor(objetivo, defensas)
	local m = objetivo:getMaxHealth()
	doTargetCombatHealth(origen, objetivo, tipo, -math.floor(m * pct[1] / 100 * factor), -math.floor(m * pct[2] / 100 * factor), efecto)
	return usada
end

-- Interrupciones: el encuentro registra qué hacer si alguien interrumpe a una criatura mientras canaliza.
local interrumpibles = {} -- [creatureId] = function(fuente) -> true si se interrumpió

function Combate.registrarInterrumpible(criatura, alInterrumpir)
	interrumpibles[criatura:getId()] = alInterrumpir
end

function Combate.quitarInterrumpible(criatura)
	interrumpibles[criatura:getId()] = nil
end

-- La llaman los hechizos que interrumpen (Golpe Aturdidor). Devuelve true si cortó una canalización.
function Combate.interrumpir(objetivo, fuente)
	local fn = objetivo and interrumpibles[objetivo:getId()]
	if not fn then
		return false
	end
	interrumpibles[objetivo:getId()] = nil
	return fn(fuente) == true
end
