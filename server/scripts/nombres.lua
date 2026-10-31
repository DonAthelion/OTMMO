-- Nombres visibles con tilde y eñe (27-oct). Los tipos de monstruo y de NPC se siguen registrando con su nombre ASCII de
-- siempre («Capitan Osario», «Nuno»): esa CLAVE es la que usan los spawns del mapa (maps/vigilia/vigilia-monster.xml y
-- vigilia-npc.xml, generados por los .mts del editor), Game.createMonster/createNpc, las misiones (matar X, da/recibe),
-- los jefes de heroicas, los logros, los planos de las dungeons… Cambiarla rompería todo eso. En su lugar:
--   * al arrancar, MonsterType:name(visible) / NpcType:name(visible) cambian el nombre que pinta el cliente (Monster::getName
--     y Npc::getName de C++ leen el del tipo) sin tocar la búsqueda por clave (el mapa de tipos está indexado por la clave);
--   * Monster.getName y Npc.getName de Lua se sobrescriben para devolver la CLAVE: los scripts que comparan
--     m:getName() == "Capitan Osario" siguen igual (Creature(id), getSpectators, onKill… dan userdata con la metatabla
--     «Monster»/«Npc», así que la sobrescritura aplica a todos);
--   * Nombres.ver(clave) da el nombre visible (cp1252) para los textos que se le muestran al jugador, y Nombres.texto(s)
--     cambia dentro de un texto las claves de monstruo enteras por su nombre visible (lo llama Cine.limpio).
--   * la descripción de cada tipo («un capitan osario», o en UTF-8 «el ánima…») se pasa a cp1252 y con tildes.
-- Los nombres visibles van en cp1252 con escapes decimales (á=\225 é=\233 í=\237 ó=\243 ú=\250 ñ=\241 Á=\193 Í=\205).
-- Canary no carga los scripts en orden: aquí no se usa nada de otros archivos al cargar, y fuera de aquí Nombres se usa
-- solo dentro de funciones y con guarda (Nombres and Nombres.ver(x) or x). Monstruo o NPC nuevo con tilde: añadirlo aquí
-- (la clave sigue en ASCII). La wiki (scripts/generar-wiki.py) lee esta tabla para mostrar los nombres visibles.

Nombres = Nombres or {}
local N = Nombres

-- clave ASCII (createMonsterType) -> nombre visible
N.MONSTRUOS = {
	["Acechador de la Camara"] = "Acechador de la C\225mara", -- Acechador de la Cámara
	["Amortajado del Bastion"] = "Amortajado del Basti\243n", -- Amortajado del Bastión
	["Anima de Jurado"] = "\193nima de Jurado", -- Ánima de Jurado
	["Anima del Palacio"] = "\193nima del Palacio", -- Ánima del Palacio
	["Arana de Cristal"] = "Ara\241a de Cristal", -- Araña de Cristal
	["Arana de Cristal de la Fundicion"] = "Ara\241a de Cristal de la Fundici\243n", -- Araña de Cristal de la Fundición
	["Arpia de la Bateria"] = "Arp\237a de la Bater\237a", -- Arpía de la Batería
	["Arpia del Viento"] = "Arp\237a del Viento", -- Arpía del Viento
	["Ayudante de Hurgon"] = "Ayudante de Hurg\243n", -- Ayudante de Hurgón
	["Behemot de la Bateria"] = "Behemot de la Bater\237a", -- Behemot de la Batería
	["Buscador de la Bateria"] = "Buscador de la Bater\237a", -- Buscador de la Batería
	["Buscador del Conclave"] = "Buscador del C\243nclave", -- Buscador del Cónclave
	["Caballero Caido"] = "Caballero Ca\237do", -- Caballero Caído
	["Caiman de Ria"] = "Caim\225n de R\237a", -- Caimán de Ría
	["Campeon Caido"] = "Campe\243n Ca\237do", -- Campeón Caído
	["Capitan Neral"] = "Capit\225n Neral", -- Capitán Neral
	["Capitan Osario"] = "Capit\225n Osario", -- Capitán Osario
	["Centinela de la Bateria"] = "Centinela de la Bater\237a", -- Centinela de la Batería
	["Chaman Orco"] = "Cham\225n Orco", -- Chamán Orco
	["Chispa de la Bateria"] = "Chispa de la Bater\237a", -- Chispa de la Batería
	["Ciclope Fundidor"] = "C\237clope Fundidor", -- Cíclope Fundidor
	["Ciclope Fundidor de la Fundicion"] = "C\237clope Fundidor de la Fundici\243n", -- Cíclope Fundidor de la Fundición
	["Ciclope de Carga"] = "C\237clope de Carga", -- Cíclope de Carga
	["Ciclope de Carga de la Fundicion"] = "C\237clope de Carga de la Fundici\243n", -- Cíclope de Carga de la Fundición
	["Ciclope de las Fallas"] = "C\237clope de las Fallas", -- Cíclope de las Fallas
	["Contrabandista de la Fundicion"] = "Contrabandista de la Fundici\243n", -- Contrabandista de la Fundición
	["Contramaestre del Bastion"] = "Contramaestre del Basti\243n", -- Contramaestre del Bastión
	["Corredor del Hollin"] = "Corredor del Holl\237n", -- Corredor del Hollín
	["Cuerpo Fructifero"] = "Cuerpo Fruct\237fero", -- Cuerpo Fructífero
	["Custodio de la Camara"] = "Custodio de la C\225mara", -- Custodio de la Cámara
	["Driada Marchita"] = "Dr\237ada Marchita", -- Dríada Marchita
	["Driada Marchita del Santuario"] = "Dr\237ada Marchita del Santuario", -- Dríada Marchita del Santuario
	["Eco de la Abadia"] = "Eco de la Abad\237a", -- Eco de la Abadía
	["Eco de la Guarnicion"] = "Eco de la Guarnici\243n", -- Eco de la Guarnición
	["Eco de la Guarnicion del Bastion"] = "Eco de la Guarnici\243n del Basti\243n", -- Eco de la Guarnición del Bastión
	["El Fundidor del Conclave"] = "El Fundidor del C\243nclave", -- El Fundidor del Cónclave
	["El Gran Chambelan"] = "El Gran Chambel\225n", -- El Gran Chambelán
	["El Sacristan"] = "El Sacrist\225n", -- El Sacristán
	["Elector de la Camara"] = "Elector de la C\225mara", -- Elector de la Cámara
	["Elector del Conclave"] = "Elector del C\243nclave", -- Elector del Cónclave
	["Elemental de Destello de la Fundicion"] = "Elemental de Destello de la Fundici\243n", -- Elemental de Destello de la Fundición
	["Elemental de la Bateria"] = "Elemental de la Bater\237a", -- Elemental de la Batería
	["Ent de Raiz"] = "Ent de Ra\237z", -- Ent de Raíz
	["Ent de Raiz del Santuario"] = "Ent de Ra\237z del Santuario", -- Ent de Raíz del Santuario
	["Farolero del Bastion"] = "Farolero del Basti\243n", -- Farolero del Bastión
	["Gargola de la Atalaya"] = "G\225rgola de la Atalaya", -- Gárgola de la Atalaya
	["Gargola del Bastion"] = "G\225rgola del Basti\243n", -- Gárgola del Bastión
	["Golem de Vidrio de la Fundicion"] = "Golem de Vidrio de la Fundici\243n", -- Golem de Vidrio de la Fundición
	["Golem de la Camara"] = "Golem de la C\225mara", -- Golem de la Cámara
	["Grifo de la Bateria"] = "Grifo de la Bater\237a", -- Grifo de la Batería
	["Guardia Colmillo de la Fundicion"] = "Guardia Colmillo de la Fundici\243n", -- Guardia Colmillo de la Fundición
	["Guardian de Corteza"] = "Guardi\225n de Corteza", -- Guardián de Corteza
	["Guardian de las Catacumbas"] = "Guardi\225n de las Catacumbas", -- Guardián de las Catacumbas
	["Guardian del Palacio"] = "Guardi\225n del Palacio", -- Guardián del Palacio
	["Gusano de Fulgurita de la Fundicion"] = "Gusano de Fulgurita de la Fundici\243n", -- Gusano de Fulgurita de la Fundición
	["Hermana de la Abadia"] = "Hermana de la Abad\237a", -- Hermana de la Abadía
	["Hurgon"] = "Hurg\243n", -- Hurgón
	["Igneo de la Camara"] = "\205gneo de la C\225mara", -- Ígneo de la Cámara
	["Igneo del Umbral"] = "\205gneo del Umbral", -- Ígneo del Umbral
	["Jabali de los Vinedos"] = "Jabal\237 de los Vi\241edos", -- Jabalí de los Viñedos
	["La Madre del Carbon"] = "La Madre del Carb\243n", -- La Madre del Carbón
	["Lobo Companero"] = "Lobo Compa\241ero", -- Lobo Compañero
	["Luciernaga Gigante"] = "Luci\233rnaga Gigante", -- Luciérnaga Gigante
	["Maton"] = "Mat\243n", -- Matón
	["Murcielago de Gruta"] = "Murci\233lago de Gruta", -- Murciélago de Gruta
	["Naufrago Descarnado"] = "N\225ufrago Descarnado", -- Náufrago Descarnado
	["Necrofago"] = "Necr\243fago", -- Necrófago
	["Necrofago del Osario"] = "Necr\243fago del Osario", -- Necrófago del Osario
	["Penitente de la Abadia"] = "Penitente de la Abad\237a", -- Penitente de la Abadía
	["Penitente del Conclave"] = "Penitente del C\243nclave", -- Penitente del Cónclave
	["Portaantorchas de la Camara"] = "Portaantorchas de la C\225mara", -- Portaantorchas de la Cámara
	["Portaantorchas del Conclave"] = "Portaantorchas del C\243nclave", -- Portaantorchas del Cónclave
	["Raquero de Garfio del Bastion"] = "Raquero de Garfio del Basti\243n", -- Raquero de Garfio del Bastión
	["Raquero del Bastion"] = "Raquero del Basti\243n", -- Raquero del Bastión
	["Retono Arraigado"] = "Reto\241o Arraigado", -- Retoño Arraigado
	["Retono Arraigado del Santuario"] = "Reto\241o Arraigado del Santuario", -- Retoño Arraigado del Santuario
	["Retono del Guardian"] = "Reto\241o del Guardi\225n", -- Retoño del Guardián
	["Retono del Tronco"] = "Reto\241o del Tronco", -- Retoño del Tronco
	["Rinoceronte de la Bateria"] = "Rinoceronte de la Bater\237a", -- Rinoceronte de la Batería
	["Tizon del Pozo"] = "Tiz\243n del Pozo", -- Tizón del Pozo
	-- R1 El Primer Farero (raid/farero_monstruos.lua)
	["Capellan del Faro"] = "Capell\225n del Faro", -- Capellán del Faro
	["Mastin de Brasa"] = "Mast\237n de Brasa", -- Mastín de Brasa
	["Portalampara"] = "Portal\225mpara", -- Portalámpara
	["Acolito Apagador"] = "Ac\243lito Apagador", -- Acólito Apagador
	["Acolito de Ceniza"] = "Ac\243lito de Ceniza", -- Acólito de Ceniza
	["Tizon de Ceniza"] = "Tiz\243n de Ceniza", -- Tizón de Ceniza
	-- Carcelero del Pozo y Siervo del Pozo (clases/brujo.lua) no llevan tilde: no hace falta entrada.
}

-- clave ASCII (createNpcType) -> nombre visible
N.NPCS = {
	["Bastian"] = "Basti\225n", -- Bastián
	["Brigida"] = "Br\237gida", -- Brígida
	["Fabian"] = "Fabi\225n", -- Fabián
	["Fermin"] = "Ferm\237n", -- Fermín
	["Ines"] = "In\233s", -- Inés
	["Nuno"] = "Nu\241o", -- Nuño
	["Rosalia"] = "Rosal\237a", -- Rosalía
	["Sauco"] = "Sa\250co", -- Saúco
}

N.INV_MONSTRUOS, N.INV_NPCS = {}, {}
for k, v in pairs(N.MONSTRUOS) do N.INV_MONSTRUOS[v] = k end
for k, v in pairs(N.NPCS) do N.INV_NPCS[v] = k end

--- Nombre visible (cp1252) de un monstruo o NPC a partir de su clave; si no tiene entrada, la propia clave.
function N.ver(clave)
	if type(clave) ~= "string" then return clave end
	return N.MONSTRUOS[clave] or N.NPCS[clave] or clave
end

--- Clave ASCII a partir del nombre visible (o la clave misma).
function N.clave(nombre)
	if type(nombre) ~= "string" then return nombre end
	return N.INV_MONSTRUOS[nombre] or N.INV_NPCS[nombre] or nombre
end

-- claves de monstruo de la más larga a la más corta («Ayudante de Hurgon» antes que «Hurgon»)
local ORDEN = {}
for k in pairs(N.MONSTRUOS) do ORDEN[#ORDEN + 1] = k end
table.sort(ORDEN, function(a, b) return #a > #b end)

--- Cambia en un texto (cp1252 o UTF-8) las claves de monstruo ENTERAS por su nombre visible. Solo monstruos: los nombres
--- de NPC son nombres de pila corrientes (un jugador puede llamarse Ines) y se escriben ya con tilde en los textos.
function N.texto(s)
	if type(s) ~= "string" or s == "" then return s end
	for _, k in ipairs(ORDEN) do
		if s:find(k, 1, true) then
			s = s:gsub("%f[%w]" .. k .. "%f[%W]", N.MONSTRUOS[k])
		end
	end
	return s
end

-- getName de Lua -> clave ------------------------------------------------------------------------------------------------
-- El original se guarda una sola vez para que un /reload no envuelva la envoltura.
N._monsterGetName = N._monsterGetName or Monster.getName
N._npcGetName = N._npcGetName or Npc.getName
do
	local orig = N._monsterGetName
	Monster.getName = function(self)
		local n = orig(self)
		return n and N.INV_MONSTRUOS[n] or n
	end
	local origNpc = N._npcGetName
	Npc.getName = function(self)
		local n = origNpc(self)
		return n and N.INV_NPCS[n] or n
	end
end

-- Descripciones ------------------------------------------------------------------------------------------------------------
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["ü"] = "\252",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["Ñ"] = "\209", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local MINUS = { ["\193"] = "\225", ["\201"] = "\233", ["\205"] = "\237", ["\211"] = "\243", ["\218"] = "\250", ["\209"] = "\241" }
local function minus(s)
	return (s:lower():gsub("[\193\201\205\211\218\209]", MINUS))
end

-- palabras que cambian entre clave y visible: «Campeon Caido» -> { campeon = campeón, caido = caído } (y con mayúscula)
local function pares(clave, visible)
	local a, b, out = {}, {}, {}
	for w in clave:gmatch("%S+") do a[#a + 1] = w end
	for w in visible:gmatch("%S+") do b[#b + 1] = w end
	if #a == #b then
		for i = 1, #a do
			if a[i] ~= b[i] then
				out[#out + 1] = { a[i]:lower(), minus(b[i]) }
				out[#out + 1] = { a[i], b[i] }
			end
		end
	end
	return out
end

local function descripcion(desc, clave)
	local d = cp(desc)
	local v = clave and N.MONSTRUOS[clave]
	if v then
		for _, p in ipairs(pares(clave, v)) do
			d = d:gsub("%f[%w]" .. p[1] .. "%f[%W]", p[2])
		end
	end
	return d
end
N.descripcion = descripcion

-- Los tipos de Canary que siguen cargados (data-canary/monster: «Wolf», «Rat»…) tienen la descripción en inglés («a wolf»):
-- si un GM invoca uno (/m wolf) o lo crea un script, el aviso de botín salía «Botín de a wolf» y al mirarlo «Ves a wolf».
-- Se les pone la descripción del monstruo de VALDREN con el mismo aspecto (lookType; si hay varios, el de menos
-- experiencia: el lobo y no el Lobo del Coto) o, si no hay ninguno, «una criatura». Solo la descripción: el nombre (y con
-- él las misiones, que cuentan por nombre) no cambia. Candidatos: descripciones de VALDREN que empiezan por «un/una».
local function enIngles(d)
	d = d:lower()
	return d:find("^an? ") ~= nil or d:find("^the ") ~= nil
end
function N.descripcionesDeCanary(tipos)
	local porAspecto, vistos = {}, {}
	for _, mt in pairs(tipos) do
		local d = mt:nameDescription() or ""
		local o = mt:outfit()
		local lt = o and o.lookType or 0
		local e = mt:experience() or 0
		if lt > 0 and e > 0 and (d:find("^un ") or d:find("^una ")) then -- sin experiencia: invocaciones y compañeros
			local p = porAspecto[lt]
			if not p or e < p.e or (e == p.e and d < p.d) then
				porAspecto[lt] = { d = d, e = e }
			end
		end
	end
	local n = 0
	for _, mt in pairs(tipos) do
		local d = mt:nameDescription() or ""
		if not vistos[mt:name()] and enIngles(d) then
			vistos[mt:name()] = true
			local o = mt:outfit()
			local p = porAspecto[o and o.lookType or 0]
			mt:nameDescription(p and p.d or "una criatura")
			n = n + 1
		end
	end
	return n
end

--- Aplica los nombres visibles a los tipos. Lo llama el arranque; se puede repetir sin efectos.
function N.aplicar()
	local tipos, n, nd = Game.getMonsterTypes(), 0, 0
	for clave, visible in pairs(N.MONSTRUOS) do
		local mt = tipos[clave:lower()]
		if mt then
			mt:name(visible)
			n = n + 1
		end
	end
	local vistos = {}
	N._descCambiada = {}
	for _, mt in pairs(tipos) do
		local nombre = mt:name()
		if not vistos[nombre] then
			vistos[nombre] = true
			local d = mt:nameDescription() or ""
			local nueva = descripcion(d, N.INV_MONSTRUOS[nombre])
			if nueva ~= d then
				mt:nameDescription(nueva)
				N._descCambiada[nombre] = true
				nd = nd + 1
			end
		end
	end
	nd = nd + N.descripcionesDeCanary(tipos)
	local npcs = 0
	for clave, visible in pairs(N.NPCS) do
		local t = Game.createNpcType(clave) -- devuelve el tipo ya creado por npcs/*.lua
		if t then
			t:name(visible)
			npcs = npcs + 1
		end
	end
	return n, nd, npcs
end

-- Los monstruos del mapa nacen antes que los onStartup y copian la descripción del tipo al crearse: se corrigen aquí.
local function corregirVivos()
	local n = 0
	for z = 0, 15 do
		for _, c in ipairs(Game.getSpectators(Position(1400, 1700, z), false, false, 1400, 1400, 1700, 1700)) do
			local mt = c:isMonster() and c:getType()
			local tipo = mt and mt:name()
			-- solo los de un tipo cuya descripción cambió y sin nombre propio (setName de un script)
			if tipo and N._descCambiada[tipo] and N._monsterGetName(c) == tipo then
				c:setName(tipo, mt:nameDescription():lower())
				n = n + 1
			end
		end
	end
	return n
end

local arranque = GlobalEvent("NombresArranque")
function arranque.onStartup()
	local ok, a, b, c = pcall(N.aplicar)
	if not ok then
		logger.error("[Nombres] {}", tostring(a))
		return true
	end
	local ok2, vivos = pcall(corregirVivos)
	logger.info("[Nombres] {} monstruos y {} NPC con nombre visible; {} descripciones arregladas; {} monstruos vivos al día{}",
		a, c, b, ok2 and vivos or 0, ok2 and "" or (" (error: " .. tostring(vivos) .. ")"))
	return true
end
arranque:register()
