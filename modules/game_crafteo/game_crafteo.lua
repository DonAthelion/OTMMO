-- OT-MMO: ventana de crafteo de las estaciones de Refugio. Solo muestra y pide: el servidor
-- (server/scripts/crafteo/crafteo.lua) valida, quita materiales y crea el objeto. Opcode extendido 103:
--   «R|profesion|nombre|nivel|xp|xpNivel|xpSiguiente|r1~r2~...»
--   receta: id^nombre^nivel^resultado^cantidad^ingredientes^xp^equipo^nivelPj^calidadMin^indice^tramo (los cuatro últimos y el
--   nombre de cada ingrediente «id:necesita:tiene:nombre», desde el 27-oct; con un servidor viejo faltan y no pasa nada)
--   El cliente envía «F|receta|veces» (saltar el minijuego) o «M|receta|veces|asistido» (jugarlo).
--   Minijuegos (5-nov, vault OT-MMO/crafteo/minijuegos.md): «S|receta|juego|golpes|lead|pausa|asistido|tol100|tol0|
--   fila~...» empieza (filas por juego: crafteo.lua JUEGOS); el cliente acusa con «K|0|0», juega la escena y manda
--   «K|n|ms[|dir]» en cada entrada y «G|ms,...» al final (ms desde que llegó «S»); «X» salta a mitad. El servidor
--   valida los tiempos, puntúa y responde «T|puntos|banda|motivo».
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
-- Oficios con minijuego (el servidor decide igual: si no lo tiene, fabrica normal).
local CON_JUEGO = { herreria = '\171Al rojo\187', sastreria = '\171Puntadas\187', carpinteria = '\171La veta\187',
                    alquimia = '\171Matiz\187', cocina = '\171En su punto\187' }

-- ¿Esta receta abre minijuego? Equipo (calidad), pociones de Alquimia y platos de Cocina (unidades extra).
local function conJuego(r)
    if not r or not CON_JUEGO[oficio] then
        return false
    end
    return r.equipo or oficio == 'cocina' or (oficio == 'alquimia' and r.nombre:lower():find('poci') ~= nil)
end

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
    local hayJuego = conJuego(r)
    if hayJuego and r.equipo then
        calidad = calidad .. ' Minijuego ' .. CON_JUEGO[oficio] .. ': jugar mejor sube la calidad.'
    elseif hayJuego and oficio == 'cocina' then
        calidad = 'Minijuego ' .. CON_JUEGO[oficio] .. ': Muy bien (70+) +1 plato, Perfecto +2. Quemado = sin plato.'
    elseif hayJuego then
        calidad = 'Minijuego ' .. CON_JUEGO[oficio] .. ': Muy bien (70+) +1 poción, Perfecto +2.'
    end
    d.calidad:setText(calidad)
    ventana.opcionesJuego:setVisible(hayJuego and true or false)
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


-- Minijuegos de crafteo (5-nov): Herrería «Al rojo», Sastrería «Puntadas», Carpintería «La veta», Alquimia «Matiz» y
-- Cocina «En su punto». Escenas: data/images/crafteo/<oficio>.png, fotogramas de 160x96 a x3 (fuente:
-- arte/crafteo/build.py). El texto de cada entrada sale de la cuenta del cliente (cosmético); la puntuación que cuenta
-- es la del servidor («T»), que también decide el patrón («S»: filas distintas por juego, ver crafteo.lua JUEGOS).
local FOTO_W, FOTO_H, ESCALA = 160, 96, 3
local GOLPE_ANIM = { { 2, 45 }, { 3, 120 }, { 4, 80 }, { 5, 90 }, { 6, 120 } } -- fotograma (desde 0) y ms
local PALABRAS = { perfecto = 55, excelente = 61, muybien = 53, bien = 31, fallo = 33, quemado = 49 } -- ancho a 1x (alto 11)
local PALABRA_BANDA = { Perfecto = 'perfecto', Excelente = 'excelente', ['Muy bien'] = 'muybien', Bien = 'bien', Quemado = 'quemado' }
-- Calidades (crafteo.lua CALIDADES y BANDAS, para la tabla de probabilidades): pesos a oficio 1 y 20, multiplicadores.
local CAL = { { 85, 40 }, { 14, 40 }, { 1, 17 }, { 0, 3 } }
local BANDAS = { { 100, 3, 7, 15, 'Perfecto' }, { 90, 2.2, 4.5, 8, 'Excelente' }, { 70, 1.7, 2.8, 4, 'Muy bien' },
                 { 40, 1.3, 1.7, 2, 'Bien' }, { 0, 1, 1, 1, 'Normal' } }
local COLOR_GOLPE = { [100] = '#C1A16B', [70] = '#52A674', [35] = '#9AA7AE', [0] = '#C94242' }
local ORO, ORO_TENUE = '#C7A86B', '#C1A16B40'
-- Textos de cada juego. cantidad = Alquimia y Cocina (unidades extra en vez de calidad).
local INFO = {
    herreria = { titulo = 'Al rojo', unidad = 'Golpe', etiquetas = { 'Frío', 'Al rojo', 'Blanco' },
                 ayuda = 'Golpea cuando el marcador pase por la zona dorada.',
                 tecla = 'Espacio, Intro o clic en la escena. Esc salta.' },
    sastreria = { titulo = 'Puntadas', unidad = 'Puntada', etiquetas = { 'Inicio', '', 'Remate' },
                  ayuda = 'Pulsa cuando la aguja llegue a cada marca. El ritmo no cambia: síguelo.',
                  tecla = 'Espacio, Intro o clic en la escena. Esc salta.' },
    carpinteria = { titulo = 'La veta', unidad = 'Veta', etiquetas = { 'Abre', 'Centro', 'Cierra' },
                    ayuda = 'Pulsa la flecha que se ilumina mientras su ventana está abierta. Mejor en el centro.',
                    tecla = 'Flechas o WASD. Esc salta.' },
    alquimia = { titulo = 'Matiz', unidad = 'Ingrediente', etiquetas = { 'Rojo', 'Matiz del caldero', 'Rojo' }, cantidad = 'poción',
                 ayuda = 'Echa cada ingrediente cuando el caldero tenga el color pedido (muestra y letra arriba).',
                 tecla = 'Espacio, Intro o clic en la escena. Esc salta.' },
    cocina = { titulo = 'En su punto', unidad = 'Al fuego', etiquetas = { 'Crudo', 'En su punto', 'Quemado' }, cantidad = 'plato',
               ayuda = 'Retíralo del fuego en la zona verde. Tarde = quemado: sin plato, pero aprendes igual.',
               tecla = 'Espacio, Intro o clic en la escena. Esc salta (tarde también se quema).' },
}
-- Tonos de la Alquimia (crafteo.lua: 30 + 60·k grados): nombre y letra, para no depender solo del color.
local TONOS = { [30] = { 'Naranja', 'N' }, [90] = { 'Lima', 'L' }, [150] = { 'Esmeralda', 'E' }, [210] = { 'Celeste', 'C' },
                [270] = { 'Violeta', 'V' }, [330] = { 'Rosa', 'R' } }
local DIRS = { [KeyUp] = 1, [KeyW] = 1, [KeyDown] = 2, [KeyS] = 2, [KeyLeft] = 3, [KeyA] = 3, [KeyRight] = 4, [KeyD] = 4 }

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

-- Matiz (0-360) -> color: saturado pero no chillón (la escena es oscura).
local function colorMatiz(h)
    h = h % 360
    local s, v = 0.72, 0.92
    local c = v * s
    local x = c * (1 - math.abs((h / 60) % 2 - 1))
    local r, g, b = 0, 0, 0
    if h < 60 then r, g = c, x elseif h < 120 then r, g = x, c elseif h < 180 then g, b = c, x
    elseif h < 240 then g, b = x, c elseif h < 300 then r, b = x, c else r, b = c, x end
    local m = v - c
    return string.format('#%02X%02X%02X', math.floor((r + m) * 255), math.floor((g + m) * 255), math.floor((b + m) * 255))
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

-- Igual que crafteo.lua errorMatiz y medidorCocina.
local function errorMatiz(tau, g, ciclo)
    if tau < 0 then
        return math.huge
    end
    local fase = ((g.tono - g.h0) % 360) / 360 * ciclo
    local k, mejor = math.floor((tau - fase) / ciclo), math.huge
    for j = k - 1, k + 1 do
        mejor = math.min(mejor, math.abs(tau - (fase + j * ciclo)))
    end
    return mejor
end

local function medidor(g, tau)
    if tau <= 0 then
        return 0
    end
    local f = math.rad(g.fase)
    return 1000 * (tau + g.A * math.sin(2 * math.pi * tau / g.W + f) - g.A * math.sin(f)) / g.T
end

local function puntosError(e)
    return e <= juego.t100 and 100 or math.max(0, math.floor(100 * (juego.t0 - e) / (juego.t0 - juego.t100)))
end

-- Tramo de la barra (0-1) en el que el error es <= tol: alrededor del paso de subida (la bajada pasa por el mismo).
local function rango(g, tol)
    local th = math.acos(1 - 2 * g.centro / 1000)
    local d = 2 * math.pi * tol / g.periodo
    return (1 - math.cos(math.max(0, th - d))) / 2, (1 - math.cos(math.min(math.pi, th + d))) / 2
end

local function foto(k)
    ventana.juego.marco.escena:setImageClip({ x = k * FOTO_W, y = 0, width = FOTO_W, height = FOTO_H })
    if juego and juego.clave == 'alquimia' then
        ventana.juego.marco.liquido:setImageClip({ x = k * FOTO_W, y = 0, width = FOTO_W, height = FOTO_H })
    end
end

-- Animación corta: pasos { {fotograma, ms}, ... } y luego el de reposo.
local function animar(pasos, reposo)
    juego.anim = { desde = ahora(), pasos = pasos, reposo = reposo }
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

local function palabraPor(p)
    palabra(p >= 100 and 'perfecto' or p >= 85 and 'excelente' or p >= 65 and 'muybien' or p >= 35 and 'bien' or 'fallo')
end

-- Tramo [a, b] (0-1) de la barra en un hijo de la barra (zona, zonaOro o una marca).
local function tramoBarra(w, a, b, minimo)
    local ancho = ventana.juego.calor:getWidth() - 2
    a, b = math.max(0, math.min(1, a)), math.max(0, math.min(1, b))
    w:setMarginLeft(1 + math.floor(a * ancho))
    w:setWidth(math.max(minimo or 2, math.floor((b - a) * ancho)))
end

local function marca(color, a, b)
    local w = g_ui.createWidget('MarcaBarra', ventana.juego.calor.marcas)
    w:setBackgroundColor(color)
    tramoBarra(w, a, b, 2)
    return w
end

local function contador(texto)
    ventana.juego.marco.contador:setText(texto)
end

local function pintarZonas()
    local calor = ventana.juego.calor
    if juego.clave == 'herreria' then
        local g = juego.patron[juego.n]
        local a, b = rango(g, juego.t100)
        tramoBarra(calor.zonaOro, a, b)
        a, b = rango(g, (juego.t100 + juego.t0) / 2)
        tramoBarra(calor.zona, a, b)
        contador(string.format('Golpe %d/%d', juego.n, juego.golpes))
    elseif juego.clave == 'alquimia' then
        local g = juego.patron[juego.n]
        local d1 = juego.t100 / juego.pausa
        local d2 = (juego.t100 + juego.t0) / 2 / juego.pausa
        local c = g.tono / 360
        tramoBarra(calor.zonaOro, c - d1, c + d1)
        tramoBarra(calor.zona, c - d2, c + d2)
        local tono = TONOS[g.tono] or { '?', '?' }
        local m = ventana.juego.marco.muestra
        m:setBackgroundColor(colorMatiz(g.tono))
        m.letra:setText(tono[2])
        m:setTooltip(tono[1])
        contador(string.format('%s %d/%d · %s', INFO.alquimia.unidad, juego.n, juego.golpes, tono[1]))
        local fila = ventana.juego.marco.fila
        for i = 1, fila:getChildCount() do
            fila:getChildByIndex(i):setBorderColor(i == juego.n and ORO or '#39444C')
        end
    end
end

local function pintarPuntos(p, nombreBanda)
    local lado = ventana.juego.lado
    lado.puntos:setText(tostring(p))
    lado.banda:setText(nombreBanda)
    if not INFO[juego.clave].cantidad then
        local minimo = elegida and elegida.calidadMin or 1
        pintarFila(lado.probAhora, 'Ahora', probabilidades(p, minimo), OtmmoTheme.color.text)
    end
end

-- Nombre de la banda para el panel; en Alquimia y Cocina, con las unidades extra (>= 70 +1, 100 +2).
local function rotuloBanda(p)
    local nombre = banda(p)[5]
    local cant = INFO[juego.clave].cantidad
    if cant and p >= 70 then
        return string.format('%s · +%d %s', nombre, p >= 100 and 2 or 1, p >= 100 and (cant == 'poción' and 'pociones' or 'platos') or cant)
    end
    return nombre
end

local function colorMarca(n, p)
    local m = ventana.juego.lado.golpes:getChildByIndex(n)
    if not m then
        return
    end
    for umbral, color in pairs(COLOR_GOLPE) do
        if p >= umbral and (not m.umbral or umbral > m.umbral) then
            m.umbral = umbral
            m:setBackgroundColor(color)
        end
    end
end

local function media()
    local suma, n = 0, 0
    for _, x in pairs(juego.puntos) do
        suma, n = suma + x, n + 1
    end
    return n > 0 and math.floor(suma / n) or 0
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

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function terminar()
    if juego.fin then
        return
    end
    juego.fin = true
    juego.finDesde = ahora()
    enviar('G|' .. table.concat(juego.tiempos, ','))
end

-- Pulsación (dir: Carpintería). Devuelve sin hacer nada si no toca (el servidor rechazaría la entrada).
function golpear(dir)
    if not juego or juego.fin then
        return
    end
    local t = ahora() - juego.inicio
    local c = juego.clave
    local n = #juego.tiempos + 1
    local ultimo = juego.tiempos[n - 1]
    if c == 'herreria' then
        if juego.anim or t < juego.arranque then
            return -- el marcador aún no se mueve
        end
        local p = puntosError(errorGolpe(t - juego.arranque, juego.patron[n]))
        juego.tiempos[n], juego.puntos[n] = t, p
        enviar(string.format('K|%d|%d', n, t))
        palabraPor(p)
        colorMarca(n, p)
        animar(GOLPE_ANIM, 0)
        if n >= juego.golpes then
            terminar()
        else
            juego.n = n + 1
            juego.arranque = t + juego.pausa
            pintarZonas()
        end
    elseif c == 'sastreria' then
        if n > juego.golpes or t < juego.lead - 220 or (ultimo and t - ultimo < 180) then
            return
        end
        juego.tiempos[n] = t
        enviar(string.format('K|%d|%d', n, t))
        local mejor, e = nil, math.huge -- la marca libre más cercana (como el servidor)
        for i, g in ipairs(juego.patron) do
            if not juego.puntos[i] and math.abs(t - g.t) < e then
                mejor, e = i, math.abs(t - g.t)
            end
        end
        if mejor and e < juego.t0 then
            local p = puntosError(e)
            juego.puntos[mejor] = p
            colorMarca(mejor, p)
            juego.marcas[mejor]:setBackgroundColor(p >= 70 and '#52A674' or p > 0 and '#9AA7AE' or '#C94242')
            palabraPor(p)
        else
            palabra('fallo')
        end
        juego.hechas = math.min(10, juego.hechas + 1)
        animar({ { 2 * juego.hechas - 1, 110 } }, 2 * juego.hechas) -- aguja dentro, sale en la siguiente marca
        if n >= juego.golpes then
            terminar()
        end
    elseif c == 'carpinteria' then
        local i = math.floor((t - juego.lead) / juego.pausa) + 1
        local g = juego.patron[i]
        if not dir or not g or juego.usadas[i] or (ultimo and t - ultimo < 150) then
            return
        end
        juego.usadas[i] = true
        juego.tiempos[n] = t
        enviar(string.format('K|%d|%d|%d', n, t, dir))
        local flecha = ventana.juego.marco.fila:getChildByIndex(i)
        if dir == g.dir then
            local e, medio = math.abs(t - (g.inicio + juego.pausa / 2)), juego.pausa / 2
            local p = e <= juego.t100 and 100 or math.max(50, math.floor(100 - 50 * (e - juego.t100) / (medio - juego.t100)))
            juego.puntos[i] = p
            colorMarca(i, p)
            palabraPor(p)
            flecha:setImageClip({ x = (8 + g.dir - 1) * 13, y = 0, width = 13, height = 13 })
        else
            juego.puntos[i] = 0
            juego.castigo = juego.castigo + 10
            colorMarca(i, 0)
            palabra('fallo')
            flecha:setImageClip({ x = (12 + g.dir - 1) * 13, y = 0, width = 13, height = 13 })
        end
        juego.cortes = juego.cortes + 1
        foto(juego.cortes)
    elseif c == 'alquimia' then
        if n > juego.golpes or t < juego.lead or (ultimo and t - ultimo < juego.hueco) then
            return
        end
        local p = puntosError(errorMatiz(t - juego.lead, juego.patron[n], juego.pausa))
        juego.tiempos[n], juego.puntos[n] = t, p
        enviar(string.format('K|%d|%d', n, t))
        palabraPor(p)
        colorMarca(n, p)
        -- el ingrediente cae al caldero (240 ms) y salpica
        local cae = ventana.juego.marco.ingrediente
        local icono = ventana.juego.marco.fila:getChildByIndex(n)
        cae:setItemId(icono and icono:getItemId() or 0)
        cae:show()
        cae:raise()
        juego.cae = ahora()
        if n >= juego.golpes then
            terminar()
        else
            juego.n = n + 1
            pintarZonas()
        end
    elseif c == 'cocina' then
        if n > 1 or t < juego.lead then
            return
        end
        local g = juego.patron[1]
        local d = medidor(g, t - juego.lead) - g.centro
        local p
        if d > g.medio then
            p = -1
        elseif math.abs(d) <= 0.3 * g.medio then
            p = 100
        elseif math.abs(d) <= g.medio then
            p = math.floor(100 - 30 * (math.abs(d) - 0.3 * g.medio) / (0.7 * g.medio))
        else
            p = math.max(0, math.floor(20 * (1 - (math.abs(d) - g.medio) / 150)))
        end
        juego.tiempos[1] = t
        juego.retirado = t
        enviar(string.format('K|1|%d', t))
        if p < 0 then
            palabra('quemado')
            p = 0
        else
            palabraPor(p)
        end
        juego.puntos[1] = p
        colorMarca(1, p)
        terminar()
    end
    local m = media() - (juego.castigo or 0)
    m = math.max(0, m)
    pintarPuntos(m, rotuloBanda(m))
end

-- Cada 16 ms: marcador, escena y textos de cada juego.
local function ticJuego()
    if not juego or not ventana then
        return cerrarJuego()
    end
    local t = ahora() - juego.inicio
    local c = juego.clave
    local calor = ventana.juego.calor
    local x = juego.ultimaX or 0
    if c == 'herreria' then
        local g = juego.patron[juego.n]
        if not juego.fin and t >= juego.arranque then
            x = (1 - math.cos(2 * math.pi * (t - juego.arranque) / g.periodo)) / 2
        end
    elseif c == 'sastreria' then
        -- la aguja recorre la costura: marca i en i/(N+1) a su tiempo
        x = (t - juego.lead + juego.pausa) / ((juego.golpes + 1) * juego.pausa)
        local ultimaMarca = juego.patron[juego.golpes].t
        contador(string.format('Puntada %d/%d', math.min(juego.golpes, juego.hechas + 1), juego.golpes))
        if not juego.fin and t > ultimaMarca + juego.t0 + 60 then
            terminar() -- se acabó la costura
        end
    elseif c == 'carpinteria' then
        local i = math.floor((t - juego.lead) / juego.pausa) + 1
        if i ~= juego.ventanaActual then
            local fila = ventana.juego.marco.fila
            local antes = juego.patron[juego.ventanaActual or 0]
            if antes and not juego.usadas[juego.ventanaActual] then
                fila:getChildByIndex(juego.ventanaActual):setImageClip({ x = (12 + antes.dir - 1) * 13, y = 0, width = 13, height = 13 })
                colorMarca(juego.ventanaActual, 0)
            end
            local g = juego.patron[i]
            if g then
                fila:getChildByIndex(i):setImageClip({ x = (4 + g.dir - 1) * 13, y = 0, width = 13, height = 13 })
                contador(string.format('Veta %d/%d', i, juego.golpes))
            end
            juego.ventanaActual = i
        end
        x = t < juego.lead and 0 or ((t - juego.lead) % juego.pausa) / juego.pausa
        if not juego.fin and t > juego.lead + juego.golpes * juego.pausa then
            terminar()
        end
    elseif c == 'alquimia' then
        local h = (juego.patron[1].h0 + 360 * math.max(0, t - juego.lead) / juego.pausa) % 360
        x = h / 360
        ventana.juego.marco.liquido:setImageColor(colorMatiz(h))
        if juego.cae then
            local e = ahora() - juego.cae
            local cae = ventana.juego.marco.ingrediente
            if e < 240 then
                cae:setMarginTop(30 + math.floor(e / 60) * 30) -- 4 pasos, como el pixel art
            else
                cae:hide()
                juego.cae = nil
                animar({ { 1, 160 } }, 0)
            end
        end
    elseif c == 'cocina' then
        local g = juego.patron[1]
        local tt = juego.retirado or t
        local m = medidor(g, tt - juego.lead)
        x = m / 1000
        local k = m > g.centro + g.medio and 3 or m >= g.centro - g.medio and 2 or m >= 0.45 * g.centro and 1 or 0
        if k ~= juego.foto then
            juego.foto = k
            foto(k)
            if k == 3 and not juego.retirado then
                palabra('quemado')
            end
        end
        if not juego.fin and m > g.centro + g.medio and t > juego.lead and m >= 1000 then
            terminar() -- no lo retiró: se quema (el servidor lo confirma)
        end
    end
    juego.ultimaX = x
    calor.marcador:setMarginLeft(math.floor(math.max(0, math.min(1, x)) * (calor:getWidth() - 4)) + 1)
    -- animación
    if juego.anim then
        local e, k = ahora() - juego.anim.desde, nil
        for _, f in ipairs(juego.anim.pasos) do
            if e < f[2] then
                k = f[1]
                break
            end
            e = e - f[2]
        end
        foto(k or juego.anim.reposo)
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
        if e >= 400 and not juego.resultado and not (c == 'cocina' and juego.foto == 3) then
            w:hide()
            juego.palabraDesde = nil
        end
    end
    if juego.fin and not juego.resultado and ahora() - juego.finDesde > 3000 then
        cerrarJuego() -- sin respuesta del servidor
    end
end

-- Lo de cada juego al empezar: barra, filas de la escena, marcas del panel.
local function prepararJuego(partes)
    local j = ventana.juego
    local calor, marco = j.calor, j.marco
    local c = juego.clave
    local info = INFO[c]
    calor.marcas:destroyChildren()
    marco.fila:destroyChildren()
    marco.muestra:setVisible(c == 'alquimia')
    marco.liquido:setVisible(c == 'alquimia')
    marco.ingrediente:hide()
    calor.zona:setBackgroundColor(ORO_TENUE)
    calor.zonaOro:setBackgroundColor(ORO)
    calor.zonaOro:setBorderWidth(0)
    calor.zona:show()
    calor.zonaOro:show()
    marco.escena:setImageSource('/images/crafteo/' .. c)
    j.frio:setText(info.etiquetas[1])
    j.alrojo:setText(info.etiquetas[2])
    j.blanco:setText(info.etiquetas[3])
    j.lado.titulo:setText(info.titulo)
    j.lado.ayuda:setText(info.ayuda)
    j.lado.tecla:setText(info.tecla)
    local cantidad = info.cantidad ~= nil
    j.lado.cabecera:setVisible(not cantidad)
    j.lado.probSaltar:setVisible(not cantidad)
    j.lado.probAhora:setVisible(not cantidad)
    if c == 'alquimia' then
        j.lado.nota:setText('Muy bien (70+) = +1 poción; Perfecto = +2. Saltar = lo de siempre.')
    elseif c == 'cocina' then
        j.lado.nota:setText('Muy bien (70+) = +1 plato; Perfecto = +2. Quemado = sin plato. Saltar = lo de siempre.')
    else
        j.lado.nota:setText('Perfecto añade la marca «Obra maestra» (cosmética). Saltar = calidad normal.')
    end
    for _, par in ipairs(partes[10]:split('~')) do
        local f = par:split(':')
        local g
        if c == 'herreria' and #f >= 2 then
            g = { periodo = tonumber(f[1]), centro = tonumber(f[2]) }
        elseif c == 'sastreria' and #f >= 1 then
            g = { t = tonumber(f[1]) }
        elseif c == 'carpinteria' and #f >= 2 then
            g = { dir = tonumber(f[1]), inicio = tonumber(f[2]) }
        elseif c == 'alquimia' and #f >= 2 then
            g = { tono = tonumber(f[1]), h0 = tonumber(f[2]) }
        elseif c == 'cocina' and #f >= 6 then
            g = { T = tonumber(f[1]), W = tonumber(f[2]), A = tonumber(f[3]), fase = tonumber(f[4]), centro = tonumber(f[5]),
                  medio = tonumber(f[6]) }
        end
        if g then
            juego.patron[#juego.patron + 1] = g
        end
    end
    if #juego.patron < (c == 'cocina' and 1 or juego.golpes) then
        return false
    end
    if c == 'herreria' then
        foto(0)
    elseif c == 'sastreria' then
        juego.hechas, juego.marcas = 0, {}
        calor.zona:hide()
        calor.zonaOro:hide()
        for i = 1, juego.golpes do
            local x = i / (juego.golpes + 1)
            juego.marcas[i] = marca(ORO, x - 0.004, x + 0.004)
        end
        foto(0)
        contador(string.format('Puntada 1/%d', juego.golpes))
    elseif c == 'carpinteria' then
        juego.usadas, juego.cortes, juego.castigo = {}, 0, 0
        tramoBarra(calor.zona, 0, 1)
        local tol = juego.t100 / juego.pausa
        tramoBarra(calor.zonaOro, 0.5 - tol, 0.5 + tol)
        for _, g in ipairs(juego.patron) do
            local w = g_ui.createWidget('FlechaVeta', marco.fila)
            w:setImageClip({ x = (g.dir - 1) * 13, y = 0, width = 13, height = 13 })
        end
        marco.fila:setWidth(#juego.patron * 43 - 4) -- centrada sobre la escena
        foto(0)
        contador(string.format('Veta 1/%d', juego.golpes))
    elseif c == 'alquimia' then
        for k = 0, 23 do
            marca(colorMatiz(k * 15 + 7.5), k / 24, (k + 1) / 24)
        end
        calor.zona:setBackgroundColor('#FFFFFF30')
        calor.zonaOro:setBackgroundColor('#00000000')
        calor.zonaOro:setBorderWidth(1)
        calor.zonaOro:setBorderColor('#F2F4F4')
        local ings = elegida and elegida.ing or {}
        for i = 1, juego.golpes do
            local w = g_ui.createWidget('IngredienteJuego', marco.fila)
            local ing = ings[(i - 1) % math.max(1, #ings) + 1]
            w:setItemId(ing and ing.id or 3736)
        end
        marco.fila:setWidth(juego.golpes * 40 - 4)
        foto(0)
        pintarZonas()
    elseif c == 'cocina' then
        local g = juego.patron[1]
        calor.zona:setBackgroundColor('#52A67455')
        calor.zonaOro:setBackgroundColor('#52A674')
        tramoBarra(calor.zona, (g.centro - g.medio) / 1000, (g.centro + g.medio) / 1000)
        tramoBarra(calor.zonaOro, (g.centro - 0.3 * g.medio) / 1000, (g.centro + 0.3 * g.medio) / 1000)
        marca('#C9424255', (g.centro + g.medio) / 1000, 1)
        juego.foto = 0
        foto(0)
        contador(INFO.cocina.unidad)
    end
    if c == 'herreria' then
        pintarZonas()
    end
    return true
end

local function empezarJuego(partes)
    if not ventana or not partes[10] or not INFO[partes[3]] then
        return
    end
    juego = { receta = tonumber(partes[2]), clave = partes[3], golpes = tonumber(partes[4]) or 5, lead = tonumber(partes[5]) or 800,
              pausa = tonumber(partes[6]) or 460, asistido = partes[7] == '1', t100 = tonumber(partes[8]) or 40,
              t0 = tonumber(partes[9]) or 250, patron = {}, tiempos = {}, puntos = {}, n = 1, hueco = 400 }
    juego.inicio = ahora()
    juego.arranque = juego.lead
    enviar('K|0|0') -- acuse: el servidor mide el desfase de la red con esto
    local j = ventana.juego
    j:show()
    j:raise()
    ventana:focus()
    j.marco.palabra:hide()
    if not prepararJuego(partes) then
        enviar('Q')
        return cerrarJuego()
    end
    j.lado.golpes:destroyChildren()
    for i = 1, (juego.clave == 'cocina' and 1 or juego.golpes) do
        g_ui.createWidget('MarcaGolpe', j.lado.golpes)
    end
    local minimo = elegida and elegida.calidadMin or 1
    pintarFila(j.lado.cabecera, '', { 'Común', 'Poco', 'Rara', 'Épica' })
    pintarFila(j.lado.probSaltar, 'Saltar', probabilidades(nil, minimo))
    pintarPuntos(0, juego.asistido and 'Normal · asistido' or 'Normal')
    if cicloJuego then
        removeEvent(cicloJuego)
    end
    cicloJuego = cycleEvent(ticJuego, 16)
end

local function resultadoJuego(partes)
    if not juego or not ventana then
        return
    end
    juego.resultado = true
    local p = tonumber(partes[2]) or 0
    local nombre = partes[3] or 'Normal'
    local texto = nombre == 'Quemado' and 'Quemado: sin plato' or (rotuloBanda(p) .. ' · ' .. p)
    pintarPuntos(p, (partes[4] and partes[4] ~= '') and 'No cuenta: resultado normal' or texto)
    if nombre == 'Quemado' and juego.clave == 'cocina' then
        juego.foto = 3
        juego.retirado = juego.retirado or (ahora() - juego.inicio)
        foto(3)
    end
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
        if juego.clave ~= 'carpinteria' then
            golpear()
        end
        return true
    end
    if DIRS[keyCode] then
        if juego.clave == 'carpinteria' then
            golpear(DIRS[keyCode])
        end
        return true -- durante el minijuego las flechas no mueven al personaje
    end
    return false
end

-- Saltar a mitad: el servidor fabrica como siempre (la carga de 2 s). En la Cocina, si ya se pasó, se quema.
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
    if conJuego(elegida) and not g_settings.getBoolean('crafteo-saltar') then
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
