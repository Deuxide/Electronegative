// One light (or glow) added into a light buffer.
// Falloff is 1 / (1 + (r/soft)^2), faded to zero at the radius. Optional cone
// (fov < 359) points along dir. Optional shadow: multiply by the light's occlusion map.
precision highp float;

varying vec2 pos;

uniform vec2 u_lpos;        // light position, world px
uniform float u_soft;       // distance where the light has dropped to half
uniform float u_radius;     // cut-off, world px
uniform vec3 u_color;       // colour x intensity
uniform float u_dir;        // cone direction, degrees, GameMaker convention
uniform float u_fov;        // cone width, degrees (360 = no cone)
uniform float u_occ_on;     // 1 = multiply by the occlusion map
uniform vec2 u_cam;         // view top-left, world px
uniform vec2 u_camsize;     // view size, world px
uniform sampler2D u_occ;    // occlusion map of this light

#define PI 3.1415926538

void main() {
    vec2 d = pos - u_lpos;
    float r = length(d);

    float f = 1.0 / (1.0 + (r * r) / (u_soft * u_soft));
    f *= 1.0 - smoothstep(u_radius * 0.6, u_radius, r);

    if (u_fov < 359.0) {
        // Angle in GameMaker's convention: 0 = right, 90 = up
        float a = atan(-d.y, d.x);
        // Angular distance from the cone direction, 0..PI
        float diff = abs(mod(a - radians(u_dir) + 3.0 * PI, 2.0 * PI) - PI);
        f *= clamp((1.0 - diff / (radians(u_fov) * 0.5)) * 5.0, 0.0, 1.0);
    }

    if (u_occ_on > 0.5) {
        f *= texture2D(u_occ, (pos - u_cam) / u_camsize).r;
    }

    gl_FragColor = vec4(u_color * f, 1.0);
}
