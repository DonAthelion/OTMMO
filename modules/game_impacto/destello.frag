// OT-MMO (game_impacto): la criatura golpeada se aclara un instante; la forma (alfa) no cambia.
// u_Time no se usa, pero el motor solo aplica sombreadores de atuendo que la declaran.
uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);
    gl_FragColor = vec4(mix(col.rgb, vec3(1.0, 0.95, 0.88), 0.62), col.a);
}
