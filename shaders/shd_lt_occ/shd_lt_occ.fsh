// Shadowed area is black. Everything else stays white in the occlusion map.
precision highp float;

void main() {
    gl_FragColor = vec4(0.0, 0.0, 0.0, 1.0);
}
