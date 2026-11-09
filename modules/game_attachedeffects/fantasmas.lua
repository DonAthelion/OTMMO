--[[
    Fantasmas de Sotavento, la ciudad caida (10-nov-2026; vault OT-MMO/diseno/ciudad-fantasma.md).
    El mismo dibujo que el eco del Monje (espiritus.lua): cada habitante es su lookType de Tibia pintado con el shader
    'Espiritu - Azul' (la luminancia del sprite a una rampa azul) y semitransparente, con una luz azul tenue y una
    respiracion muy lenta. Como el espiritu suelto del Monje, tapa a su dueno (hideOwner): el NPC no se dibuja y en su
    casilla queda el fantasma, que camina con el (fase de paso del dueno).
    El servidor los pega con npc:attachEffectById(id) (server/scripts/sotavento/fantasma.lua). Ids 140-146: si cambian
    aqui, cambian tambien alli. Se carga despues de espiritus.lua (orden alfabetico de scripts: [lib, effects, *]), que
    crea el shader; aun asi se vuelve a fijar al pegarlo, como hace el Monje.
]]

local OPACIDAD = 0.6
local SHADER = 'Espiritu - Azul'
local LUZ = { color = 89, intensity = 2 } -- el azul de la luz del Ascenso

local function fantasma(id, nombre, looktype)
    AttachedEffectManager.register(id, 'Fantasma - ' .. nombre, looktype, ThingCategoryCreature, {
        opacity = OPACIDAD,
        shader = SHADER,
        hideOwner = true,
        pulse = { 0, 2, 60000 },
        light = LUZ,
        onAttach = function(effect)
            effect:setShader(SHADER)
        end
    })
end

fantasma(140, 'Ausenda', 138)
fantasma(141, 'Bartolo', 128)
fantasma(142, 'Eufemia', 136)
fantasma(143, 'Tobias', 128)
fantasma(144, 'Ulpiano', 98)
fantasma(145, 'Dulce', 140)
fantasma(146, 'Crispin', 129)
