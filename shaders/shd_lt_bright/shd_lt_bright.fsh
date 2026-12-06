// Bloom input: the lit image (scene * light + emissive), with the part above
// the threshold kept and rescaled to 0..1.
precision highp float;

varying vec2 v_vTexcoord;
varying vec4 v_vColour;

uniform sampler2D u_light;
uniform sampler2D u_emit;
uniform float u_threshold;

void main() {
    vec2 uv = v_vTexcoord;
    vec3 scene = texture2D(gm_BaseTexture, uv).rgb;
    vec3 lit = scene * texture2D(u_light, uv).rgb + texture2D(u_emit, uv).rgb;
    vec3 bright = max(lit - vec3(u_threshold), vec3(0.0)) / (1.0 - u_threshold);
    gl_FragColor = vec4(bright, 1.0);
}
