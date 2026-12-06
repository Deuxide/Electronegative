// Final composite over the scene.
//   scene * light              : lit surfaces (shadows already in the light buffer)
//   + emissive                 : glows that show in the dark
//   + wall edge rim            : wall pixels that touch open floor, lit by nearby light
//   + bloom                    : blurred bright parts
precision highp float;

varying vec2 v_vTexcoord;
varying vec4 v_vColour;

uniform sampler2D u_light;
uniform sampler2D u_emit;
uniform sampler2D u_wall;     // 1 on walls, 0 on floor (window resolution)
uniform sampler2D u_bloom;
uniform vec2 u_texel;         // 1 / window size
uniform float u_rim_px;       // rim width, window px
uniform vec3 u_rim_col;
uniform float u_rim_str;
uniform float u_bloom_str;
uniform float u_light_max;

float lum(vec3 c) {
    return max(c.r, max(c.g, c.b));
}

void main() {
    vec2 uv = v_vTexcoord;

    vec3 scene = texture2D(gm_BaseTexture, uv).rgb;
    vec3 light = texture2D(u_light, uv).rgb * u_light_max;
    vec3 emit  = texture2D(u_emit, uv).rgb;
    vec3 col = scene * light + emit;

    // Edge lighting: a wall pixel that has a floor pixel next to it
    vec2 ox = vec2(u_texel.x * u_rim_px, 0.0);
    vec2 oy = vec2(0.0, u_texel.y * u_rim_px);
    float w = texture2D(u_wall, uv).r;
    float wn = min(
        min(texture2D(u_wall, uv + ox).r, texture2D(u_wall, uv - ox).r),
        min(texture2D(u_wall, uv + oy).r, texture2D(u_wall, uv - oy).r)
    );
    float rim = w * (1.0 - wn);

    // Light reaching the wall edge: the brightest light a few px out, since the
    // wall pixel itself is in shadow from its own edges
    vec2 s1 = u_texel * 4.0;
    vec2 s2 = u_texel * 8.0;
    float rl = 0.0;
    rl = max(rl, lum(texture2D(u_light, uv + vec2( s1.x, 0.0)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(-s1.x, 0.0)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(0.0,  s1.y)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(0.0, -s1.y)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2( s2.x, 0.0)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(-s2.x, 0.0)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(0.0,  s2.y)).rgb));
    rl = max(rl, lum(texture2D(u_light, uv + vec2(0.0, -s2.y)).rgb));

    col += u_rim_col * rim * rl * u_rim_str;

    // Bloom
    col += texture2D(u_bloom, uv).rgb * u_bloom_str;

    gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
