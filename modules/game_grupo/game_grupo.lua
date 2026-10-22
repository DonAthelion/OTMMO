-- OT-MMO: marcos de grupo estilo WoW. El servidor (server/scripts/grupo.lua) manda por el opcode 105 la
-- lista completa del grupo con vida y maná, también de quienes no están a la vista:
--   «G|id^nombre^vocacion^vida%^mana%^lider^cerca~...»  («G|» = sin grupo)
-- Clic izquierdo en un marco: elegir aliado (la Curación Directa de la barra irá a él).
-- Clic derecho: curarlo ya. La cabecera se arrastra; el botón cambia entre columna, fila y cuadrícula.
-- Posición y forma se guardan en los ajustes.
local OPCODE = 105
local ANCHO, ALTO, HUECO = 150, 38, 3
-- vocación del servidor -> clase, rol y símbolo de rol. La vida va en hp para todos (guía: el color marca el
-- estado, no la clase; antes cada clase tenía su tono, varios marrones).
local C = OtmmoTheme.color
local VIDA, FONDO = C.hp .. 'B3', C.bg2 .. 'F2' -- relleno al 70 %: el marco entero en rojo pleno se leía como alarma
local CLASES = {
    [4] = { nombre = 'Guardián', rol = 'Tanque', color = VIDA, fondo = FONDO, simbolo = 'T' },
    [2] = { nombre = 'Druida', rol = 'Sanador', color = VIDA, fondo = FONDO, simbolo = '+' },
    [1] = { nombre = 'Hechicero', rol = 'Daño', color = VIDA, fondo = FONDO, simbolo = 'D' },
    [3] = { nombre = 'Cazador', rol = 'Daño', color = VIDA, fondo = FONDO, simbolo = 'D' },
    [11] = { nombre = 'Brujo', rol = 'Daño', color = VIDA, fondo = FONDO, simbolo = 'D' },
}
local FORMAS = { 'columna', 'fila', 'cuadricula' }
local ETIQUETA = { columna = 'Columna', fila = 'Fila', cuadricula = 'Rejilla' }
local SIN_CLASE = { nombre = '', rol = '', color = VIDA, fondo = FONDO, simbolo = '' }
-- Hechizos que van al aliado elegido.
local CON_ALIADO = { curar = true }

grupoController = Controller:new()
grupoController:setUI('grupo', modules.game_interface.getRootPanel())

local miembros = {}
local aliado = nil -- nombre del aliado elegido
local forma = 'columna'

local function guardar()
    local ui = grupoController.ui
    g_settings.setNode('game_grupo', { forma = forma, x = ui:getX(), y = ui:getY() })
    g_settings.save()
end

local function columnas(n)
    if forma == 'fila' then
        return math.max(1, n)
    elseif forma == 'cuadricula' then
        return math.min(n, 3)
    end
    return 1
end

-- Lo llama la barra de habilidades: «curar» pasa a «curar "Nombre» si hay aliado elegido.
function conAliado(palabras)
    if aliado and CON_ALIADO[palabras] then
        return string.format('%s "%s', palabras, aliado)
    end
    return palabras
end

local dibujar

local function elegir(nombre)
    aliado = aliado ~= nombre and nombre or nil
    dibujar()
end

local function curar(nombre)
    g_game.talk(string.format('curar "%s', nombre))
end

dibujar = function()
    local ui = grupoController.ui
    if not ui then
        return
    end
    local lista = ui.lista
    lista:destroyChildren()
    ui:setVisible(#miembros > 0)
    if #miembros == 0 then
        aliado = nil
        return
    end
    local cols = columnas(#miembros)
    local filas = math.ceil(#miembros / cols)
    local sigue = false
    for i, m in ipairs(miembros) do
        local clase = CLASES[m.voc] or SIN_CLASE
        local marco = g_ui.createWidget('MarcoMiembro', lista)
        local col, fila = (i - 1) % cols, math.floor((i - 1) / cols)
        marco:addAnchor(AnchorTop, 'parent', AnchorTop)
        marco:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        marco:setMarginTop(fila * (ALTO + HUECO))
        marco:setMarginLeft(col * (ANCHO + HUECO))
        marco.vida:setBackgroundColor(m.vida > 0 and clase.color or C.bg)
        marco.vida:setWidth(math.max(1, math.floor((ANCHO - 2) * m.vida / 100)))
        marco.mana:setWidth(math.max(1, math.floor((ANCHO - 2) * m.mana / 100)))
        marco:setBackgroundColor(clase.fondo)
        marco.rol:setText(clase.simbolo)
        marco.nombre:setText((m.lider and '* ' or '') .. m.nombre)
        marco.pct:setText(m.vida > 0 and (m.vida .. '%') or 'Muerto')
        marco.pct:setColor(m.vida > 0 and C.text or C.errorText)
        marco:setOpacity(m.cerca and 1 or 0.45) -- lejos: no se le puede curar
        marco:setTooltip(string.format('%s · %s (%s)\nClic: elegir · Clic derecho: curar', m.nombre, clase.nombre, clase.rol))
        if m.vida > 0 and m.vida < 35 then
            marco:setBorderColor(C.hp)
        end
        if m.nombre == aliado then
            sigue = true
            marco:setBorderWidth(2)
            marco:setBorderColor(C.accent)
        end
        local nombre = m.nombre
        marco.onMouseRelease = function(w, pos, boton)
            if not w:containsPoint(pos) then
                return false
            end
            if boton == MouseRightButton then
                curar(nombre)
            else
                elegir(nombre)
            end
            return true
        end
    end
    if not sigue then
        aliado = nil
    end
    local w = cols * ANCHO + (cols - 1) * HUECO
    local h = filas * ALTO + (filas - 1) * HUECO
    lista:setSize({ width = w, height = h })
    ui:setSize({ width = math.max(w, ANCHO), height = h + 20 }) -- cabecera 18 + 2 de aire
    ui.cabecera.forma:setText(ETIQUETA[forma])
end

local function onOpcode(protocol, opcode, buffer)
    miembros = {}
    for _, fila in ipairs((buffer:sub(3)):split('~')) do
        local f = fila:split('^')
        if #f >= 7 then
            miembros[#miembros + 1] = { id = tonumber(f[1]), nombre = f[2], voc = tonumber(f[3]),
                                        vida = tonumber(f[4]) or 0, mana = tonumber(f[5]) or 0,
                                        lider = f[6] == '1', cerca = f[7] == '1' }
        end
    end
    dibujar()
end

function cambiarForma()
    for i, f in ipairs(FORMAS) do
        if f == forma then
            forma = FORMAS[i % #FORMAS + 1]
            break
        end
    end
    dibujar()
    guardar()
end

function grupoController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    local ui = self.ui
    local ajustes = g_settings.getNode('game_grupo') or {}
    forma = ajustes.forma or 'columna'
    if ajustes.x and ajustes.y then
        ui:breakAnchors()
        ui:setPosition({ x = ajustes.x, y = ajustes.y })
    end
    -- arrastrar por la cabecera mueve todo el panel
    local cab = ui.cabecera
    cab.onMousePress = function() return true end -- sin esto no queda «presionada» y no se arrastra
    cab.onDragEnter = function(w, pos)
        ui:breakAnchors()
        w.ref = { x = pos.x - ui:getX(), y = pos.y - ui:getY() }
        return true
    end
    cab.onDragMove = function(w, pos)
        ui:setPosition({ x = pos.x - w.ref.x, y = pos.y - w.ref.y })
        ui:bindRectToParent()
        return true
    end
    cab.onDragLeave = function()
        guardar()
        return true
    end
end

-- Al entrar se pide la lista: lo que el servidor manda en el primer instante del login puede perderse.
function grupoController:onGameStart()
    scheduleEvent(function()
        local protocol = g_game.getProtocolGame()
        if protocol then
            protocol:sendExtendedOpcode(OPCODE, 'P')
        end
    end, 1000)
end

function grupoController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
end

function grupoController:onGameEnd()
    miembros = {}
    aliado = nil
    dibujar()
end
