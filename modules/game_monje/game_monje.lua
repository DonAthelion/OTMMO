-- OT-MMO: el Monje del Eco (vocación 9, clientid 5). Barra de Concentración y estado del espíritu. Solo dibuja: el
-- servidor (server/scripts/clases/monje.lua) lleva la Concentración, el espíritu y las etapas. Opcode 177:
--   servidor «C|valor|max|estado|rama|etapa|dispersoMs»  estado M fuera · G guardado · D disperso · S sostiene
--   cliente  «P» pide el estado
-- La forma del espíritu sale de game_attachedeffects/espiritus.lua (EspiritusMonje: looktype y shader por rama/etapa).
-- El libro de hechizos (game_libro) pregunta a bloqueo() por las habilidades de rama que piden una etapa.
local OPCODE = 177
local VOC = 5 -- clientid de vocations.xml
local C = OtmmoTheme.color
-- Color de la barra por rama: los tonos del espíritu (shader de espiritus.lua), apagados para la pizarra
local COLOR = { ira = '#8F6BC4', baluarte = '#C9A25F', amparo_eco = '#5FA86F', chispa = '#9AA7AE' }
local RAMA = { ira = 'Ira', baluarte = 'Baluarte', amparo_eco = 'Amparo del Eco' }
local ETAPA = { [0] = 'Chispa', 'Despertar', 'Forma', 'Plenitud', 'Ascenso' }
local NIVEL_ETAPA = { 10, 30, 60, 90 }

monjeController = Controller:new()

local hud = nil
local st = { c = 100, max = 100, estado = 'G', rama = 'chispa', etapa = 0, disperso = 0, desde = 0 }
local ciclo = nil
local lookPuesto = nil

local function enviar(texto)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, texto)
    end
end

local function esMonje()
    local p = g_game.getLocalPlayer()
    return p and p:getVocation() == VOC
end

local function segundos(ms)
    return (string.format('%.1f', math.max(0, ms) / 1000):gsub('%.', ','))
end

local function espiritus()
    local m = modules.game_attachedeffects
    return m and m.EspiritusMonje
end

local function pintarForma()
    local e = espiritus()
    local look = e and e.look[st.rama] and e.look[st.rama][st.etapa] or 48
    if lookPuesto ~= look .. st.rama then
        lookPuesto = look .. st.rama
        hud.forma:setOutfit({ type = look })
        local cr = hud.forma:getCreature()
        if cr and e then
            cr:setShader(e.shader[st.rama] or e.shader.chispa)
        end
    end
    hud.forma:setOpacity((st.estado == 'M' or st.estado == 'S') and 1 or 0.45)
end

local function pintar()
    if not hud then return end
    if not esMonje() then
        hud:hide()
        return
    end
    hud:show()
    local b = hud.barra
    local frac = st.max > 0 and math.max(0, math.min(1, st.c / st.max)) or 0
    b.fill:setWidth(math.max(0, math.floor((b:getWidth() - 2) * frac)))
    b.fill:setBackgroundColor(COLOR[st.rama] or COLOR.chispa)
    b.text:setText(string.format('%d / %d', st.c, st.max))
    hud.umbral:setMarginLeft(1 + math.floor((b:getWidth() - 2) * 25 / st.max))
    local texto, color = 'Guardado', C.text2
    if st.estado == 'M' then
        texto, color = 'Fuera', C.text
    elseif st.estado == 'S' then
        texto, color = 'Sostiene', C.text
    elseif st.estado == 'D' then
        texto, color = 'Disperso ' .. segundos(st.disperso - (g_clock.millis() - st.desde)) .. ' s', C.warn
    end
    hud.estado:setText(texto)
    hud.estado:setColor(color)
    local nombre = st.rama == 'chispa' and 'Chispa' or (RAMA[st.rama] .. ' · ' .. ETAPA[st.etapa])
    -- (el marco es phantom: la ficha va en la barra, que sí recibe el ratón). Solo se rehace si cambia lo que dice.
    local disperso = st.estado == 'D' and math.ceil(math.max(0, st.disperso - (g_clock.millis() - st.desde)) / 1000) or 0
    local clave = st.c .. '/' .. st.max .. nombre .. texto:sub(1, 4) .. disperso
    hud:setTooltip(nil)
    if hud.barra.fichaClave ~= clave then
        hud.barra.fichaClave = clave
        hud.barra:setFicha({
            titulo = 'Concentración', etiqueta = string.format('%d / %d', st.c, st.max),
            sub = 'Espíritu: ' .. nombre .. '  \183  ' .. texto:lower():gsub(' [%d,]+ s$', ''),
            texto = 'El recurso del Monje (no es maná). Con el espíritu fuera baja cada segundo; guardado se recupera '
                .. '(más rápido fuera de combate) y tus golpes de puño la cargan. Hacen falta 25 para manifestarlo.',
            extra = disperso > 0 and ('Disperso: llegó a 0 y se guardó solo. Podrás sacarlo en ' .. disperso .. ' s.') or nil,
            meta = 'Las habilidades de rama solo salen con el espíritu fuera.',
        })
    end

    pintarForma()
end

local function tic()
    if st.estado == 'D' then
        if g_clock.millis() - st.desde > st.disperso + 1500 then st.estado = 'G' end
        pintar()
    end
end

local function onOpcode(protocol, opcode, buffer)
    local m = {}
    for x in (buffer .. '|'):gmatch('(.-)|') do m[#m + 1] = x end
    if m[1] == 'C' then
        st.c, st.max = tonumber(m[2]) or 0, tonumber(m[3]) or 100
        st.estado, st.rama, st.etapa = m[4] or 'G', m[5] or 'chispa', tonumber(m[6]) or 0
        st.disperso, st.desde = tonumber(m[7]) or 0, g_clock.millis()
        pintar()
    end
end

-- Para el libro (game_libro): motivo por el que una habilidad de rama del Monje aún no se puede usar, o nil.
function bloqueo(s)
    local espec = nil
    if modules.game_talentos and modules.game_talentos.getRamas then
        local _, e = modules.game_talentos.getRamas()
        espec = e
    end
    if espec ~= s.monje then
        return 'Habilidad de la rama ' .. (RAMA[s.monje] or s.monje)
    end
    local et = st.rama == s.monje and st.etapa or 0
    if et < (s.etapa or 1) then
        return 'Etapa ' .. ETAPA[s.etapa or 1] .. ' del espíritu: misión de la Maestra Ione (nivel ' .. NIVEL_ETAPA[s.etapa or 1] .. ')'
    end
end

-- Para las capturas sin servidor: modules.game_monje.probar('C|72|100|M|ira|2|0')
function probar(texto)
    onOpcode(nil, OPCODE, texto)
end

function monjeController:onInit()
    g_ui.importStyle('monje')
    hud = g_ui.createWidget('MonjeHud', modules.game_interface.getRootPanel())
    hud:addAnchor(AnchorBottom, 'vitals', AnchorTop)
    hud:addAnchor(AnchorLeft, 'vitals', AnchorLeft)
    hud:addAnchor(AnchorRight, 'vitals', AnchorRight)
    hud:setMarginBottom(4)
    hud:hide()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then
        self:onGameStart()
    end
end

function monjeController:onGameStart()
    if ciclo then removeEvent(ciclo) end
    ciclo = cycleEvent(tic, 100)
    lookPuesto = nil
    if esMonje() then
        enviar('P')
        pintar()
    end
end

function monjeController:onGameEnd()
    if ciclo then
        removeEvent(ciclo)
        ciclo = nil
    end
    st = { c = 100, max = 100, estado = 'G', rama = 'chispa', etapa = 0, disperso = 0, desde = 0 }
    if hud then hud:hide() end
end

function monjeController:onTerminate()
    self:onGameEnd()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if hud then hud:destroy() end
    hud = nil
end
