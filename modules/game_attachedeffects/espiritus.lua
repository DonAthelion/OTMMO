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

    Ids 100-103: los 1-11 de effects.lua son los ejemplos del módulo y Canary usa 2, 7, 8 y 11 para alas y auras
    (data/XML/attachedeffects.xml). Si cambian aquí, cambian también en el servidor.
]]

local OPACIDAD = 0.65

-- tono (H de HLS, 0-1) y saturación relativa de cada rama; la chispa es gris (saturación casi nula)
local SHADERS = {
    { nombre = 'Espiritu - Morado', tono = 0.78, sat = 1.0 },
    { nombre = 'Espiritu - Azul', tono = 0.58, sat = 1.0 },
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
local function espiritu(id, nombre, looktype, shader, crece, desp)
    AttachedEffectManager.register(id, nombre, looktype, ThingCategoryCreature, {
        opacity = OPACIDAD,
        shader = shader,
        pulse = { crece, 2, 60000 },
        bounce = { 0, 3, 3000 },
        dirOffset = detras(desp),
        -- el shader se crea en el despachador del motor: se vuelve a fijar al pegarlo por si no existía al registrar
        onAttach = function(effect)
            effect:setShader(shader)
        end
    })
end

local DETRAS = {
    [West] = { 22, -16 },
    [East] = { -15, -14 },
    [South] = { -2, -16 },
    [North] = { 22, -16 },
}

espiritu(100, 'Espiritu - Ira', 35, 'Espiritu - Morado', 0, DETRAS)
espiritu(101, 'Espiritu - Alcance', 104, 'Espiritu - Azul', 0, DETRAS)
espiritu(102, 'Espiritu - Amparo', 51, 'Espiritu - Verde', 0, DETRAS)
-- el fantasma pequeño es un sprite de 1x1 casilla: el motor lo dibuja más abajo y a la derecha que los de 2x2
espiritu(103, 'Espiritu - Chispa', 48, 'Espiritu - Gris', 0, {
    [West] = { 14, -26 },
    [East] = { -14, -24 },
    [South] = { -6, -28 },
    [North] = { 14, -26 },
})
