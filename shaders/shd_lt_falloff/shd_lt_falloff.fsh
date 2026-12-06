// One light (or glow) added into a light buffer.
// Falloff is 1 / (1 + (r/soft)^2), faded to zero at the radius. Optional cone
// (fov < 359) points along dir. Optional shadow: the occlusion map is sampled over a
// small disk whose size grows with the distance from the wall, so shadows are sharp
// at the wall and soften farther away.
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
uniform sampler2D u_occ;    // occlusion map: red = visible, green = distance from the wall
uniform float u_reach;      // world px that green = 1 stands for
uniform float u_pen;        // penumbra as a fraction of the distance from the wall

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
        vec2 ouv = (pos - u_cam) / u_camsize;
        vec4 o = texture2D(u_occ, ouv);
        float centre = o.r;
        float rad = o.g * u_reach * u_pen;      // penumbra radius, world px
        float vis = centre;
        if (rad > 0.5) {
            float sum = centre;
            for (int i = 0; i < 8; i++) {
                float a = float(i) * 0.7853982;
                sum += texture2D(u_occ, ouv + vec2(cos(a), sin(a)) * rad / u_camsize).r;
            }
            vis = sum / 9.0;
        }
        f *= vis;
    }

    gl_FragColor = vec4(u_color * f, 1.0);
}
