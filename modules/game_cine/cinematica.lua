-- OT-MMO: visor de cinemáticas con ilustraciones a pantalla completa (estilo cutscene de SNES).
-- Datos en cinematicas.lua. Lo abren: el servidor por el opcode 107 «I|id» (game_cine.lua) y el botón
-- Opciones > Ayuda > «Ver introducción» (modules.game_cine.reproducirCinematica('creacion')).
-- Controles: clic, Espacio o Intro = completar el texto / siguiente caja; Retroceso o flecha izq. = caja anterior;
-- Esc o el botón = saltar (pide una segunda pulsación); M = silenciar la música.
local BASE_W, BASE_H = 320, 180
local MS_LETRA = 32                         -- ~30 letras por segundo
local PAUSA = { ['.'] = 250, ['!'] = 250, ['?'] = 250, [':'] = 250, [','] = 120, [';'] = 120 }
local FUNDIDO = 600                         -- a negro entre ilustraciones (mitad de ida, mitad de vuelta)
local CRUCE = 300                           -- entre cajas de la misma ilustración
local FINAL_MS = 3200                       -- cartel final
local PASO = 16

local capa = nil
local est = nil                             -- estado de la cinemática en curso
local anim = {}                             -- [clave] = evento

local function parar(clave)
    if anim[clave] then removeEvent(anim[clave]) end
    anim[clave] = nil
end

local function pararTodo()
    for k in pairs(anim) do parar(k) end
end

local function despues(clave, ms, f)
    parar(clave)
    anim[clave] = scheduleEvent(function() anim[clave] = nil f() end, ms)
end

-- Opacidad de w de `desde` a `hasta` en ms.
local function fundir(clave, w, desde, hasta, ms, alFinal)
    parar(clave)
    local inicio = g_clock.millis()
    local function paso()
        local t = math.min(1, (g_clock.millis() - inicio) / math.max(1, ms))
        w:setOpacity(desde + (hasta - desde) * t)
        if t < 1 then
            anim[clave] = scheduleEvent(paso, PASO)
        else
            anim[clave] = nil
            if alFinal then alFinal() end
        end
    end
    paso()
end

-- ---------------------------------------------------------------------------------------------------------
-- Disposición: ×N entero si cabe (nunca estirar), si no, proporcional; el resto, barras del color de fondo.
local function ajustar()
    if not capa then return end
    local W, H = capa:getWidth(), capa:getHeight()
    if W <= 0 or H <= 0 then return end
    local k = math.min(W / BASE_W, H / BASE_H)
    if k >= 1 then k = math.floor(k) end
    local iw, ih = math.floor(BASE_W * k), math.floor(BASE_H * k)
    capa.imagen:setSize({ width = iw, height = ih })
    local f = iw / 1280 -- márgenes de la referencia 1280x720
    local lado = math.max(16, math.floor(96 * f))
    capa.caja:setMarginLeft(lado)
    capa.caja:setMarginRight(lado)
    capa.caja:setMarginBottom(math.max(12, math.floor(32 * f)))
    capa.caja:setHeight(math.max(96, math.floor(108 * f)))
end

-- Corta el texto en líneas que caben en el ancho de la caja, con la misma fuente (medidor).
local function envolver(texto)
    local ancho = capa.caja.texto:getWidth()
    if ancho <= 0 then return texto end
    local lineas, linea = {}, ''
    for palabra in texto:gmatch('%S+') do
        local prueba = linea == '' and palabra or (linea .. ' ' .. palabra)
        capa.medidor:setText(prueba)
        if linea ~= '' and capa.medidor:getTextSize().width > ancho then
            lineas[#lineas + 1] = linea
            linea = palabra
        else
            linea = prueba
        end
    end
    if linea ~= '' then lineas[#lineas + 1] = linea end
    return table.concat(lineas, '\n')
end

-- ---------------------------------------------------------------------------------------------------------
-- Música: el canal de música del cliente (como modules/client/client.lua). Sin archivo, en silencio.
local function canal()
    if not g_sounds or (g_sounds.isAudioEnabled and not g_sounds.isAudioEnabled()) then return nil end
    return g_sounds.getChannel(SoundChannels.Music)
end

local function musica(pista)
    if not est or est.mudo or not pista or pista == est.pista then return end
    local c = canal()
    if not c then return end
    if not g_resources.fileExists('/sounds/' .. pista .. '.ogg') then return end
    c:stop(0.8)
    c:enqueue('sounds/' .. pista, 0.8, 0.35)
    est.pista = pista
end

local function callarMusica(seg)
    local c = canal()
    if c and est and est.pista then c:stop(seg or 0.8) end
    if est then est.pista = nil end
end

-- ---------------------------------------------------------------------------------------------------------
local function progreso()
    local p = capa.progreso
    p:destroyChildren()
    for i = 1, #est.def.escenas do
        local r = g_ui.createWidget('RayaProgreso', p)
        if i == est.escena then
            r:setBackgroundColor('#C1A16B') -- = $otmmo-accent
        elseif i < est.escena then
            r:setBackgroundColor('#9AA7AE') -- = $otmmo-text-2 (ya vistas)
        end
    end
end

local function textoSaltar(confirmar)
    capa.saltar:setText(confirmar and 'Esc otra vez para saltar' or 'Esc  Saltar')
end

local avanzar -- adelantada

local function cajaTerminada()
    est.escribiendo = false
    capa.caja.texto:setText(est.texto)
    local c = capa.caja.continuar
    c:show()
    local visible = true
    local function parpadeo()
        visible = not visible
        c:setOpacity(visible and 1 or 0)
        anim.parpadeo = scheduleEvent(parpadeo, 500)
    end
    c:setOpacity(1)
    parar('parpadeo')
    anim.parpadeo = scheduleEvent(parpadeo, 500)
    if est.def.avance_auto or g_settings.getBoolean('cineAvanceAuto', false) then
        despues('auto', 1500 + 45 * #est.texto, function() avanzar() end)
    end
end

local function escribir(texto)
    parar('letras') parar('parpadeo') parar('auto')
    capa.caja.continuar:hide()
    est.texto = envolver(texto)
    est.escrito = 0
    est.escribiendo = true
    capa.caja.texto:setText('')
    local n = #est.texto
    local function paso()
        anim.letras = nil
        est.escrito = est.escrito + 1
        capa.caja.texto:setText(est.texto:sub(1, est.escrito))
        if est.escrito >= n then return cajaTerminada() end
        local c = est.texto:sub(est.escrito, est.escrito)
        anim.letras = scheduleEvent(paso, PAUSA[c] or MS_LETRA)
    end
    paso()
end

local function mostrarCaja()
    local escena = est.def.escenas[est.escena]
    escribir(escena.cajas[est.caja] or '')
end

local function ponerEscena()
    local escena = est.def.escenas[est.escena]
    capa.imagen:setImageSource(est.def.carpeta .. '/' .. escena.img)
    local e = capa.caja.etiqueta
    e:setVisible(escena.lugar ~= nil and escena.lugar ~= '')
    e:setText(escena.lugar or '')
    capa.caja.texto:setText('')
    capa.caja.continuar:hide()
    progreso()
    musica(escena.musica or est.def.musica)
end

local function cerrar()
    pararTodo()
    callarMusica(1.5)
    local alTerminar = est and est.alTerminar
    est = nil
    if capa then
        capa:ungrabKeyboard()
        capa:destroy()
        capa = nil
    end
    if alTerminar then alTerminar() end
end

local function cartelFinal()
    local f = est.def.final
    if not f then return cerrar() end
    est.enFinal = true
    parar('letras') parar('parpadeo') parar('auto')
    capa.caja:hide()
    capa.progreso:hide()
    capa.saltar:hide()
    fundir('velo', capa.velo, capa.velo:getOpacity(), 1, FUNDIDO / 2, function()
        capa.imagen:hide()
        if f.logo and capa.finalLogo then -- 13-nov: logo dorado + lema en Cinzel (más largo: es el cierre de la intro)
            local c = capa.finalLogo
            c.lema.texto:setText((f.sub or ''):upper())
            c.logo:setOpacity(0)
            c.lema:setOpacity(0)
            c:show()
            fundir('final', c.logo, 0, 1, 900, function()
                fundir('lema', c.lema, 0, 1, 700, function()
                    despues('final', 2600, function()
                        fundir('final', c, 1, 0, 900, cerrar)
                    end)
                end)
            end)
            return
        end
        capa.final.nombre:setText(f.titulo or '')
        capa.final.sub:setText(f.sub or '')
        capa.final:setOpacity(0)
        capa.final:show()
        fundir('final', capa.final, 0, 1, 450, function()
            despues('final', FINAL_MS - 1050, function()
                fundir('final', capa.final, 1, 0, 600, cerrar)
            end)
        end)
    end)
end

-- Ir a la caja (escena, caja). Otra ilustración: fundido a negro; la misma: cruce corto de la caja.
local function irA(escena, caja)
    if est.transicion then return end
    if escena ~= est.escena then
        est.transicion = true
        parar('letras') parar('parpadeo') parar('auto')
        fundir('velo', capa.velo, capa.velo:getOpacity(), 1, FUNDIDO / 2, function()
            est.escena, est.caja = escena, caja
            ponerEscena()
            fundir('velo', capa.velo, 1, 0, FUNDIDO / 2, function()
                est.transicion = false
                mostrarCaja()
            end)
        end)
    else
        est.transicion = true
        local t = capa.caja.texto
        fundir('cruce', t, 1, 0, CRUCE / 2, function()
            est.caja = caja
            t:setOpacity(1)
            est.transicion = false
            mostrarCaja()
        end)
    end
end

avanzar = function()
    if not est or est.enFinal or est.transicion then return end
    if est.escribiendo then
        parar('letras')
        return cajaTerminada()
    end
    local escena = est.def.escenas[est.escena]
    if est.caja < #escena.cajas then
        irA(est.escena, est.caja + 1)
    elseif est.escena < #est.def.escenas then
        irA(est.escena + 1, 1)
    else
        cartelFinal()
    end
end

local function retroceder()
    if not est or est.enFinal or est.transicion then return end
    if est.caja > 1 then
        irA(est.escena, est.caja - 1)
    elseif est.escena > 1 then
        irA(est.escena - 1, #est.def.escenas[est.escena - 1].cajas)
    end
end

local function saltar()
    if not est or est.enFinal then return end
    if est.def.saltable == false then return end
    if not est.confirmar then
        est.confirmar = true
        textoSaltar(true)
        despues('confirmar', 2500, function()
            if est then est.confirmar = false textoSaltar(false) end
        end)
        return
    end
    cartelFinal()
end

local function silenciar()
    if not est then return end
    est.mudo = not est.mudo
    if est.mudo then
        callarMusica(0.3)
    else
        musica(est.def.escenas[est.escena].musica or est.def.musica)
    end
end

-- ---------------------------------------------------------------------------------------------------------
-- id: clave de Cinematicas. alTerminar: función opcional (al acabar o saltar).
function reproducirCinematica(id, alTerminar)
    local def = Cinematicas and Cinematicas[id]
    if not def or not def.escenas or #def.escenas == 0 then
        g_logger.warning('[cinematica] no existe: ' .. tostring(id))
        return false
    end
    if capa then cerrar() end
    g_ui.importStyle('cinematica')
    capa = g_ui.createWidget('CinematicaCapa', rootWidget)
    capa:raise()
    capa:focus()
    capa:grabKeyboard()
    est = { id = id, def = def, escena = 1, caja = 1, alTerminar = alTerminar,
            mudo = g_settings.getBoolean('cineMudo', false) }
    textoSaltar(false)
    capa.saltar:setVisible(def.saltable ~= false)
    capa.saltar.onClick = saltar
    capa.onGeometryChange = ajustar
    capa.onMousePress = function(_, _, boton)
        if boton == MouseLeftButton then avanzar() end
        return true
    end
    capa.onMouseWheel = function() return true end
    capa.onKeyDown = function(_, tecla)
        if tecla == KeySpace or tecla == KeyEnter or tecla == KeyRight then
            avanzar()
        elseif tecla == KeyBackspace or tecla == KeyLeft then
            retroceder()
        elseif tecla == KeyEscape then
            saltar()
        elseif tecla == KeyM then
            silenciar()
        end
        return true
    end
    -- Otras ventanas que se abren al entrar (consejos, diálogos) no deben quedar por encima.
    local function encima()
        if capa then capa:raise() end
        anim.encima = scheduleEvent(encima, 400)
    end
    encima()
    ajustar()
    ponerEscena()
    capa.velo:setOpacity(1)
    est.transicion = true
    fundir('velo', capa.velo, 1, 0, FUNDIDO, function()
        est.transicion = false
        ajustar() -- la geometría de la raíz ya es la final
        mostrarCaja()
    end)
    return true
end

function cerrarCinematica()
    if capa then cerrar() end
end

function cinematicaAbierta()
    return capa ~= nil
end
