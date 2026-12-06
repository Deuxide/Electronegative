// Separable 9-tap gaussian. u_dir is one buffer texel times the step, along one axis.
precision highp float;

varying vec2 v_vTexcoord;
varying vec4 v_vColour;

uniform vec2 u_dir;

void main() {
    vec2 uv = v_vTexcoord;
    vec3 c = texture2D(gm_BaseTexture, uv).rgb * 0.2270270;
    c += texture2D(gm_BaseTexture, uv + u_dir * 1.0).rgb * 0.1945946;
    c += texture2D(gm_BaseTexture, uv - u_dir * 1.0).rgb * 0.1945946;
    c += texture2D(gm_BaseTexture, uv + u_dir * 2.0).rgb * 0.1216216;
    c += texture2D(gm_BaseTexture, uv - u_dir * 2.0).rgb * 0.1216216;
    c += texture2D(gm_BaseTexture, uv + u_dir * 3.0).rgb * 0.0540541;
    c += texture2D(gm_BaseTexture, uv - u_dir * 3.0).rgb * 0.0540541;
    c += texture2D(gm_BaseTexture, uv + u_dir * 4.0).rgb * 0.0162162;
    c += texture2D(gm_BaseTexture, uv - u_dir * 4.0).rgb * 0.0162162;
    gl_FragColor = vec4(c, 1.0);
}
