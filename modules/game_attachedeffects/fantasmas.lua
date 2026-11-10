--[[
    Fantasmas de Sotavento, la ciudad caida (10-nov-2026; vault OT-MMO/diseno/ciudad-fantasma.md).
    El mismo dibujo que el eco del Monje (espiritus.lua): cada habitante es su lookType de Tibia pintado con el shader
    'Espiritu - Azul' (la luminancia del sprite a una rampa azul) y semitransparente, con una luz azul tenue y una
    respiracion muy lenta. Como el espiritu suelto del Monje, tapa a su dueno (hideOwner): el NPC no se dibuja y en su
    casilla queda el fantasma, que camina con el (fase de paso del dueno).
    El servidor los pega con npc:attachEffectById(id) (server/scripts/sotavento/fantasma.lua y bruma.lua). Ids 140-146 (habitantes) y 147-152 (criaturas de la Bruma): si cambian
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

-- Criaturas de la Bruma (server/scripts/sotavento/monstruos.lua, SotaventoBruma.EFECTO): el mismo dibujo, sobre el
-- monstruo (la barra de vida y el nombre siguen saliendo: hideOwner solo esconde el sprite). Sin sus nombres: el
-- cliente es público y la isla es secreta.
fantasma(147, 'Bruma 1', 195)
fantasma(148, 'Bruma 2', 347)
fantasma(149, 'Bruma 3', 235)
fantasma(150, 'Bruma 4', 241)
fantasma(151, 'Bruma 5', 716) -- 716 y no 730: el lobo fantasma de Tibia es casi blanco y el tinte lo dejaba blanco
fantasma(152, 'Bruma 6', 78)
