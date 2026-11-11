-- OT-MMO: pesca v2 en el mapa (piloto, 9-nov; vault OT-MMO/diseno/pesca-v2.md §7). No hay ventana de minijuego: todo lo
-- esencial son efectos del servidor (server/scripts/pesca/pesca.lua) y sin este módulo se pesca igual. Aquí solo:
--   - el acuse «A» de cada lanzamiento (el servidor mide la ida y vuelta y la suma a las ventanas, con tope);
--   - el clic rápido (decisión 6): durante el modo pesca, un clic izquierdo sobre una casilla de agua usa la caña ahí
--     (el mismo «usar con» de siempre: el servidor valida igual);
--   - el color de los bancos (decisión 7): un efecto de burbujas pegado a cada casilla del banco, teñido con un shader;
--   - el Cuaderno del pescador (nivel, experiencia, cupo y especies).
-- 11-nov: el minijuego (minijuego.lua): ESPACIO al picar y la barra vertical. Este módulo contesta «A|2» al
-- lanzar; así el servidor sabe que el cliente lo trae (sin él, la pesca de los saltos de siempre).
-- Opcode extendido 152:
--   «S|1|caña» / «S|0» modo pesca · «L|...» lanzaste (se contesta «A») · «X|...» resultado (los mensajes los manda el servidor)
--   «B|id|color|x,y,z;...» banco (color vacío = se deshizo) · «C|nivel|xp|xpNivel|cupo|filas» el Cuaderno (se pide con «N»)
local OPCODE = 152

pescaController = Controller:new()

local cuaderno = nil
local modo = nil -- { cana = id } mientras dura el modo pesca
local bancos = {} -- [id] = { posiciones }
local original = nil -- processMouseAction de game_interface, mientras el clic rápido está puesto

-- Agua de Tibia (la misma lista que el servidor; sin el «tar pit»).
local AGUA = {}
for _, id in ipairs({ 622, 629, 630, 631, 632, 633, 634, 4597, 4598, 4599, 4600, 4601, 4602, 4609, 4610, 4611, 4612, 4613, 4614,
    7236, 12560, 12561, 12562, 12563, 13988, 13989, 727, 728, 729, 730, 2144, 21479, 21480, 21481, 21482 }) do
    AGUA[id] = true -- 10-nov: el agua honda (622), la ciénaga y la lava (con la caña de basalto), como el servidor
end
for id = 4680, 4744 do
    AGUA[id] = true
end

-- Color de los bancos: las burbujas de Tibia (efecto 26) con la luminancia pasada a una rampa del color (como los espíritus
-- del Monje, game_attachedeffects/espiritus.lua). Ids 160-163; 140-152 son los fantasmas de Sotavento (fantasmas.lua), 300+ el pack WsT (los 100-132 son de los espíritus).
local COLORES = {
    plata = { id = 160, tono = 0.58, sat = 0.10 },
    verde = { id = 161, tono = 0.36, sat = 1.0 },
    azul = { id = 162, tono = 0.58, sat = 1.0 },
    morado = { id = 163, tono = 0.78, sat = 1.0 },
}
local BURBUJAS = 26
local registrados = false

local FRAG = [[
uniform sampler2D u_Tex0;
uniform float u_Opacity;
varying vec2 v_TexCoord;

float canal(float p, float q, float t)
{
    if (t < 0.0) t += 1.0;
    if (t > 1.0) t -= 1.0;
    if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
    if (t < 0.5) return q;
    if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
    return p;
}

void main()
{
    vec4 c = texture2D(u_Tex0, v_TexCoord);
    float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
    l = 0.25 + 0.7 * pow(max(l, 0.0), 0.8);
    float s = (0.7 - 0.3 * l) * SAT;
    float q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
    float p = 2.0 * l - q;
    vec3 rgb = vec3(canal(p, q, TONO + 1.0 / 3.0), canal(p, q, TONO), canal(p, q, TONO - 1.0 / 3.0));
    gl_FragColor = vec4(rgb, c.a * u_Opacity);
}
]]

local function registrar()
    if registrados then
        return
    end
    registrados = true
    for nombre, c in pairs(COLORES) do
        local shader = 'Pesca - Banco ' .. nombre
        g_shaders.createFragmentShaderFromCode(shader, string.format('#define TONO %.3f\n#define SAT %.3f\n', c.tono, c.sat) .. FRAG, false)
        local e = g_attachedEffects.registerByThing(c.id, 'Pesca - Banco ' .. nombre, BURBUJAS, ThingCategoryEffect)
        if e then
            e:setPermanent(true)
            e:setOpacity(0.9)
        end
        c.shader = shader
    end
end

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

-- Bancos --------------------------------------------------------------------------------------------------------------
local function quitarBanco(id)
    local b = bancos[id]
    if not b then
        return
    end
    for _, pos in ipairs(b.casillas) do
        local tile = g_map.getTile(pos)
        if tile then
            tile:detachEffectById(b.efecto)
        end
    end
    bancos[id] = nil
end

local function ponerBanco(id, color, lista)
    quitarBanco(id)
    local c = COLORES[color]
    if not c or lista == '' then
        return
    end
    registrar()
    local b = { casillas = {}, efecto = c.id }
    for trozo in lista:gmatch('[^;]+') do
        local x, y, z = trozo:match('^(%d+),(%d+),(%d+)$')
        if x then
            local pos = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
            b.casillas[#b.casillas + 1] = pos
            local tile = g_map.getTile(pos)
            local e = tile and g_attachedEffects.getById(c.id)
            if e then
                e:setShader(c.shader)
                tile:attachEffect(e)
            end
        end
    end
    bancos[id] = b
end

local function vaciarBancos()
    for id in pairs(bancos) do
        quitarBanco(id)
    end
end

-- Clic rápido ---------------------------------------------------------------------------------------------------------
local function clic(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
    if modo and mouseButton == MouseLeftButton and g_keyboard.getModifiers() == KeyboardNoModifier and autoWalkPos then
        local tile = g_map.getTile(autoWalkPos)
        local suelo = tile and tile:getGround()
        if suelo and AGUA[suelo:getId()] then
            -- la caña de verdad (mochila o manos) con un «usar con» normal; si no está a la vista, como atajo (el servidor
            -- la busca, pero avisa «usas el último...»)
            local cana = g_game.findItemInContainers(modo.cana, -1, 0)
            local yo = g_game.getLocalPlayer()
            for slot = InventorySlotFirst, InventorySlotLast do
                local it = not cana and yo and yo:getInventoryItem(slot)
                if it and it:getId() == modo.cana then
                    cana = it
                end
            end
            if cana then
                g_game.useWith(cana, suelo)
            else
                g_game.useInventoryItemWith(modo.cana, suelo)
            end
            return true
        end
    end
    return original(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
end

local function ponerClic()
    local gi = modules.game_interface
    if original or not gi or not gi.processMouseAction then
        return
    end
    original = gi.processMouseAction
    gi.processMouseAction = clic
end

local function quitarClic()
    local gi = modules.game_interface
    if original and gi and gi.processMouseAction == clic then
        gi.processMouseAction = original
    end
    original = nil
end

local function empezarModo(cana)
    modo = { cana = cana }
    ponerClic()
end

local function terminarModo()
    modo = nil
    quitarClic()
end

-- Cuaderno -------------------------------------------------------------------------------------------------------------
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
        local partes = {} -- solo lo que exista: sin clima quedaba «qa · Día ·» con el punto colgando
        for _, p in ipairs({ e.sitio, e.franja, e.clima }) do
            if p ~= '' then
                partes[#partes + 1] = p
            end
        end
        local donde = #partes > 0 and table.concat(partes, ' · ') or 'sin anotar'
        cuaderno.ficha:setText(string.format('%s · capturas: %d · récord: %d cm · limpias: %d\nLa primera: %s',
            (e.rango:gsub('^%l', string.upper)), e.n, e.talla, e.limpias, donde))
    else
        cuaderno.nombre:setText('Sin anotar')
        cuaderno.ficha:setText(string.format('Pez %s. Aún no lo has pescado: prueba otras aguas, otra hora u otro tiempo.', e.rango))
    end
end

local function barra(w, parte, total)
    local ancho = w:getWidth() - 2
    w.lleno:setWidth(total > 0 and math.max(0, math.min(ancho, math.floor(ancho * parte / total))) or ancho)
end

local function mostrarCuaderno(partes, filas)
    if not cuaderno then
        cuaderno = g_ui.displayUI('cuaderno')
    end
    cuaderno:show()
    cuaderno:raise()
    cuaderno:focus()
    local nivel, xp, pide, cupo = tonumber(partes[2]) or 1, tonumber(partes[3]) or 0, tonumber(partes[4]) or 0, tonumber(partes[5]) or 0
    cuaderno.nivel:setText(string.format('Nivel de pesca %d', nivel))
    cuaderno.cupo:setText(string.format('Cupo de hoy: %d', cupo))
    cuaderno.cupo:setTooltip('Capturas que aún dan experiencia (150 al día, se guardan hasta 450).')
    if pide > 0 then
        cuaderno.xp:setText(string.format('%d / %d de experiencia', xp, pide))
    else
        cuaderno.xp:setText('Nivel máximo')
    end
    barra(cuaderno.barraNivel, xp, pide)
    local caja = cuaderno.casillas
    caja:destroyChildren()
    local conocidas, total, primera = 0, 0, nil
    for _, f in ipairs(filas:split('~')) do
        local c = {} -- split('^') se salta los campos vacíos (sitio, franja y clima de lo que aún no se pescó)
        for campo in (f .. '^'):gmatch('([^%^]*)%^') do
            c[#c + 1] = campo
        end
        if #c >= 6 then
            total = total + 1
            local e = { id = c[1], nombre = c[2], item = tonumber(c[3]) or 0, n = tonumber(c[4]) or 0, talla = tonumber(c[5]) or 0,
                        limpias = tonumber(c[6]) or 0, sitio = c[7] or '', franja = c[8] or '', clima = c[9] or '', rango = c[10] or '' }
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
    barra(cuaderno.barra, conocidas, math.max(1, total))
    if primera then
        caja:focusChild(primera.w, KeyboardFocusReason)
        ficha(primera.e)
    end
end

-- Tensión (paso 10, solo las legendarias; vault pesca-v2.md §2.5 y §7.4 plan B): una barra fina en el HUD, encima
-- de la barra de acciones, con zonas verde, naranja y roja, borde oro y una aguja blanca. El servidor manda
-- «T|tensión|fase» cada 250 ms (fase «tiron»: el pez se lleva el sedal, no uses la caña) y «T|-1|» al acabar.
local tension = nil

-- Lo que ya va pegado encima del bloque de vida, maná y experiencia (game_vitals, «vitals»): la franja del Gunslinger,
-- la tira del Bardo o del Monje. La tensión se pone encima de todo eso; devuelve cuántos px por encima de «vitals».
local function encimaDeVitals(raiz, vit)
    local v = vit:getRect()
    local tope = v.y
    local otra = true
    while otra do
        otra = false
        for _, w in ipairs(raiz:getChildren()) do
            if w ~= vit and w ~= tension and w:isVisible() and w:getHeight() > 0 and w:getHeight() < 120 then
                local r = w:getRect()
                local bajo = r.y + r.height
                if r.y < tope and bajo <= tope + 1 and bajo >= tope - 12 and r.x < v.x + v.width and v.x < r.x + r.width then
                    tope = r.y
                    otra = true
                end
            end
        end
    end
    return v.y - tope
end

local function colocarTension(w)
    local raiz = w:getParent()
    local vit = raiz and raiz:getChildById('vitals')
    if vit and vit:isVisible() and vit:getHeight() > 0 then
        local margen = encimaDeVitals(raiz, vit) + 6
        if w.anclado ~= 'vitals' then
            w:breakAnchors()
            w:addAnchor(AnchorHorizontalCenter, 'vitals', AnchorHorizontalCenter)
            w:addAnchor(AnchorBottom, 'vitals', AnchorTop)
            w.anclado = 'vitals'
        end
        if w:getMarginBottom() ~= margen then
            w:setMarginBottom(margen)
        end
    elseif w.anclado ~= 'raiz' then
        w:breakAnchors()
        w:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        w:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        w:setMarginBottom(140)
        w.anclado = 'raiz'
    end
end

-- 10-nov: antes iba a 120 px del borde de abajo, montada 3 px sobre la experiencia y con su texto debajo de los avisos
-- del servidor (game_textmessage). Ahora va pegada encima del bloque de vida (y de lo que ya haya pegado ahí), con el
-- texto DENTRO de su rectángulo: así game_textmessage la ve y apila los avisos por encima.
local function barraTension()
    if tension then
        return tension
    end
    local raiz = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
    if not raiz then
        return nil
    end
    local w = g_ui.createWidget('UIWidget', raiz)
    w:setId('pescaTension')
    w:setSize({ width = 190, height = 40 })
    w:setBackgroundColor('#10161CE0') -- piel oscura de las tarjetas de aviso (game_textmessage): legible sobre cualquier suelo
    w:setBorderWidth(1)
    w:setBorderColor('#39444C')
    w:setPhantom(true)
    local barra = g_ui.createWidget('UIWidget', w)
    barra:setId('barra')
    barra:setSize({ width = 180, height = 14 })
    barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    barra:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    barra:setMarginBottom(5)
    barra:setBackgroundColor('#C7A86B')
    barra:setPhantom(true)
    local zonas = { { 0, 0.55, '#3f8f4a' }, { 0.55, 0.8, '#d08a2a' }, { 0.8, 1.0, '#b83a2e' } }
    for i, z in ipairs(zonas) do
        local c = g_ui.createWidget('UIWidget', barra)
        c:setSize({ width = math.floor(176 * (z[2] - z[1])), height = 10 })
        c:addAnchor(AnchorTop, 'parent', AnchorTop)
        c:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        c:setMarginTop(2)
        c:setMarginLeft(2 + math.floor(176 * z[1]))
        c:setBackgroundColor(z[3])
        c:setPhantom(true)
    end
    local aguja = g_ui.createWidget('UIWidget', barra)
    aguja:setId('aguja')
    aguja:setSize({ width = 3, height = 14 })
    aguja:addAnchor(AnchorTop, 'parent', AnchorTop)
    aguja:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    aguja:setBackgroundColor('#ffffff')
    aguja:setPhantom(true)
    local texto = g_ui.createWidget('GameLabelStrong', w)
    texto:setId('texto')
    texto:addAnchor(AnchorTop, 'parent', AnchorTop)
    texto:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    texto:setMarginTop(4)
    texto:setColor('#ffffff')
    texto:setTextAutoResize(true)
    texto:setPhantom(true)
    tension = w
    colocarTension(w)
    if modules.game_textmessage and modules.game_textmessage.recolocar then
        modules.game_textmessage.recolocar()
    end
    return w
end

local function mostrarTension(valor, fase)
    if valor < 0 then
        if tension then
            tension:destroy()
            tension = nil
            if modules.game_textmessage and modules.game_textmessage.recolocar then
                modules.game_textmessage.recolocar()
            end
        end
        return
    end
    local w = barraTension()
    if not w then
        return
    end
    colocarTension(w)
    w.barra.aguja:setMarginLeft(math.floor(176 * math.min(100, valor) / 100))
    w.texto:setText(fase == 'tiron' and '\161Tira! No uses la ca\241a' or string.format('Tensi\243n %d', valor))
    w.texto:setColor(fase == 'tiron' and '#ff6a4a' or '#ffffff')
end

-- Modo asistido (§7.7) y Cartas del mar: el servidor manda «Q|asistido|cartas|total» tras el Cuaderno; el botón manda «M».
function cambiarAsistido()
    enviar('M')
end

local function estadoCuaderno(partes)
    if not cuaderno then
        return
    end
    cuaderno.asistidoBoton:setText(partes[2] == '1' and 'Modo asistido: sí' or 'Modo asistido: no')
    cuaderno.cartas:setText(string.format('Cartas del mar: %d / %d', tonumber(partes[3]) or 0, tonumber(partes[4]) or 20))
end

-- Opcode ------------------------------------------------------------------------------------------------------------
local function onOpcode(protocol, opcode, buffer)
    -- split('|') se salta los campos vacíos: se parte a mano
    local partes = {}
    for campo in (buffer .. '|'):gmatch('([^|]*)|') do
        partes[#partes + 1] = campo
    end
    local c = partes[1]
    if c == 'L' then
        enviar('A|2')
        Minijuego.lance(partes)
    elseif c == 'P' then
        Minijuego.picada(partes)
    elseif c == 'J' then
        Minijuego.empezar(partes)
    elseif c == 'X' then
        Minijuego.fin(partes)
    elseif c == 'S' then
        if partes[2] == '1' then
            empezarModo(tonumber(partes[3]) or 3483)
        else
            terminarModo()
            Minijuego.cerrar()
        end
    elseif c == 'Q' then
        estadoCuaderno(partes)
    elseif c == 'T' then
        mostrarTension(tonumber(partes[2]) or -1, partes[3] or '')
    elseif c == 'B' then
        ponerBanco(tonumber(partes[2]) or 0, partes[3] or '', partes[4] or '')
    elseif c == 'C' then
        mostrarCuaderno(partes, buffer:match('^C|[^|]*|[^|]*|[^|]*|[^|]*|(.*)$') or '')
    end
end

-- Para las pruebas (arnés aislado): ¿está puesto el clic rápido? ¿qué bancos se pintan?
function estado()
    return modo, bancos, original ~= nil
end

function pescaController:onInit()
    Minijuego.iniciar(enviar)
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
end

function pescaController:onTerminate()
    Minijuego.cerrar()
    terminarModo()
    vaciarBancos()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if cuaderno then
        cuaderno:destroy()
        cuaderno = nil
    end
end

function pescaController:onGameEnd()
    Minijuego.cerrar()
    mostrarTension(-1)
    terminarModo()
    bancos = {}
    cerrarCuaderno()
end
