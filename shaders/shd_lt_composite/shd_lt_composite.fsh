// Final composite over the scene.
//   scene * light              : lit surfaces (shadows already in the light buffer)
//   * ambient occlusion        : lit floor darkens where it meets a wall
//   + emissive                 : glows that show in the dark
//   + bloom                    : blurred bright parts
precision highp float;

varying vec2 v_vTexcoord;
varying vec4 v_vColour;

uniform sampler2D u_light;
uniform sampler2D u_emit;
uniform sampler2D u_wall;     // 1 on walls, 0 on floor (light resolution)
uniform sampler2D u_ao;       // wall mask, blurred: high close to walls
uniform sampler2D u_bloom;
uniform float u_ao_str;
uniform float u_bloom_str;
uniform float u_light_max;

void main() {
    vec2 uv = v_vTexcoord;

    vec3 scene = texture2D(gm_BaseTexture, uv).rgb;
    vec3 light = texture2D(u_light, uv).rgb * u_light_max;
    vec3 emit  = texture2D(u_emit, uv).rgb;

    // Ambient occlusion: darken the light on floor pixels near walls, not on walls
    float wall = texture2D(u_wall, uv).r;
    float ao = texture2D(u_ao, uv).r;
    light *= 1.0 - u_ao_str * ao * (1.0 - wall);

    vec3 col = scene * light + emit;

    // Bloom
    col += texture2D(u_bloom, uv).rgb * u_bloom_str;

    gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
