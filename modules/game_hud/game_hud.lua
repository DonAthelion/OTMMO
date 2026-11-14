-- OT-MMO: HUD de la esquina derecha.
-- · Minimapa redondo (UIMinimap:setCircular, cambio en C++) en un contenedor pizarra con N/S/E/O y dos columnas de
--   botones (fase 3, concepto A.6b): zoom, centrar y mapa a la izquierda; buscar grupo, logros, misiones y opciones a
--   la derecha.
-- · Ventana de Personaje (I): reutiliza el panel de equipo de game_inventory (se reubica dentro), con nivel,
--   clase, vida, maná y capacidad. La C ya es la diagonal sureste al caminar con WASD, por eso es la I.
-- · 29-oct: Personaje y Bolsas son UNA ventana (estilo WoW): stats (opcode 143, server/scripts/equipo/equipo.lua) a la
--   izquierda, equipo al centro y la bolsa a la derecha; I y B la abren. Comparar al pasar el ratón y equipar con clic
--   derecho en la bolsa. «bolsas» apunta a la misma ventana: el código de la bolsa sigue igual.
-- · Bolsa unificada (B): una cuadrícula con todas las casillas de la mochila de la espalda y de las bolsas
--   que lleva dentro. Es solo presentación sobre los contenedores abiertos del protocolo de Tibia (cada
--   casilla tiene su posición real, así arrastrar, usar y equipar van al servidor como siempre); las
--   ventanas normales de esas mochilas se ocultan.
-- · Micromenú: grupo aparte abajo a la derecha, 6 botones con íconos de línea propios y contadores;
--   lo que no cabe va en el menú «Más» o en la columna derecha del minimapa (y todo sigue con su tecla).
-- · 23-oct (pedido del usuario): todo lo de la derecha va pegado al borde derecho de la pantalla, sin hueco: el marco del
--   minimapa, el micromenú, Personaje, Bolsas y la columna de Tibia (Enemigos, Amigos). acomodarDerecha() los apila sin
--   encimarlos: Personaje bajo el minimapa (a la izquierda de Enemigos si esa columna tiene algo abierto), Bolsas sobre
--   el micromenú (a la izquierda de Enemigos si chocarían). Lo que el jugador arrastra a mano se queda donde lo dejó.
hudController = Controller:new()

local CLASES = { [1] = 'Guardián', [2] = 'Cazador', [3] = 'Hechicero', [4] = 'Druida', [6] = 'Brujo', [7] = 'Bardo', [8] = 'Pistolero', [5] = 'Monje del Eco', [9] = 'Velador', [10] = 'Ladrón' } -- vocación del cliente
local MAX_BOLSAS = 6

local personaje, bolsas, micromenu, marcoMapa = nil, nil, nil, nil
local contadoresEvento = nil
local nuestros = {} -- [containerId] = Container: contenedores que muestra la bolsa unificada
local pendientes = {} -- ids de objeto (bolsas) que pedimos abrir y aún no llegan
local abiertasPorBolsa = {} -- [x:y:z de la casilla] = true: sub-bolsas ya pedidas
-- [claveObjeto] = true: bolsas cerradas a mano con clic derecho (no se reabren solas).
-- ponytail: la clave lleva la casilla; si la bolsa se mueve de sitio, vuelve a abrirse sola
local bolsasCerradas = {}
local refrescoProgramado = nil
local todos = {} -- [containerId] = Container: todo lo abierto (para adoptar la mochila abierta al entrar)
local botones = {}


-- Micromenú -------------------------------------------------------------------------------------

local function aviso(texto)
    modules.game_textmessage.displayStatusMessage(texto)
end

local ICONOS = '/images/game/hud/iconos/'

local function contrato()
    aviso('Los contratos se aceptan en el tablón del Campamento; el seguimiento sale arriba al centro.')
end

-- Fila del micromenú (A.6b: unos 6). id, texto del tooltip (con su tecla), ícono, acción.
local BOTONES = {
    { 'personaje', 'Personaje (I / B)', 'personaje', function() togglePersonaje() end },
    { 'hechizos', 'Hechizos (P)', 'hechizos', function() modules.game_libro.toggle() end },
    { 'talentos', 'Talentos (N)', 'talentos', function() modules.game_talentos.toggle() end },
    { 'monturas', 'Monturas (U)', 'montura', function() if modules.game_monturas then modules.game_monturas.toggle() end end },
    { 'enemigos', 'Enemigos (Ctrl+B)', 'enemigos', function() modules.game_battle.toggle() end },
    { 'bloqueo', 'Bloquear / desbloquear UI', 'ajustes', function() OtmmoVentanas.alternarBloqueo() end },
    { 'pvp', 'Activar / desactivar ataques PvP', 'enemigos', function()
        local activar = g_game.isSafeFight()
        g_game.setSafeFight(not activar)
        if g_game.getFeature(GamePVPMode) then g_game.setPVPMode(activar and PVPRedFist or PVPWhiteDove) end
        aviso(activar and 'PvP activo fuera de zonas protegidas.' or 'Ataques a jugadores desactivados.')
    end },
    { 'autobotin', 'Botín automático: apagado (clic para activar)', 'botin', function()
        modules.game_autobotin.alternar()
    end },
    { 'mas', 'Más', 'mas', function(boton) abrirMas(boton) end },
    { 'admin', 'Admin Panel', 'admin', function() modules.game_admin.toggle() end }, -- solo GM: ver mostrarAdmin
    { 'staff', 'Staff (F10)', 'staff', function() modules.game_staff.toggle() end }, -- solo staff: ver mostrarStaff
}

-- Columnas del minimapa: izquierda = el mapa; derecha = accesos.
local BOTONES_MAPA_IZQ = {
    { 'zoomMas', 'Acercar', 'zoom-mas', function() modules.game_minimap.zoomIn() refrescarZoom() end },
    { 'zoomMenos', 'Alejar', 'zoom-menos', function() modules.game_minimap.zoomOut() refrescarZoom() end },
    { 'centrar', 'Centrar en mí', 'centrar', function() modules.game_minimap.resetMap() end },
    { 'mapa', 'Mapa (M)', 'mapa', function() modules.game_mapa.toggle() end },
    { 'recursos', 'Buscar recursos de tu oficio', 'recursos', function() modules.game_recursos.toggle() end },
}
local BOTONES_MAPA_DER = {
    { 'buscador', 'Buscar grupo (O)', 'grupo', function() modules.game_buscador.toggle() end },
    { 'logros', 'Logros (Y)', 'logros', function() modules.game_logros.toggle() end },
    { 'misiones', 'Misiones (L)', 'misiones', function() modules.game_misiones.toggleDiario() end },
    { 'opciones', 'Opciones', 'ajustes', function() modules.client_options.toggle() end },
}

-- Bloquear la barra de acción (antes, un candado de Tibia pegado a la barra; ahora en «Más»).
local function barraBloqueada()
    return modules.client_options and modules.client_options.getOption('actionBarBottomLocked')
end

local function alternarBloqueo()
    local candado = modules.game_interface.getBottomLockPanel and modules.game_interface.getBottomLockPanel()
    if candado and modules.game_actionbar then
        modules.game_actionbar.changeLockStatus(candado, 'Bottom')
    end
end

-- «Más > Interfaz»: automática (según el tamaño de la ventana), compacta o normal.
local NOMBRE_MODO = { auto = 'autom\225tica', compacto = 'compacta', normal = 'normal' }
local SIGUIENTE_MODO = { auto = 'compacto', compacto = 'normal', normal = 'auto' }

-- Menú «Más»: lo que salió de la fila. Se abre encima del botón.
function abrirMas(boton)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption('Amigos', function() modules.game_viplist.toggle() scheduleEvent(refrescarEstados, 100) end, 'Ctrl+P')
    menu:addOption('Grupo', function() toggleGrupo() end)
    menu:addOption('Jugador contra jugador', function() if modules.game_pvp then modules.game_pvp.toggle() end end, 'H')
    if modules.game_gremio then
        menu:addOption('Gremio', function() modules.game_gremio.toggle() end, 'G')
    end
    if modules.game_reputacion then
        menu:addOption('Reputación', function() modules.game_reputacion.toggle() end, 'Shift+Y')
    end
    menu:addOption('Oficios', function() g_game.talk('!oficios') end)
    menu:addOption('Contratos', contrato)
    if modules.game_consejos then
        menu:addOption('Libro de la Vigía', function() modules.game_consejos.toggleLibro() end, 'K')
    end
    if modules.game_bola and modules.game_bola.estaDisponible and modules.game_bola.estaDisponible() then
        menu:addOption('Bola de cristal: transmitir', function() modules.game_bola.toggleTransmitir() end)
    end
    menu:addSeparator()
    menu:addOption(barraBloqueada() and 'Desbloquear las barras' or 'Bloquear las barras', alternarBloqueo)
    local ab = modules.game_actionbar
    if ab and ab.segundaBarraVisible and OtmmoHud.modo == 'compacto' and ab.segundaBarraVisible() then
        -- HUD compacto: la barra 2 sigue encendida pero plegada tras el botón de la barra 1
        menu:addOption(ab.barra2Desplegada() and 'Plegar la segunda barra' or 'Desplegar la segunda barra',
            function() ab.alternarBarra2Compacta() end)
    elseif ab and ab.segundaBarraVisible then
        menu:addOption(ab.segundaBarraVisible() and 'Ocultar la segunda barra' or 'Mostrar la segunda barra',
            function() ab.alternarSegundaBarra() end)
    end
    local pref = OtmmoHud.preferencia()
    menu:addOption('Interfaz: ' .. NOMBRE_MODO[pref], function() OtmmoHud.fijar(SIGUIENTE_MODO[pref]) end)
    menu:addOption('Recolocar el HUD', recolocarHud)
    menu:addOption('Opciones', function() modules.client_options.toggle() end)
    menu:addSeparator()
    menu:addOption('Salir', function() modules.game_interface.tryLogout(true) end)
    local x = boton and boton:getX() or 0
    menu:display({ x = x, y = boton and boton:getY() or 0 })
    addEvent(function() -- el alto se conoce tras el primer acomodo
        if not menu:isDestroyed() and boton then
            menu:setPosition({ x = math.min(x, rootWidget:getWidth() - menu:getWidth() - 8),
                               y = boton:getY() - menu:getHeight() - 6 })
        end
    end)
end

-- Contadores pequeños: misiones listas para entregar y puntos de talento sin gastar.
local function contador(boton, n)
    if not boton or not boton.contador then return end
    boton.contador:setVisible(n ~= nil and n > 0)
    boton.contador:setText(n and n > 9 and '9+' or tostring(n or ''))
end

-- + y - del minimapa: apagados en el límite del zoom (game_minimap).
function refrescarZoom()
    local mm = modules.game_minimap
    if not mm or not mm.getZoomEstado then return end
    local z, zmin, zmax = mm.getZoomEstado()
    if botones.zoomMas then botones.zoomMas:setEnabled(z < zmax) end
    if botones.zoomMenos then botones.zoomMenos:setEnabled(z > zmin) end
end

-- Columna derecha ------------------------------------------------------------------------------------------------------
-- Borde inferior de lo que hay abierto en la columna de Tibia (Enemigos, Amigos...) y su ancho; nil si está vacía.
local function columnaTibia()
    local panel = modules.game_interface.getRightPanel()
    if not panel or not panel:isVisible() then return nil end
    local principal = modules.game_interface.getMainRightPanel()
    local abajo = nil
    for _, w in ipairs(panel:getChildren()) do
        if w ~= principal and w:isVisible() and w:getHeight() > 0 then
            local b = w:getY() + w:getHeight()
            if not abajo or b > abajo then abajo = b end
        end
    end
    return abajo, panel:getWidth()
end

local ultimoAcomodo = nil
function acomodarDerecha()
    if not marcoMapa or not micromenu then return end
    local abajoTibia, anchoTibia = columnaTibia()
    local bajoMapa = marcoMapa:getMarginTop() + marcoMapa:getHeight() + 8
    local seg = modules.game_interface.getRootPanel():getChildById('seguimientoMisiones')
    local clave = table.concat({ tostring(abajoTibia ~= nil), tostring(anchoTibia), bajoMapa,
        tostring(personaje and personaje.movida), tostring(seg and seg:isVisible()), OtmmoHud.modo,
        rootWidget:getHeight(), micromenu:getHeight(), micromenu:getY() }, '|')
    if clave == ultimoAcomodo then return end -- cada segundo: solo se reancla si algo cambió
    ultimoAcomodo = clave
    if personaje and not personaje.movida and not InventarioNuevo.es(personaje) then -- la nueva va centrada (inventario.lua)
        -- 2-nov (pedido del usuario): columna derecha, pegada al borde, bajo el minimapa y apoyada sobre el micromenú
        -- (8 px). Si no cabe entre los dos (ventana baja / modo compacto), justo bajo el minimapa aunque tape el micromenú.
        personaje:breakAnchors()
        personaje:addAnchor(AnchorRight, 'parent', AnchorRight)
        personaje:setMarginRight(0)
        if micromenu:getY() - 8 - personaje:getHeight() < bajoMapa then
            personaje:addAnchor(AnchorTop, 'parent', AnchorTop)
            personaje:setMarginTop(bajoMapa)
            personaje:setMarginBottom(0)
        else
            personaje:addAnchor(AnchorBottom, 'micromenu', AnchorTop)
            personaje:setMarginBottom(8)
            personaje:setMarginTop(0)
        end
    end
    -- el seguimiento de misiones va a la izquierda del minimapa
    if seg and not seg.movida then
        seg:breakAnchors()
        seg:addAnchor(AnchorTop, 'marcoMinimapa', AnchorTop)
        seg:addAnchor(AnchorRight, 'marcoMinimapa', AnchorLeft)
        seg:setMarginRight(8)
        seg:setMarginTop(0)
    end
end

-- Lo llama game_autobotin cuando el servidor dice si el botín automático está activo (también al entrar).
function marcarAutobotin(on)
    local b = botones.autobotin
    if b then
        b:setOn(on and true or false)
        b:setTooltip(on and 'Botín automático: activo (clic para apagar)' or 'Botín automático: apagado (clic para activar)')
    end
end

local function refrescarContadores()
    if botones.bloqueo then
        botones.bloqueo:setOn(OtmmoVentanas.bloqueada())
        botones.bloqueo:setTooltip(OtmmoVentanas.bloqueada() and 'UI bloqueada: clic para editar' or 'UI editable: clic para bloquear')
    end
    if botones.pvp then botones.pvp:setOn(not g_game.isSafeFight()) end
    marcarAutobotin(modules.game_autobotin and modules.game_autobotin.activo())
    local m = modules.game_misiones
    contador(botones.misiones, m and m.getListas and m.getListas() or nil)
    local t = modules.game_talentos
    contador(botones.talentos, t and t.getLibres and t.getLibres() or nil)
    refrescarZoom()
    acomodarDerecha()
end

local function ventanaEnemigos()
    return rootWidget:recursiveGetChildById('battleWindow')
end

local function marcar(id, on)
    if botones[id] then
        botones[id]:setOn(on)
    end
end

function toggleGrupo()
    modules.game_grupo.toggle()
end

-- Lo llama game_admin cuando el servidor dice si el personaje es GM (también al entrar). Oculto no deja hueco.
function mostrarAdmin(gm)
    if botones.admin then
        botones.admin:setVisible(gm and true or false)
    end
end

-- Lo llama game_staff cuando el servidor dice el rango (admin o moderador). Oculto no deja hueco.
function mostrarStaff(si)
    if botones.staff then
        botones.staff:setVisible(si and true or false)
    end
    revisarModoInventario() -- la vista combinada, mientras está en pruebas, es solo del staff
end

-- El borde oro de un botón = su ventana está abierta (estado real, mirando la ventana).
function refrescarEstados()
    local vip = modules.game_viplist and modules.game_viplist.vipWindow
    marcar('amigos', vip and vip:isVisible() or false)
    local bw = ventanaEnemigos()
    marcar('enemigos', bw and bw:isVisible() or false)
    -- se recuerda si Enemigos y Amigos quedaron abiertas
    g_settings.setNode('game_hud', { enemigos = bw and bw:isVisible() or false, amigos = vip and vip:isVisible() or false })
    local sp = modules.game_spelllist and modules.game_spelllist.spelllistWindow
    marcar('hechizos', sp and sp:isVisible() or false)
    marcar('personaje', personaje and personaje:isVisible() or false)
    marcar('bolsas', bolsas and bolsas:isVisible() or false)
    marcar('admin', modules.game_admin and modules.game_admin.abierta() or false)
    marcar('staff', modules.game_staff and modules.game_staff.abierta() or false)
    marcar('monturas', modules.game_monturas and modules.game_monturas.abierta() or false)
end

-- Personaje -------------------------------------------------------------------------------------

local contenedores, abrirSubBolsas, asegurarMochila, programarPintado -- de la bolsa, más abajo
local armarResumen, pintarCarga -- del resumen de stats, más abajo

local function refrescarPersonaje()
    local p = g_game.getLocalPlayer()
    if not personaje or not p or not personaje:isVisible() then
        return
    end
    personaje.nombre:setText(p:getName())
    personaje.clase:setText(string.format('Nivel %d · %s', p:getLevel(), CLASES[p:getVocation()] or 'Aventurero'))
    armarResumen()
    pintarCarga()
end

-- Stats y comparación (opcode 143) --------------------------------------------------------------

local OPCODE = 143 -- el 141 es de game_tiendas (carga antes: con el mismo, game_hud no cargaba)
-- Orden de la columna de stats. false = separador. [3] = tooltip.
local STATS = {
    { 'vida', 'Vida' }, { 'mana', 'Maná' }, { 'velocidad', 'Velocidad' }, false,
    { 'nivel_magico', 'Nivel mágico' }, { 'distancia', 'Distancia' }, { 'cuerpo', 'Cuerpo a cuerpo' },
    { 'escudo', 'Escudo' }, false,
    { 'armadura', 'Armadura', 'Suma de la armadura de tus piezas.' }, { 'defensa', 'Defensa' }, { 'ataque', 'Ataque' }, false,
    { 'templanza', 'Templanza', 'Contra jugadores: % menos de daño recibido.' },
    { 'ferocidad', 'Ferocidad', 'Contra jugadores: % más de daño causado.' },
}
local NOMBRE = {} -- [col] = etiqueta
for _, s in ipairs(STATS) do if s then NOMBRE[s[1]] = s[2] end end
local PIEZA = { 'armadura', 'defensa', 'ataque' }
local GRUPOS_STATS = { -- panel de Detalle: { título, columnas... }
    { 'Habilidades', 'nivel_magico', 'distancia', 'cuerpo', 'escudo' },
    { 'Combate', 'armadura', 'defensa', 'ataque' },
    { 'Contra jugadores', 'templanza', 'ferocidad' },
}
local RANURA = { cabeza = { InventorySlotHead }, collar = { InventorySlotNeck }, cuerpo = { InventorySlotBody },
    piernas = { InventorySlotLeg }, pies = { InventorySlotFeet }, anillo = { InventorySlotFinger },
    mano = { InventorySlotLeft, InventorySlotRight }, municion = { InventorySlotAmmo } }
local ultimasStats = nil -- lo último que mandó el servidor (para pintar el resumen si se rehace)
local catalogo, calidades = {}, {} -- del servidor: [id] = { r, n, k, b, v } · [calidad] = { m, x }

-- Casillas ocupadas / total de TODA la bolsa, también las bolsas cerradas (el cliente solo ve las abiertas): las cuenta
-- el servidor («B», equipo.lua). Como mucho una petición cada 300 ms.
local ultimaCasillas = 0
local function pedirCasillas()
    local protocolo = g_game.getProtocolGame()
    if protocolo and g_clock.millis() - ultimaCasillas > 300 then
        ultimaCasillas = g_clock.millis()
        protocolo:sendExtendedOpcode(OPCODE, 'B')
    end
end

local function pedirStats()
    local protocolo = g_game.getProtocolGame()
    -- 12-nov: «PC» si no tenemos catálogo (cliente nuevo tras una caída: el servidor cree que ya lo mandó)
    if protocolo and personaje and personaje:isVisible() then protocolo:sendExtendedOpcode(OPCODE, next(catalogo) and 'P' or 'PC') end
end

local function pintarFila(fila, col, v)
    local esPieza = col == 'armadura' or col == 'defensa' or col == 'ataque'
    fila.valor:setText(tostring(v.t))
    -- en armadura/defensa/ataque todo viene de las piezas: no se repite la cifra en verde
    fila.extra:setText((not esPieza and v.e ~= 0) and string.format('%+d', v.e) or '')
    if not esPieza then
        fila:setTooltip(string.format('Base %d · equipo %+d', v.t - v.e, v.e))
    end
end

-- Pinta el detalle (columna derecha) y el resumen (centro) con lo mismo que manda el servidor.
local function pintarStats(d)
    if not personaje then return end
    ultimasStats = d
    for col, v in pairs(d.s or {}) do
        for _, panel in ipairs({ personaje.stats, personaje.resumen }) do
            local fila = panel:recursiveGetChildById(col) -- en estadísticas las filas van dentro de su pozo
            if fila then pintarFila(fila, col, v) end
        end
    end
end

-- 2-nov: resumen fijo en la columna central (capacidad de carga, vida, maná, velocidad; la stat principal de la clase
-- va solo en el detalle) y detalle plegable a la derecha.
local RESUMEN = { 'capacidad', 'vida', 'mana', 'velocidad' }

local ORO = { [3031] = 1, [3035] = 100, [3043] = 10000 } -- valor en monedas de oro

-- Identifica una bolsa entre sesiones (plegado y orden): id del objeto contenedor + nombre.
local function claveBolsa(c)
    return tostring(c:getContainerItem() and c:getContainerItem():getId() or 0) .. ':' .. (c:getName() or '')
end

local function miles(n)
    return (tostring(math.floor(n)):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local ICONO = { vida = 'corazon', mana = 'gota' } -- 12 px, en su color (generar-iconos-hud.py)
local ANCHO_CARGA = 204 -- ponytail: ancho del resumen (fondo 220 - 2 x 8 del pozo); si cambia, cambiar aquí
local ultimoTotal = 0 -- último total de carga distinto de 0

local function pieza(padre, props)
    local w = g_ui.createWidget('UIWidget', padre)
    w:setPhantom(true)
    for k, v in pairs(props) do w['set' .. k](w, v) end
    return w
end

armarResumen = function()
    if not personaje or #personaje.resumen:getChildren() > 0 then return end
    for _, col in ipairs(RESUMEN) do
        local fila = g_ui.createWidget('FilaStat', personaje.resumen)
        fila:setId(col)
        fila.etiqueta:setText(col == 'capacidad' and 'Capacidad' or NOMBRE[col])
        fila.valor:setText('-')
        if ICONO[col] then -- vida y maná con su ícono de color: se leen de reojo
            local ic = pieza(fila, { ImageSource = '/images/game/hud/iconos/' .. ICONO[col], Size = { width = 12, height = 12 } })
            ic:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            ic:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
            fila.etiqueta:setMarginLeft(18)
        elseif col == 'capacidad' then -- barra de carga de 3 px bajo la fila
            fila:setHeight(28)
            local barra = pieza(fila, { Id = 'barra', Height = 3, BackgroundColor = OtmmoTheme.color.bg })
            barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
            barra:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            barra:addAnchor(AnchorRight, 'parent', AnchorRight)
            local lleno = pieza(barra, { Id = 'lleno', Width = 0, BackgroundColor = OtmmoTheme.color.accent })
            lleno:addAnchor(AnchorTop, 'parent', AnchorTop)
            lleno:addAnchor(AnchorBottom, 'parent', AnchorBottom)
            lleno:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        end
    end
    if ultimasStats then pintarStats(ultimasStats) end
end

-- Carga libre / total (oz), del cliente; en rojo con 20 % libre o menos (como game_skills).
pintarCarga = function()
    if InventarioNuevo.pintarCarga(personaje) then return end -- inventario nuevo: peso que llevas / máximo
    local p = g_game.getLocalPlayer()
    local fila = personaje and p and personaje.resumen:getChildById('capacidad')
    if not fila then return end
    local libre, total = p:getFreeCapacity(), p:getTotalCapacity()
    -- a veces llega un total 0 (uno de los tres mensajes que lo fijan, protocolgameparse.cpp): se usa el último bueno.
    -- ponytail: el origen del 0 en el protocolo queda sin tocar; investigarlo si afecta a otros módulos
    if total > 0 then ultimoTotal = total else total = ultimoTotal end
    fila.valor:setText(total > 0 and (miles(libre) .. ' / ' .. miles(total)) or miles(libre))
    local justa = total > 0 and libre / total <= 0.2
    fila.valor:setColor(justa and OtmmoTheme.color.hp or OtmmoTheme.color.text)
    if fila.barra then
        fila.barra:setVisible(total > 0)
    end
    if fila.barra and total > 0 then -- lo que ya cargas (no lo libre), en rojo con 20 % libre o menos
        fila.barra.lleno:setWidth(total > 0 and math.floor(ANCHO_CARGA * (total - libre) / total) or 0)
        fila.barra.lleno:setBackgroundColor(justa and OtmmoTheme.color.hp or OtmmoTheme.color.accent)
    end
    fila:setTooltip('Carga libre / total (oz)')
end

-- 2-nov (pedido del usuario): «Detalle» ensancha la ventana hacia la izquierda (está anclada por la derecha) y muestra
-- las stats completas en una columna a la derecha del equipo; «Ocultar» la devuelve a su ancho.
local ANCHO = { plegada = 624, desplegada = 832 } -- desplegada = + stats (196) + hueco (12)
local function aplicarDetalle(abierto)
    if not personaje then return end
    personaje.stats:setVisible(abierto)
    personaje:setWidth(abierto and ANCHO.desplegada or ANCHO.plegada)
    personaje.fondo:setMarginRight(abierto and (12 + 196 + 12) or 12) -- 12 = aire del panel central
    personaje.detalleBoton:setText(abierto and 'Ocultar' or 'Detalle')
end

function alternarDetalle()
    if InventarioNuevo.es(personaje) then return InventarioNuevo.pestana('atributos') end
    local abierto = not g_settings.getBoolean('otmmoPersonajeDetalle', false)
    g_settings.set('otmmoPersonajeDetalle', abierto)
    aplicarDetalle(abierto)
end

-- Lo que da una pieza con su calidad (igual que bonusDe/ajustarPieza del servidor: entero, redondeo, sin agrandar castigos).
local function valoresDeId(id, calidad)
    local f = catalogo[tostring(id)]
    if not f then return nil end
    local c = calidades[tostring(calidad or 0)]
    local m = c and c.m or 100
    local t = {}
    for col, v in pairs(f.b) do t[col] = v > 0 and math.floor((v * m + 50) / 100) or v end
    for _, col in ipairs(PIEZA) do
        local v = (f.v[col] or 0) + ((c and f.v.p == col) and c.x or 0)
        if v ~= 0 then t[col] = v end
    end
    return t, f
end
local function valoresDe(item)
    if not item then return nil end
    return valoresDeId(item:getId(), item:getTier() or 0)
end

-- Lo que lleva puesto en la ranura de esa pieza. En las manos: la que suma a lo mismo (arma con arma, escudo con escudo).
local function puestoPara(f)
    local p = g_game.getLocalPlayer()
    for _, slot in ipairs(RANURA[f.r] or {}) do
        local it = p and p:getInventoryItem(slot)
        local g = it and catalogo[tostring(it:getId())]
        if it and (f.r ~= 'mano' or (g and g.v.p == f.v.p)) then return it end
    end
end

local function textoComparar(item)
    local t, f = valoresDe(item)
    if not t then return nil end
    local puesto = puestoPara(f)
    local otro = puesto and valoresDe(puesto) or {}
    local lineas = { f.n > 0 and ('Nivel ' .. f.n) or nil }
    for _, s in ipairs(STATS) do
        local col = s and s[1]
        if col and ((t[col] or 0) ~= 0 or (otro[col] or 0) ~= 0) then
            local dif = (t[col] or 0) - (otro[col] or 0)
            lineas[#lineas + 1] = string.format('%s %d%s', NOMBRE[col], t[col] or 0, dif ~= 0 and string.format('  (%+d)', dif) or '')
        end
    end
    lineas[#lineas + 1] = puesto and 'Entre paréntesis: contra lo que llevas puesto.' or 'No llevas nada en esa ranura.'
    lineas[#lineas + 1] = 'Clic derecho: equipar.'
    return table.concat(lineas, '\n')
end

-- game_incrustaciones (3-nov): rombos de gemas, su tooltip y la ventana Incrustaciones
local function inc()
    return modules.game_incrustaciones and modules.game_incrustaciones.Incrustaciones
end

local function onOpcode(protocol, opcode, buffer)
    local tipo, resto = buffer:match('^(%a)|(.*)$')
    local ok, d = pcall(json.decode, resto or '')
    if not ok or type(d) ~= 'table' then return end
    if tipo == 'C' then
        if d.q then calidades = d.q end
        for id, f in pairs(d.i or {}) do catalogo[id] = f end
        programarPintado() -- los tooltips de la bolsa dependen del catálogo
    elseif tipo == 'D' then
        pintarStats(d)
    elseif tipo == 'G' then
        if inc() and inc().recibir(d) then programarPintado() end
    elseif tipo == 'N' then
        MochilasCombinadas.recibirNombres(d) -- nombres en español para el buscador (mochilas.lua)
    elseif tipo == 'B' and personaje then
        -- en la vista combinada las bolsas de la barra no ocupan casilla de la cuadrícula: no se cuentan
        local b = MochilasCombinadas.activa() and MochilasCombinadas.enBarra() or 0
        personaje.cartera.cuenta:setText(string.format('%d/%d', (tonumber(d.u) or 0) - b, (tonumber(d.t) or 0) - b))
    end
end

-- Decisión del usuario (guía E): el muñeco de Personaje queda solo con el equipo. Fuera posturas, modos de
-- combate, PvP, «Stop», capacidad, alma, bolsa «purse», bendiciones y la fila de condiciones de Tibia.
-- Se ocultan (no se borran): game_inventory sigue teniéndolos y su lógica no cambia.
local TIBIA_INVENTARIO = { 'changeSize', 'blessings', 'purseButton', 'standPosture', 'followPosture', 'expert', 'pvp',
    'whiteHandBox', 'redFistBox', 'whiteDoveBox', 'yellowHandBox', 'attack', 'balanced', 'defense', 'stop', 'icons',
    'soulPanel', 'capacityPanel' }

function ocultarTibia(inv)
    local panel = inv and inv.onPanel
    if not panel then return end
    for _, id in ipairs(TIBIA_INVENTARIO) do
        local w = panel:getChildById(id)
        if w then w:hide() end
    end
end

local function montarEquipo()
    local ic = modules.game_inventory and modules.game_inventory.inventoryController
    local inv = ic and ic.ui
    ocultarTibia(inv) -- cada vez: game_inventory vuelve a mostrar algunos (purse, modos) al refrescar
    -- 11-nov: en la vista combinada la mochila de la espalda es la 1 de la barra: su casilla del equipo no se ve
    if inv and inv.onPanel and inv.onPanel.backpack then inv.onPanel.backpack:setVisible(not MochilasCombinadas.activa()) end
    if not inv or not personaje or inv:getParent() == personaje.equipo then
        return
    end
    inv:setParent(personaje.equipo)
    inv:breakAnchors()
    inv:addAnchor(AnchorTop, 'parent', AnchorTop)
    inv:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    inv:setWidth(124) -- tres columnas de casillas (8 + 3 x 34 + 2 x 3 + 8), centradas en el panel
    inv:setMarginTop(2)
    inv:setHeight(154)
    inv:setDraggable(false)
    inv:setImageSource('')
    inv:setBackgroundColor('alpha')
    inv:setBorderWidth(0)
    inv:show()
end

-- La ventana: Personaje de siempre o el inventario nuevo (inventario.lua), según la opción. Se rehace al cambiar de vista:
-- el panel del equipo (de game_inventory) se muda de una a otra.
function crearPersonaje()
    local raiz = modules.game_interface.getRootPanel()
    local vieja, abierta = personaje, personaje and personaje:isVisible()
    local nuevo = InventarioNuevo.activo()
    if vieja then
        -- la vieja se destruye ANTES de crear la otra: las dos se llaman «personaje» y, al destruir la vieja después, el
        -- panel del juego olvidaba ese id (getChildById devolvía nil). El equipo sale antes para no destruirse con ella.
        local ic = modules.game_inventory and modules.game_inventory.inventoryController
        local inv = ic and ic.ui
        if inv and inv:getParent() == vieja.equipo then
            inv:setParent(raiz)
            inv:hide()
        end
        InventarioNuevo.soltar() -- Talentos o Reputación incrustados vuelven a su ventana antes de destruirla
        vieja:destroy()
    end
    InventarioNuevo.estilos(nuevo)
    personaje = g_ui.createWidget(nuevo and 'VentanaInventario' or 'VentanaPersonaje', raiz)
    personaje.cerrar.onClick = togglePersonaje
    personaje:hide()
    bolsas = personaje -- la bolsa es una columna de Personaje
    -- columna de estadísticas por grupos; vida, maná y velocidad ya están en el resumen y no se repiten
    local tips = {}
    for _, s in ipairs(STATS) do if s and s[3] then tips[s[1]] = s[3] end end
    local pozo = personaje.stats.pozo -- un solo bloque; los grupos, separados por un divisor
    for i, g in ipairs(GRUPOS_STATS) do
        if i > 1 then g_ui.createWidget('GameDivider', pozo):setMarginTop(4) end
        for j = 2, #g do
            local fila = g_ui.createWidget('FilaStat', pozo)
            fila:setId(g[j])
            fila.etiqueta:setText(NOMBRE[g[j]])
            fila.valor:setText('-')
            if tips[g[j]] then fila:setTooltip(tips[g[j]]) end
        end
    end
    personaje.detalleBoton.onClick = alternarDetalle
    if nuevo then
        InventarioNuevo.montar(personaje)
    else
        aplicarDetalle(g_settings.getBoolean('otmmoPersonajeDetalle', false))
        -- 2-nov (pedido del usuario): fija; no se arrastra ni cambia de tamaño. La coloca acomodarDerecha.
        OtmmoVentanas.olvidar('personaje')
        personaje.movida = nil
    end
    if vieja then
        montarEquipo() -- muda el equipo a la ventana nueva
        ultimoAcomodo = nil
        acomodarDerecha()
        if abierta then togglePersonaje() end
    end
end

function togglePersonaje()
    if not personaje then return end
    if personaje:isVisible() then
        personaje:hide()
        InventarioNuevo.alCerrar(personaje)
        acomodarDerecha()
        programarPintado() -- vuelve la barra de mochilas del HUD
    else
        montarEquipo()
        personaje:show()
        personaje:raise()
        acomodarDerecha()
        InventarioNuevo.alAbrir(personaje)
        refrescarPersonaje()
        pedirStats()
        if #contenedores() == 0 then asegurarMochila() else abrirSubBolsas() end
        programarPintado()
    end
    marcar('personaje', personaje:isVisible())
end

-- Bolsa unificada -------------------------------------------------------------------------------

-- Clave del objeto físico de un contenedor (o de una bolsa dentro de otro): id + posición del objeto.
local function claveObjeto(it)
    local pos = it and it:getPosition()
    return it and string.format('%d@%d:%d:%d', it:getId(), pos and pos.x or 0, pos and pos.y or 0, pos and pos.z or 0) or ''
end

-- 2-nov: «me duplica la mochila»: entraban contenedores ya CERRADOS (el servidor reabre la mochila con otro objeto al
-- cambiar su contenido) y el mismo objeto abierto dos veces. Fuera los cerrados y, del mismo objeto, el más reciente.
function contenedores()
    local porObjeto = {}
    for id, c in pairs(nuestros) do -- guardamos los objetos: g_game.getContainers() no llega bien a Lua
        if c:isClosed() then
            nuestros[id] = nil
        else
            local k = claveObjeto(c:getContainerItem())
            if not porObjeto[k] or porObjeto[k]:getId() < c:getId() then porObjeto[k] = c end
        end
    end
    local lista = {}
    for _, c in pairs(porObjeto) do lista[#lista + 1] = c end
    table.sort(lista, function(a, b) return a:getId() < b:getId() end)
    return lista
end

local function claveDe(pos)
    return pos and string.format('%d:%d:%d', pos.x, pos.y, pos.z) or ''
end

-- Abre las bolsas que hay dentro de las nuestras (una vez cada una).
function abrirSubBolsas()
    if MochilasCombinadas.activa() then return MochilasCombinadas.asegurar() end
    local lista = contenedores()
    local total, vivas = #lista, {}
    for _, c in ipairs(lista) do vivas[claveObjeto(c:getContainerItem())] = true end
    for _, c in ipairs(lista) do
        for _, it in ipairs(c:getItems()) do
            if total >= MAX_BOLSAS then return end
            if it:isContainer() and not vivas[claveObjeto(it)] and not bolsasCerradas[claveObjeto(it)] then
                -- se pide si no hay un contenedor vivo para esa bolsa (y no se pidió hace menos de 3 s)
                local k = claveDe(it:getPosition())
                if g_clock.millis() - (abiertasPorBolsa[k] or -10000) > 3000 then
                    abiertasPorBolsa[k] = g_clock.millis()
                    pendientes[#pendientes + 1] = it:getId()
                    g_game.open(it, nil)
                    total = total + 1
                end
            end
        end
    end
end

local mochilaEspalda -- definida más abajo

-- Tooltip de comparar, gemas y clic derecho para equipar de una casilla con una pieza del catálogo (las dos vistas).
local function decorarCasilla(w, it)
    if not catalogo[tostring(it:getId())] then return end
    local gemas = inc() and inc().texto(w.position)
    w:setTooltip(textoComparar(it) .. (gemas and ('\n' .. gemas) or ''))
    if inc() then inc().marcar(w, w.position) end
    w.onMouseRelease = function(self, pos, boton)
        if boton == MouseRightButton and g_keyboard.isCtrlPressed() and inc() then
            inc().abrir(it, w.position)
            return true
        end
        if boton == MouseRightButton then
            g_game.equipItem(it) -- el servidor decide (clase, nivel) y avisa si no puede
            return true
        end
        return UIItem.onMouseRelease(self, pos, boton)
    end
end
HudBolsa = { ORO = ORO, miles = miles, pintar = function() programarPintado() end, decorar = function(w, it)
    ItemsDatabase.setCalidad(w, it)
    if not it:isContainer() then decorarCasilla(w, it) end
end, esPieza = function(it) return it ~= nil and catalogo[tostring(it:getId())] ~= nil end,
    -- 14-nov (NPC 2.0, ficha de las recompensas de misión; game_misiones/npc2.lua): los mismos cálculos de comparar que el
    -- tooltip de la bolsa. pieza(id, calidad) -> stats con la calidad, fila del catálogo; puesto(f) -> lo equipado en esa
    -- ranura; valores(item) -> sus stats; STATS / NOMBRE: orden y etiquetas; pedirCatalogo() si aún no llegó.
    pieza = valoresDeId, puesto = puestoPara, valores = valoresDe, STATS = STATS, NOMBRE = NOMBRE,
    pedirCatalogo = function()
        local protocolo = g_game.getProtocolGame()
        if protocolo and not next(catalogo) then protocolo:sendExtendedOpcode(OPCODE, 'PC') end
    end }

-- Cambio de vista (opción inventarioCombinado o el rango de staff que llega del servidor).
function revisarModoInventario()
    local p = modules.client_options and modules.client_options.panels and modules.client_options.panels.interface
    local cb = p and p:recursiveGetChildById('inventarioCombinado')
    if cb and cb:getParent() then cb:getParent():setVisible(MochilasCombinadas.permitido()) end
    local cn = p and p:recursiveGetChildById('inventarioNuevo')
    if cn and cn:getParent() then cn:getParent():setVisible(InventarioNuevo.permitido()) end
    local cambio = MochilasCombinadas.revisarModo()
    -- la ventana (Personaje de siempre o el inventario nuevo) se rehace si cambió cuál toca
    if personaje and InventarioNuevo.activo() ~= InventarioNuevo.es(personaje) then
        crearPersonaje()
        cambio = true
    end
    if not cambio then return end
    if MochilasCombinadas.activa() then
        -- las sub-bolsas de la vista clásica se cierran; la mochila de la espalda la adopta la combinada
        for _, c in pairs(nuestros) do
            if c:hasParent() and not c:isClosed() then g_game.close(c) end
        end
        nuestros, pendientes, abiertasPorBolsa = {}, {}, {}
    end
    montarEquipo()
    if bolsas and bolsas:isVisible() then asegurarMochila() end
    programarPintado()
end

local function pintarBolsas()
    refrescoProgramado = nil
    MochilasCombinadas.pintarHud(bolsas ~= nil and bolsas:isVisible()) -- 12-nov: la barra de mochilas del HUD
    if not bolsas or not bolsas:isVisible() then return end
    local panel = bolsas.casillas
    -- 23-oct: no se rehace la cuadrícula con una casilla arrastrándose (se destruiría a medio arrastre y el ícono podía
    -- quedarse pegado al ratón): se repinta al soltar.
    local arrastrada = g_ui.getDraggingWidget()
    if arrastrada and not arrastrada:isDestroyed() and arrastrada.casillaBolsa then
        refrescoProgramado = scheduleEvent(pintarBolsas, 200)
        return
    end
    -- 11-nov: vista combinada (mochilas.lua): barra de 5 mochilas + una sola cuadrícula
    local combinada = MochilasCombinadas.activa()
    local alto = combinada and MochilasCombinadas.barraAlta() or 0
    if not InventarioNuevo.es(bolsas) then -- en el inventario nuevo la barra tiene su sitio fijo (inventario.otui)
        panel:setMarginTop(alto)
        bolsas.scrollBolsas:setMarginTop(alto)
    end
    if combinada then
        InventarioNuevo.antesDePintar(bolsas)
        local u, t, o = MochilasCombinadas.pintar(bolsas)
        InventarioNuevo.despuesDePintar(bolsas)
        bolsas.vacio:setVisible(u == nil)
        bolsas.vacio:setText(mochilaEspalda() and 'Abriendo tu mochila...' or 'No llevas mochila: suelta una en la casilla 1 de la barra.')
        bolsas.cartera.oro:setText(miles(o or 0))
        bolsas.cartera.cuenta:setText(string.format('%d/%d', u or 0, t or 0))
        if u == nil and mochilaEspalda() then
            scheduleEvent(function() if bolsas and bolsas:isVisible() then MochilasCombinadas.asegurar() programarPintado() end end, 2100)
        end
        pedirCasillas()
        if inc() then inc().enviar() end
        return
    end
    panel:destroyChildren()
    local usadas, total, oro = 0, 0, 0
    local lista = contenedores()
    local abiertas = {} -- [claveObjeto de la bolsa] = su contenedor vivo
    for _, c in ipairs(lista) do abiertas[claveObjeto(c:getContainerItem())] = c end
    -- 2-nov (pedido del usuario): orden elegido arrastrando la cabecera (otmmoBolsasOrden: clave -> puesto); las que no
    -- tienen puesto van al final por id. ponytail: dos bolsas iguales (mismo id y nombre) comparten puesto.
    local orden, base = g_settings.getNode('otmmoBolsasOrden') or {}, {}
    for i, c in ipairs(lista) do base[c] = i end
    table.sort(lista, function(a, b)
        local pa = tonumber(orden[claveBolsa(a)]) or (1000 + base[a])
        local pb = tonumber(orden[claveBolsa(b)]) or (1000 + base[b])
        if pa ~= pb then return pa < pb end
        return base[a] < base[b]
    end)
    -- 2-nov: un bloque por contenedor (cabecera + casillas en filas de 8); contenedores() ya viene por id, así que la
    -- mochila de la espalda (la primera que se abre) sale arriba
    local plegadas = g_settings.getNode('otmmoBolsasPlegadas') or {}
    for _, c in ipairs(lista) do
        local bloque = g_ui.createWidget('BloqueBolsa', panel)
        local cap, ocupadas = c:getCapacity(), 0
        local cab = bloque.cabecera
        cab.icono:setItem(c:getContainerItem())
        cab.titulo:setText((((modules.game_textmessage and modules.game_textmessage.traducirContenedor and modules.game_textmessage.traducirContenedor(c:getName()) or c:getName()) or 'Bolsa'):gsub('^%l', string.upper)))
        -- plegado / desplegado por contenedor (id del objeto + nombre), recordado entre sesiones; desplegado por defecto
        local clave = claveBolsa(c)
        bloque.clave = clave
        local function aplicar(plegado)
            bloque.rejilla:setVisible(not plegado)
            bloque:setHeight(plegado and 30 or (44 + math.ceil(cap / 8) * 36))
            cab.signo:setText(plegado and '+' or '-')
            cab:setTooltip((plegado and 'Clic: desplegar' or 'Clic: plegar') .. ' · Arrastra para ordenar')
        end
        aplicar(plegadas[clave] == true)
        cab.casillaBolsa = true -- el repintado espera mientras se arrastra
        cab.onDragEnter = function(self)
            self.arrastrando = true
            bloque:setOpacity(0.5)
            return true
        end
        cab.onDragMove = function(self, pos)
            -- línea de acento arriba o abajo de la tarjeta de destino: la misma mitad con la que se suelta
            for _, b in ipairs(panel:getChildren()) do
                b:setBorderWidth(1)
                b:setBorderColor(OtmmoTheme.color.border)
                b:setBorderColorTop(OtmmoTheme.color.borderHover)
                local r = b:getRect()
                if b ~= bloque and pos.y >= r.y and pos.y < r.y + r.height then
                    if pos.y < r.y + r.height / 2 then
                        b:setBorderWidthTop(2)
                        b:setBorderColorTop(OtmmoTheme.color.accent)
                    else
                        b:setBorderWidthBottom(2)
                        b:setBorderColorBottom(OtmmoTheme.color.accent)
                    end
                end
            end
            return true
        end
        cab.onDragLeave = function(self, _, pos)
            bloque:setOpacity(1)
            local claves, puesto = {}, nil
            for _, b in ipairs(panel:getChildren()) do
                b:setBorderWidth(1)
                b:setBorderColor(OtmmoTheme.color.border)
                b:setBorderColorTop(OtmmoTheme.color.borderHover)
                if b ~= bloque then
                    table.insert(claves, b.clave)
                    local r = b:getRect()
                    if not puesto and pos and pos.y < r.y + r.height / 2 then puesto = #claves end
                end
            end
            table.insert(claves, puesto or (#claves + 1), clave)
            local n = {}
            for i, cl in ipairs(claves) do n[cl] = i end
            g_settings.setNode('otmmoBolsasOrden', n)
            programarPintado()
            return true
        end
        cab.onClick = function(self)
            if self.arrastrando then -- soltar tras arrastrar no pliega
                self.arrastrando = nil
                return true
            end
            local n = g_settings.getNode('otmmoBolsasPlegadas') or {}
            n[clave] = not n[clave] or nil
            g_settings.setNode('otmmoBolsasPlegadas', n)
            aplicar(n[clave] == true)
        end
        for slot = 0, cap - 1 do
            local it = c:getItem(slot)
            if it then ocupadas = ocupadas + 1 end
            local w = g_ui.createWidget('CasillaBolsa', bloque.rejilla)
            w.casillaBolsa = true
            w:setItem(it)
            ItemsDatabase.setCalidad(w, it) -- marco de color de la calidad (gamelib/items.lua)
            w.position = c:getSlotPosition(slot)
            total = total + 1
            if it then
                usadas = usadas + 1
                oro = oro + (ORO[it:getId()] or 0) * it:getCount()
                if it:isContainer() then
                    -- 2-nov (pedido del usuario): clic derecho abre o cierra su tarjeta (no la abre encima de la mochila)
                    local k = claveObjeto(it)
                    local abierta = abiertas[k]
                    w.onMouseRelease = function(self, pos, boton)
                        if boton ~= MouseRightButton then return UIItem.onMouseRelease(self, pos, boton) end
                        if abierta and not abierta:isClosed() then
                            bolsasCerradas[k] = true
                            g_game.close(abierta)
                        else
                            bolsasCerradas[k] = nil
                            abiertasPorBolsa[claveDe(it:getPosition())] = g_clock.millis()
                            pendientes[#pendientes + 1] = it:getId()
                            g_game.open(it, nil)
                        end
                        return true
                    end
                    w:setBorderWidth(1)
                    w:setBorderColor(abierta and OtmmoTheme.color.accent or OtmmoTheme.color.borderHover)
                    w:setTooltip(abierta and 'Clic derecho: cerrar' or 'Clic derecho: abrir')
                else
                    decorarCasilla(w, it)
                end
            else
                w:setOpacity(0.55)
            end
        end
        cab.cuenta:setText(string.format('%d/%d', ocupadas, cap))
    end
    bolsas.vacio:setVisible(#lista == 0)
    if #lista == 0 and mochilaEspalda() then
        bolsas.vacio:setText('Abriendo tu mochila...')
        scheduleEvent(function() -- si se cerró (p. ej. al usarla desde Personaje), se vuelve a pedir
            if bolsas and bolsas:isVisible() and #contenedores() == 0 then
                asegurarMochila()
                programarPintado()
            end
        end, 2100)
    else
        bolsas.vacio:setText('No llevas mochila: equipa una en la espalda (ventana Personaje, I).')
    end
    bolsas.cartera.oro:setText(miles(oro))
    bolsas.cartera.cuenta:setText(string.format('%d/%d', usadas, total)) -- provisional: la respuesta «B» la pisa
    pedirCasillas()
    if inc() then inc().enviar() end
end

function programarPintado()
    if not refrescoProgramado then
        refrescoProgramado = scheduleEvent(pintarBolsas, 30)
    end
end

-- La mochila de la espalda, si es un contenedor.
function mochilaEspalda()
    local p = g_game.getLocalPlayer()
    local espalda = p and p:getInventoryItem(InventorySlotBack)
    return espalda
end

-- ¿Este contenedor abierto es la mochila de la espalda? (raíz, mismo objeto y, si se sabe, en la ranura del personaje)
local function esLaMochila(c, espalda)
    local it = c:getContainerItem()
    if not espalda or not it or c:hasParent() or it:getId() ~= espalda:getId() then return false end
    local pos = it:getPosition()
    return not pos or pos.x == 65535
end

-- 23-oct: «si abro Bolsas directamente me dice que no tengo bolsa». Antes solo se pedía abrir la mochila si no había
-- NINGÚN contenedor abierto (por miedo a cerrarla pidiéndola dos veces): con el buzón de la tienda, un cadáver o un
-- cofre abierto, no se pedía y la ventana decía «No llevas mochila» aunque la hubiera. Ahora: si la mochila ya está
-- abierta se adopta; si no, se pide (una vez cada 2 s como mucho, por si el servidor no contesta).
local ultimoPedido = 0
function asegurarMochila()
    if MochilasCombinadas.activa() then return MochilasCombinadas.asegurar() end
    if #contenedores() > 0 then return end
    local espalda = mochilaEspalda()
    if not espalda then return end
    -- el servidor puede haberla abierto ya al entrar (antes de que el equipo estuviera cargado). Se mira también la
    -- lista del motor: pedir abrir una mochila ya abierta la CERRARÍA (el servidor alterna).
    pcall(function()
        for id, c in pairs(g_game.getContainers() or {}) do
            if type(c) == 'userdata' and not todos[id] then todos[id] = c end
        end
    end)
    for id, c in pairs(todos) do
        if not c:isClosed() and esLaMochila(c, espalda) then
            nuestros[id] = c
            if c.window then c.window:hide() end
        end
    end
    if #contenedores() > 0 then
        abrirSubBolsas()
        return
    end
    if g_clock.millis() - ultimoPedido < 2000 then return end
    ultimoPedido = g_clock.millis()
    pendientes[#pendientes + 1] = espalda:getId()
    g_game.open(espalda, nil)
end

function toggleBolsas() -- B: la bolsa vive en la ventana Personaje
    togglePersonaje()
end

local function esperado(container)
    local it = container:getContainerItem()
    local id = it and it:getId()
    for i, pid in ipairs(pendientes) do
        if pid == id then
            table.remove(pendientes, i)
            return true
        end
    end
    -- la mochila de la espalda abierta a mano (clic derecho en el equipo) también es nuestra
    local p = g_game.getLocalPlayer()
    local espalda = p and p:getInventoryItem(InventorySlotBack)
    return not container:hasParent() and espalda and id == espalda:getId() and next(nuestros) == nil
end

local function onOpen(container, previous)
    todos[container:getId()] = container
    if MochilasCombinadas.activa() then
        if MochilasCombinadas.onOpen(container, previous) then programarPintado() end
        return
    end
    -- el servidor reabre la misma mochila al cambiar su contenido (open con previous = la vieja): sigue siendo nuestra
    local eraNuestra = previous and nuestros[previous:getId()] ~= nil
    if eraNuestra then
        nuestros[previous:getId()] = nil
    end
    if not eraNuestra and not esperado(container) then return end
    nuestros[container:getId()] = container
    scheduleEvent(function()
        if container.window then container.window:hide() end
    end, 1)
    abrirSubBolsas()
    programarPintado()
end

local function onClose(container)
    if todos[container:getId()] == container then
        todos[container:getId()] = nil
    end
    if MochilasCombinadas.onClose(container) then programarPintado() end
    -- el cierre de la versión vieja llega DESPUÉS de abrir la nueva con el mismo id: no tocar la nueva
    if nuestros[container:getId()] == container then
        nuestros[container:getId()] = nil
        abiertasPorBolsa = {}
        programarPintado()
    end
end

local function onCambio(container)
    if MochilasCombinadas.activa() then
        if MochilasCombinadas.esNuestro(container) then programarPintado() end
        return
    end
    if nuestros[container:getId()] then
        if container.window and container.window:isVisible() then container.window:hide() end
        programarPintado()
    end
end

-- Vista combinada: añadir o quitar en la mochila 1 corre las casillas de sus bolsas (mochilas.lua).
local function onAgregar(container, slot)
    if MochilasCombinadas.activa() then
        if MochilasCombinadas.onAddItem(container, slot) then programarPintado() end
        return
    end
    onCambio(container)
end

local function onQuitar(container, slot)
    if MochilasCombinadas.activa() then
        if MochilasCombinadas.onRemoveItem(container, slot) then programarPintado() end
        return
    end
    onCambio(container)
end

-- Minimapa redondo ------------------------------------------------------------------------------

local function crearBoton(estilo, padre, b)
    local w = g_ui.createWidget(estilo, padre)
    w:setId('hud_' .. b[1])
    w:setIcon(ICONOS .. b[3])
    w:setTooltip(b[2])
    w.onClick = function(self)
        b[4](self)
        scheduleEvent(refrescarEstados, 100)
    end
    botones[b[1]] = w
    return w
end

-- El minimapa (game_minimap) sale de su panel de Tibia y entra en el marco pizarra. game_minimap sigue usando
-- mapController.ui.minimapBorder: se deja como campo Lua para que lo encuentre aunque ya no sea hijo de ese panel
-- (DESPUÉS de setParent: al sacar un hijo, OTClient borra el campo con su id en el padre viejo).
local function montarMinimapa()
    local mc = modules.game_minimap and modules.game_minimap.mapController
    local ui = mc and mc.ui
    if not ui or not marcoMapa then return end
    local borde = ui.minimapBorder or (marcoMapa and marcoMapa.minimapBorder)
    if not borde then return end
    if borde:getParent() ~= marcoMapa then
        borde:setParent(marcoMapa)
        ui.minimapBorder = borde
        borde:breakAnchors()
        borde:addAnchor(AnchorHorizontalCenter, 'hueco', AnchorHorizontalCenter)
        borde:addAnchor(AnchorVerticalCenter, 'hueco', AnchorVerticalCenter)
        borde:setImageSource('')
        borde:setMargin(0)
        borde:setSize({ width = 176, height = 176 })
        borde.minimap:setMargin(12)
        borde.minimap:setCircular(true)
        marcoMapa.rosa:raise()
    end
    -- el panel de Tibia queda vacío: sin alto, para que no robe clics en la esquina
    ui:setHeight(0)
    ui.panelHeight = 0
    ui:hide()
    -- las mini ventanas de Tibia (Enemigos, Amigos...) empiezan debajo del marco, no detrás
    local panel = modules.game_interface.getMainRightPanel()
    if panel then
        panel:setMarginTop(marcoMapa:getMarginTop() + marcoMapa:getHeight() + 8)
    end
    -- la columna de Tibia, pegada al borde derecho (sin hueco)
    local columna = modules.game_interface.getRightPanel()
    if columna then
        columna:setMarginRight(0)
    end
end

-- Arranque --------------------------------------------------------------------------------------

-- 31-oct: medidas del minimapa y del micromenú según el modo del HUD (OtmmoHud, corelib/ui/hudmodo.lua). En COMPACTO el
-- marco baja de 264 x 192 a 220 x 152 (minimapa de 140) y los botones del micromenú de 32 a 28: en una ventana baja el
-- mapa del mundo es lo que importa.
local MEDIDAS = {
    normal = { marco = { width = 264, height = 192 }, borde = 176, aro = 12, micro = 32, microAlto = 46, microPad = 7 },
    compacto = { marco = { width = 220, height = 152 }, borde = 140, aro = 10, micro = 28, microAlto = 40, microPad = 6 },
}
local function adaptar(e)
    local m = MEDIDAS[e and e.compacto and 'compacto' or 'normal']
    if marcoMapa then
        marcoMapa:setSize(m.marco)
        marcoMapa.hueco:setSize({ width = m.borde, height = m.borde })
        local mc = modules.game_minimap and modules.game_minimap.mapController
        local borde = mc and mc.ui and mc.ui.minimapBorder
        if borde and borde:getParent() == marcoMapa then
            borde:setSize({ width = m.borde, height = m.borde })
            borde.minimap:setMargin(m.aro)
        end
        local panel = modules.game_interface.getMainRightPanel()
        if panel then panel:setMarginTop(marcoMapa:getMarginTop() + m.marco.height + 8) end
        if marcoMapa.movida then marcoMapa:bindRectToParent() end
    end
    if micromenu then
        micromenu:setHeight(m.microAlto)
        micromenu:setPadding(m.microPad)
        for _, b in ipairs(micromenu:getChildren()) do b:setSize({ width = m.micro, height = m.micro }) end
    end
    ultimoAcomodo = nil
    acomodarDerecha()
end

-- «Más > Recolocar el HUD»: olvida lo arrastrado (barras, vida y maná, minimapa) y todo vuelve a su sitio por defecto.
function recolocarHud()
    local raiz = modules.game_interface.getRootPanel()
    for clave, id in pairs({ ['barra-1'] = 'barraFlotante1', ['barra-2'] = 'barraFlotante2', vitales = 'vitals',
                             minimapa = 'marcoMinimapa' }) do
        OtmmoVentanas.olvidar(clave)
        local w = raiz:recursiveGetChildById(id)
        if w then w.movida = nil end
    end
    g_settings.save()
    if marcoMapa then
        marcoMapa:breakAnchors()
        marcoMapa:addAnchor(AnchorTop, 'parent', AnchorTop)
        marcoMapa:addAnchor(AnchorRight, 'parent', AnchorRight)
        marcoMapa:setMarginTop(8)
        marcoMapa:setMarginRight(0)
    end
    OtmmoHud.revisar(true)
end

local function montar()
    -- el panel de botones de Tibia (VIP, habilidades...) lo sustituye el micromenú
    local oc = modules.game_mainpanel and modules.game_mainpanel.optionsController
    if oc and oc.ui then
        oc.ui:hide()
    end
    montarMinimapa()
    montarEquipo()
    if modules.game_mainpanel then modules.game_mainpanel.reloadMainPanelSizes() end
    -- La barra superior de Tibia (iconos repetidos con el micromenú) se oculta: el mapa gana esa franja.
    if modules.client_topmenu then modules.client_topmenu.hide() end
    -- Barra de acciones: una sola fila de 10; las flechas para pasar de página de Tibia sobran.
    local raiz = modules.game_interface.getRootPanel()
    local function ocultarFlechas(w)
        for _, h in ipairs(w:getChildren()) do
            local id = h:getId()
            if id == 'prevPanel' or id == 'nextPanel' then
                h:setWidth(0)
                h:hide()
            else
                ocultarFlechas(h)
            end
        end
    end
    ocultarFlechas(raiz)
    modules.game_actionbar.instalarFlotantes()
    -- el candado de Tibia pegado a la barra sobra: «Bloquear la barra» está en el menú «Más»
    local candado = raiz:recursiveGetChildById('lockPanel')
    if candado then
        candado:setWidth(0)
        candado:hide()
    end
    -- Seguimiento de misiones: arriba a la derecha, a la izquierda del marco del minimapa (antes iba pegado al panel
    -- derecho de Tibia, que ahora queda debajo del marco)
    local seg = raiz:recursiveGetChildById('seguimientoMisiones')
    if seg and marcoMapa and not seg.movida then
        seg:breakAnchors()
        seg:addAnchor(AnchorTop, 'marcoMinimapa', AnchorTop)
        seg:addAnchor(AnchorRight, 'marcoMinimapa', AnchorLeft)
        seg:setMarginTop(0)
        seg:setMarginRight(8)
    end
    -- Enemigos y Amigos ya no están fijas en el panel derecho: solo se abren desde el micromenú
    local guardado = g_settings.getNode('game_hud') or {}
    local bw = ventanaEnemigos()
    if bw and bw:isVisible() ~= (guardado.enemigos == true) then modules.game_battle.toggle() end
    local vip = modules.game_viplist and modules.game_viplist.vipWindow
    if vip and vip:isVisible() ~= (guardado.amigos == true) then modules.game_viplist.toggle() end
    refrescarEstados()
    refrescarZoom()
    OtmmoHud.alCambiar('hud', adaptar) -- también coloca la columna derecha
end

function hudController:onInit()
    g_ui.importStyle('hud')
    g_ui.importStyle('inventario')
    InventarioNuevo.iniciar()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    -- 12-nov: «Organizar» y mochilas ignoradas (mochilas.lua, server/scripts/organizar.lua)
    ProtocolGame.registerExtendedOpcode(128, function(...) MochilasCombinadas.alOpcode(...) end)
    connect(Container, { onOpen = onOpen, onClose = onClose, onSizeChange = onCambio, onUpdateItem = onCambio,
                         onAddItem = onAgregar, onRemoveItem = onQuitar })
    Keybind.new('Ventanas', 'Personaje', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'I' }, '')
    -- I/B no deben abrir ventanas mientras se escribe en otra caja (p. ej. la ventana de NPC, que no activa el chat)
    local function escribiendo()
        local w = rootWidget
        while w:getFocusedChild() do w = w:getFocusedChild() end
        return w:getClassName() == 'UITextEdit' and w:isVisible()
    end
    Keybind.bind('Ventanas', 'Personaje', { { type = KEY_DOWN, callback = function() if not escribiendo() then togglePersonaje() end end } })
    Keybind.new('Ventanas', 'Bolsas', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'B' }, '')
    Keybind.bind('Ventanas', 'Bolsas', { { type = KEY_DOWN, callback = function() if not escribiendo() then toggleBolsas() end end } })
end

function hudController:onTerminate()
    disconnect(Container, { onOpen = onOpen, onClose = onClose, onSizeChange = onCambio, onUpdateItem = onCambio,
                            onAddItem = onAgregar, onRemoveItem = onQuitar })
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    ProtocolGame.unregisterExtendedOpcode(128)
    quitarCerrarAlUsar()
    InventarioNuevo.soltar()
    InventarioNuevo.terminar()
    Keybind.delete('Ventanas', 'Personaje')
    Keybind.delete('Ventanas', 'Bolsas')
    removeEvent(contadoresEvento)
    for _, w in ipairs({ personaje, micromenu, marcoMapa }) do
        if w then w:destroy() end
    end
end

function hudController:onGameStart()
    instalarCerrarAlUsar() -- cerrar_al_usar.lua
    local raiz = modules.game_interface.getRootPanel()
    if not personaje then
        crearPersonaje()
        micromenu = g_ui.createWidget('Micromenu', raiz)
        -- grupo aparte abajo a la derecha, pegado al borde (23-oct) y a la altura de la barra principal
        micromenu:addAnchor(AnchorRight, 'parent', AnchorRight)
        micromenu:addAnchor(AnchorBottom, 'gameBottomActionPanel', AnchorBottom)
        micromenu:setMarginRight(0)
        micromenu:setMarginBottom(2)
        for _, b in ipairs(BOTONES) do
            crearBoton('BotonMicro', micromenu, b)
        end
        mostrarAdmin(modules.game_admin and modules.game_admin.puede())
        mostrarStaff(modules.game_staff and modules.game_staff.puede())
        marcoMapa = g_ui.createWidget('MarcoMinimapa', raiz)
        marcoMapa:addAnchor(AnchorTop, 'parent', AnchorTop)
        marcoMapa:addAnchor(AnchorRight, 'parent', AnchorRight)
        marcoMapa:setMarginTop(8)
        local agarre = g_ui.createWidget('UIButton', marcoMapa)
        agarre:setId('moverMapa')
        agarre:setText('Mapa')
        agarre:setSize({ width = 70, height = 18 })
        agarre:addAnchor(AnchorTop, 'parent', AnchorTop)
        agarre:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        agarre:setTooltip('Arrastra para mover el minimapa')
        OtmmoVentanas.moverCon(marcoMapa, agarre, 'minimapa')
        marcoMapa:setMarginRight(0) -- pegado al borde derecho, como el resto de la columna (23-oct)
        for _, b in ipairs(BOTONES_MAPA_IZQ) do
            crearBoton('BotonMapa', marcoMapa.columnaIzq, b)
        end
        for _, b in ipairs(BOTONES_MAPA_DER) do
            crearBoton('BotonMapa', marcoMapa.columnaDer, b)
        end
    end
    removeEvent(contadoresEvento)
    contadoresEvento = cycleEvent(refrescarContadores, 1000)
    -- 23-oct: una vez, las posiciones guardadas de Personaje y Bolsas se olvidan para que entren en la columna nueva
    -- 29-oct: Personaje creció (equipo + stats + bolsa) y va centrada: se olvida la posición vieja una vez
    if not g_settings.getBoolean('otmmoPersonajeUnificado', false) then
        OtmmoVentanas.olvidar('personaje')
        personaje.movida = nil
        g_settings.set('otmmoPersonajeUnificado', true)
    end
    if not g_settings.getBoolean('otmmoColumnaDerecha', false) then
        OtmmoVentanas.olvidar('personaje')
        personaje.movida = nil
        g_settings.set('otmmoColumnaDerecha', true)
    end
    -- colocar las ventanas: personaje bajo el minimapa, bolsas sobre el micromenú, pegadas al borde derecho
    ultimoAcomodo = nil
    acomodarDerecha()
    -- (no se vacía «todos»: la mochila puede abrirse antes de onGameStart)
    scheduleEvent(montar, 300)
    scheduleEvent(montar, 1500) -- algunos módulos rehacen su panel al arrancar
    -- 12-nov: la barra de mochilas del HUD necesita las bolsas abiertas (ocultas) aunque no se abra el inventario
    scheduleEvent(function() if MochilasCombinadas.activa() then MochilasCombinadas.asegurar() programarPintado() end end, 1600)
    hudController:registerEvents(LocalPlayer, {
        onLevelChange = function() refrescarPersonaje() pedirStats() end,
        onFreeCapacityChange = function() pintarCarga() end, onTotalCapacityChange = function() pintarCarga() end,
        onHealthChange = function() InventarioNuevo.vitales(personaje) end, onManaChange = function() InventarioNuevo.vitales(personaje) end,
        onInventoryChange = function(_, slot)
            if slot == InventorySlotBack and MochilasCombinadas.activa() then -- también con la ventana cerrada (HUD)
                MochilasCombinadas.asegurar()
                programarPintado()
            end
            if not (bolsas and bolsas:isVisible()) then return end
            if slot == InventorySlotBack then asegurarMochila() end
            programarPintado() -- la comparación de los tooltips depende de lo equipado
        end,
    })
end

function hudController:onGameEnd()
    removeEvent(contadoresEvento)
    if modules.client_topmenu then modules.client_topmenu.show() end
    nuestros, pendientes, abiertasPorBolsa, todos, bolsasCerradas = {}, {}, {}, {}, {}
    MochilasCombinadas.reiniciar()
    catalogo, calidades = {}, {} -- el servidor lo manda otra vez en la sesión nueva
    if personaje then personaje:hide() end
    if bolsas then bolsas:hide() end
    for id in pairs(botones) do marcar(id, false) end
    InventarioNuevo.reiniciar()
end
