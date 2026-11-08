-- OT-MMO: avisos propios de progreso. Canary manda la subida de nivel y de habilidad como texto (MESSAGE_EVENT_ADVANCE:
-- «¡Subiste del nivel X al nivel Y!», «¡Subiste a nivel mágico N!», «¡Tu habilidad de espada subió a nivel N!»; o en
-- inglés con un binario viejo). game_textmessage le pasa cada texto a interceptar() ANTES de pintar su tarjeta: si es
-- uno de estos, la consola conserva su línea corta y en pantalla sale lo nuestro (avances.otui):
--   * nivel: banner centrado arriba del personaje con «Nivel N» y lo que trae ese nivel; suena la fanfarria; se va solo.
--   * habilidad y nivel mágico: tarjeta pequeña a la derecha del mapa, sin sonido. En VALDREN las habilidades ya no se
--     entrenan: suben solas con el nivel (clases/habilidades.lua, +1 cada 10) y el servidor no manda texto, así que
--     también se escucha la subida de la habilidad BASE en el jugador (onBaseSkillChange / onBaseMagicLevelChange; la
--     que no cuenta el equipo, para que ponerse una pieza no avise). Lo primero que llega al entrar no avisa (QUIETO_ENTRAR). Si la misma habilidad vuelve a subir
--     mientras se ve, se actualiza (cuenta «+2») en vez de apilar otra; las que suben juntas al mismo nivel van en una
--     sola tarjeta («Espada · Hacha · Maza · Escudo  nivel 12»); como mucho MAX_TARJETAS.
-- Lo que trae el nivel llega ANTES que el texto del nivel (onAdvance corre antes de que Canary lo mande) y se junta:
--   * opcode extendido 186 «N|nivel|habilidad~habilidad» (server/scripts/avances.lua): hechizos del maestro de tu clase
--     que se desbloquean;
--   * los textos de talentos.lua («Tienes un punto de talento nuevo (N).», «Tu clase se divide…»): se retienen RETENER ms;
--     si no llega un nivel, salen como tarjeta normal;
--   * la región cuyo «Niveles A a B» empieza en este nivel (lista de game_zonas, opcode 124).
-- La captura automática de pantalla al subir (game_notifications) no se toca: llega después del texto y ya ve el banner.
-- Todo en pcall: un error aquí nunca puede tragarse un mensaje del servidor.
local OPCODE = 186
local PASO = 16
local SONIDO = '/sounds/anuncios/fanfarria.ogg'
-- banner de nivel
local B_ENTRA, B_SALE, B_DESLIZA = 240, 360, 12   -- ms y px de la entrada (sube + fundido) y de la salida
local B_QUIETO, B_POR_LINEA = 4200, 900          -- ms quieto, más por cada novedad
local B_ALTURA = 0.24                            -- parte del alto del mapa a la que va el borde de arriba
local B_SEPARADOR = 48
local B_ANCHO_MIN, B_ANCHO_MAX = 360, 560
-- tarjetas de habilidad
local T_ENTRA, T_SALE, T_DESLIZA = 180, 300, 16
local T_QUIETO = 3800
local T_ALTURA = 0.30
local T_MARGEN, T_HUECO = 16, 4
local MAX_TARJETAS = 5
local JUNTAS = 400 -- ms: subidas al mismo nivel dentro de esta ventana van en la misma tarjeta
-- novedades que esperan al texto del nivel
local VIGENCIA = 2000 -- ms que vale una novedad sin nivel
local RETENER = 250   -- ms que se retiene un texto de talentos antes de sacarlo como tarjeta normal
local QUIETO_ENTRAR = 4000 -- ms tras entrar en los que un cambio de habilidad base es la carga inicial, no una subida

local C = OtmmoTheme.color

-- Textos del servidor (cp1252, como este archivo).
local NIVEL = { '^\161Subiste del nivel (%d+) al nivel (%d+)!$', '^You advanced from Level (%d+) to Level (%d+)%.$' }
local MAGIA = { '^\161Subiste a nivel m\225gico (%d+)!$', '^You advanced to magic level (%d+)%.$' }
local HABILIDAD = { '^\161Tu habilidad de (.-) subi\243 a nivel (%d+)!$', '^You advanced to (.-) level (%d+)%.$' }
local INGLES = {
    ['fist fighting'] = 'combate sin armas', ['club fighting'] = 'maza', ['sword fighting'] = 'espada',
    ['axe fighting'] = 'hacha', ['distance fighting'] = 'distancia', ['shielding'] = 'escudo', ['fishing'] = 'pesca',
}
local NOMBRES = { -- Skill.* (gamelib/const.lua) -> nombre en pantalla (los de getSkillName del servidor)
    [Skill.Fist] = 'Combate sin armas', [Skill.Club] = 'Maza', [Skill.Sword] = 'Espada', [Skill.Axe] = 'Hacha',
    [Skill.Distance] = 'Distancia', [Skill.Shielding] = 'Escudo', [Skill.Fishing] = 'Pesca',
}
local TALENTOS = {
    { '^Tienes un punto de talento nuevo %(N%)%.$', 'Punto de talento nuevo', 'tecla N' },
    { '^Tu clase se divide: elige tu camino en la ventana de talentos %(N%)%.$', 'Tu clase se divide', 'elige tu camino con N' },
}

avancesController = Controller:new()

local banner = nil
local bannerEstado = nil -- { inicio, hasta, lineas = { widgets } }
local bannerEvento = nil
local tarjetas = {}      -- { widget, claves, nombres, nivel, desde, creada, inicio, hasta } (1 = la más nueva, arriba)
local tarjetasEvento = nil
local novedades = {}     -- { t, tipo = 'habilidades'|'talento', ... }
local desde = 0          -- g_clock.millis() a partir del cual una habilidad base que sube es una subida de verdad

local function ahora() return g_clock.millis() end
local function salida(k) -- ease-out-expo, de 0 a 1
    if k <= 0 then return 0 end
    return k >= 1 and 1 or 1 - 2 ^ (-10 * k)
end

local function mayuscula(s)
    return (s:gsub('^%l', string.upper))
end

local function sonar()
    if not g_sounds then return end
    pcall(function()
        local canal = g_sounds.getChannel(SoundChannels.SoundUI)
        if canal then canal:play(SONIDO, 0, 1.0, 1.0) end
    end)
end

local function registrarError(err)
    ultimoError = tostring(err) -- visible desde la terminal: modules.game_avances.ultimoError
    g_logger.error('[game_avances] ' .. tostring(err))
end

-- Banner de nivel -------------------------------------------------------------------------------------------------------

-- En la raíz (capa de avisos, A.8 de la guía): por encima de las ventanas que se abren con el mismo nivel (talentos al
-- dividirse la clase, consejos). Phantom: no roba clics. Se coloca respecto al mapa en cada paso.
local function crearBanner()
    if banner and not banner:isDestroyed() then return banner end
    banner = g_ui.createWidget('NivelBanner', g_ui.getRootWidget())
    return banner
end

local function colocarBanner(dy)
    local r = modules.game_interface.getMapPanel():getRect()
    banner:setPosition({ x = r.x + math.floor((r.width - banner:getWidth()) / 2),
        y = r.y + math.floor(r.height * B_ALTURA + dy + 0.5) })
end

local function pararBanner()
    if bannerEvento then removeEvent(bannerEvento) bannerEvento = nil end
end

local function pasoBanner()
    local ok, err = pcall(function()
        bannerEvento = nil
        if not (banner and bannerEstado) then return end
        local t = ahora()
        local e, quedan = t - bannerEstado.inicio, bannerEstado.hasta - t
        if e < B_ENTRA then
            local k = salida(e / B_ENTRA)
            banner:setOpacity(k)
            colocarBanner(B_DESLIZA * (1 - k))
        elseif quedan < B_SALE then
            local k = math.max(0, quedan / B_SALE)
            banner:setOpacity(k)
            colocarBanner(-B_DESLIZA * (1 - k) * 0.5)
        else
            banner:setOpacity(1)
            colocarBanner(0)
        end
        -- el separador se abre desde el centro y las novedades entran una tras otra (60 ms entre cada una)
        local s = salida(math.max(0, math.min(1, (e - 120) / 420)))
        banner.separador:setWidth(math.max(1, math.floor(B_SEPARADOR * s)))
        for i, l in ipairs(bannerEstado.lineas) do
            local k = salida(math.max(0, math.min(1, (e - 160 - 60 * (i - 1)) / 260)))
            l:setOpacity(math.min(k, banner:getOpacity()))
        end
        if quedan <= 0 then
            banner:hide()
            bannerEstado = nil
            return
        end
        bannerEvento = scheduleEvent(pasoBanner, PASO)
    end)
    if not ok then
        registrarError(err)
        bannerEstado = nil
        if banner then banner:hide() end
    end
end

-- Novedades de este nivel: las recogidas en los últimos VIGENCIA ms (y se consumen) más la región.
local function novedadesDe(antes, despues)
    local lineas = {}
    local t = ahora()
    local habilidades = {}
    for _, n in ipairs(novedades) do
        if t - n.t <= VIGENCIA and not n.usada then
            n.usada = true
            if n.tipo == 'habilidades' then
                for _, h in ipairs(n.lista) do table.insert(habilidades, h) end
            elseif n.tipo == 'talento' then
                table.insert(lineas, { n.etiqueta, n.valor })
            end
        end
    end
    novedades = {}
    if #habilidades > 0 then
        local valor = #habilidades == 1 and habilidades[1]
            or (table.concat(habilidades, ' · ', 1, #habilidades - 1) .. ' y ' .. habilidades[#habilidades])
        table.insert(lineas, 1, { #habilidades == 1 and 'Nueva en el maestro' or 'Nuevas en el maestro', valor })
    end
    local zonas = modules.game_zonas
    local region = zonas and zonas.regionNueva and zonas.regionNueva(antes, despues)
    if region then
        table.insert(lineas, { 'Región a tu nivel', region })
    end
    return lineas
end

-- «{etiqueta: , gris}{valor, claro}»: las comas del valor romperían el formato, se cambian por «·».
local function coloreado(etiqueta, valor)
    valor = tostring(valor or ''):gsub(',', ' ·'):gsub('[{}]', '')
    if valor == '' then return '{' .. etiqueta .. ', ' .. C.text2 .. '}' end
    return '{' .. etiqueta .. ':  , ' .. C.text2 .. '}{' .. valor .. ', ' .. C.text .. '}'
end

local function mostrarNivel(antes, despues)
    local b = crearBanner()
    if not b then return end
    local lineas = novedadesDe(antes, despues)
    b.arriba:setText(despues - antes > 1 and ('Subiste ' .. (despues - antes) .. ' niveles') or 'Subiste de nivel')
    b.nivel:setText('Nivel ' .. despues)
    b.lineas:destroyChildren()
    local widgets = {}
    for i, l in ipairs(lineas) do
        local w = g_ui.createWidget('NivelLinea', b.lineas)
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
        w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        w:addAnchor(AnchorRight, 'parent', AnchorRight)
        w:setMarginTop((i - 1) * 18)
        w:setColoredText(coloreado(l[1], l[2]))
        w:setOpacity(0)
        table.insert(widgets, w)
    end
    local n = #widgets
    -- ancho: el de la línea más larga + 32, entre B_ANCHO_MIN y B_ANCHO_MAX
    local ancho = B_ANCHO_MIN
    for _, w in ipairs(widgets) do ancho = math.max(ancho, w:getTextSize().width + 32) end
    b:setWidth(math.min(ancho, B_ANCHO_MAX))
    b.separador:setVisible(n > 0)
    b.lineas:setVisible(n > 0)
    b.lineas:setHeight(math.max(1, n * 18))
    -- 16 arriba + etiqueta 14 + 4 + nivel 30 + (12 + separador + 12 + líneas) + 16 abajo
    b:setHeight(16 + 14 + 4 + 30 + (n > 0 and (12 + 1 + 12 + n * 18) or 0) + 16)
    local t = ahora()
    bannerEstado = { inicio = t, hasta = t + B_QUIETO + B_POR_LINEA * n + B_ENTRA, lineas = widgets }
    b:setOpacity(0)
    b.separador:setWidth(1)
    b:show()
    colocarBanner(B_DESLIZA)
    b:raise()
    sonar()
    pararBanner()
    pasoBanner()
    -- lo nuevo también queda en la consola, en una línea por novedad
    local consola = modules.game_console
    if consola and consola.addText then
        for _, l in ipairs(lineas) do
            if l[1]:find('^Habilidad') or l[1]:find('^Región') then
                pcall(consola.addText, l[1] .. ': ' .. l[2] .. '.', { color = C.accent }, tr('Server Log'))
            end
        end
    end
end

-- Tarjetas de habilidad -------------------------------------------------------------------------------------------------

local function base()
    local m = modules.game_interface.getMapPanel()
    local r = m:getRect()
    return r.x + r.width - T_MARGEN, r.y + math.floor(r.height * T_ALTURA)
end

local function pasoTarjetas()
    local ok, err = pcall(function()
        tarjetasEvento = nil
        if #tarjetas == 0 then return end
        local t = ahora()
        local derecha, y = base()
        for i = #tarjetas, 1, -1 do
            local a = tarjetas[i]
            if t >= a.hasta then
                a.widget:destroy()
                table.remove(tarjetas, i)
            end
        end
        for _, a in ipairs(tarjetas) do
            local w = a.widget
            local e, quedan = t - a.inicio, a.hasta - t
            local op, dx = 1, 0
            if e < T_ENTRA then
                local k = salida(e / T_ENTRA)
                op, dx = k, math.floor(T_DESLIZA * (1 - k))
            elseif quedan < T_SALE then
                op = math.max(0, quedan / T_SALE)
            end
            w:setOpacity(op)
            -- la posición vertical se desliza hacia su hueco (cuando entra otra arriba, las demás bajan sin saltar)
            local destino = y
            a.y = a.y and (a.y + (destino - a.y) * 0.35) or destino
            if math.abs(a.y - destino) < 0.5 then a.y = destino end
            w:setPosition({ x = derecha - w:getWidth() + dx, y = math.floor(a.y + 0.5) })
            y = y + w:getHeight() + T_HUECO
        end
        if #tarjetas > 0 then
            tarjetasEvento = scheduleEvent(pasoTarjetas, PASO)
        end
    end)
    if not ok then registrarError(err) end
end

local function pintarTarjeta(a)
    local w = a.widget
    local nombre = table.concat(a.nombres, ' · ')
    local subidas = a.nivel - a.desde
    if subidas > 1 then
        w.nombre:setColoredText('{' .. nombre .. ', ' .. C.text .. '}{  +' .. subidas .. ', ' .. C.text2 .. '}')
    else
        w.nombre:setText(nombre)
    end
    w.valor:setText(tostring(a.nivel))
    local ancho = 12 + w.nombre:getWidth() + 24 + w.etiqueta:getWidth() + 4 + w.valor:getWidth() + 12
    w:setWidth(math.max(208, ancho))
end

-- Una tarjeta por subida. Si la misma habilidad vuelve a subir mientras se ve, se actualiza («+2»). Si varias suben al
-- mismo nivel a la vez (el Guardián sube espada, hacha, maza y escudo juntos cada 10 niveles), van en UNA tarjeta.
local function mostrarHabilidad(nombre, nivel)
    local clave = nombre:lower()
    local t = ahora()
    for _, a in ipairs(tarjetas) do
        if a.claves[clave] and t < a.hasta - T_SALE then
            a.nivel = math.max(a.nivel, nivel)
            pintarTarjeta(a)
            a.hasta = t + T_QUIETO
            return
        end
    end
    for _, a in ipairs(tarjetas) do
        if t - a.creada < JUNTAS and a.nivel == nivel and a.desde == nivel - 1 and #a.nombres < 4 then
            a.claves[clave] = true
            table.insert(a.nombres, nombre)
            pintarTarjeta(a)
            return
        end
    end
    local w = g_ui.createWidget('HabilidadAviso', g_ui.getRootWidget())
    w:setOpacity(0)
    local a = { widget = w, claves = { [clave] = true }, nombres = { nombre }, nivel = nivel, desde = nivel - 1,
        creada = t, inicio = t, hasta = t + T_QUIETO }
    pintarTarjeta(a)
    table.insert(tarjetas, 1, a)
    while #tarjetas > MAX_TARJETAS do
        table.remove(tarjetas).widget:destroy()
    end
    -- las que llegan juntas salen escalonadas, no de golpe
    for i, b in ipairs(tarjetas) do
        if b ~= a and t - b.creada < JUNTAS then a.inicio = t + 80 * i break end
    end
    if not tarjetasEvento then pasoTarjetas() end
end

-- Entrada desde game_textmessage ----------------------------------------------------------------------------------------

local function primero(patrones, text)
    for _, p in ipairs(patrones) do
        local a, b = text:match(p)
        if a then return a, b end
    end
end

local function retenerTalento(text, etiqueta, valor)
    local n = { t = ahora(), tipo = 'talento', etiqueta = etiqueta, valor = valor }
    table.insert(novedades, n)
    scheduleEvent(function()
        if not n.usada then -- no vino un nivel detrás: tarjeta normal
            n.usada = true
            local tm = modules.game_textmessage
            if tm and tm.probarAviso then tm.probarAviso('sistema', text) end
        end
    end, RETENER)
end

local function interceptarSinProteger(text)
    local antes, despues = primero(NIVEL, text)
    if antes then
        antes, despues = tonumber(antes), tonumber(despues)
        if despues > antes then
            mostrarNivel(antes, despues)
            return true
        end
        return false
    end
    local magia = primero(MAGIA, text)
    if magia then
        mostrarHabilidad('Nivel mágico', tonumber(magia))
        return true
    end
    local nombre, nivel = primero(HABILIDAD, text)
    if nombre then
        nombre = INGLES[nombre:lower()] or nombre
        mostrarHabilidad(mayuscula(nombre), tonumber(nivel))
        return true
    end
    for _, t in ipairs(TALENTOS) do
        if text:find(t[1]) then
            retenerTalento(text, t[2], t[3])
            return true
        end
    end
    return false
end

-- true = este módulo se encarga de lo que se ve en pantalla (la consola la sigue escribiendo game_textmessage).
function interceptar(text)
    if type(text) ~= 'string' or not g_game.isOnline() then return false end
    local ok, r = pcall(interceptarSinProteger, text)
    if not ok then
        registrarError(r)
        return false
    end
    return r
end

local function alSubirBase(nombre, nuevo, viejo)
    if ahora() < desde or not nuevo or not viejo or nuevo <= viejo then return end
    local ok, err = pcall(mostrarHabilidad, nombre, nuevo)
    if not ok then registrarError(err) end
end

local function onBaseSkillChange(player, skill, nuevo, viejo)
    if NOMBRES[skill] then alSubirBase(NOMBRES[skill], nuevo, viejo) end
end

local function onBaseMagicLevelChange(player, nuevo, viejo)
    alSubirBase('Nivel mágico', nuevo, viejo)
end

local function onOpcode(protocol, opcode, buffer)
    local ok, err = pcall(function()
        local nivel, lista = buffer:match('^N|(%d+)|(.*)$')
        if not nivel or lista == '' then return end
        local nombres = {}
        for x in lista:gmatch('[^~]+') do table.insert(nombres, x) end
        table.insert(novedades, { t = ahora(), tipo = 'habilidades', nivel = tonumber(nivel), lista = nombres })
    end)
    if not ok then registrarError(err) end
end

-- Para probar desde la terminal:
--   modules.game_avances.probar('\161Subiste del nivel 14 al nivel 15!')
--   modules.game_avances.probarOpcode('N|15|Grito de Guerra')
function probar(text)
    return interceptar(text)
end

function probarOpcode(buffer)
    onOpcode(nil, OPCODE, buffer)
end

local function limpiar()
    pararBanner()
    bannerEstado = nil
    if banner and not banner:isDestroyed() then banner:hide() end
    if tarjetasEvento then removeEvent(tarjetasEvento) tarjetasEvento = nil end
    for _, a in ipairs(tarjetas) do a.widget:destroy() end
    tarjetas = {}
    novedades = {}
end

function avancesController:onInit()
    g_ui.importStyle('avances')
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    connect(LocalPlayer, { onBaseSkillChange = onBaseSkillChange, onBaseMagicLevelChange = onBaseMagicLevelChange })
    desde = ahora() + QUIETO_ENTRAR
end

function avancesController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(LocalPlayer, { onBaseSkillChange = onBaseSkillChange, onBaseMagicLevelChange = onBaseMagicLevelChange })
    limpiar()
    if banner and not banner:isDestroyed() then banner:destroy() end
    banner = nil
end

function avancesController:onGameStart()
    limpiar()
    desde = ahora() + QUIETO_ENTRAR
end

function avancesController:onGameEnd()
    limpiar()
end
