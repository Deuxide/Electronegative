// Shadow volumes for one light's occlusion map.
// A vertex with z = 0 is an edge end. z = 1 is the same point pushed radially
// away from the light, so each edge becomes a quad from the wall out to the
// reach distance. Drawn black, these quads are the shadow.
precision highp float;

attribute vec3 in_Position;     // (x, y, 0 = edge end, 1 = pushed-out end)

uniform vec2 u_lpos;            // light position, world px
uniform float u_reach;          // how far the pushed-out ends go, world px

void main() {
    vec2 p = in_Position.xy;

    if (in_Position.z > 0.5) {
        vec2 d = p - u_lpos;
        float l = length(d);
        if (l > 0.0001) {
            p += d / l * u_reach;
        }
    }

    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(p, 0.0, 1.0);
}
