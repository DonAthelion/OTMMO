-- Dungeons HEROICAS (vault OT-MMO/raids/plan-raids.md §13.5-8, decisiones del usuario del 26-oct; números y precios en
-- OT-MMO/dungeons/heroicas.md). Cada una de las 11 dungeons tiene su versión heroica: la misma instancia y el mismo plano,
-- solo a nivel 100, una vez cada 24 h por personaje y dungeon, con monstruos y jefes reescalados al nivel 100 y botín de
-- equipo de índice 110 (escalera: 100 → crafteo/heroica 110 → R1/R2 120 → raid final 130). Cada jefe heroico da Emblemas
-- del Faro a todos los del grupo que estén dentro (no a dados); con ellos se compra el mismo equipo 110 en Vigilia
-- (heroicas/vendedor.lua). Lo demás no cambia: grupos de 4 del buscador (1/1/2), Necesidad/Codicia/Pasar, montura a dados,
-- abatido con 3 resurrecciones por combate de jefe y jefes en ESPERA hasta que se les hace daño.
--
-- Cómo se elige: en el buscador (buscador.lua) cada dungeon sale dos veces, «Mazmorra» y «Heroica» (id «<id>_heroica»); en
-- el portal de entrada (sala_dungeon.lua) el líder elige con «!heroica si» antes de usarlo («!heroica no» para volver a la
-- normal; «!heroica» a secas enseña los bloqueos que tienes).
--
-- Dónde engancha (llamadas cortas, todas con «if Heroica»):
--   dungeon.lua       D.entrar marca la copia (inst.heroica) si se abrió desde Heroica.entrar; sin bono diario en heroica
--   dungeon_balance   DungeonBalance.aplicar → Heroica.escalar: vida de monstruos y jefes (además del balance normal)
--   botin_dados.lua   BotinDados.repartir → Heroica.botin: el botín del jefe pasa a ser el de índice 110
--   buscador.lua      las actividades «_heroica» y su motivo (nivel 100, bloqueo)
--   sala_dungeon.lua  Sala.pedir → Heroica.fichaSala (el portal abre la heroica si el líder la eligió)
--   dungeon_admin.lua ids «<id>_heroica» en el panel (cerrar solo la heroica, partidas completadas aparte)
--   cripta.lua        el bloqueo diario del botín del Rey Hueco no se aplica en heroica
-- El daño se escala ANTES de la armadura (EventCallback creatureOnCombat): un golpe de la Fortaleza no lo para entero la
-- armadura de un nivel 100. Lo que ya es un porcentaje de la vida (mecánicas de jefe) no se multiplica igual: ver H.MECANICA.

Heroica = Heroica or {}
local H = Heroica

H.SUFIJO = "_heroica"
H.NIVEL = 100
H.BLOQUEO_S = 24 * 3600 -- 24 h desde que cae el PRIMER jefe heroico de esa dungeon (como el bloqueo diario de WoW)
H.EMBLEMA = 22516 -- objeto viejo «emblema del Faro» (26-oct, primera versión): se pasa al contador al entrar o al usarlo
H.ST_SALDO = 47912 -- Emblemas del Faro: CONTADOR del personaje (moneda; no se pierde al morir)
H.EMBLEMAS = { jefe = 1, final = 2 } -- por jefe heroico y por cabeza (4 por dungeon de 3 jefes)
H.INDICE = 110
-- Cristales del Faro (objeto 24962, se pueden comerciar): material del equipo crafteado de índice 110
-- (crafteo/crafteo.lua). Como los emblemas, a cada uno del grupo dentro de la copia: 1 por jefe y 2 el final.
H.CRISTAL = 24962
H.CRISTALES = { jefe = 1, final = 2 }
H.ST_BASE = 47900 -- storage 47901-47911: os.time() del bloqueo de cada dungeon (orden de H.IDS)
H.IDS = { "fortaleza", "gorruk", "cripta", "abadia", "bastion", "fundicion", "santuario", "archivo", "bateria", "palacio", "camara" }
H.ST = {}
for i, id in ipairs(H.IDS) do
	H.ST[id] = H.ST_BASE + i
end

-- Reescalado al nivel 100. Objetivo: lo de la Cámara del Noveno Sello (96-100) × 1,3 de vida y × 1,2 de daño, sea cual sea
-- la dungeon. Comunes: vida = 3800 / vida mediana de sus comunes (con el balance normal ya aplicado); daño = 360 / golpe
-- máximo mediano. Jefes por orden (1.º, 2.º, final): vida para llegar a 49 000 / 66 000 / 116 000 y daño para un golpe
-- de ≈ 450. jefes[nombre] = { vida, daño, orden }; orden 3 = jefe final (más emblemas). PROVISIONALES: medir con bots.
H.CONFIG = {
	fortaleza = { vida = 9.7, danio = 9.2, jefes = { ["Sargento Garra"] = { 20, 9.0, 1 }, ["Domador de Perros"] = { 17, 12, 2 }, ["Varg el Tuerto"] = { 55, 7.5, 3 } } },
	gorruk = { vida = 21, danio = 8.0, jefes = { ["Capataz Skarn"] = { 29, 4.7, 1 }, ["Rompehielo"] = { 41, 5.6, 2 }, ["Gorruk Rompehielos"] = { 22, 4.1, 3 } } },
	cripta = { vida = 9.5, danio = 8.0, jefes = { ["Capitan Osario"] = { 31, 5.0, 1 }, ["Campeon Caido"] = { 30, 4.5, 2 }, ["Rey Hueco"] = { 15, 3.9, 3 } } },
	abadia = { vida = 6.3, danio = 4.0, jefes = { ["El Sacristan"] = { 15, 3.8, 1 }, ["El Campanero"] = { 15, 3.2, 2 }, ["Madre Sorda"] = { 9.7, 3.0, 3 } } },
	bastion = { vida = 4.6, danio = 3.0, jefes = { ["Brea"] = { 8.2, 3.0, 1 }, ["El Archivero"] = { 8.2, 3.2, 2 }, ["Capitan Neral"] = { 6.4, 2.5, 3 } } },
	fundicion = { vida = 3.5, danio = 2.6, jefes = { ["Hurgon"] = { 5.4, 2.8, 1 }, ["Vitra"] = { 6.0, 3.0, 2 }, ["Maese Urd"] = { 4.5, 2.4, 3 } } },
	santuario = { vida = 2.5, danio = 2.0, jefes = { ["Cardo el Podador"] = { 4.1, 2.2, 1 }, ["Mirra la Tejedora"] = { 4.4, 2.4, 2 }, ["Guardian de Corteza"] = { 3.3, 1.9, 3 } } },
	archivo = { vida = 1.9, danio = 1.7, jefes = { ["Hifa la Archivera"] = { 2.2, 2.0, 1 }, ["El Fiel de la Balanza"] = { 2.2, 1.8, 2 }, ["El Tasador"] = { 2.2, 1.7, 3 } } },
	bateria = { vida = 1.8, danio = 1.5, jefes = { ["La Veleta"] = { 1.8, 1.7, 1 }, ["El Condensador"] = { 1.8, 1.7, 2 }, ["El Mariscal Lorre"] = { 1.9, 1.6, 3 } } },
	palacio = { vida = 1.5, danio = 1.3, jefes = { ["El Heraldo de la Regencia"] = { 1.5, 1.5, 1 }, ["La Jurada Mayor"] = { 1.5, 1.5, 2 }, ["El Regente de los Ecos"] = { 1.6, 1.3, 3 } } },
	camara = { vida = 1.3, danio = 1.2, jefes = { ["El Carcelero de Ascuas"] = { 1.3, 1.3, 1 }, ["La Lectora de Cadencias"] = { 1.3, 1.3, 2 }, ["El Portaascuas"] = { 1.3, 1.2, 3 } } },
}
-- Golpes sin autor (zonas de las mecánicas que el script lanza sin el jefe como origen): el daño medio de los jefes.
for _, c in pairs(H.CONFIG) do
	local s, n = 0, 0
	for _, j in pairs(c.jefes) do
		s, n = s + j[2], n + 1
	end
	c.mecanica = n > 0 and s / n or c.danio
end
-- Un golpe que ya vale ≥ umbral % de la vida máxima del objetivo es una mecánica en porcentaje (o un jefe ya fuerte):
-- solo × extra. El resto se multiplica por el factor de la dungeon, pero sin pasar de tope % de la vida máxima de un golpe.
H.MECANICA = { umbral = 8, extra = 1.15, tope = 35 }

-- Equipo de índice 110 (scripts/generar-items.py, AJUSTES_HEROICA; nivel para equipar 100). Lo sueltan los jefes heroicos
-- (a dados, con la calidad de Equipo) y lo vende Aurelia en Vigilia por emblemas (calidad poco común). precio en emblemas.
-- clases: 1 Hechicero, 2 Druida, 3 Cazador, 4 Guardián, 11 Brujo, 12 Bardo (cuero; sus tres instrumentos del Faro),
-- 13 Gunslinger (cuero; sus tres armas del Faro).
local TELA, CUERO, PLACAS, TODAS = { 1, 2, 11 }, { 3, 12, 13 }, { 4 }, { 1, 2, 3, 4, 11, 12, 13 }
H.PIEZAS = {
	{ id = 39151, nombre = "diadema del Faro", ranura = "cabeza", tipo = "Tela", clases = TELA, precio = 30 },
	{ id = 34096, nombre = "manto del Faro", ranura = "cuerpo", tipo = "Tela", clases = TELA, precio = 40 },
	{ id = 34093, nombre = "calzas del Faro", ranura = "piernas", tipo = "Tela", clases = TELA, precio = 35 },
	{ id = 43887, nombre = "sandalias del Faro", ranura = "pies", tipo = "Tela", clases = TELA, precio = 25 },
	{ id = 39149, nombre = "capucha del Faro", ranura = "cabeza", tipo = "Cuero", clases = CUERO, precio = 30 },
	{ id = 34094, nombre = "jubón del Faro", ranura = "cuerpo", tipo = "Cuero", clases = CUERO, precio = 40 },
	{ id = 43881, nombre = "perneras del Faro", ranura = "piernas", tipo = "Cuero", clases = CUERO, precio = 35 },
	{ id = 34098, nombre = "botas de rastreo del Faro", ranura = "pies", tipo = "Cuero", clases = CUERO, precio = 25 },
	{ id = 39148, nombre = "yelmo del Faro", ranura = "cabeza", tipo = "Placas", clases = PLACAS, precio = 30 },
	{ id = 39147, nombre = "coraza del Faro", ranura = "cuerpo", tipo = "Placas", clases = PLACAS, precio = 40 },
	{ id = 43876, nombre = "grebas del Faro", ranura = "piernas", tipo = "Placas", clases = PLACAS, precio = 35 },
	{ id = 34097, nombre = "escarpes del Faro", ranura = "pies", tipo = "Placas", clases = PLACAS, precio = 25 },
	{ id = 43882, nombre = "varita del Faro", ranura = "arma", tipo = "Arma", clases = { 1, 11 }, precio = 50 },
	{ id = 43885, nombre = "vara del Faro", ranura = "arma", tipo = "Arma", clases = { 2 }, precio = 50 },
	{ id = 43877, nombre = "arco del Faro", ranura = "arma", tipo = "Arma", clases = { 3 }, precio = 50 },
	{ id = 43864, nombre = "espada del Faro", ranura = "arma", tipo = "Arma", clases = { 4 }, precio = 50 },
	{ id = 34099, nombre = "escudo del Faro", ranura = "escudo", tipo = "Escudo", clases = { 4 }, precio = 35 },
	-- Bardo: un instrumento por familia (arte/bardo/instrumentos.json, tramo 100); Aurelia vende el de su rama
	{ id = 60112, nombre = "bandurria del Faro", ranura = "arma", tipo = "Arma", clases = { 12 }, precio = 50, familia = "guerra" },
	{ id = 60125, nombre = "cuerno del Faro", ranura = "arma", tipo = "Arma", clases = { 12 }, precio = 50, familia = "disonancia" },
	{ id = 60138, nombre = "arpa del Faro", ranura = "arma", tipo = "Arma", clases = { 12 }, precio = 50, familia = "himno" },
	-- Gunslinger: un arma por familia (arte/gunslinger/armas.json, tramo 100); Aurelia vende la de su rama
	{ id = 60152, nombre = "pistolas del Faro", ranura = "arma", tipo = "Arma", clases = { 13 }, precio = 50, familia = "pistolas" },
	{ id = 60165, nombre = "rifle del Faro", ranura = "arma", tipo = "Arma", clases = { 13 }, precio = 50, familia = "rifle" },
	{ id = 60178, nombre = "metralleta del Faro", ranura = "arma", tipo = "Arma", clases = { 13 }, precio = 50, familia = "metralleta" },
	{ id = 31621, nombre = "anillo del Faro", ranura = "anillo", tipo = "Accesorio", clases = TODAS, precio = 25 },
	{ id = 31631, nombre = "amuleto del Faro", ranura = "amuleto", tipo = "Accesorio", clases = TODAS, precio = 30 },
}
-- Botín de los jefes heroicos por clase (el formato de BotinDados: { [voc] = { { id, nombre } } }).
H.POOL = {}
for _, voc in ipairs(TODAS) do
	H.POOL[voc] = {}
end
for _, p in ipairs(H.PIEZAS) do
	for _, voc in ipairs(p.clases) do
		table.insert(H.POOL[voc], { p.id, p.nombre })
	end
end
EquipoFuentes = EquipoFuentes or {}
for _, p in ipairs(H.PIEZAS) do
	table.insert(EquipoFuentes, { "Dungeons heroicas y emblemas del Faro (Aurelia, Vigilia)", { p.id } })
end

local function ahora()
	return os.time()
end

local function log(fmt, ...)
	logger.info("[Heroica] " .. fmt, ...)
end

local function aviso(p, texto)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine and Cine.limpio(texto) or texto)
end
H.aviso = aviso

function H.base(id)
	return id and id:match("^(.-)" .. H.SUFIJO .. "$")
end

-- ── Bloqueo diario (storage persistente: sobrevive al reinicio y al relog) ──────────────────────────────────────────
--- Segundos que le quedan de bloqueo en esa dungeon (0 = libre).
function H.restante(player, id)
	local st = H.ST[id]
	local desde = st and player:getStorageValue(st) or -1
	if not desde or desde <= 0 then
		return 0
	end
	return math.max(0, desde + H.BLOQUEO_S - ahora())
end

function H.tiempo(s)
	local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
	if h > 0 then
		return ("%d h %d min"):format(h, m)
	end
	return ("%d min"):format(math.max(1, m))
end

function H.bloquear(player, id)
	if H.restante(player, id) > 0 or not H.ST[id] then
		return false
	end
	player:setStorageValue(H.ST[id], ahora())
	player:save()
	return true
end

--- Por qué no puede entrar en la heroica (nil = puede): nivel y bloqueo.
function H.bloqueo(player, id)
	if player:getLevel() < H.NIVEL then
		return ("Hace falta nivel %d"):format(H.NIVEL)
	end
	local r = H.restante(player, id)
	if r > 0 then
		return "Bloqueada " .. H.tiempo(r)
	end
end

-- ── Ficha heroica (la de la dungeon, cambiada) ──────────────────────────────────────────────────────────────────
local fichas = {} -- [ficha normal] = ficha heroica

function H.ficha(id, base)
	if not base then
		return nil
	end
	local f = fichas[base]
	if f then
		return f
	end
	f = {}
	for k, v in pairs(base) do
		f[k] = v
	end
	f.heroica, f.baseId = true, id
	f.nombre = base.nombre .. " (heroica)"
	f.dificultad = "Heroica"
	f.nivel = { H.NIVEL, H.NIVEL }
	f.lema = "Nivel 100, una vez cada 24 h. Enemigos reforzados, mecánicas nuevas, equipo 110 y emblemas del Faro."
	if base.jefe then -- la mecánica nueva del jefe final se ve en la ficha (mecanicas.lua)
		local extra = {}
		for _, m in ipairs(H.MECANICAS and H.MECANICAS[base.jefe[1]] or {}) do
			extra[#extra + 1] = m[2]
		end
		f.jefe = { base.jefe[1], base.jefe[2], #extra > 0 and ("Heroica: " .. table.concat(extra, " · ")) or base.jefe[3] }
	end
	f.botin = {}
	for voc, lista in pairs(H.POOL) do
		f.botin[voc] = {}
		for _, pieza in ipairs(lista) do
			f.botin[voc][#f.botin[voc] + 1] = { pieza[1], 3 }
		end
	end
	f.entrar = function(grupo)
		H.entrar(id, grupo)
	end
	fichas[base] = f
	return f
end

local function idDeFicha(ficha)
	for _, id in ipairs(H.IDS) do
		local M = ({ fortaleza = Fortaleza, gorruk = Gorruk, cripta = Cripta, abadia = Abadia, bastion = Bastion, fundicion = Fundicion,
			santuario = Santuario, archivo = Archivo, bateria = Bateria, palacio = Palacio, camara = Camara })[id]
		if M and M.FICHA == ficha then
			return id
		end
	end
end

H.modo = H.modo or {} -- [guid del líder] = true: el portal abre la heroica

--- Sala.pedir: si el líder eligió la heroica, la ficha pasa a ser la heroica (nil = no se puede; ya se avisó).
function H.fichaSala(player, ficha)
	if ficha.heroica or not H.modo[player:getGuid()] then
		return ficha
	end
	local id = idDeFicha(ficha)
	if not id then
		return ficha
	end
	if DungeonAdmin then
		local abierta, porque = DungeonAdmin.abierta(id .. H.SUFIJO)
		if not abierta then
			aviso(player, ("%s (heroica): %s. Vuelve más tarde."):format(ficha.nombre, porque))
			return nil
		end
	end
	local party = player:getParty()
	local grupo = { player }
	if party then
		grupo = { party:getLeader() }
		for _, m in ipairs(party:getMembers()) do
			grupo[#grupo + 1] = m
		end
	end
	for _, m in ipairs(grupo) do
		local no = H.bloqueo(m, id)
		if no then
			aviso(player, ("Heroica: %s: %s. («!heroica no» para la normal.)"):format(m:getName(), no))
			return nil
		end
	end
	return H.ficha(id, ficha)
end

-- ── Copias heroicas ─────────────────────────────────────────────────────────────────────────────────────────────
H.enCurso = nil -- id de la dungeon mientras su entrar() abre una copia heroica (dungeon.lua y las antiguas lo miran)

local ANTIGUAS = { gorruk = function() return Gorruk end, cripta = function() return Cripta end }

--- La copia de dungeon que contiene esa posición: inst, id (o nil). Biblioteca Dungeon y las dos antiguas.
function H.instEn(pos)
	if Dungeon and Dungeon.instEn and Instancias and Instancias.enRegion(pos) then
		local inst = Dungeon.instEn(pos)
		if inst then
			return inst, inst.tipo
		end
	end
	for id, f in pairs(ANTIGUAS) do
		local M = f()
		local copia = M and M.copiaDe and M.copiaDe(pos)
		local inst = copia and M.instancias and M.instancias[copia]
		if inst then
			return inst, id
		end
	end
end

--- Miembros en línea dentro de la copia (vivos o abatidos).
function H.dentro(inst, id)
	if inst.dentro then
		return inst:dentro()
	end
	local l, M = {}, ANTIGUAS[id] and ANTIGUAS[id]()
	for _, nombre in pairs(inst.miembros or {}) do
		local p = Player(nombre)
		if p and M and M.copiaDe(p:getPosition()) == inst.copia then
			l[#l + 1] = p
		end
	end
	return l
end

--- Abre la heroica de `id` para el grupo (buscador y portal). Vuelve a mirar nivel y bloqueo de todos.
function H.entrar(id, grupo)
	for _, m in ipairs(grupo) do
		local no = H.bloqueo(m, id)
		if no then
			for _, q in ipairs(grupo) do
				aviso(q, ("La heroica no se abre: %s: %s."):format(m:getName(), no))
			end
			return
		end
	end
	local M = ({ fortaleza = Fortaleza, gorruk = Gorruk, cripta = Cripta, abadia = Abadia, bastion = Bastion, fundicion = Fundicion,
		santuario = Santuario, archivo = Archivo, bateria = Bateria, palacio = Palacio, camara = Camara })[id]
	if not (M and M.FICHA) then
		return
	end
	if DungeonAdmin then
		DungeonAdmin.entrada(id .. H.SUFIJO)
	end
	for _, m in ipairs(grupo) do
		aviso(m, "Dungeon HEROICA: enemigos reforzados al nivel 100, equipo de índice 110 y emblemas del Faro por cada jefe. "
			.. "El bloqueo de 24 h empieza al caer el primer jefe.")
	end
	H.enCurso = id
	local ok, err = pcall(M.FICHA.entrar, grupo)
	H.enCurso = nil
	if not ok then
		logger.error("[Heroica] {}: {}", id, tostring(err))
	end
	local A = ANTIGUAS[id] and ANTIGUAS[id]()
	if A and A.instancias and grupo[1] then -- las antiguas abren en el acto: se marca su tabla de copia
		for _, inst in pairs(A.instancias) do
			if inst.miembros[grupo[1]:getGuid()] then
				inst.heroica = true
			end
		end
	end
	log("{} heroica para {} ({} jugadores)", id, grupo[1] and grupo[1]:getName() or "?", #grupo)
end

-- ── Escala de los monstruos ─────────────────────────────────────────────────────────────────────────────────────
local danio = {} -- [id del monstruo] = multiplicador de daño heroico
local vidaF = {} -- [id del monstruo] = multiplicador de vida (también para sus curas)
local jefes = {} -- [id del monstruo] = { id, orden, nombre }

--- DungeonBalance.aplicar lo llama al crear cada monstruo dentro de una copia (después del balance normal).
function H.escalar(m, dungeon)
	local c = H.CONFIG[dungeon]
	if not (m and c) then
		return
	end
	local inst, id = H.instEn(m:getPosition())
	if not inst or id ~= dungeon then
		return
	end
	if inst.heroica == nil and H.enCurso == dungeon then
		inst.heroica = true
	end
	if not inst.heroica then
		return
	end
	local j = c.jefes[m:getName()]
	local v = j and j[1] or c.vida
	local max = math.max(1, math.floor(m:getMaxHealth() * v + 0.5))
	m:setMaxHealth(max)
	m:addHealth(max - m:getHealth())
	local mid = m:getId()
	danio[mid], vidaF[mid] = j and j[2] or c.danio, v
	if j then
		jefes[mid] = { id = dungeon, orden = j[3], nombre = m:getName() }
		if H.registrarJefe then -- heroicas/mecanicas.lua: mecánicas nuevas del jefe heroico
			H.registrarJefe(m, dungeon)
		end
	end
	m:registerEvent("HeroicaMuerte")
end

function H.multDanio(m)
	return m and danio[m:getId()] or 1
end

local function escalarGolpe(e, f, max)
	local raw = -e.value
	if raw <= 0 then
		return
	end
	local M = H.MECANICA
	local nuevo
	if raw * 100 >= max * M.umbral then
		nuevo = raw * M.extra
	else
		nuevo = math.min(raw * f, math.max(raw * M.extra, max * M.tope / 100))
	end
	e.value = -math.floor(nuevo + 0.5)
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

-- Antes del bloqueo de armadura y escudo (combat.cpp: CombatHealthFunc). Golpes y conjuros de monstruos (y golpes sin
-- autor) contra jugadores o sus invocaciones dentro de una copia heroica; curas de los monstruos heroicos.
local golpe = EventCallback("HeroicaDanio")
function golpe.creatureOnCombat(caster, target, damage)
	if not target or not damage then
		return
	end
	if target:isMonster() and not target:getMaster() then
		local f = vidaF[target:getId()]
		if f and caster and caster:isMonster() and damage.primary.type == COMBAT_HEALING and damage.primary.value > 0 then
			damage.primary.value = math.floor(damage.primary.value * f + 0.5)
		end
		return
	end
	if not delJugador(target) or delJugador(caster) then
		return
	end
	local inst, id = H.instEn(target:getPosition())
	if not (inst and inst.heroica) then
		return
	end
	local c = H.CONFIG[id]
	local f = caster and (danio[caster:getId()] or c.danio) or c.mecanica
	local extra = caster and H.extraDanio and H.extraDanio[caster:getId()] or 1 -- frenesí / furia (mecanicas.lua)
	local max = target:getMaxHealth()
	for _, e in ipairs({ damage.primary, damage.secondary }) do
		if e and e.type ~= COMBAT_HEALING and tonumber(e.value) then
			escalarGolpe(e, f, max)
			if extra ~= 1 then
				e.value = math.floor(e.value * extra + 0.5)
			end
		end
	end
end
golpe:register()

-- Jefe heroico muerto: emblemas a todos los del grupo dentro de la copia (vivos o abatidos) y bloqueo de 24 h.
local muerte = CreatureEvent("HeroicaMuerte")
function muerte.onDeath(creature)
	local mid = creature:getId()
	local j = jefes[mid]
	danio[mid], vidaF[mid], jefes[mid] = nil, nil, nil
	if not j then
		return true
	end
	local inst = H.instEn(creature:getPosition())
	if not (inst and inst.heroica) then
		return true
	end
	local n = j.orden == 3 and H.EMBLEMAS.final or H.EMBLEMAS.jefe
	for _, p in ipairs(H.dentro(inst, j.id)) do
		H.sumar(p, n)
		pcall(db.query, ("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, %d, %d)")
			:format(p:getGuid(), inst.id or 0, db.escapeString(j.nombre .. " (heroica)"), H.EMBLEMA, n, os.time()))
		local nuevo = H.bloquear(p, j.id)
		local nc = j.orden == 3 and H.CRISTALES.final or H.CRISTALES.jefe
		if not p:addItem(H.CRISTAL, nc, false) then
			p:getInbox():addItem(H.CRISTAL, nc, INDEX_WHEREEVER, FLAG_NOLIMIT)
		end
		pcall(db.query, ("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, %d, %d)")
			:format(p:getGuid(), inst.id or 0, db.escapeString(j.nombre .. " (heroica)"), H.CRISTAL, nc, os.time()))
		aviso(p, ("%s: +%d %s (llevas %d) y %d %s.%s"):format(j.nombre, n, n == 1 and "emblema del Faro" or "emblemas del Faro",
			H.saldo(p), nc, nc == 1 and "cristal del Faro" or "cristales del Faro", nuevo and " Quedas ligado a esta heroica 24 h." or ""))
		p:save()
	end
	log("{} ({}): {} emblemas a {} jugadores", j.nombre, j.id, n, #H.dentro(inst, j.id))
	return true
end
muerte:register()

-- ── Emblemas del Faro: contador del personaje ───────────────────────────────────────────────────────────────────
function H.saldo(player)
	return math.max(0, player:getStorageValue(H.ST_SALDO))
end

function H.sumar(player, n)
	player:setStorageValue(H.ST_SALDO, H.saldo(player) + n)
end

--- Descuenta n si los tiene (true) o no toca nada (false).
function H.gastar(player, n)
	local s = H.saldo(player)
	if s < n then
		return false
	end
	player:setStorageValue(H.ST_SALDO, s - n)
	return true
end

--- Pasa al contador los emblemas-objeto que queden (mochila, equipo y buzón) de la primera versión. Devuelve cuántos.
function H.convertir(player)
	local n = player:getItemCount(H.EMBLEMA)
	if n > 0 then
		player:removeItem(H.EMBLEMA, n)
	end
	local buzon = player:getInbox()
	if buzon then
		for _, it in ipairs(buzon:getItems(true) or {}) do
			if it:getId() == H.EMBLEMA then
				n = n + it:getCount()
				it:remove()
			end
		end
	end
	if n > 0 then
		H.sumar(player, n)
		player:save()
		aviso(player, ("Tus %d emblemas del Faro pasan a tu saldo de emblemas (ya no ocupan sitio ni se pierden al morir). Saldo: %d.")
			:format(n, H.saldo(player)))
		log("{}: {} emblemas-objeto pasados al contador", player:getName(), n)
	end
	return n
end

local usar = Action()
function usar.onUse(player, item)
	H.convertir(player)
	return true
end
usar:id(22516)
usar:register()

-- ── Botín ───────────────────────────────────────────────────────────────────────────────────────────────────────
--- BotinDados.repartir: en una copia heroica, el botín es el equipo de índice 110.
-- Jefes que en la dungeon normal sueltan 1 pieza desde el 30-oct (botín por tramos) y en la heroica, ninguna.
H.SIN_PIEZAS = { ["Sargento Garra"] = true, ["Capataz Skarn"] = true, ["Capitan Osario"] = true, ["El Sacristan"] = true, ["Brea"] = true,
	["Hurgon"] = true, ["Cardo el Podador"] = true, ["Mirra la Tejedora"] = true, ["Hifa la Archivera"] = true, ["La Veleta"] = true,
	["El Heraldo de la Regencia"] = true, ["El Carcelero de Ascuas"] = true }
function H.botin(o)
	local p = o and o.jugadores and o.jugadores[1]
	local inst = p and H.instEn(p:getPosition())
	if not (inst and inst.heroica) then
		return o
	end
	local h = {}
	for k, v in pairs(o) do
		h[k] = v
	end
	h.pool = H.POOL
	if H.SIN_PIEZAS[o.jefe] then -- en la heroica, equipo solo del jefe 2 y del final (como antes del 30-oct)
		h.piezas = 0
	end
	h.origen = ("Botín heroico de %s · índice de objeto %d"):format(o.jefe or "un jefe", H.INDICE)
	h.gema = "heroica" -- equipo/gemas.lua: más probabilidad y rareza que en normal
	return h
end

-- ── !heroica ────────────────────────────────────────────────────────────────────────────────────────────────────
local NOMBRES = { fortaleza = "Fortaleza", gorruk = "Gorruk", cripta = "Cripta", abadia = "Abadía", bastion = "Bastión",
	fundicion = "Fundición", santuario = "Santuario", archivo = "Archivo", bateria = "Batería", palacio = "Palacio", camara = "Cámara" }

local cmd = TalkAction("!heroica")
function cmd.onSay(player, words, param)
	param = (param or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local guid = player:getGuid()
	if param == "si" or param == "s\237" or param == "on" then
		H.modo[guid] = true
		aviso(player, "Modo heroico: el portal de entrada abrirá la versión heroica (nivel 100, 1 vez cada 24 h). «!heroica no» para la normal.")
		return false
	elseif param == "no" or param == "off" then
		H.modo[guid] = nil
		aviso(player, "Modo normal: el portal de entrada abre la dungeon normal.")
		return false
	end
	local l = {}
	for _, id in ipairs(H.IDS) do
		local r = H.restante(player, id)
		if r > 0 then
			l[#l + 1] = NOMBRES[id] .. " " .. H.tiempo(r)
		end
	end
	aviso(player, ("Heroicas (%s en el portal): %s. Emblemas del Faro: %d. «!heroica si» / «!heroica no».")
		:format(H.modo[guid] and "modo heroico" or "modo normal", #l > 0 and ("bloqueadas: " .. table.concat(l, ", ")) or "ninguna bloqueada",
			H.saldo(player)))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()

local salida = CreatureEvent("HeroicaLogout")
function salida.onLogout(player)
	H.modo[player:getGuid()] = nil
	return true
end
salida:register()

local entrada = CreatureEvent("HeroicaLogin")
function entrada.onLogin(player)
	player:registerEvent("HeroicaLogout")
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if p then
			H.convertir(p)
		end
	end, 1500)
	return true
end
entrada:register()
