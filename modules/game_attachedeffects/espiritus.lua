--[[
    Espíritus del Monje del Eco (prueba técnica, 7-nov-2026; diseño en el vault, OT-MMO/clases/monje.md).
    El servidor los pega con creature:attachEffectById(id) (server/scripts/talkactions/espiritu.lua, «/espiritu …»).

    Cada espíritu es una criatura de Tibia dibujada:
      - teñida como fantasma: un shader propio pasa la luminancia del sprite a una rampa del color de la rama, así se
        conserva el sombreado de Tibia (misma fórmula que la lámina aprobada, tinte.py);
      - semitransparente (la opacidad entra en el mismo shader con u_Opacity);
      - a su tamaño de Tibia (escala ~1), con una respiración muy lenta (pulse) y un flote suave (bounce);
      - detrás del personaje según hacia dónde mira (dirOffset) y debajo de él (onTop = false);
      - caminando con él: el motor le pasa la fase de paso del dueño (AttachedEffect::m_ownerWalkPhase).

    7-nov (clase construida): etapas Despertar 104-106, Forma 107-109, Plenitud 100-102 y Ascenso 110-112, y sus sueltos
    (+20: tapan a la criatura «Reflejo» cuando el espíritu se separa). Los pega server/scripts/clases/monje.lua.

    Ids 100-103: los 1-11 de effects.lua son los ejemplos del módulo y Canary usa 2, 7, 8 y 11 para alas y auras
    (data/XML/attachedeffects.xml). Si cambian aquí, cambian también en el servidor.
]]

local OPACIDAD = 0.65

-- tono (H de HLS, 0-1) y saturación relativa de cada rama; la chispa es gris (saturación casi nula)
local SHADERS = {
    { nombre = 'Espiritu - Morado', tono = 0.78, sat = 1.0 },
    { nombre = 'Espiritu - Ambar', tono = 0.10, sat = 0.8 }, -- Baluarte (14-nov; antes Azul, la rama Alcance)
    { nombre = 'Espiritu - Verde', tono = 0.38, sat = 1.0 },
    { nombre = 'Espiritu - Gris', tono = 0.60, sat = 0.12 },
}

-- GLSL 1.00 (vale para GL de escritorio y para WebGL; en GLES el motor antepone la precisión)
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
    l = 0.12 + 0.83 * pow(max(l, 0.0), 0.85);
    float s = (0.55 - 0.35 * l) * SAT;
    float h = fract(TONO + 0.04 * (l - 0.5));
    float q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
    float p = 2.0 * l - q;
    vec3 rgb = vec3(canal(p, q, h + 1.0 / 3.0), canal(p, q, h), canal(p, q, h - 1.0 / 3.0));
    gl_FragColor = vec4(rgb, c.a * u_Opacity);
}
]]

for _, s in ipairs(SHADERS) do
    local codigo = string.format('#define TONO %.3f\n#define SAT %.3f\n', s.tono, s.sat) .. FRAG
    g_shaders.createFragmentShaderFromCode(s.nombre, codigo, false)
end

-- Desplazamiento del sprite del espíritu respecto al del personaje, en px a escala 1 (x a la derecha, y hacia abajo),
-- ajustado en el cliente real. dirOffset va al revés (el motor resta el offset al punto de dibujo).
local function detras(desp)
    local r = {}
    for dir, d in pairs(desp) do
        r[dir] = { -d[1], -d[2], false }
    end
    return r
end

-- escala = 1 + crece/100 (pulse: el motor suma minimo/100 a la escala, más una respiración de «alto»/100, aquí 2 %)
-- o.suelto: el espíritu separado (criatura «Reflejo» del servidor): sin desplazamiento y tapando a esa criatura.
-- o.luz: { color, intensity } (el Ascenso brilla); o.alto y o.ritmo: la respiración (% de escala y ms).
-- Baluarte (14-nov): el espíritu va DELANTE del monje y a un lado; mirando al norte queda detrás en pantalla (debajo).
local function delante(desp)
    local r = {}
    for dir, d in pairs(desp) do
        r[dir] = { -d[1], -d[2], dir ~= North }
    end
    return r
end

local function espiritu(id, nombre, looktype, shader, crece, desp, o)
    o = o or {}
    local config = {
        opacity = OPACIDAD,
        shader = shader,
        pulse = { crece, o.alto or 2, o.ritmo or 60000 },
        bounce = { 0, 3, 3000 },
        light = o.luz,
        -- el shader se crea en el despachador del motor: se vuelve a fijar al pegarlo por si no existía al registrar
        onAttach = function(effect)
            effect:setShader(shader)
        end
    }
    if o.suelto then
        config.hideOwner = true
    else
        config.dirOffset = o.delante and delante(desp) or detras(desp)
    end
    AttachedEffectManager.register(id, nombre, looktype, ThingCategoryCreature, config)
end

local DETRAS = {
    [West] = { 22, -16 },
    [East] = { -15, -14 },
    [South] = { -2, -16 },
    [North] = { 22, -16 },
}
local DELANTE = {
    [West] = { -20, 16 },
    [East] = { 26, 16 },
    [South] = { 40, 34 },
    [North] = { -12, -22 },
}
local DELANTE_1X1 = {
    [West] = { -24, 10 },
    [East] = { 14, 10 },
    [South] = { 20, 20 },
    [North] = { -10, -20 },
}
-- el fantasma pequeño (y los de 1x1 casilla) los dibuja el motor más abajo y a la derecha que los de 2x2
local DETRAS_1X1 = {
    [West] = { 14, -26 },
    [East] = { -14, -24 },
    [South] = { -6, -28 },
    [North] = { 14, -26 },
}

-- Etapas (servidor: Monje.EF en server/scripts/clases/monje.lua). 100-102 Plenitud (los adultos aprobados: demonio,
-- marid y djinn), 103 Chispa, 104-106 Despertar, 107-109 Forma, 110-112 Ascenso (el adulto un 15 % más grande, con
-- luz). Los sueltos son el mismo id + 20.
local SHADER = { 'Espiritu - Morado', 'Espiritu - Ambar', 'Espiritu - Verde' }
local RAMA = { 'Ira', 'Baluarte', 'Amparo' }
local LUZ = { 199, 206, 30 } -- color de la luz del Ascenso por rama (paleta de 8 bits de Tibia)
local ETAPAS = {
    -- id base, nombre, looktype por rama, crecimiento, desplazamiento, opciones
    { 104, 'Despertar', { 235, 78, 241 }, 0, DETRAS_1X1 },
    { 107, 'Forma', { 1068, 1068, 1068 }, 20, DETRAS }, -- el asura es menudo: un 20 % más grande que su sprite
    { 100, 'Plenitud', { 35, 67, 51 }, 0, DETRAS }, -- Baluarte: gólem de piedra (decisión 14-nov)
    { 110, 'Ascenso', { 35, 67, 51 }, 15, DETRAS, { alto = 4, ritmo = 4000 } },
}
for _, e in ipairs(ETAPAS) do
    for r = 1, 3 do
        local o = {}
        for k, v in pairs(e[6] or {}) do o[k] = v end
        if e[2] == 'Ascenso' then o.luz = { color = LUZ[r], intensity = 3 } end
        local id = e[1] + r - 1
        local desp = e[5]
        if r == 2 then -- Baluarte: delante
            o.delante = true
            desp = e[5] == DETRAS_1X1 and DELANTE_1X1 or DELANTE
        end
        espiritu(id, 'Espiritu - ' .. RAMA[r] .. ' ' .. e[2], e[3][r], SHADER[r], e[4], desp, o)
        o.suelto = true
        espiritu(id + 20, 'Espiritu suelto - ' .. RAMA[r] .. ' ' .. e[2], e[3][r], SHADER[r], e[4], desp, o)
    end
end
espiritu(103, 'Espiritu - Chispa', 48, 'Espiritu - Gris', 0, DETRAS_1X1)
espiritu(123, 'Espiritu suelto - Chispa', 48, 'Espiritu - Gris', 0, DETRAS_1X1, { suelto = true })

-- Para el HUD de Concentración (modules/game_monje): looktype y shader de cada forma.
EspiritusMonje = { shader = { ira = SHADER[1], baluarte = SHADER[2], amparo_eco = SHADER[3], chispa = 'Espiritu - Gris' } }
EspiritusMonje.look = { chispa = { [0] = 48 } }
for i, k in ipairs({ 'ira', 'baluarte', 'amparo_eco' }) do
    EspiritusMonje.look[k] = {}
    for et, e in ipairs({ ETAPAS[1], ETAPAS[2], ETAPAS[3], ETAPAS[4] }) do
        EspiritusMonje.look[k][et] = e[3][i]
    end
end
