-- VALDREN: versión del cliente y actualización obligatoria. Servidor: server/scripts/version_cliente.lua (opcode 195).
--
-- La versión («2026.11.11-6922fe5»: día de publicación + commit corto del cliente) la escriben scripts/build-web.sh y
-- scripts/publicar-windows.sh en /data/version.txt (ignorado en git). Sin el archivo (compilado a mano) se manda
-- «sin-sello». Se enseña abajo a la derecha del login y de la lista de personajes, y al pie de Opciones.
--
-- Opcode 195 (ver el servidor): al entrar se manda «V|version|plataforma» (web | escritorio). Si la versión ya no es
-- la que se publica, el servidor manda la cuenta atrás («A|segundos|motivo»), la espera por combate o mazmorra
-- («E|segundos»), la anulación («C») y la salida («S»), y saca al personaje con un logout normal.
--
-- Actualizar: en Windows se cierra el juego (el launcher baja la versión nueva al abrirlo). En el navegador se deja
-- /actualizar.txt en el directorio de escritura (/user/.otclient); el shell de la página (browser/shell.html) lo
-- recoge, vacía la copia del paquete guardada en IndexedDB (EM_PRELOAD_CACHE) y recarga. Si a los 5 s sigue aquí,
-- g_app.exit(), que en el navegador también recarga la página.
-- Archivo en cp1252, como el resto de módulos.

local OPCODE = 195
local ARCHIVO = '/data/version.txt'
local ORDEN_WEB = '/actualizar.txt'

local version = nil
local etiqueta, etiquetaOpciones, aviso, ventana = nil, nil, nil, nil
local cuenta = nil -- { fin, motivo, esperando, tope } (ms de g_clock.millis)
local reloj = nil
local actualizarAlSalir = false
local eventos = {}

local function leerVersion()
    if not g_resources.fileExists(ARCHIVO) then -- sin excepción nativa si falta (LuaJIT/Win64)
        return nil
    end
    local ok, v = pcall(g_resources.readFileContents, ARCHIVO)
    v = ok and type(v) == 'string' and v:match('^%s*([%w%.%-_]+)') or nil
    return v and #v <= 40 and v or nil
end

local function esWeb()
    return g_platform.isBrowser()
end

function getVersion()
    return version
end

local function textoVersion()
    return version and ('Valdren ' .. version) or 'Valdren (sin versión: compilado a mano)'
end

local function programar(f, ms)
    local e
    e = scheduleEvent(function()
        table.removevalue(eventos, e)
        f()
    end, ms)
    table.insert(eventos, e)
end

local function mmss(ms)
    local s = math.max(0, math.ceil(ms / 1000))
    return string.format('%d:%02d', math.floor(s / 60), s % 60)
end

local function enviarVersion()
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, 'V|' .. (version or 'sin-sello') .. '|' .. (esWeb() and 'web' or 'escritorio'))
    end
end

-- -- Actualizar -------------------------------------------------------------------------------------------------------
function actualizar()
    if esWeb() then
        pcall(g_resources.writeFileContents, ORDEN_WEB, version or 'sin-sello')
        programar(function() g_app.exit() end, 5000)
    else
        g_app.exit()
    end
end

-- Botón del aviso: primero un logout normal (el servidor no lo deja en combate); al salir del juego, se actualiza.
function actualizarAhora()
    if g_game.isOnline() then
        actualizarAlSalir = true
        g_game.safeLogout()
    else
        actualizar()
    end
end

-- -- Aviso con cuenta atrás (arriba al centro del mapa) ---------------------------------------------------------------
local function quitarAviso()
    if reloj then
        removeEvent(reloj)
        reloj = nil
    end
    if aviso then
        aviso:destroy()
        aviso = nil
    end
end

local function pintar()
    if not aviso or not cuenta then
        return
    end
    local t = g_clock.millis()
    if cuenta.esperando then
        aviso.titulo:setText('Valdren se actualizó')
        aviso.linea:setText('Saldrás al acabar el combate o la mazmorra (máx. ' .. mmss(cuenta.tope - t) .. ').')
    elseif cuenta.motivo == 'entrada' then
        aviso.titulo:setText('Hay una versión nueva de Valdren')
        aviso.linea:setText('Saldrás en ' .. mmss(cuenta.fin - t) .. ' para actualizar el juego.')
    else
        aviso.titulo:setText('Valdren se actualizó')
        aviso.linea:setText('Tienes ' .. mmss(cuenta.fin - t) .. ' para terminar lo que estás haciendo.')
    end
end

local function mostrarAviso()
    if not aviso then
        local raiz = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
        if not raiz then
            return
        end
        aviso = g_ui.createWidget('VersionAviso', raiz)
        aviso.titulo = aviso:getChildById('titulo')
        aviso.linea = aviso:getChildById('linea')
        aviso:getChildById('boton'):setText(esWeb() and 'Actualizar ahora' or 'Cerrar el juego')
    end
    aviso:raise()
    pintar()
    if not reloj then
        reloj = cycleEvent(pintar, 250)
    end
end

-- -- Ventana final (se queda encima de la lista de personajes) ----------------------------------------------------------
local function cerrarVentana()
    if ventana then
        ventana:destroy()
        ventana = nil
    end
end

local function mostrarVentana()
    if ventana then
        return
    end
    local botones
    if esWeb() then
        botones = { { text = 'Actualizar ahora', callback = function() cerrarVentana(); actualizar() end },
                    { text = 'Más tarde', callback = cerrarVentana } }
    else
        botones = { { text = 'Cerrar el juego', callback = function() cerrarVentana(); actualizar() end },
                    { text = 'Más tarde', callback = cerrarVentana } }
    end
    local texto = esWeb() and 'Hay una versión nueva de Valdren. Pulsa «Actualizar ahora» para cargarla.'
                          or 'Hay una versión nueva de Valdren. Cierra y vuelve a abrir el juego.'
    ventana = displayGeneralBox('Actualización de Valdren', texto, botones, botones[1].callback, cerrarVentana)
end

-- La lista de personajes vuelve DESPUÉS de salir del juego (y encima de todo): la ventana se sube otra vez.
local function subirVentana()
    for _, ms in ipairs({ 50, 400, 1200 }) do
        programar(function()
            if ventana then
                ventana:raise()
                ventana:focus()
            end
        end, ms)
    end
end

-- -- Opcode -------------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    local tipo = buffer:sub(1, 1)
    if tipo == '?' then
        enviarVersion()
    elseif tipo == 'A' then
        local s, motivo = buffer:match('^A|(%d+)|(%a+)$')
        if s then
            cuenta = { fin = g_clock.millis() + tonumber(s) * 1000, motivo = motivo, esperando = false }
            mostrarAviso()
        end
    elseif tipo == 'E' then
        local s = buffer:match('^E|(%d+)$')
        if s and cuenta then
            cuenta.esperando = true
            cuenta.tope = g_clock.millis() + tonumber(s) * 1000
            mostrarAviso()
        end
    elseif tipo == 'C' then
        cuenta = nil
        quitarAviso()
    elseif tipo == 'S' then
        cuenta = nil
        quitarAviso()
        mostrarVentana()
    end
end

local function alEntrar()
    actualizarAlSalir = false
    enviarVersion()
end

local function alSalir()
    cuenta = nil
    quitarAviso()
    subirVentana()
    if actualizarAlSalir then
        actualizarAlSalir = false
        actualizar()
    end
end

-- -- Etiquetas --------------------------------------------------------------------------------------------------------
local function ponerEtiquetas()
    local fondo = modules.client_background and modules.client_background.getBackground and modules.client_background.getBackground()
    if fondo and not etiqueta then
        etiqueta = g_ui.createWidget('VersionEtiqueta', fondo)
        etiqueta:setText(textoVersion())
    end
    local opciones = rootWidget:recursiveGetChildById('optionsWindow')
    if opciones and not etiquetaOpciones and opciones:getChildById('buttonShowAdvancedOptions') then
        etiquetaOpciones = g_ui.createWidget('VersionOpciones', opciones)
        etiquetaOpciones:setText(textoVersion())
    end
end

function init()
    version = leerVersion()
    g_ui.importStyle('client_version')
    ponerEtiquetas()
    addEvent(ponerEtiquetas) -- Opciones puede crear su ventana después
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    connect(g_game, { onGameStart = alEntrar, onGameEnd = alSalir })
    if g_game.isOnline() then -- recargado a mitad de partida
        alEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = alEntrar, onGameEnd = alSalir })
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    for _, e in ipairs(eventos) do
        removeEvent(e)
    end
    eventos = {}
    quitarAviso()
    cerrarVentana()
    for _, w in ipairs({ etiqueta, etiquetaOpciones }) do
        if w and not w:isDestroyed() then
            w:destroy()
        end
    end
    etiqueta, etiquetaOpciones = nil, nil
end
