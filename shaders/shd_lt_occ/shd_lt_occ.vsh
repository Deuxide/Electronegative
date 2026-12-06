// Shadow volumes for one light's occlusion map.
// Each edge is a quad: z = 0 is the edge, z = 1 is the same point pushed radially
// away from the light, so the quad runs from the wall out to the reach distance.
// Edges facing the light cast no shadow (their quads would cover the wall itself),
// so they are moved outside the view and drawn as nothing.
precision highp float;

attribute vec3 in_Position;     // (x, y, 0 = edge end, 1 = pushed-out end)
attribute vec4 in_Colour;       // edge's outward normal: r = nx, g = ny (0 = -1, 0.5 = 0, 1 = +1)

uniform vec2 u_lpos;            // light position, world px
uniform float u_reach;          // how far the pushed-out ends go, world px

void main() {
    vec2 p = in_Position.xy;
    vec2 n = in_Colour.rg * 2.0 - 1.0;

    // Light on the outward side of the edge: the edge faces the light
    if (dot(n, u_lpos - p) > 0.0) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
        return;
    }

    if (in_Position.z > 0.5) {
        vec2 d = p - u_lpos;
        float l = length(d);
        if (l > 0.0001) {
            p += d / l * u_reach;
        }
    }

    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(p, 0.0, 1.0);
}
