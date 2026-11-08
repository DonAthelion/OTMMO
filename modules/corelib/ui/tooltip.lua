-- @docclass
g_tooltip = {}

-- Tokens del Design System (data/styles/0-vars.otui, &otmmo-*). Lua no lee $var: se repiten aquí.
-- GameTooltip (guía A.5): fondo surface, borde 1 px border, texto text, Geist 12.
local OTMMO_TOOLTIP = {
    background = '#232C32',  -- otmmo-surface
    border = '#39444C',      -- otmmo-border
    text = '#E2E5E6',        -- otmmo-text
    text2 = '#9AA7AE',       -- otmmo-text-2
    font = 'geist',          -- otmmo-font
    fontStrong = 'geistsemibold', -- otmmo-font-strong
    size = 12                -- otmmo-size-sm
}

local function aplicarFuente(widget, fuente)
    pcall(function() widget:setTTFFont(fuente, OTMMO_TOOLTIP.size, 0, '#00000000') end)
end

-- private variables
local toolTipLabel
local SpecialToolTipLabel
local currentHoveredWidget
local fichaLabel -- ficha (tooltip con estructura): ver g_tooltip.displayFicha

-- private functions
local function moveToolTip(first)
    if not first and (not toolTipLabel:isVisible() or toolTipLabel:getOpacity() < 0.1) then
        return
    end

    local pos = g_window.getMousePosition()
    local windowSize = g_window.getSize()
    local labelSize = toolTipLabel:getSize()

    pos.x = pos.x + 1
    pos.y = pos.y + 1

    if windowSize.width - (pos.x + labelSize.width) < 10 then
        pos.x = pos.x - labelSize.width - 3
    else
        pos.x = pos.x + 10
    end

    if windowSize.height - (pos.y + labelSize.height) < 10 then
        pos.y = pos.y - labelSize.height - 3
    else
        pos.y = pos.y + 10
    end

    toolTipLabel:setPosition(pos)
end
local function moveSpecialToolTip(first)
    if not first and (not SpecialToolTipLabel:isVisible() or SpecialToolTipLabel:getOpacity() < 0.1) then
        return
    end

    local pos = g_window.getMousePosition()
    local windowSize = g_window.getSize()
    local labelSize = SpecialToolTipLabel:getSize()

    pos.x = pos.x + 1
    pos.y = pos.y + 1

    if windowSize.width - (pos.x + labelSize.width) < 10 then
        pos.x = pos.x - labelSize.width - 3
    else
        pos.x = pos.x + 10
    end

    if windowSize.height - (pos.y + labelSize.height) < 10 then
        pos.y = pos.y - labelSize.height - 3
    else
        pos.y = pos.y + 10
    end

    SpecialToolTipLabel:setPosition(pos)
end

-- Ficha (8-nov): mismo GameTooltip (surface, borde 1 px) con estructura: título, etiqueta a la derecha, una línea de
-- tipo en el acento, el «qué hace» con ajuste de línea y una línea de datos apagada. La usan la barra de acción
-- (habilidades y objetos) y los estados de arriba a la izquierda (game_estados).
--   widget:setFicha(f)  f = tabla o función que la devuelve (se llama al entrar el ratón: los datos salen al día)
--   f = { titulo, etiqueta, sub, subColor, texto, extra, meta, aviso, avisoColor }
local FICHA_ANCHO, FICHA_PAD = 280, 12

local function colocarJunto(w)
    local pos = g_window.getMousePosition()
    local windowSize = g_window.getSize()
    local size = w:getSize()
    pos.x = pos.x + 1
    pos.y = pos.y + 1
    if windowSize.width - (pos.x + size.width) < 10 then
        pos.x = pos.x - size.width - 3
    else
        pos.x = pos.x + 10
    end
    if windowSize.height - (pos.y + size.height) < 10 then
        pos.y = pos.y - size.height - 3
    else
        pos.y = pos.y + 10
    end
    w:setPosition(pos)
end

local function moveFicha()
    if fichaLabel and fichaLabel:isVisible() then
        colocarJunto(fichaLabel)
    end
end

-- El ajuste de línea de OTClient (Font::wrapText) no vuelve a cero tras un «\n» y no mide como el dibujo: la ficha
-- parte las líneas aquí, midiendo cada una con un rótulo oculto de la misma fuente (lo que mide es lo que se pinta).
-- «\160» (espacio duro) une palabras que no deben separarse («Nivel 10»); al pintar vuelve a ser un espacio.
local sondas = {}
local function medir(fuente, tam, s)
    local k = fuente .. tam
    local l = sondas[k]
    if not l then
        l = g_ui.createWidget('UILabel', rootWidget)
        l:hide()
        l:setPhantom(true)
        pcall(function() l:setTTFFont(fuente, tam, 0, '#00000000') end)
        l:setTextAutoResize(true)
        sondas[k] = l
    end
    l:setText(s)
    return l:getTextSize().width
end

local function partir(texto, fuente, tam, ancho)
    local lineas = {}
    for parrafo in (texto .. '\n'):gmatch('(.-)\n') do
        local linea = ''
        for palabra in parrafo:gmatch('%S+') do
            local prueba = linea == '' and palabra or (linea .. ' ' .. palabra)
            if linea ~= '' and medir(fuente, tam, prueba:gsub('\160', ' ')) > ancho then
                lineas[#lineas + 1] = linea
                linea = palabra
            else
                linea = prueba
            end
        end
        lineas[#lineas + 1] = linea
    end
    return (table.concat(lineas, '\n'):gsub('\160', ' '))
end

-- Una línea (o párrafo) de la ficha: ancho fijo; el alto sale del texto ya partido.
local function fichaTexto(texto, fuente, tam, color, y, ancho)
    local l = g_ui.createWidget('UILabel', fichaLabel)
    l:setPhantom(true)
    l:setTextAlign(AlignTopLeft)
    pcall(function() l:setTTFFont(fuente, tam, 0, '#00000000') end)
    l:setColor(color)
    l:addAnchor(AnchorTop, 'parent', AnchorTop)
    l:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    l:setMarginTop(y)
    l:setMarginLeft(FICHA_PAD)
    l:setTextAutoResize(true)
    l:setText(partir(tostring(texto), fuente, tam, ancho))
    return l:getHeight()
end

local function vacio(t)
    return t == nil or t == false or t == ''
end

function g_tooltip.displayFicha(f, refresco)
    if type(f) == 'function' then
        local ok, r = pcall(f)
        f = ok and r or nil
    end
    if type(f) ~= 'table' or vacio(f.titulo) or not fichaLabel then
        return false
    end
    local C = OtmmoTheme.color
    local ancho = FICHA_ANCHO - 2 * FICHA_PAD
    fichaLabel:destroyChildren()
    local y = FICHA_PAD - 2
    local etiqueta = 0
    if not vacio(f.etiqueta) then
        local e = g_ui.createWidget('UILabel', fichaLabel)
        e:setPhantom(true)
        pcall(function() e:setTTFFont(OTMMO_TOOLTIP.font, 11, 0, '#00000000') end)
        e:setColor(C.text2)
        e:setTextAutoResize(true)
        e:setText(f.etiqueta)
        e:addAnchor(AnchorTop, 'parent', AnchorTop)
        e:addAnchor(AnchorRight, 'parent', AnchorRight)
        e:setMarginTop(y + 2)
        e:setMarginRight(FICHA_PAD)
        etiqueta = e:getWidth() + 8
    end
    y = y + fichaTexto(f.titulo, OTMMO_TOOLTIP.fontStrong, 13, C.text, y, ancho - etiqueta)
    if not vacio(f.sub) then
        y = y + 2 + fichaTexto(f.sub, OTMMO_TOOLTIP.font, 11, f.subColor or C.accent, y + 2, ancho)
    end
    if not vacio(f.texto) then
        y = y + 8 + fichaTexto(f.texto, OTMMO_TOOLTIP.font, 12, C.text, y + 8, ancho)
    end
    if not vacio(f.extra) then
        y = y + 4 + fichaTexto(f.extra, OTMMO_TOOLTIP.font, 12, C.text, y + 4, ancho)
    end
    if not vacio(f.meta) then
        y = y + 8 + fichaTexto(f.meta, OTMMO_TOOLTIP.font, 11, C.text2, y + 8, ancho)
    end
    if not vacio(f.aviso) then
        y = y + 4 + fichaTexto(f.aviso, OTMMO_TOOLTIP.font, 11, f.avisoColor or C.warn, y + 4, ancho)
    end
    fichaLabel:resize(FICHA_ANCHO, y + FICHA_PAD - 2)
    local yaVisible = fichaLabel:isVisible() -- al repintar no se vuelve a fundir (quedaría siempre a medias)
    fichaLabel:show()
    fichaLabel:raise()
    if not (refresco and yaVisible) then
        g_effects.fadeIn(fichaLabel, 100)
    end
    colocarJunto(fichaLabel)
    connect(rootWidget, {
        onMouseMove = moveFicha
    })
    return true
end

function g_tooltip.hideFicha()
    if not fichaLabel then
        return
    end
    removeEvent(fichaLabel.fadeEvent)
    fichaLabel.fadeEvent = nil
    fichaLabel:hide()
    disconnect(rootWidget, {
        onMouseMove = moveFicha
    })
end

local function onWidgetDestroy(widget)
    if widget == currentHoveredWidget then
        if widget.ficha then
            g_tooltip.hideFicha()
        end
        if widget.tooltip or widget.parseColoreDisplay then
            g_tooltip.hide()
        end
        if widget.specialtooltip then
            g_tooltip.hideSpecial()
        end
        currentHoveredWidget = nil
    end
end

local function onWidgetHoverChange(widget, hovered)
    if hovered then
        g_tooltip.hide()
        g_tooltip.hideSpecial()
        g_tooltip.hideFicha()
        currentHoveredWidget = nil
        if widget.ficha and not g_mouse.isPressed() and g_tooltip.displayFicha(widget.ficha) then
            currentHoveredWidget = widget
        elseif widget.tooltip and not g_mouse.isPressed() then
            g_tooltip.display(widget.tooltip)
            currentHoveredWidget = widget
        elseif widget.specialtooltip and not g_mouse.isPressed() then
            g_tooltip.displaySpecial(widget.specialtooltip)
            currentHoveredWidget = widget
        elseif widget.parseColoreDisplay and not g_mouse.isPressed() then
            g_tooltip.parseColoreDisplay(widget.parseColoreDisplay)
            currentHoveredWidget = widget
        end
    else
        if widget == currentHoveredWidget then
            if widget.tooltip or widget.parseColoreDisplay then
                g_tooltip.hide()
            end
            if widget.specialtooltip then
                g_tooltip.hideSpecial()
            end
            g_tooltip.hideFicha()
            currentHoveredWidget = nil
        end
    end
end

local function onWidgetStyleApply(widget, styleName, styleNode)
    if styleNode.tooltip then
        widget.tooltip = styleNode.tooltip
    end
    if styleNode.specialtooltip then
        widget.specialtooltip = {{header = '', info = styleNode.specialtooltip}}
    end

    local tooltipWidget = widget:getChildById('toolTipWidget')
    if widget:getId() == 'toolTipWidget' then
        tooltipWidget = widget
        widget = widget:getParent()
    end
    if tooltipWidget then
        if widget.tooltip then
            tooltipWidget.tooltip = widget.tooltip
            widget.tooltip = nil
        end
        if widget.specialtooltip then
            tooltipWidget.specialtooltip = widget.specialtooltip
            widget.specialtooltip = nil
        end
        if widget.parseColoreDisplay then
            tooltipWidget.parseColoreDisplay = widget.parseColoreDisplay
            widget.parseColoreDisplay = nil
        end
        if tooltipWidget.tooltip or tooltipWidget.specialtooltip or widget.parseColoreDisplay then
            tooltipWidget:setOpacity(1)
        else
            tooltipWidget:setOpacity(0.4)
        end
    end
end

-- public functions
function g_tooltip.init()
    connect(UIWidget, {
        onStyleApply = onWidgetStyleApply,
        onHoverChange = onWidgetHoverChange,
        onDestroy = onWidgetDestroy
    })

    addEvent(function()
        toolTipLabel = g_ui.createWidget('UILabel', rootWidget)
        toolTipLabel:setId('toolTip')
        toolTipLabel:setBackgroundColor(OTMMO_TOOLTIP.background)
        toolTipLabel:setTextAlign(AlignTopLeft)
        toolTipLabel:setColor(OTMMO_TOOLTIP.text)
        toolTipLabel:setBorderColor(OTMMO_TOOLTIP.border)
        toolTipLabel:setBorderWidth(1)
        toolTipLabel:setTextOffset(topoint('8 4'))
        aplicarFuente(toolTipLabel, OTMMO_TOOLTIP.font)
        toolTipLabel:hide()
        toolTipLabel:setPhantom(true)
    end)

    addEvent(function()
        SpecialToolTipLabel = g_ui.createWidget('UIWidget', rootWidget)
        SpecialToolTipLabel:setBackgroundColor(OTMMO_TOOLTIP.background)
        SpecialToolTipLabel:setBorderColor(OTMMO_TOOLTIP.border)
        SpecialToolTipLabel:setBorderWidth(1)
        SpecialToolTipLabel:setWidth(455)
        SpecialToolTipLabel:setPaddingTop(2)
        SpecialToolTipLabel:hide()
        SpecialToolTipLabel:setPhantom(true)
    end)

    addEvent(function()
        fichaLabel = g_ui.createWidget('UIWidget', rootWidget)
        fichaLabel:setId('fichaTooltip')
        fichaLabel:setBackgroundColor(OTMMO_TOOLTIP.background)
        fichaLabel:setBorderColor(OTMMO_TOOLTIP.border)
        fichaLabel:setBorderWidth(1)
        fichaLabel:setFocusable(false)
        fichaLabel:hide()
        fichaLabel:setPhantom(true)
    end)
end

function g_tooltip.terminate()
    disconnect(UIWidget, {
        onStyleApply = onWidgetStyleApply,
        onHoverChange = onWidgetHoverChange,
        onDestroy = onWidgetDestroy
    })

    currentHoveredWidget = nil
    toolTipLabel:destroy()
    toolTipLabel = nil
    if fichaLabel then
        fichaLabel:destroy()
        fichaLabel = nil
    end
    for _, l in pairs(sondas) do
        l:destroy()
    end
    sondas = {}

    g_tooltip = nil
end

function g_tooltip.display(text)
    if not text then
        return
    end
    
    -- Convert to string if not already
    if type(text) ~= "string" then
        text = tostring(text)
    end
    
    if text:len() == 0 then
        return
    end
    
    if not toolTipLabel then
        return
    end

    toolTipLabel:setText(text)
    toolTipLabel:resizeToText()
    toolTipLabel:resize(toolTipLabel:getWidth() + 8, toolTipLabel:getHeight() + 4)
    toolTipLabel:show()
    toolTipLabel:raise()
    toolTipLabel:enable()
    g_effects.fadeIn(toolTipLabel, 100)
    moveToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.parseColoreDisplay(text)
    if text == nil or text:len() == 0 then
        return
    end
    if not toolTipLabel then
        return
    end

    toolTipLabel:parseColoredText(text)
    toolTipLabel:resizeToText()
    toolTipLabel:resize(toolTipLabel:getWidth() + 8, toolTipLabel:getHeight() + 4)
    toolTipLabel:show()
    toolTipLabel:raise()
    toolTipLabel:enable()
    g_effects.fadeIn(toolTipLabel, 100)
    moveToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.displaySpecial(special)
    if not SpecialToolTipLabel then
        return
    end

    local width = 4
    local height = 4
    SpecialToolTipLabel:destroyChildren()
    for index, data in ipairs(special) do
        local headerW = 0
        local headerH = 0
        if string.len(data.header) > 0 then
            local header = g_ui.createWidget('UILabel', SpecialToolTipLabel)
            if index == 1 then
                header:addAnchor(AnchorTop, 'parent', AnchorTop)
            else
                header:addAnchor(AnchorTop, 'prev', AnchorBottom)
            end
            header:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            header:setText(data.header)
            header:setTextAlign(AlignLeft)
            header:setColor(OTMMO_TOOLTIP.text)
            header:setFont('verdana-11px-monochrome-underline')
            aplicarFuente(header, OTMMO_TOOLTIP.fontStrong)
            header:setTextOffset(topoint('8 4'))
            header:resizeToText()
            header:resize(header:getWidth(), header:getHeight())
            headerW = header:getWidth()
            headerH = header:getHeight()
        end

        local info = g_ui.createWidget('UILabel', SpecialToolTipLabel)
        if string.len(data.header) > 0 then
            info:addAnchor(AnchorTop, 'prev', AnchorBottom)
        else
            info:addAnchor(AnchorTop, 'parent', AnchorTop)
        end
        info:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        info:setText(data.info:wrap(445))
        info:setTextAlign(AlignLeft)
        info:setColor(OTMMO_TOOLTIP.text2)
        aplicarFuente(info, OTMMO_TOOLTIP.font)
        info:setTextOffset(topoint('8 2'))
        info:resizeToText()
        info:resize(info:getWidth(), info:getHeight())
        width = width + math.max(headerW, info:getWidth())
        height = height + headerH + info:getHeight()
    end

    SpecialToolTipLabel:resize(width, height)
    SpecialToolTipLabel:show()
    SpecialToolTipLabel:raise()
    SpecialToolTipLabel:enable()
    g_effects.fadeIn(SpecialToolTipLabel, 100)
    moveSpecialToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveSpecialToolTip
    })
end

function g_tooltip.hide()
    g_effects.fadeOut(toolTipLabel, 100)

    disconnect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.hideSpecial()
    g_effects.fadeOut(SpecialToolTipLabel, 100)
    disconnect(rootWidget, {
        onMouseMove = moveSpecialToolTip
    })
end

-- @docclass UIWidget @{

-- UIWidget extensions
function UIWidget:setTooltip(text)
    local tooltipWidget = self:getChildById('toolTipWidget')
    if tooltipWidget then
        tooltipWidget.tooltip = text
    else
        self.tooltip = text
    end
end

function UIWidget:parseColoreDisplayToolTip(text)
    local tooltipWidget = self:getChildById('toolTipWidget')
    if tooltipWidget then
        tooltipWidget.parseColoreDisplay = text
    else
        self.parseColoreDisplay = text
    end
end

function UIWidget:setSpecialToolTip(special)
    if type(special) == "string" then
        special = {{header = '', info = special}}
    end
    self.specialtooltip = special
end

function UIWidget:removeTooltip()
    self.tooltip = nil
    self.specialtooltip = nil
    self.parseColoreDisplay = nil
    self.ficha = nil
end

-- Ficha (ver g_tooltip.displayFicha). Con el ratón encima se repinta al momento (estados con cuenta atrás).
function UIWidget:setFicha(f)
    self.ficha = f
    if currentHoveredWidget == self then
        if not f or not g_tooltip.displayFicha(f, true) then
            g_tooltip.hideFicha()
        end
    end
end

function UIWidget:getTooltip()
    return self.tooltip
end

function UIWidget:getSpecialTooltip()
    return self.specialtooltip
end

-- @}

g_tooltip.init()
connect(g_app, {
    onTerminate = g_tooltip.terminate
})
