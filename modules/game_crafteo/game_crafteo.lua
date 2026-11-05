-- OT-MMO: ventana de crafteo de las estaciones de Refugio. Solo muestra y pide: el servidor
-- (server/scripts/crafteo/crafteo.lua) valida, quita materiales y crea el objeto. Opcode extendido 103:
--   «R|profesion|nombre|nivel|xp|xpNivel|xpSiguiente|r1~r2~...»
--   receta: id^nombre^nivel^resultado^cantidad^ingredientes^xp^equipo^nivelPj^calidadMin^indice^tramo (los cuatro últimos y el
--   nombre de cada ingrediente «id:necesita:tiene:nombre», desde el 27-oct; con un servidor viejo faltan y no pasa nada)
--   El cliente envía «F|receta|veces» (saltar el minijuego) o «M|receta|veces|asistido» (jugarlo).
--   Minijuegos (5-nov, vault OT-MMO/crafteo/minijuegos.md): «S|receta|juego|golpes|lead|pausa|asistido|tol100|tol0|
--   periodo:centro~...» empieza; el cliente juega la escena y manda «K|n|ms» en cada golpe y «G|ms,...» al final
--   (ms desde que llegó «S»); «X» salta a mitad. El servidor valida los tiempos, puntúa y responde «T|puntos|banda|motivo».
--   Profesión (30-oct): «P|modo|precio|actual|clave^nombre^nivel^resumen~...» abre la ventana de profesión
--   (profesion.otui); el cliente envía «E|clave» (elegir o conservar) o «C|clave» (cambiar con Telmo).
local OPCODE = 103
-- Nombres en español de los materiales (los de Tibia vienen en inglés).
local NOMBRES = { [5880] = 'Mineral de hierro', [5901] = 'Madera', [3736] = 'Hierba estrella', [3115] = 'Hueso',
                  [3110] = 'Lingote de hierro', [5941] = 'Mango', [5878] = 'Cuero', [3577] = 'Carne' }

crafteoController = Controller:new()

local ventana = nil
local recetas = {}
local nivelOficio = 1
local elegida = nil
local oficio = nil
-- Oficios con minijuego (el servidor decide igual: si no lo tiene, fabrica normal). Piloto: Herrería.
local CON_JUEGO = { herreria = true }

local function nivelPj()
    local p = g_game.getLocalPlayer()
    return p and p:getLevel() or 999 -- sin personaje (capturas de prueba) no se bloquea: el servidor valida igual
end

-- Rótulo del tramo de una receta (la lista va agrupada).
local function tramo(r)
    if r.tramo ~= '' then
        return r.tramo
    elseif r.indice >= 110 then
        return 'Índice 110 · personaje 100'
    elseif r.pj >= 90 then
        return 'Umbral de Brasa · personaje 90'
    end
    return 'Oficio 1-20'
end

local function nombreDe(id, nombre)
    if nombre and nombre ~= '' then
        return nombre
    end
    if NOMBRES[id] then
        return NOMBRES[id]
    end
    local t = g_things.getThingType(id, ThingCategoryItem)
    return t and t:getName() ~= '' and t:getName() or 'objeto'
end

local function puede(r)
    if nivelOficio < r.nivel or nivelPj() < r.pj then
        return false
    end
    for _, i in ipairs(r.ing) do
        if i.tiene < i.necesita then
            return false
        end
    end
    return true
end

local function mostrar(r)
    if not ventana or not r then
        return
    end
    elegida = r
    local d = ventana.detalle
    d.marco.resultado:setItemId(r.resultado)
    d.marco.resultado:setItemCount(r.cantidad)
    d.nombre:setText(r.nombre)
    local bloqueada = nivelOficio < r.nivel or nivelPj() < r.pj
    local req = string.format('Oficio %d', r.nivel)
    if r.pj > 0 then
        req = req .. string.format(' · personaje %d', r.pj)
    end
    d.requisito:setText(req .. string.format(' · +%d de experiencia', r.xp))
    d.requisito:setColor(bloqueada and OtmmoTheme.color.errorText or OtmmoTheme.color.text2)
    local calidad = ''
    if r.equipo and r.calidadMin >= 2 then
        calidad = 'Sale poco común, rara o épica. Mejora con tu oficio.'
    elseif r.equipo then
        calidad = 'Sale con calidad: común, poco común, rara o épica. Mejora con tu oficio.'
    end
    if r.indice > 0 then
        calidad = calidad .. string.format(' Índice de objeto %d.', r.indice)
    end
    local conJuego = CON_JUEGO[oficio] and r.equipo
    if conJuego then
        calidad = calidad .. ' Minijuego \171Al rojo\187: jugar mejor sube la calidad.'
    end
    d.calidad:setText(calidad)
    ventana.opcionesJuego:setVisible(conJuego and true or false)
    d.ingredientes:destroyChildren()
    for _, i in ipairs(r.ing) do
        local fila = g_ui.createWidget('FilaIngrediente', d.ingredientes)
        fila.icono:setItemId(i.id)
        fila.nombre:setText(nombreDe(i.id, i.nombre))
        fila.cuenta:setText(string.format('%d / %d', i.tiene, i.necesita))
        fila.cuenta:setColor(i.tiene >= i.necesita and OtmmoTheme.color.ok or OtmmoTheme.color.errorText)
    end
    local ok = puede(r)
    ventana.botones.uno:setEnabled(ok)
    ventana.botones.cinco:setEnabled(ok)
end

local function abrir(partes)
    oficio = partes[2]
    nivelOficio = tonumber(partes[4]) or 1
    local xp, xpNivel, xpSig = tonumber(partes[5]) or 0, tonumber(partes[6]) or 0, tonumber(partes[7]) or 1
    recetas = {}
    for _, fila in ipairs((partes[8] or ''):split('~')) do
        local f = fila:split('^')
        if #f >= 8 then
            local r = { id = tonumber(f[1]), nombre = f[2], nivel = tonumber(f[3]), resultado = tonumber(f[4]),
                        cantidad = tonumber(f[5]), xp = tonumber(f[7]), equipo = f[8] == '1', pj = tonumber(f[9]) or 0,
                        calidadMin = tonumber(f[10]) or 1, indice = tonumber(f[11]) or 0, tramo = f[12] or '', ing = {} }
            for _, par in ipairs(f[6]:split(',')) do
                local id, necesita, tiene, nombre = par:match('^(%d+):(%d+):(%d+):?(.*)$')
                if id then
                    r.ing[#r.ing + 1] = { id = tonumber(id), necesita = tonumber(necesita), tiene = tonumber(tiene), nombre = nombre }
                end
            end
            recetas[#recetas + 1] = r
        end
    end

    if not ventana then
        g_ui.importStyle('/game_viaje/valdren') -- marco y estilos VALDREN (modules/game_viaje/valdren.otui)
        ventana = g_ui.displayUI('crafteo')
        OtmmoVentanas.recordar(ventana, 'crafteo') -- posición entre sesiones (fase 4)
        ventana.opcionesJuego.saltar:setChecked(g_settings.getBoolean('crafteo-saltar'))
        ventana.opcionesJuego.asistido:setChecked(g_settings.getBoolean('crafteo-asistido'))
        connect(ventana, { onKeyDown = teclaJuego })
    end
    ventana:setText(partes[3] or 'Crafteo')
    ventana:show()
    ventana:raise()
    ventana:focus()
    ventana.oficio:setText(string.format('%s · nivel %d', partes[3] or '', nivelOficio))
    local frac = xpSig > xpNivel and math.max(0, math.min(1, (xp - xpNivel) / (xpSig - xpNivel))) or 1
    ventana.barra.fill:setWidth(math.max(1, math.floor((ventana.barra:getWidth() - 2) * frac)))
    ventana.xpTexto:setText(string.format('%d / %d', xp, xpSig))

    local lista = ventana.lista
    lista:destroyChildren()
    local foco, primeraFila, rotulo = nil, nil, nil
    for _, r in ipairs(recetas) do
        if tramo(r) ~= rotulo then
            rotulo = tramo(r)
            g_ui.createWidget('FilaTramo', lista):setText(rotulo)
        end
        local fila = g_ui.createWidget('FilaReceta', lista)
        primeraFila = primeraFila or fila
        fila.icono:setItemId(r.resultado)
        fila.nombre:setText(r.nombre)
        fila.nivel:setText('Nivel ' .. r.nivel)
        if nivelOficio < r.nivel or nivelPj() < r.pj then
            fila.nivel:setText(nivelOficio < r.nivel and ('Requiere oficio ' .. r.nivel) or ('Requiere personaje ' .. r.pj))
            fila.nombre:setColor(OtmmoTheme.color.textDisabled)
            fila.icono:setOpacity(0.4)
        elseif not puede(r) then
            fila.nivel:setText('Nivel ' .. r.nivel .. ' · faltan materiales')
        end
        fila.onFocusChange = function(w, focused)
            if focused then
                mostrar(r)
            end
        end
        if elegida and elegida.id == r.id then
            foco = fila
        end
    end
    local primero = foco or primeraFila
    if primero then
        lista:focusChild(primero, KeyboardFocusReason)
    end
end

-- Profesión (30-oct): «P|modo|precio|actual|clave^nombre^nivel^resumen~...», «P|hecho» y «P|cerrar».
local ESTACION = { herreria = 3458, alquimia = 8995, carpinteria = 2743, sastreria = 24414 }
local ventanaProf, modoProf, eleccion, filasProf = nil, nil, nil, {}

function cerrarProfesion()
    if ventanaProf then
        ventanaProf:destroy()
        ventanaProf = nil
    end
end

local function pintarEleccion(precio, actual)
    for clave, w in pairs(filasProf) do
        w:setChecked(clave == eleccion)
    end
    local b = ventanaProf.elegir
    local nombre = eleccion and filasProf[eleccion].nombre:getText() or nil
    b:setEnabled(eleccion ~= nil)
    if modoProf == 'cambiar' then
        b:setText(nombre and string.format('Cambiar a %s (%d de oro)', nombre, precio) or 'Elige la nueva')
    elseif modoProf == 'conservar' then
        b:setText(nombre and ('Quedarme con ' .. nombre) or 'Elige una')
    else
        b:setText(nombre and ('Ser de ' .. nombre) or 'Elige una')
    end
end

local function abrirProfesion(partes)
    modoProf = partes[2]
    local precio, actual = tonumber(partes[3]) or 0, partes[4] or ''
    cerrarProfesion()
    g_ui.importStyle('/game_viaje/valdren')
    ventanaProf = g_ui.displayUI('profesion')
    eleccion, filasProf = nil, {}
    local textos = {
        crear = { 'Elige tu profesión', 'Cada personaje ejerce un solo oficio. Lo que no fabriques tú se lo compras a quien lo fabrica: por correo, en mano o en las tiendas de la plaza. La Cocina es libre para todos.' },
        conservar = { 'Elige con cuál te quedas', 'Desde ahora cada personaje ejerce un solo oficio. Conservas el nivel del que elijas y olvidas los demás. La Cocina no cambia.' },
        cambiar = { 'Cambiar de profesión', string.format('Telmo te enseña otro oficio por %d de oro. Olvidas todo lo que sabes del tuyo y empiezas el nuevo en el nivel 1.', precio) },
    }
    local t = textos[modoProf] or textos.crear
    ventanaProf:setText(t[1])
    ventanaProf.texto:setText(t[2])
    ventanaProf.nota:setText(modoProf == 'crear' and 'Se puede cambiar más tarde con Telmo, en los Talleres de Vigilia, pagando oro.' or '')
    for _, fila in ipairs((partes[5] or ''):split('~')) do
        local c = fila:split('^')
        local clave, nombre, nivel, resumen = c[1], c[2], c[3], c[4]
        if clave and nombre then
            local w = g_ui.createWidget('FilaOficio', ventanaProf.opciones)
            w.icono:setItemId(ESTACION[clave] or 0)
            w.nombre:setText(nombre)
            nivel = tonumber(nivel) or 0
            local suya = clave == actual
            w.nivel:setText(suya and string.format('Tu profesión · nivel %d', nivel) or (nivel > 0 and ('Nivel ' .. nivel) or ''))
            w.resumen:setText(resumen or '')
            w:setEnabled(not suya)
            w.onClick = function()
                eleccion = clave
                pintarEleccion(precio, actual)
            end
            filasProf[clave] = w
        end
    end
    pintarEleccion(precio, actual)
    ventanaProf:show()
    ventanaProf:raise()
    ventanaProf:focus()
end

function confirmarProfesion()
    local protocol = g_game.getProtocolGame()
    if protocol and eleccion then
        protocol:sendExtendedOpcode(OPCODE, (modoProf == 'cambiar' and 'C|' or 'E|') .. eleccion)
    end
end


-- Minijuego de Herrería «Al rojo» (5-nov) ----------------------------------------------------------------------------
-- Escena: data/images/crafteo/herreria.png, 7 fotogramas de 160x96 (fuente: arte/crafteo/build.py). El 1 se queda
-- mientras oscila el marcador; al golpear: 3 -> 4 (golpe) -> 5 -> 6 -> 7 -> 1. El texto de cada golpe sale de la cuenta
-- del cliente (cosmético); la puntuación que cuenta es la del servidor («T»).
local FOTO_W, FOTO_H, ESCALA = 160, 96, 3
local GOLPE_ANIM = { { 2, 45 }, { 3, 120 }, { 4, 80 }, { 5, 90 }, { 6, 120 } } -- fotograma (desde 0) y ms
local PALABRAS = { perfecto = 55, excelente = 61, muybien = 53, bien = 31, fallo = 33 } -- ancho a 1x (alto 11)
local PALABRA_BANDA = { Perfecto = 'perfecto', Excelente = 'excelente', ['Muy bien'] = 'muybien', Bien = 'bien' }
-- Calidades (crafteo.lua CALIDADES y BANDAS, para la tabla de probabilidades): pesos a oficio 1 y 20, multiplicadores.
local CAL = { { 85, 40 }, { 14, 40 }, { 1, 17 }, { 0, 3 } }
local BANDAS = { { 100, 3, 7, 15, 'Perfecto' }, { 90, 2.2, 4.5, 8, 'Excelente' }, { 70, 1.7, 2.8, 4, 'Muy bien' },
                 { 40, 1.3, 1.7, 2, 'Bien' }, { 0, 1, 1, 1, 'Normal' } }
local COLOR_GOLPE = { [100] = '#C1A16B', [70] = '#52A674', [35] = '#9AA7AE', [0] = '#C94242' }

local juego = nil
local cicloJuego = nil

local function ahora()
    return g_clock.millis()
end

local function banda(p)
    for _, b in ipairs(BANDAS) do
        if p >= b[1] then
            return b
        end
    end
    return BANDAS[#BANDAS]
end

local function probabilidades(puntos, minimo)
    local t = (math.max(1, nivelOficio) - 1) / 19
    local b = banda(puntos or 0)
    local peso, total = {}, 0
    for i = 1, 4 do
        peso[i] = i >= minimo and (CAL[i][1] + (CAL[i][2] - CAL[i][1]) * t) * (i == 1 and 1 or b[i]) or 0
        total = total + peso[i]
    end
    for i = 1, 4 do
        peso[i] = math.floor(100 * peso[i] / total + 0.5)
    end
    return peso
end

local function pintarFila(fila, rotulo, valores, color)
    fila.rotulo:setText(rotulo)
    for i = 1, 4 do
        fila['c' .. i]:setText(type(valores[i]) == 'number' and tostring(valores[i]) or valores[i])
        fila['c' .. i]:setColor(color or OtmmoTheme.color.text2)
    end
end

-- Error (ms) entre tau y el paso más cercano del marcador por el centro (igual que crafteo.lua errorGolpe).
local function errorGolpe(tau, g)
    if tau < 0 then
        return math.huge
    end
    local th = math.acos(1 - 2 * g.centro / 1000) / (2 * math.pi)
    local f = tau / g.periodo
    local k, mejor = math.floor(f), math.huge
    for base = k - 1, k + 1 do
        for _, x in ipairs({ base + th, base + 1 - th }) do
            if x >= 0 then
                mejor = math.min(mejor, math.abs(f - x) * g.periodo)
            end
        end
    end
    return mejor
end

-- Tramo de la barra (0-1) en el que el error es <= tol: alrededor del paso de subida (la bajada pasa por el mismo).
local function rango(g, tol)
    local th = math.acos(1 - 2 * g.centro / 1000)
    local d = 2 * math.pi * tol / g.periodo
    return (1 - math.cos(math.max(0, th - d))) / 2, (1 - math.cos(math.min(math.pi, th + d))) / 2
end

local function foto(k)
    ventana.juego.marco.escena:setImageClip({ x = k * FOTO_W, y = 0, width = FOTO_W, height = FOTO_H })
end

local function palabra(nombre)
    local w = ventana.juego.marco.palabra
    local ancho = PALABRAS[nombre]
    if not ancho then
        w:hide()
        return
    end
    w:setImageSource('/images/crafteo/texto/' .. nombre)
    w:setSize({ width = ancho * (ESCALA + 1), height = 11 * (ESCALA + 1) }) -- «pop»: x4 40 ms y luego x3 (escala entera)
    w:show()
    w:raise()
    juego.palabraDesde = ahora()
    juego.palabraAncho = ancho
end

local function pintarZonas()
    local g = juego.patron[juego.n]
    local calor = ventana.juego.calor
    local ancho = calor:getWidth() - 2
    local a, b = rango(g, juego.t100)
    calor.zonaOro:setMarginLeft(1 + math.floor(a * ancho))
    calor.zonaOro:setWidth(math.max(2, math.floor((b - a) * ancho)))
    a, b = rango(g, (juego.t100 + juego.t0) / 2)
    calor.zona:setMarginLeft(1 + math.floor(a * ancho))
    calor.zona:setWidth(math.max(2, math.floor((b - a) * ancho)))
    ventana.juego.marco.contador:setText(string.format('Golpe %d/%d', juego.n, juego.golpes))
end

local function pintarPuntos(p, nombreBanda)
    local lado = ventana.juego.lado
    lado.puntos:setText(tostring(p))
    lado.banda:setText(nombreBanda)
    local minimo = elegida and elegida.calidadMin or 1
    pintarFila(lado.probAhora, 'Ahora', probabilidades(p, minimo), OtmmoTheme.color.text)
end

local function cerrarJuego()
    if cicloJuego then
        removeEvent(cicloJuego)
        cicloJuego = nil
    end
    juego = nil
    if ventana then
        ventana.juego:hide()
    end
end

local function ticJuego()
    if not juego or not ventana then
        return cerrarJuego()
    end
    local t = ahora() - juego.inicio
    -- marcador
    local g = juego.patron[juego.n]
    local x = 0
    if not juego.fin and t >= juego.arranque then
        x = (1 - math.cos(2 * math.pi * (t - juego.arranque) / g.periodo)) / 2
    elseif juego.fin or juego.anim then
        x = juego.ultimaX or 0
    end
    juego.ultimaX = x
    local calor = ventana.juego.calor
    calor.marcador:setMarginLeft(math.floor(x * (calor:getWidth() - 4)) + 1)
    -- animación del golpe
    if juego.anim then
        local e, k = ahora() - juego.anim, nil
        for _, f in ipairs(GOLPE_ANIM) do
            if e < f[2] then
                k = f[1]
                break
            end
            e = e - f[2]
        end
        foto(k or 0)
        if not k then
            juego.anim = nil
        end
    end
    -- texto de feedback: x4 -> x3 a los 40 ms, fuera a los 400 ms (el final se queda)
    if juego.palabraDesde then
        local e = ahora() - juego.palabraDesde
        local w = ventana.juego.marco.palabra
        if e >= 40 and w:getWidth() ~= juego.palabraAncho * ESCALA then
            w:setSize({ width = juego.palabraAncho * ESCALA, height = 11 * ESCALA })
        end
        if e >= 400 and not juego.resultado then
            w:hide()
            juego.palabraDesde = nil
        end
    end
    if juego.fin and not juego.resultado and ahora() - juego.finDesde > 3000 then
        cerrarJuego() -- sin respuesta del servidor
    end
end

local function empezarJuego(partes)
    if not ventana or not partes[10] then
        return
    end
    juego = { receta = tonumber(partes[2]), clave = partes[3], golpes = tonumber(partes[4]) or 5, lead = tonumber(partes[5]) or 800,
              pausa = tonumber(partes[6]) or 460, asistido = partes[7] == '1', t100 = tonumber(partes[8]) or 40,
              t0 = tonumber(partes[9]) or 250, patron = {}, tiempos = {}, puntos = {}, n = 1 }
    for _, par in ipairs(partes[10]:split('~')) do
        local periodo, centro = par:match('^(%d+):(%d+)$')
        if periodo then
            juego.patron[#juego.patron + 1] = { periodo = tonumber(periodo), centro = tonumber(centro) }
        end
    end
    if #juego.patron < juego.golpes then
        juego = nil
        return
    end
    juego.inicio = ahora()
    juego.arranque = juego.lead
    local j = ventana.juego
    j:show()
    j:raise()
    ventana:focus()
    j.marco.palabra:hide()
    foto(0)
    j.lado.golpes:destroyChildren()
    for i = 1, juego.golpes do
        g_ui.createWidget('MarcaGolpe', j.lado.golpes)
    end
    local minimo = elegida and elegida.calidadMin or 1
    pintarFila(j.lado.cabecera, '', { 'Com\250n', 'Poco', 'Rara', '\201pica' })
    pintarFila(j.lado.probSaltar, 'Saltar', probabilidades(nil, minimo))
    pintarPuntos(0, juego.asistido and 'Normal \183 asistido' or 'Normal')
    pintarZonas()
    if cicloJuego then
        removeEvent(cicloJuego)
    end
    cicloJuego = cycleEvent(ticJuego, 16)
end

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

function golpear()
    if not juego or juego.fin or juego.anim then
        return
    end
    local t = ahora() - juego.inicio
    if t < juego.arranque then
        return -- el marcador aún no se mueve
    end
    local n = juego.n
    juego.tiempos[n] = t
    enviar(string.format('K|%d|%d', n, t))
    local e = errorGolpe(t - juego.arranque, juego.patron[n])
    local p = e <= juego.t100 and 100 or math.max(0, math.floor(100 * (juego.t0 - e) / (juego.t0 - juego.t100)))
    juego.puntos[n] = p
    palabra(p >= 100 and 'perfecto' or p >= 85 and 'excelente' or p >= 65 and 'muybien' or p >= 35 and 'bien' or 'fallo')
    local marca = ventana.juego.lado.golpes:getChildByIndex(n)
    for umbral, color in pairs(COLOR_GOLPE) do
        if p >= umbral and (not marca.umbral or umbral > marca.umbral) then
            marca.umbral = umbral
            marca:setBackgroundColor(color)
        end
    end
    local suma = 0
    for _, x in ipairs(juego.puntos) do
        suma = suma + x
    end
    local media = math.floor(suma / n)
    pintarPuntos(media, banda(media)[5])
    juego.anim = ahora()
    if n >= juego.golpes then
        juego.fin = true
        juego.finDesde = ahora()
        enviar('G|' .. table.concat(juego.tiempos, ','))
    else
        juego.n = n + 1
        juego.arranque = t + juego.pausa
        pintarZonas()
    end
end

local function resultadoJuego(partes)
    if not juego or not ventana then
        return
    end
    juego.resultado = true
    local p = tonumber(partes[2]) or 0
    local nombre = partes[3] or 'Normal'
    pintarPuntos(p, (partes[4] and partes[4] ~= '') and 'No cuenta: calidad normal' or (nombre .. ' \183 ' .. p))
    palabra(PALABRA_BANDA[nombre] or 'fallo')
    scheduleEvent(function()
        if juego and juego.resultado then
            cerrarJuego()
        end
    end, 1600)
end

function teclaJuego(widget, keyCode, mods)
    if not juego then
        return false
    end
    if keyCode == KeySpace or keyCode == KeyEnter or keyCode == KeyReturn then
        golpear()
        return true
    end
    return false
end

-- Saltar a mitad: el servidor fabrica como siempre (la carga de 2 s).
function saltar()
    if juego and not juego.fin then
        enviar('X')
    end
    cerrarJuego()
end

function opcion(clave, valor)
    g_settings.set(clave, valor)
end

local function onOpcode(protocol, opcode, buffer)
    local partes = buffer:split('|')
    if partes[1] == 'R' then
        abrir(partes)
    elseif partes[1] == 'S' then
        empezarJuego(partes)
    elseif partes[1] == 'T' then
        -- split('|') se salta los vacíos: el motivo puede ir vacío
        local p, b, m = buffer:match('^T|([^|]*)|([^|]*)|(.*)$')
        resultadoJuego({ 'T', p, b, m })
    elseif partes[1] == 'P' then
        if partes[2] == 'hecho' or partes[2] == 'cerrar' then
            cerrarProfesion()
        else
            -- split('|') se salta los campos vacíos («actual» va vacío si aún no tiene): se parte a mano
            local modo, precio, actual, filas = buffer:match('^P|([^|]*)|([^|]*)|([^|]*)|(.*)$')
            abrirProfesion({ 'P', modo, precio, actual, filas })
        end
    end
end

-- Capturas sin servidor (cliente web de prueba): modules.game_crafteo.probar('R|...').
function probar(buffer)
    onOpcode(nil, OPCODE, buffer)
end

function fabricar(veces)
    local protocol = g_game.getProtocolGame()
    if not protocol or not elegida or juego then
        return
    end
    if CON_JUEGO[oficio] and elegida.equipo and not g_settings.getBoolean('crafteo-saltar') then
        protocol:sendExtendedOpcode(OPCODE, string.format('M|%d|%d|%d', elegida.id, veces, g_settings.getBoolean('crafteo-asistido') and 1 or 0))
    else
        protocol:sendExtendedOpcode(OPCODE, string.format('F|%d|%d', elegida.id, veces))
    end
end

function cerrar()
    if juego then
        return saltar() -- Esc (o cerrar) durante el minijuego = Saltar
    end
    if ventana then
        ventana:hide()
    end
end

function crafteoController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function crafteoController:onTerminate()
    if juego then
        enviar('Q') -- se descarga el módulo a mitad: no se fabrica nada
    end
    cerrarJuego()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    cerrarProfesion()
    if ventana then
        ventana:destroy()
        ventana = nil
    end
end

function crafteoController:onGameEnd()
    cerrarJuego()
    cerrar()
    cerrarProfesion()
end
