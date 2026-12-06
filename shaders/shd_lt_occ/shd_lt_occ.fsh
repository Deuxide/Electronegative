// Shadow: red 0, green = distance from the wall (0 at the wall, 1 at reach).
// Everything else is cleared to red 1, green 0.
precision highp float;

varying float v_t;

void main() {
    gl_FragColor = vec4(0.0, v_t, 0.0, 1.0);
}
