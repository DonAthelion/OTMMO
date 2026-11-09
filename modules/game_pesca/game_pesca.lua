-- OT-MMO: minijuego de pesca «Tira y afloja» y Cuaderno del pescador (piloto, 9-nov; vault OT-MMO/diseno/pesca.md).
-- Solo dibuja y cuenta lo que hace el jugador: el servidor (server/scripts/pesca/pesca.lua) decide la picada, valida los
-- tiempos y da el resultado. La física es la misma en los dos lados (fisica.lua, PescaFisica): aquí se avanza con el
-- reloj del cliente para dibujar; el servidor la vuelve a simular con los tiempos validados.
-- Opcode extendido 152:
--   «L|sitio|franja|clima|cebo»  lanzaste (se acusa con «A») · «P|ventana»  ¡pica! (se responde «R|ms|asistido»)
--   «S|semilla|comp|dif|alto|asistido|cofreT|cofreY|especie|caña|cebo|cofrePct»  empieza: «K|0|0» y luego
--   «K|n|ms|1» (pulsa) / «K|n|ms|0» (suelta) en directo; al acabar, «G|ms,ms,...|fin» · «Q» soltar el sedal
--   «T|resultado|especie|item|talla|perfecta|cofre|nueva|motivo»  resultado · «C|...»  el Cuaderno (se pide con «N»)
local OPCODE = 152
local HUECO = 30 -- ms mínimos entre dos entradas (el servidor rechaza menos)
local PISTA = 298 -- alto interior de la pista (300 - borde)
local MEDIDOR = 296 -- alto interior del medidor (300 - margen)

pescaController = Controller:new()

local ventana, cuaderno = nil, nil
local fase = nil -- nil, espera, picada, reaccion, juego, fin
local datos = {} -- lo de «L»: sitio, franja, clima, cebo
local juego = nil
local ciclo = nil
local cierre = nil
local tPicada = 0
local fotoFila = 0
local abajo = false -- Espacio o ratón mantenido (sin la repetición del teclado)

local COMP = { tranquilo = 'Tranquilo', mixto = 'Mixto', fondo = 'De fondo', boyante = 'Boyante', huidizo = 'Huidizo' }
local FRANJA = { Alba = 0, ['Día'] = 1, Ocaso = 2, Noche = 3 }
local MOJADO = { Lluvia = true, Tormenta = true, Temporal = true }
local PALABRAS = { pica = 31, atrapado = 55, perfecta = 55, escapo = 55, tarde = 33, cofre = 37 }
local MOVER = { [KeyUp] = true, [KeyDown] = true, [KeyLeft] = true, [KeyRight] = true, [KeyW] = true, [KeyA] = true,
                [KeyS] = true, [KeyD] = true }

local AYUDA = {
    espera = 'Cuando pique, pulsa Espacio o haz clic: tienes un instante.\n\nMoverte o recibir daño recoge el sedal.',
    juego = 'Mantén Espacio o el botón del ratón: el sedal sube. Suelta: baja.\n\nCon el pez dentro del sedal, la captura sube; fuera, baja.\n\n100 %: lo sacas.\n0 %: se escapa.',
    cofre = '\n\nPasa por el cofre para llevártelo también.',
}

local function ahora()
    return g_clock.millis()
end

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function fila(w, rotulo, valor, color)
    w.rotulo:setText(rotulo)
    w.valor:setText(valor)
    w.valor:setColor(color or OtmmoTheme.color.text)
end

local function foto(k)
    ventana.area.escena.foto:setImageClip({ x = k * 120, y = fotoFila * 72, width = 120, height = 72 })
end

local function palabra(nombre)
    local w = ventana.area.escena.palabra
    if not nombre or not PALABRAS[nombre] then
        w:hide()
        return
    end
    w:setImageSource('/images/pesca/texto/' .. nombre)
    w:setSize({ width = PALABRAS[nombre] * 2, height = 22 })
    w:show()
    w:raise()
end

local function pararCiclo()
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
end

local function ocultar()
    pararCiclo()
    if cierre then
        removeEvent(cierre)
        cierre = nil
    end
    fase, juego, abajo = nil, nil, false
    if ventana then
        ventana:hide()
    end
end

-- Pista: de 0 (fondo) a 1000 (arriba) -> margen desde arriba en px.
local function y(u)
    return 1 + math.floor((1 - u / 1000) * PISTA + 0.5)
end

local function pintarMedidor(m)
    local a = ventana.area
    local h = math.max(0, math.min(MEDIDOR, math.floor(m * MEDIDOR + 0.5)))
    a.medidor.lleno:setHeight(math.max(1, h))
    a.medidor.lleno:setVisible(h > 0)
    a.porcentaje:setMarginTop(math.max(0, math.min(270, 300 - 2 - h - 8)))
    a.porcentaje:setText(string.format('%d %%', math.floor(m * 100 + 0.0001)))
end

local function pintarSedal(b, alto)
    local s = ventana.area.pista.sedal
    s:setHeight(math.max(4, math.floor(alto / 1000 * PISTA + 0.5)))
    s:setMarginTop(y(b + alto))
end

local function pintar()
    local e, p = juego.e, juego.p
    local pista = ventana.area.pista
    pintarSedal(e.b, p.alto)
    pista.pez:setMarginTop(y(e.pez) - 8)
    pista.pez:setVisible(e.t >= PescaFisica.LEAD - 200)
    local k = e.cofre
    local verCofre = k ~= nil and k.visto and not k.hecho
    pista.cofre:setVisible(verCofre)
    pista.anillo:setVisible(verCofre)
    if verCofre then
        pista.cofre:setMarginTop(y(k.y) - 8)
        pista.anillo.lleno:setWidth(math.floor(18 * k.p + 0.5))
    end
    if k and k.hecho and not juego.cofreVisto then
        juego.cofreVisto = true
        fila(ventana.area.filaCofre, 'Cofre del tesoro', '¡enganchado!', OtmmoTheme.color.accent)
        palabra('cofre')
        juego.palabraHasta = ahora() + 900
    end
    pintarMedidor(e.m)
    pista.sedal:setBorderColor(e.dentro and OtmmoTheme.color.accent or OtmmoTheme.color.border)
end

local function tic()
    if not ventana or not fase then
        return pararCiclo()
    end
    local t = ahora()
    if fase == 'espera' then
        foto(math.floor(t / 500) % 2)
    elseif fase == 'picada' or fase == 'reaccion' then
        foto(2)
    elseif fase == 'juego' and juego then
        foto(3 + math.floor(t / 180) % 2)
        PescaFisica.avanzar(juego.e, juego.p, juego.eventos, t - juego.inicio)
        pintar()
        if juego.palabraHasta and t > juego.palabraHasta then
            juego.palabraHasta = nil
            palabra(nil)
        end
        if juego.e.fin and not juego.enviado then
            juego.enviado = true
            local ms = {}
            for i, ev in ipairs(juego.eventos) do
                ms[i] = ev[1]
            end
            enviar(string.format('G|%s|%d', table.concat(ms, ','), t - juego.inicio))
            ventana.area.estado:setText(juego.e.fin == 'atrapado' and 'Sacando el pez...' or 'Se suelta...')
        end
    end
end

local function abrirVentana()
    if not ventana then
        ventana = g_ui.displayUI('pesca')
        if OtmmoVentanas and OtmmoVentanas.recordar then
            OtmmoVentanas.recordar(ventana, 'pesca')
        end
        ventana.asistido:setChecked(g_settings.getBoolean('pesca-asistido'))
        connect(ventana, { onKeyDown = function(_, keyCode) return modules.game_pesca.tecla(keyCode, true) end,
                           onKeyUp = function(_, keyCode) return modules.game_pesca.tecla(keyCode, false) end })
    end
    if cierre then
        removeEvent(cierre)
        cierre = nil
    end
    ventana:show()
    ventana:raise()
    ventana:focus()
end

-- «L»: lanzaste. Ventana en espera.
local function lanzado(partes)
    abrirVentana()
    datos = { sitio = partes[2] or '', franja = partes[3] or '', clima = partes[4] or '', cebo = partes[5] == '1' }
    fotoFila = ((datos.sitio:find('Bah') and 0) or 4) + (FRANJA[datos.franja] or 1)
    local a = ventana.area
    ventana.cabecera:setText(string.format('%s · %s · %s', datos.sitio, datos.franja, datos.clima))
    a.escena.lluvia:setVisible(MOJADO[datos.clima] == true)
    a.estado:setText('Esperando la picada...')
    fila(a.comp, 'Comportamiento', '-', OtmmoTheme.color.text2)
    fila(a.especie, 'Especie', '-', OtmmoTheme.color.text2)
    fila(a.cana, 'Caña de junco', '', OtmmoTheme.color.text2)
    fila(a.cebo, datos.cebo and 'Lombriz' or 'Sin cebo', datos.cebo and 'picada -30 %' or '', OtmmoTheme.color.text2)
    fila(a.filaCofre, 'Cofre del tesoro', '-', OtmmoTheme.color.text2)
    a.ayuda:setText(AYUDA.espera)
    a.pista.pez:hide()
    a.pista.cofre:hide()
    a.pista.anillo:hide()
    pintarSedal(0, 240)
    a.pista.sedal:setBorderColor(OtmmoTheme.color.border)
    pintarMedidor(PescaFisica.INICIO)
    palabra(nil)
    fase, juego, abajo = 'espera', nil, false
    foto(0)
    enviar('A')
    pararCiclo()
    ciclo = cycleEvent(tic, 16)
end

local function picada(partes)
    if not ventana or fase ~= 'espera' then
        return
    end
    fase = 'picada'
    tPicada = ahora()
    palabra('pica')
    ventana.area.estado:setText('¡Pica! Tira ya')
    ventana:raise()
    ventana:focus()
end

local function empezar(partes)
    if not ventana or (fase ~= 'reaccion' and fase ~= 'picada') then
        return
    end
    local p = { semilla = tonumber(partes[2]) or 1, comp = partes[3] or 'mixto', dif = tonumber(partes[4]) or 10,
                alto = tonumber(partes[5]) or 240, asistido = partes[6] == '1', cofreT = tonumber(partes[7]) or 0,
                cofreY = tonumber(partes[8]) or 0 }
    juego = { p = p, e = PescaFisica.nuevo(p), eventos = {}, inicio = ahora() }
    enviar('K|0|0') -- acuse: el servidor mide el desfase con esto
    fase = 'juego'
    abajo = false
    local a = ventana.area
    palabra(nil)
    a.estado:setText(partes[9] ~= '?' and 'Algo tira del sedal' or 'Algo tira del sedal')
    fila(a.comp, 'Comportamiento', COMP[p.comp] or p.comp)
    fila(a.especie, 'Especie', (partes[9] == '?' or not partes[9]) and '? (sin anotar en el Cuaderno)' or partes[9])
    fila(a.cana, partes[10] or 'Caña de junco', string.format('sedal %d %%', math.floor(p.alto / 10 + 0.5)), OtmmoTheme.color.text2)
    local pct = tonumber(partes[12]) or 0
    if p.asistido then
        fila(a.filaCofre, 'Cofre del tesoro', 'asistido: no', OtmmoTheme.color.text2)
    else
        fila(a.filaCofre, 'Cofre del tesoro', string.format('%d %%', pct), OtmmoTheme.color.accent)
    end
    a.ayuda:setText(AYUDA.juego .. (p.cofreT > 0 and AYUDA.cofre or ''))
    ventana:focus()
end

local RESULTADO = {
    atrapado = { 'atrapado', 5 }, escapado = { 'escapo', 6 }, rechazado = { 'escapo', 6 }, tarde = { 'tarde', 6 },
    objeto = { nil, 5 }, cortado = { nil, 6 }, soltado = { nil, 6 }, vacio = { nil, 6 },
}

local function resultado(r, nombre, talla, perfecta, cofre, nueva, motivo)
    if not ventana or not fase then
        return
    end
    fase = 'fin'
    local cfg = RESULTADO[r] or { nil, 6 }
    foto(cfg[2])
    local a = ventana.area
    if r == 'atrapado' then
        palabra(perfecta and 'perfecta' or 'atrapado')
        a.estado:setText(string.format('%s · %d cm', nombre, talla))
        fila(a.especie, 'Especie', nueva and (nombre .. ' · nueva') or nombre, nueva and OtmmoTheme.color.accent or nil)
        if cofre then
            fila(a.filaCofre, 'Cofre del tesoro', 'tuyo', OtmmoTheme.color.accent)
        end
        pintarMedidor(1)
    elseif r == 'objeto' then
        a.estado:setText('Sacas: ' .. nombre)
    elseif r == 'tarde' then
        palabra('tarde')
        a.estado:setText('Se fue: tira en cuanto pique')
    elseif r == 'escapado' or r == 'rechazado' then
        palabra('escapo')
        a.estado:setText(r == 'rechazado' and 'Se escapó (no cuenta)' or 'Se escapó')
        pintarMedidor(0)
    else
        a.estado:setText(motivo ~= '' and (motivo:sub(1, 1):upper() .. motivo:sub(2)) or 'Recoges el sedal')
    end
    pararCiclo()
    local espera = (r == 'cortado' or r == 'soltado') and 900 or 2200
    cierre = scheduleEvent(function()
        cierre = nil
        if fase == 'fin' then
            ocultar()
        end
    end, espera)
end

-- Entradas ---------------------------------------------------------------------------------------------------------
local function registrar(mantiene)
    local t = ahora() - juego.inicio
    local ev = juego.eventos
    if #ev >= 250 then
        return
    end
    if #ev > 0 and t < ev[#ev][1] + HUECO then
        t = ev[#ev][1] + HUECO -- el servidor pide 30 ms entre entradas: esta cuenta un poco más tarde
    end
    t = math.max(0, t)
    ev[#ev + 1] = { t, mantiene }
    enviar(string.format('K|%d|%d|%d', #ev, t, mantiene and 1 or 0))
end

local function pulsar(mantiene)
    if mantiene == abajo then
        return
    end
    abajo = mantiene
    if fase == 'picada' and mantiene then
        fase = 'reaccion'
        palabra(nil)
        ventana.area.estado:setText('¡Tira!')
        enviar(string.format('R|%d|%d', ahora() - tPicada, g_settings.getBoolean('pesca-asistido') and 1 or 0))
    elseif fase == 'juego' and juego and not juego.e.fin then
        registrar(mantiene)
    end
end

function tecla(keyCode, baja)
    if not fase then
        return false
    end
    if keyCode == KeySpace then
        pulsar(baja)
        return true
    end
    if MOVER[keyCode] and fase ~= 'espera' then
        return true -- durante la picada y el juego las flechas no mueven al personaje (moverse corta la pesca)
    end
    return false
end

function raton(mantiene)
    if fase then
        pulsar(mantiene)
    end
end

function soltar()
    if fase and fase ~= 'fin' then
        enviar('Q')
    end
    ocultar()
end

function opcionAsistido(valor)
    g_settings.set('pesca-asistido', valor)
end

-- Cuaderno -----------------------------------------------------------------------------------------------------------
function pedirCuaderno()
    enviar('N')
end

function cerrarCuaderno()
    if cuaderno then
        cuaderno:hide()
    end
end

local function ficha(e)
    if e.n > 0 then
        cuaderno.nombre:setText(e.nombre)
        local donde = table.concat({ e.sitio, e.franja, e.clima }, ' · ')
        cuaderno.ficha:setText(string.format('Capturas: %d · récord: %d cm · perfectas: %d\nLa primera: %s', e.n, e.talla,
            e.perfectas, donde))
    else
        cuaderno.nombre:setText('Sin anotar')
        cuaderno.ficha:setText('Aún no la has pescado. Prueba otras aguas, otra hora u otro tiempo.')
    end
end

local function mostrarCuaderno(buffer)
    if not cuaderno then
        cuaderno = g_ui.displayUI('cuaderno')
    end
    cuaderno:show()
    cuaderno:raise()
    cuaderno:focus()
    local caja = cuaderno.casillas
    caja:destroyChildren()
    local conocidas, total, primera = 0, 0, nil
    for _, f in ipairs((buffer:sub(3)):split('~')) do
        local c = f:split('^')
        if #c >= 6 then
            total = total + 1
            local e = { id = c[1], nombre = c[2], item = tonumber(c[3]) or 0, n = tonumber(c[4]) or 0, talla = tonumber(c[5]) or 0,
                        perfectas = tonumber(c[6]) or 0, sitio = c[7] or '', franja = c[8] or '', clima = c[9] or '' }
            local w = g_ui.createWidget('CasillaEspecie', caja)
            w.icono:setItemId(e.item)
            if e.n > 0 then
                conocidas = conocidas + 1
                w.duda:hide()
                w:setTooltip(e.nombre)
            else
                w.icono:setOpacity(0.15)
                w:setTooltip('Sin anotar')
            end
            w.onFocusChange = function(_, foco)
                if foco then
                    ficha(e)
                end
            end
            if not primera or (e.n > 0 and primera.e.n == 0) then
                primera = { w = w, e = e }
            end
        end
    end
    cuaderno.cuenta:setText(string.format('%d / %d especies', conocidas, total))
    local ancho = cuaderno.barra:getWidth() - 2
    cuaderno.barra.lleno:setWidth(total > 0 and math.floor(ancho * conocidas / total) or 0)
    if primera then
        caja:focusChild(primera.w, KeyboardFocusReason)
        ficha(primera.e)
    end
end

-- Opcode ------------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    local c = buffer:sub(1, 1)
    if c == 'C' then
        return mostrarCuaderno(buffer)
    end
    -- split('|') se salta los campos vacíos: se parte a mano
    local partes = {}
    for campo in (buffer .. '|'):gmatch('([^|]*)|') do
        partes[#partes + 1] = campo
    end
    if c == 'L' then
        lanzado(partes)
    elseif c == 'P' then
        picada(partes)
    elseif c == 'S' then
        empezar(partes)
    elseif c == 'T' then
        resultado(partes[2], partes[3] or '', tonumber(partes[5]) or 0, partes[6] == '1', partes[7] == '1', partes[8] == '1',
            partes[9] or '')
    end
end

-- Estado para las pruebas (arnés aislado: el conductor XTest lee dónde están el pez y el sedal).
function estado()
    return fase, juego
end

-- Capturas sin servidor: modules.game_pesca.probar('L|Bahía del Faro|Día|Despejado|1').
function probar(buffer)
    onOpcode(nil, OPCODE, buffer)
end

function pescaController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function pescaController:onTerminate()
    if fase and fase ~= 'fin' then
        enviar('Q')
    end
    ocultar()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if ventana then
        ventana:destroy()
        ventana = nil
    end
    if cuaderno then
        cuaderno:destroy()
        cuaderno = nil
    end
end

function pescaController:onGameEnd()
    ocultar()
    cerrarCuaderno()
end
