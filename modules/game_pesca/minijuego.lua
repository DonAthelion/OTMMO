-- OT-MMO: minijuego de la pesca (11-nov; vault OT-MMO/diseno/pesca-v2.md §13; servidor server/scripts/pesca/pesca.lua).
-- Arte propio en data/images/game/pesca (fuente: arte/pesca/minijuego/build.py del repo ot-mmo).
--
--   lance   «L»: el corcho flota en su casilla con el sedal hasta la mano; ESPACIO queda para la pesca (no dispara atajos).
--   picada  «P|tok|ventana|x,y,z»: «!» sobre el pescador, la tecla ESPACIO y una franja con el tiempo que queda. ESPACIO
--           (o un clic en la tecla) manda «E|tok». El chat: si había una caja de texto escribiendo, la pesca le quita el
--           teclado durante la picada y el minijuego y se lo devuelve al acabar (con lo escrito intacto).
--   juego   «J|...»: la barra vertical junto al pescador. Mantener ESPACIO (o el botón izquierdo sobre la barra) sube la
--           zona de captura, que cae sola. El pez se mueve con la semilla, la velocidad y los arranques que manda el
--           servidor. Pez dentro: el medidor se llena; fuera, se vacía. Lleno: «R|tok|1|limpia|nudos». Vacío: gasta un nudo
--           (vuelve al punto de partida) o, sin nudos, «R|tok|0|0|nudos». El servidor comprueba los tiempos.
--   fin     «X»: captura (el nombre y la talla suben sobre el pescador; la lluvia de chispas la pone el servidor) o escape
--           (la barra tiembla y se apaga; el servidor salpica en el corcho).
-- Funciona igual en el cliente de Windows y en el web: solo usa widgets, eventos de teclado y de ratón.

Minijuego = {}
local MJ = Minijuego

local IMG = '/images/game/pesca/'
local ESC = 2 -- el arte va a ×2
local CARRIL = { x = 4, y = 4, w = 12, h = 96 } -- en el marco, a 1×
local RANURA = { x = 20, y = 4, w = 6, h = 96 }
local PASO = 10 -- ms de cada paso de la simulación

local TINTES = { -- color del pez por rango (el gris del arte se multiplica)
    comun = '#d6dde3', poco = '#9fe0a0', raro = '#8fc4ff', epico = '#d7a3ff', cofre = '#ffffff', legendario = '#ffffff',
}
local COLOR_RANGO = { comun = '#e8e8e8', poco = '#7fd37f', raro = '#6fb2ff', epico = '#c890ff', legendario = '#f4c64e',
    cofre = '#e6d3a3' }

local estado = {} -- lance actual
local raiz = nil -- gameRootPanel
local mapa = nil
local w = {} -- widgets
local evento = nil
local teclas = nil -- widget que recibe el teclado durante la pesca
local focoPrevio = nil -- lo que tenía el teclado antes (la caja del chat, normalmente)
local enviarFn = nil

-- utilidades ------------------------------------------------------------------------------------------------------------
local function ahora()
    return g_clock.millis()
end

local function crear(clase, padre)
    local x = g_ui.createWidget(clase or 'UIWidget', padre or raiz)
    x:setPhantom(true)
    return x
end

local function imagen(nombre, ancho, alto, padre)
    local x = crear('UIWidget', padre)
    x:setImageSource(IMG .. nombre)
    x:setImageSmooth(false)
    x:setSize({ width = ancho * ESC, height = alto * ESC })
    return x
end

local function cuadro(x, i, ancho, alto)
    x:setImageClip({ x = i * ancho, y = 0, width = ancho, height = alto })
end

local function destruir(x)
    if x and not x:isDestroyed() then
        x:destroy()
    end
end

local function rectDe(pos)
    if not mapa or not pos then
        return nil
    end
    local r = mapa:getTileRect(pos)
    if not r or not r.width or r.width <= 0 then
        return nil
    end
    return r
end

local function miPos()
    local yo = g_game.getLocalPlayer()
    return yo and yo:getPosition()
end

-- Generador con semilla (Park-Miller): el movimiento del pez es el que el servidor sembró.
local function azar(semilla)
    local s = (semilla % 2147483646) + 1
    return function(a, b)
        s = (s * 16807) % 2147483647
        local u = (s - 1) / 2147483646
        if a then
            return a + (b - a) * u
        end
        return u
    end
end

-- Teclado ---------------------------------------------------------------------------------------------------------------
local function cadenaFoco()
    local x = rootWidget
    while x and x:getFocusedChild() do
        x = x:getFocusedChild()
    end
    return x
end

local function enfocar(x)
    local hijo, padre = x, x:getParent()
    while padre do
        padre:focusChild(hijo, ActiveFocusReason)
        hijo, padre = padre, padre:getParent()
    end
end

local function tomarTeclado()
    if not teclas or teclas:isDestroyed() then
        return
    end
    if teclas:isFocused() and cadenaFoco() == teclas then
        return
    end
    local f = cadenaFoco()
    if f and f ~= teclas and not focoPrevio then
        focoPrevio = f
    end
    enfocar(teclas)
end

local function soltarTeclado()
    local f = focoPrevio
    focoPrevio = nil
    if f and not f:isDestroyed() and f:isVisible() then
        enfocar(f)
    elseif teclas and not teclas:isDestroyed() and teclas:isFocused() then
        local gi = modules.game_interface
        local mp = gi and gi.getMapPanel and gi.getMapPanel()
        if mp then
            enfocar(mp)
        end
    end
end

local function pulsar(abajo)
    if abajo then
        if estado.fase == 'picada' then
            estado.fase = 'enganchando'
            enviarFn('E|' .. estado.tok)
            if w.tecla then
                cuadro(w.tecla, 1, 30, 11)
            end
        end
        estado.sube = true
    else
        estado.sube = false
    end
end

local function crearTeclas()
    if teclas and not teclas:isDestroyed() then
        return
    end
    teclas = g_ui.createWidget('UIWidget', raiz)
    teclas:setId('pescaTeclas')
    teclas:setSize({ width = 1, height = 1 })
    teclas:setPosition({ x = 0, y = 0 })
    teclas:setPhantom(true)
    teclas:setFocusable(true)
    g_keyboard.bindKeyDown('Space', function()
        pulsar(true)
        return true
    end, teclas)
    g_keyboard.bindKeyUp('Space', function()
        pulsar(false)
        return true
    end, teclas)
    g_keyboard.bindKeyPress('Space', function()
        return true -- la repetición del teclado tampoco sale de aquí
    end, teclas)
    teclas.onKeyText = function(_, texto)
        return texto == ' ' -- y el espacio no llega a ninguna caja de texto
    end
end

-- Corcho y sedal ----------------------------------------------------------------------------------------------------------
local PUNTOS = 14

local function crearCorcho()
    if w.corcho then
        return
    end
    w.sedal = {}
    for i = 1, PUNTOS do
        local p = crear()
        p:setSize({ width = 2, height = 2 })
        p:setBackgroundColor('#e6d3a3b0')
        w.sedal[i] = p
    end
    w.ondas = imagen('ondas', 16, 6)
    w.ondas:setOpacity(0)
    w.corcho = imagen('corcho', 7, 10)
    cuadro(w.corcho, 0, 7, 10)
end

local function quitarCorcho()
    if w.sedal then
        for _, p in ipairs(w.sedal) do
            destruir(p)
        end
    end
    destruir(w.corcho)
    destruir(w.ondas)
    w.sedal, w.corcho, w.ondas = nil, nil, nil
end

local function pintarCorcho(t)
    if not w.corcho then
        return
    end
    local rc, rp = rectDe(estado.corcho), rectDe(miPos())
    if not rc or not rp then
        w.corcho:hide()
        w.ondas:hide()
        for _, p in ipairs(w.sedal) do
            p:hide()
        end
        return
    end
    local fase = estado.fase
    local tension = (fase == 'juego' or fase == 'enganchando')
    local hundido = fase == 'picada' or tension
    local cx, cy = rc.x + rc.width / 2, rc.y + rc.height / 2
    local mece = hundido and math.sin(t / 45) * 2 or math.sin(t / 380) * 2
    if tension then
        cx = cx + math.sin(t / 31) * 2 -- el pez tira del corcho
    end
    cuadro(w.corcho, hundido and 1 or 0, 7, 10)
    w.corcho:show()
    w.corcho:setPosition({ x = math.floor(cx - 7), y = math.floor(cy - 16 + mece) })
    -- ondas: abren cada 1,2 s flotando; rápidas en la picada y en la pelea
    local periodo = hundido and 420 or 1200
    local k = (t % periodo) / periodo
    w.ondas:show()
    cuadro(w.ondas, math.min(2, math.floor(k * 3)), 16, 6)
    w.ondas:setOpacity(1 - k * 0.8)
    w.ondas:setPosition({ x = math.floor(cx - 16), y = math.floor(cy - 2) })
    -- sedal: de la mano (arriba a un lado del pescador) al corcho, con comba que se tensa en la pelea
    local hx = rp.x + rp.width * (rc.x >= rp.x and 0.85 or 0.15)
    local hy = rp.y + rp.height * 0.05
    local tx, ty = cx, cy - 16 + mece
    local comba = tension and (math.sin(t / 60) * 2) or (18 + math.sin(t / 380) * 3)
    for i, p in ipairs(w.sedal) do
        local u = i / (PUNTOS + 1)
        local x = hx + (tx - hx) * u
        local y = hy + (ty - hy) * u + comba * 4 * u * (1 - u)
        p:show()
        p:setPosition({ x = math.floor(x), y = math.floor(y) })
    end
end

-- Aviso de la picada -------------------------------------------------------------------------------------------------------
local function crearAviso()
    w.aviso = imagen('aviso', 8, 18)
    w.tecla = imagen('tecla', 30, 11)
    cuadro(w.tecla, 0, 30, 11)
    w.tecla:setPhantom(false)
    w.tecla.onMousePress = function(_, _, boton)
        if boton == MouseLeftButton then
            pulsar(true)
            return true
        end
    end
    w.tecla.onMouseRelease = function()
        pulsar(false)
        return true
    end
    w.teclaTexto = crear('GameLabelStrong')
    w.teclaTexto:setText('ESPACIO')
    w.teclaTexto:setColor('#2a2620')
    w.teclaTexto:setTextAutoResize(true)
    w.franja = crear()
    w.franja:setBackgroundColor('#c7a86b')
    w.franjaFondo = crear()
    w.franjaFondo:setBackgroundColor('#120e0bc0')
    w.franjaFondo:raise()
    w.franja:raise()
end

local function quitarAviso()
    for _, k in ipairs({ 'aviso', 'tecla', 'teclaTexto', 'franja', 'franjaFondo' }) do
        destruir(w[k])
        w[k] = nil
    end
end

local function pintarAviso(t)
    if not w.aviso then
        return
    end
    local rp = rectDe(miPos())
    if not rp then
        return
    end
    local cx = rp.x + rp.width / 2
    -- de abajo arriba, por encima del nombre: la tecla ESPACIO, la franja del tiempo y el «!»
    local ty = math.floor(rp.y - rp.height * 0.62 - 24)
    local e = t - estado.tPicada
    -- el «!» entra grande y se asienta (180 ms), luego late
    local s = e < 90 and (0.6 + e / 90 * 0.6) or e < 180 and (1.2 - (e - 90) / 90 * 0.2) or (1 + math.sin(e / 90) * 0.04)
    local aw, ah = math.floor(16 * s), math.floor(36 * s)
    w.aviso:setSize({ width = aw, height = ah })
    w.aviso:setPosition({ x = math.floor(cx - aw / 2), y = ty - 10 - ah })
    local pulsada = estado.fase ~= 'picada' or math.floor(e / 260) % 2 == 1
    cuadro(w.tecla, pulsada and 1 or 0, 30, 11)
    w.tecla:setPosition({ x = math.floor(cx - 30), y = ty })
    w.teclaTexto:setPosition({ x = math.floor(cx - w.teclaTexto:getWidth() / 2), y = ty + 3 + (pulsada and 2 or 0) })
    local resto = math.max(0, 1 - e / math.max(1, estado.ventana))
    w.franjaFondo:setRect({ x = math.floor(cx - 28), y = ty - 7, width = 56, height = 4 })
    w.franja:setRect({ x = math.floor(cx - 27), y = ty - 6, width = math.max(0, math.floor(54 * resto)), height = 2 })
end

-- La barra ----------------------------------------------------------------------------------------------------------------
local function crearBarra()
    local b = crear()
    b:setSize({ width = 30 * ESC, height = 104 * ESC })
    b:setPhantom(false)
    b.onMousePress = function(_, _, boton)
        if boton == MouseLeftButton then
            pulsar(true)
            return true
        end
    end
    b.onMouseRelease = function()
        pulsar(false)
        return true
    end
    w.barra = b
    w.marco = imagen('marco', 30, 104, b)
    w.zona = crear('UIWidget', b)
    w.zona:setBorderWidth(2)
    w.lleno = crear('UIWidget', b)
    w.chispa = imagen('chispa', 6, 4, b)
    w.pez = imagen(estado.dif.tipo == 'leyenda' and 'leyenda' or estado.dif.tipo == 'cofre' and 'cofre' or 'pez',
        estado.dif.tipo == 'leyenda' and 14 or 12, estado.dif.tipo == 'leyenda' and 11 or (estado.dif.tipo == 'cofre' and 10 or 9), b)
    if estado.dif.tipo == 'pez' then
        w.pez:setImageColor(TINTES[estado.dif.rango] or '#ffffff')
    end
    w.carrete = imagen('carrete', 12, 12, raiz)
    w.nudos = {}
    for i = 1, estado.dif.nudos do
        local n = crear()
        n:setSize({ width = 8, height = 8 })
        n:setBackgroundColor('#c7a86b')
        n:setBorderWidth(1)
        n:setBorderColor('#120e0b')
        w.nudos[i] = n
    end
end

local function quitarBarra()
    if w.nudos then
        for _, n in ipairs(w.nudos) do
            destruir(n)
        end
    end
    destruir(w.carrete)
    destruir(w.barra)
    w.barra, w.marco, w.zona, w.lleno, w.chispa, w.pez, w.carrete, w.nudos = nil, nil, nil, nil, nil, nil, nil, nil
end

local function colorMedidor(v)
    if v < 35 then
        return '#b5533c'
    elseif v < 70 then
        return '#c7a86b'
    end
    return '#7fbf6a'
end

local function pintarBarra(t)
    local b = w.barra
    if not b then
        return
    end
    local j = estado.juego
    local rp = rectDe(miPos())
    local bx, by
    if rp then
        bx = rp.x + rp.width + math.floor(rp.width * 0.4)
        if raiz and bx + 60 > raiz:getX() + raiz:getWidth() then
            bx = rp.x - math.floor(rp.width * 0.4) - 60 -- sin sitio a la derecha: a la izquierda
        end
        by = rp.y + rp.height / 2 - 104
    else
        bx, by = b:getX(), b:getY()
    end
    -- temblor: al escapar (fuerte), en los tirones de la leyenda (ligero) y al gastar un nudo
    local tiembla = 0
    if estado.tTemblor and t < estado.tTemblor then
        tiembla = estado.fuerzaTemblor or 3
    end
    if tiembla > 0 then
        bx = bx + math.floor(math.sin(t / 17) * tiembla)
        by = by + math.floor(math.cos(t / 23) * tiembla * 0.5)
    end
    bx, by = math.floor(bx), math.floor(by)
    b:setPosition({ x = bx, y = by })
    w.marco:setPosition({ x = bx, y = by })
    local cx0, cy0, ch = bx + CARRIL.x * ESC, by + CARRIL.y * ESC, CARRIL.h * ESC
    -- zona
    local zh = math.max(8, math.floor(j.zh / 1000 * ch))
    local zy = cy0 + ch - math.floor((j.zy + j.zh) / 1000 * ch)
    w.zona:setRect({ x = cx0, y = zy, width = CARRIL.w * ESC, height = zh })
    if j.dentro then
        local pulso = 0.5 + 0.5 * math.sin(t / 70)
        w.zona:setBackgroundColor(pulso > 0.5 and '#e6d3a380' or '#e6d3a368')
        w.zona:setBorderColor('#fbf4e0')
    else
        w.zona:setBackgroundColor('#c7a86b40')
        w.zona:setBorderColor('#9c8155')
    end
    -- pez: aletea (3 cuadros, más deprisa cuanto más corre), se inclina con la velocidad y se mece
    local tipo = estado.dif.tipo
    local fw, fh = (tipo == 'leyenda' and 14 or 12), (tipo == 'leyenda' and 11 or (tipo == 'cofre' and 10 or 9))
    local rapidez = math.abs(j.fv) / math.max(1, estado.dif.vel)
    local n = tipo == 'cofre' and 2 or 3
    local ritmo = tipo == 'cofre' and 260 or math.floor(160 - 90 * math.min(1, rapidez))
    cuadro(w.pez, math.floor(t / ritmo) % n, fw, fh)
    local px = cx0 + math.floor((CARRIL.w * ESC - fw * ESC) / 2) + math.floor(math.sin(t / 110) * 1.5)
    local py = cy0 + ch - math.floor(j.fy / 1000 * ch) - math.floor(fh * ESC / 2)
    w.pez:setPosition({ x = px, y = py })
    w.pez:setRotation(math.max(-25, math.min(25, -j.fv / math.max(1, estado.dif.vel) * 22)))
    -- medidor
    local mx, my, mh = bx + RANURA.x * ESC, by + RANURA.y * ESC, RANURA.h * ESC
    local lh = math.floor(math.max(0, math.min(100, j.medidor)) / 100 * mh)
    w.lleno:setRect({ x = mx, y = my + mh - lh, width = RANURA.w * ESC, height = lh })
    w.lleno:setBackgroundColor(colorMedidor(j.medidor))
    if j.dentro and lh > 2 then
        w.chispa:show()
        w.chispa:setPosition({ x = mx, y = my + mh - lh - 3 })
        w.chispa:setOpacity(0.55 + 0.45 * math.sin(t / 55))
    else
        w.chispa:hide()
    end
    -- carrete: gira al recoger; en el tirón, al revés (el pez se lleva sedal)
    w.carrete:setPosition({ x = bx - 12 * ESC + 4, y = by + 104 * ESC - 12 * ESC - 6 })
    w.carrete:setRotation(j.giro % 360)
    -- nudos que quedan, encima del marco
    for i, nd in ipairs(w.nudos) do
        nd:setPosition({ x = bx + 6 + (i - 1) * 11, y = by - 11 })
        nd:setBackgroundColor(i <= j.nudos and '#c7a86b' or '#3f3224')
    end
end

-- Simulación ----------------------------------------------------------------------------------------------------------
local function nuevoRumbo(j, d, t)
    local r = j.azar
    j.cambio = t + r(d.cambio[1], d.cambio[2])
    j.vmax = d.vel
    j.amago = nil
    if d.dardos > 0 and r() * 100 < d.dardos then
        -- arranque brusco a un extremo; un tercio son amagos (salen hacia un lado y se vuelven)
        local arriba = j.fy < 500
        j.ft = arriba and r(820, 960) or r(40, 180)
        j.vmax = d.vel * 1.8
        j.cambio = t + r(450, 700)
        if r() < 0.34 then
            j.amago = { t = t + r(180, 300), ft = arriba and r(60, 200) or r(800, 940) }
        end
    elseif d.tipo == 'cofre' then
        local u = r()
        j.ft = 60 + u * u * 700 -- lo pesado tira hacia el fondo
    else
        j.ft = r(60, 940)
    end
end

local function paso(j, d, t)
    local dt = PASO / 1000
    -- zona: empuje al mantener, gravedad al soltar; rebota un poco en el fondo
    if estado.sube then
        j.vz = j.vz + 2600 * dt
        j.giro = j.giro + 900 * dt
    else
        j.vz = j.vz - 2000 * dt
    end
    j.vz = math.max(-950, math.min(950, j.vz))
    j.zy = j.zy + j.vz * dt
    local tope = 1000 - j.zh
    if j.zy < 0 then
        j.zy = 0
        j.vz = j.vz < -200 and -j.vz * 0.3 or 0
    elseif j.zy > tope then
        j.zy = tope
        j.vz = 0
    end
    -- pez
    if t >= j.cambio then
        nuevoRumbo(j, d, t)
    end
    if j.amago and t >= j.amago.t then
        j.ft = j.amago.ft
        j.amago = nil
    end
    if j.tirones[1] and t >= j.tirones[1] then -- tirón de la leyenda: se lleva el sedal hacia un extremo
        table.remove(j.tirones, 1)
        j.ft = j.fy < 500 and 960 or 40
        j.vmax = d.vel * 2.2
        j.cambio = t + 700
        estado.tTemblor, estado.fuerzaTemblor = t + 700, 2
        j.giro = j.giro - 400
    end
    local deseo = math.max(-j.vmax, math.min(j.vmax, (j.ft - j.fy) * 4))
    j.fv = j.fv + (deseo - j.fv) * math.min(1, dt * 6)
    j.fy = math.max(30, math.min(970, j.fy + j.fv * dt))
    -- medidor
    local margen = 25
    j.dentro = j.fy >= j.zy - margen and j.fy <= j.zy + j.zh + margen
    if j.dentro then
        j.medidor = j.medidor + d.llenar / 10 * dt
    else
        j.medidor = j.medidor - d.vaciar / 10 * dt
        if j.medidor < d.inicio then
            j.limpia = false
        end
    end
    if j.medidor >= 100 then
        j.medidor = 100
        return 'atrapado'
    end
    if j.medidor <= 0 then
        if j.nudos > 0 then
            j.nudos = j.nudos - 1
            j.usados = j.usados + 1
            j.limpia = false
            j.medidor = d.inicio
            estado.tTemblor, estado.fuerzaTemblor = t + 300, 2
        else
            return 'escapa'
        end
    end
    if t - j.t0 > d.max * 1000 then
        return 'escapa'
    end
end

-- Bucle -----------------------------------------------------------------------------------------------------------------
local function quitarTodo()
    if evento then
        removeEvent(evento)
        evento = nil
    end
    quitarAviso()
    quitarBarra()
    quitarCorcho()
    estado = {}
    soltarTeclado()
end

local function acabarJuego(resultado)
    local j = estado.juego
    if not j or j.acabado then
        return
    end
    j.acabado = resultado
    enviarFn(string.format('R|%s|%d|%d|%d', estado.tok, resultado == 'atrapado' and 1 or 0, (j.limpia and resultado == 'atrapado') and 1 or 0, j.usados))
    if resultado == 'escapa' then
        estado.tTemblor, estado.fuerzaTemblor = ahora() + 380, 4
    end
end

local function tick()
    local t = ahora()
    if not g_game.isOnline() then
        return quitarTodo()
    end
    if estado.fase == 'picada' or estado.fase == 'enganchando' or estado.fase == 'juego' then
        tomarTeclado() -- un clic en el mapa no le quita la tecla a la pesca
    end
    local j = estado.juego
    if j and not j.acabado then
        local real = math.min(100, t - (j.ultimo or t)) -- tras un tirón del propio juego, sin saltos de más de 100 ms
        j.ultimo = t
        j.resto = (j.resto or 0) + real
        while j.resto >= PASO and not j.acabado do
            j.resto = j.resto - PASO
            j.tsim = j.tsim + PASO
            local r = paso(j, estado.dif, j.t0 + j.tsim)
            if r then
                acabarJuego(r)
            end
        end
    end
    pintarCorcho(t)
    pintarAviso(t)
    pintarBarra(t)
    -- la barra se desvanece tras el resultado
    if estado.desvanecer and w.barra then
        local k = (t - estado.desvanecer) / 450
        if k >= 1 then
            quitarBarra()
            estado.desvanecer = nil
        else
            w.barra:setOpacity(1 - k)
            w.marco:setOpacity(1 - k)
            if w.carrete then
                w.carrete:setOpacity(1 - k)
            end
        end
    end
    -- el rótulo de la captura sube y se apaga
    if w.rotulo then
        local k = (t - w.rotulo.t0) / 1900
        if k >= 1 then
            destruir(w.rotulo.caja)
            w.rotulo = nil
        else
            local rp = rectDe(miPos())
            if rp then
                local caja = w.rotulo.caja
                local y = rp.y - rp.height * 0.6 - 30
                if w.barra and w.barra:getOpacity() > 0.3 then
                    y = math.min(y, w.barra:getY() - 44) -- por encima de la barra, que aún se está apagando
                end
                caja:setPosition({ x = math.floor(rp.x + rp.width / 2 - caja:getWidth() / 2), y = math.floor(y - k * 26) })
            end
            w.rotulo.caja:setOpacity(k < 0.7 and 1 or (1 - (k - 0.7) / 0.3))
        end
    end
    if not estado.fase and not w.rotulo and not w.barra then
        removeEvent(evento)
        evento = nil
    end
end

local function arrancarBucle()
    if not evento then
        evento = cycleEvent(tick, 16)
    end
end

local function prepararRaiz()
    local gi = modules.game_interface
    raiz = gi and gi.getRootPanel and gi.getRootPanel()
    mapa = gi and gi.getMapPanel and gi.getMapPanel()
    if raiz then
        crearTeclas()
    end
    return raiz ~= nil
end

local function leerPos(txt)
    local x, y, z = (txt or ''):match('^(%d+),(%d+),(%d+)$')
    if x then
        return { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
    end
end

-- API para game_pesca.lua ------------------------------------------------------------------------------------------------
function MJ.iniciar(fn)
    enviarFn = fn
end

-- «L»: lanzaste (partes[6] = corcho)
function MJ.lance(partes)
    if not prepararRaiz() then
        return
    end
    quitarAviso()
    quitarBarra()
    estado = { fase = 'espera', corcho = leerPos(partes[6]) }
    if estado.corcho then
        crearCorcho()
    end
    -- en la espera, ESPACIO es de la pesca salvo que se esté escribiendo en el chat
    if not g_keyboard.escribiendo() then
        tomarTeclado()
    end
    arrancarBucle()
end

-- «P|tok|ventana|x,y,z»
function MJ.picada(partes)
    if not prepararRaiz() then
        return
    end
    estado.fase = 'picada'
    estado.tok = partes[2]
    estado.ventana = tonumber(partes[3]) or 1200
    estado.corcho = leerPos(partes[4]) or estado.corcho
    estado.tPicada = ahora()
    estado.sube = false
    if estado.corcho then
        crearCorcho()
    end
    quitarAviso()
    crearAviso()
    tomarTeclado()
    arrancarBucle()
end

-- «J|tok|semilla|tipo|zona|vel|cambioMin|cambioMax|dardos|llenar|vaciar|inicio|nudos|tirones|maxS|rango»
function MJ.empezar(p)
    if not prepararRaiz() then
        return
    end
    quitarAviso()
    quitarBarra()
    local d = {
        tipo = p[4], zona = tonumber(p[5]) or 220, vel = tonumber(p[6]) or 300,
        cambio = { tonumber(p[7]) or 1000, tonumber(p[8]) or 2000 }, dardos = tonumber(p[9]) or 0,
        llenar = tonumber(p[10]) or 200, vaciar = tonumber(p[11]) or 180, inicio = tonumber(p[12]) or 30,
        nudos = tonumber(p[13]) or 0, tirones = tonumber(p[14]) or 0, max = tonumber(p[15]) or 60, rango = p[16] or 'comun',
    }
    estado.tok = p[2]
    estado.fase = 'juego'
    estado.dif = d
    local t = ahora()
    local r = azar(tonumber(p[3]) or 1)
    local j = {
        azar = r, t0 = t, tsim = 0, ultimo = t, zh = d.zona, zy = 0, vz = 0, fy = r(350, 650), fv = 0, ft = 500,
        cambio = t + 600, vmax = d.vel, medidor = d.inicio, limpia = true, nudos = d.nudos, usados = 0, giro = 0, tirones = {},
    }
    -- los tirones de la leyenda, repartidos por la pelea (entre el 20 y el 80 % de lo que dura bien llevada)
    local largo = (100 - d.inicio) / (d.llenar / 10) * 1000 * 1.6
    for k = 1, d.tirones do
        j.tirones[#j.tirones + 1] = t + largo * (0.2 + 0.6 * (k - 0.5 + (r() - 0.5) * 0.6) / d.tirones)
    end
    table.sort(j.tirones)
    j.zy = math.max(0, math.min(1000 - j.zh, j.fy - j.zh / 2)) -- la zona empieza con el pez dentro
    estado.juego = j
    crearBarra()
    tomarTeclado()
    arrancarBucle()
end

-- «X|resultado|nombre|item|talla|limpia|nueva|xp|nivel»: fin del lance
function MJ.fin(p)
    local res = p[2]
    local j = estado.juego
    if j and not j.acabado then
        j.acabado = res
    end
    if w.barra then
        if res == 'atrapado' then
            j.medidor = 100
            estado.tTemblor = nil
        elseif estado.tTemblor == nil or estado.tTemblor < ahora() then
            estado.tTemblor, estado.fuerzaTemblor = ahora() + 380, 4
        end
        estado.desvanecer = ahora() + (res == 'atrapado' and 250 or 380)
    end
    quitarAviso()
    quitarCorcho()
    -- el pez capturado: su icono, su nombre y su talla suben sobre el pescador
    if (res == 'atrapado' or res == 'objeto') and (p[3] or '') ~= '' and raiz then
        if w.rotulo then
            destruir(w.rotulo.caja)
        end
        local caja = crear()
        caja:setBackgroundColor('#10161cd8')
        caja:setBorderWidth(1)
        caja:setBorderColor('#c7a86b')
        local item = tonumber(p[4]) or 0
        local icono
        if item > 0 then
            icono = g_ui.createWidget('UIItem', caja)
            icono:setVirtual(true)
            icono:setItemId(item)
            icono:setSize({ width = 32, height = 32 })
            icono:setPhantom(true)
        end
        local txt = crear('GameLabelStrong', caja)
        local talla = tonumber(p[5]) or 0
        txt:setText(p[3] .. (talla > 0 and string.format('  %d cm', talla) or ''))
        local rango = estado.dif and estado.dif.rango or 'comun'
        txt:setColor(COLOR_RANGO[rango] or '#e8e8e8')
        txt:setTextAutoResize(true)
        local ancho = txt:getWidth() + (icono and 36 or 0) + 16
        caja:setSize({ width = ancho, height = 36 })
        if icono then
            icono:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            icono:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
            icono:setMarginLeft(4)
        end
        txt:addAnchor(AnchorRight, 'parent', AnchorRight)
        txt:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        txt:setMarginRight(8)
        w.rotulo = { caja = caja, t0 = ahora() }
    end
    estado.fase = nil
    estado.juego = j
    soltarTeclado()
    arrancarBucle()
end

-- «S|0»: se acabó el modo pesca (te moviste, te hirieron...)
function MJ.cerrar()
    quitarTodo()
end

-- Para las pruebas (arnés aislado): estado interno.
function MJ.estado()
    return estado, w, teclas and teclas:isFocused()
end
