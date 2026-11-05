-- OT-MMO: anuncios del servidor. Solo pinta: el servidor (server/scripts/anuncios.lua) decide qué, a quién y cuándo.
-- Opcode extendido 147:
--   cliente -> servidor «H»   al entrar: «tengo game_anuncios» (a los clientes viejos el servidor les manda texto).
--   servidor -> cliente «N|id|tipo|duración_s|cuenta_s|sonido|título|texto»   tipo: aviso, evento, mantenimiento,
--                             celebracion. cuenta_s = segundos RESTANTES de la cuenta atrás (0 = sin ella): el fin se
--                             calcula con el reloj local al recibir (como game_avisos).
-- Banner arriba al centro del mapa (anuncios.otui). Uno a la vez; cola por prioridad (mantenimiento > evento > aviso >
-- celebración) y luego llegada, máx. 5. Mantenimiento con cuenta atrás: si quedan más de 60 s se muestra «duración» s y
-- vuelve a salir en las marcas 60/30/15/10/5/3/2/1 min; en el último minuto queda fijo hasta 0. Cada anuncio se copia
-- también en la pestaña «Server Log» del chat (con el color del tipo). Suena al aparecer (data/sounds/anuncios/*.ogg).
-- Todo en pcall: un error aquí no puede cortar nada más (lección de game_zonas).
local OPCODE = 147
local PASO = 30
local ENTRA, SALE = 250, 300 -- ms de la entrada (baja 24 px + fundido) y de la salida (sube + fundido)
local MARGEN = 16 -- px bajo el borde de arriba del mapa
local DESLIZA = 24
local ANCHO_TEXTO = 488 -- 520 - 2 x 16
local MAX_COLA = 5
local MARCAS = { 3600, 1800, 900, 600, 300, 180, 120, 60 } -- segundos antes del fin (60 = queda fijo)
local GRACIA = 3 -- s que queda en «00:00» antes de irse

local C = OtmmoTheme.color
-- etiqueta, color de etiqueta / barra / cuenta, color del borde, prioridad, color en el chat
local TIPOS = {
    mantenimiento = { 'Mantenimiento', C.errorText, C.hp .. 'B3', 4 },
    evento = { 'Evento', C.accent, C.accent .. '99', 3 },
    aviso = { 'Aviso', C.text, C.text2 .. '99', 2 },
    celebracion = { 'Celebración', C.accent, C.accent .. '99', 1 },
}

anunciosController = Controller:new()

local banner = nil
local cola = {}        -- { id, tipo, dur, fin (ms locales o nil), sonido, titulo, texto, llegada }
local actual = nil     -- el que se ve: { a = anuncio, inicio, hasta (ms), fijo }
local animacion = nil
local marcas = {}      -- [id] = { eventos }
local llegada = 0

local function ahora()
    return g_clock.millis()
end

local function mmss(ms)
    local s = math.max(0, math.ceil(ms / 1000))
    return string.format('%02d:%02d', math.floor(s / 60), s % 60)
end

local function sonar(sonido)
    if not sonido or sonido == '' or not g_sounds then return end
    pcall(function()
        local canal = g_sounds.getChannel(SoundChannels.SoundUI)
        if canal then canal:play('/sounds/anuncios/' .. sonido .. '.ogg', 0, 1.0, 1.0) end
    end)
end

local function alChat(a)
    local t = TIPOS[a.tipo]
    local consola = modules.game_console
    if not (t and consola and consola.addText) then return end
    local texto = '[' .. t[1] .. '] ' .. a.titulo .. (a.texto ~= '' and (': ' .. a.texto) or '')
    pcall(consola.addText, texto, { color = t[2] }, tr('Server Log'))
end

-- Líneas que ocupa el texto a ANCHO_TEXTO (2 o 3 como mucho; 160 caracteres caben en 2-3).
local function lineas(w, texto)
    if texto == '' then return 0 end
    w:setTextWrap(false)
    w:setText(texto)
    local ancho = w:getTextSize().width
    w:setTextWrap(true)
    return math.max(1, math.min(3, math.ceil(ancho / ANCHO_TEXTO)))
end

local function pintar(a)
    local t = TIPOS[a.tipo] or TIPOS.aviso
    banner.tipo:setText(t[1])
    banner.tipo:setColor(t[2])
    banner:setBorderColor(t[3])
    banner.barra:setBackgroundColor(t[2])
    banner.titulo:setText(a.titulo)
    local n = lineas(banner.texto, a.texto)
    banner.texto:setText(a.texto)
    banner.texto:setVisible(n > 0)
    banner.texto:setHeight(n * 17)
    banner:setHeight(12 + 14 + 2 + 22 + (n > 0 and (4 + n * 17) or 0) + 14)
    banner.cuenta:setVisible(a.fin ~= nil)
end

local function parar()
    removeEvent(animacion)
    animacion = nil
end

local siguiente -- adelante

local function paso()
    local ok, err = pcall(function()
        if not (banner and actual) then return end
        local t = ahora()
        local e = t - actual.inicio
        local a = actual.a
        local quedan = actual.hasta - t
        local total = actual.hasta - actual.inicio
        -- entrada / salida: margen y opacidad
        if e < ENTRA then
            local k = e / ENTRA
            k = 1 - (1 - k) * (1 - k) -- ease-out
            banner:setOpacity(k)
            banner:setMarginTop(MARGEN - DESLIZA * (1 - k))
        elseif quedan < SALE then
            local k = math.max(0, quedan / SALE)
            banner:setOpacity(k)
            banner:setMarginTop(MARGEN - DESLIZA * (1 - k))
        else
            banner:setOpacity(1)
            banner:setMarginTop(MARGEN)
        end
        if a.fin then
            banner.cuenta:setText(mmss(a.fin - t))
        end
        banner.barra:setWidth(math.max(0, math.floor(518 * math.max(0, quedan) / math.max(1, total))))
        if quedan <= 0 then
            banner:hide()
            actual = nil
            animacion = nil
            return siguiente()
        end
        animacion = scheduleEvent(paso, PASO)
    end)
    if not ok then
        ultimoError = tostring(err) -- visible desde la terminal: modules.game_anuncios.ultimoError
        g_logger.error('[game_anuncios] ' .. tostring(err))
        actual = nil
        if banner then banner:hide() end
    end
end

local function mostrar(a)
    pintar(a)
    local t = ahora()
    local hasta = t + a.dur * 1000
    if a.fin then
        local quedan = a.fin - t
        if quedan <= 60500 then -- último minuto: fijo hasta el final
            hasta = a.fin + GRACIA * 1000
        else
            hasta = math.min(hasta, a.fin)
        end
    end
    actual = { a = a, inicio = t, hasta = hasta }
    banner:setOpacity(0)
    banner:setMarginTop(MARGEN - DESLIZA)
    banner:show()
    banner:raise()
    sonar(a.sonido)
    parar()
    paso()
end

-- El de más prioridad; a igual prioridad, el que llegó antes.
siguiente = function()
    if actual or not banner then return end
    local mejor, i = nil, nil
    for k, a in ipairs(cola) do
        local p = (TIPOS[a.tipo] or TIPOS.aviso)[4]
        if not mejor or p > (TIPOS[mejor.tipo] or TIPOS.aviso)[4] or (p == (TIPOS[mejor.tipo] or TIPOS.aviso)[4] and a.llegada < mejor.llegada) then
            mejor, i = a, k
        end
    end
    if not mejor then return end
    table.remove(cola, i)
    if mejor.fin and mejor.fin + GRACIA * 1000 <= ahora() then
        return siguiente() -- su cuenta atrás ya terminó mientras esperaba
    end
    mostrar(mejor)
end

local function encolar(a)
    llegada = llegada + 1
    a.llegada = llegada
    -- el mismo anuncio (una marca de la cuenta atrás) no se apila dos veces
    for k, b in ipairs(cola) do
        if b.id == a.id then table.remove(cola, k) break end
    end
    if actual and actual.a.id == a.id then
        actual.a.fin = a.fin
        return
    end
    table.insert(cola, a)
    if #cola > MAX_COLA then -- se va el más viejo de menor prioridad
        local peor, j = nil, nil
        for k, b in ipairs(cola) do
            local p = (TIPOS[b.tipo] or TIPOS.aviso)[4]
            if not peor or p < peor[1] or (p == peor[1] and b.llegada < peor[2]) then
                peor, j = { p, b.llegada }, k
            end
        end
        table.remove(cola, j)
    end
    siguiente()
end

-- Marcas de la cuenta atrás: el banner vuelve a salir en cada una (la de 60 s queda fija hasta el final).
local function programarMarcas(a)
    for _, ev in ipairs(marcas[a.id] or {}) do removeEvent(ev) end
    marcas[a.id] = {}
    local quedan = (a.fin - ahora()) / 1000
    for _, m in ipairs(MARCAS) do
        if quedan - m > a.dur + 1 then
            table.insert(marcas[a.id], scheduleEvent(function()
                local copia = {}
                for k, v in pairs(a) do copia[k] = v end
                pcall(encolar, copia)
            end, math.floor((quedan - m) * 1000)))
        end
    end
end

local function recibir(buffer)
    local id, tipo, dur, cuenta, sonido, titulo, texto = buffer:match('^N|(%d+)|(%a+)|(%d+)|(%d+)|(%a*)|([^|]*)|?(.*)$')
    if not id then return end
    local a = { id = tonumber(id), tipo = TIPOS[tipo] and tipo or 'aviso', dur = math.max(5, math.min(30, tonumber(dur))),
        sonido = sonido, titulo = titulo, texto = texto or '' }
    cuenta = tonumber(cuenta)
    if cuenta > 0 then
        a.fin = ahora() + cuenta * 1000
    end
    alChat(a)
    encolar(a)
    if a.fin then programarMarcas(a) end
end

local function onOpcode(protocol, opcode, buffer)
    local ok, err = pcall(recibir, buffer)
    if not ok then
        ultimoError = tostring(err)
        g_logger.error('[game_anuncios] ' .. tostring(err))
    end
end

-- Para pruebas desde la terminal: modules.game_anuncios.probar('N|1|evento|8|0|cuerno|Título|Texto')
function probar(buffer)
    onOpcode(nil, OPCODE, buffer)
end

local function limpiar()
    parar()
    actual = nil
    cola = {}
    for _, evs in pairs(marcas) do
        for _, ev in ipairs(evs) do removeEvent(ev) end
    end
    marcas = {}
    if banner then banner:hide() end
end

function anunciosController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function anunciosController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    limpiar()
    if banner then banner:destroy() banner = nil end
end

function anunciosController:onGameStart()
    if not banner then
        g_ui.importStyle('anuncios')
        local m = modules.game_interface.getMapPanel()
        banner = g_ui.createWidget('AnuncioBanner', m)
        banner:addAnchor(AnchorTop, 'parent', AnchorTop)
        banner:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        banner:setMarginTop(MARGEN)
    end
    limpiar()
    -- Se avisa un poco después de entrar: lo que se manda en el primer instante del login puede perderse.
    scheduleEvent(function()
        local protocol = g_game.getProtocolGame()
        if protocol then protocol:sendExtendedOpcode(OPCODE, 'H') end
    end, 1000)
end

function anunciosController:onGameEnd()
    limpiar()
end
