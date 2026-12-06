// Shared vertex shader for the lighting passes.
// pos is the world position, so the fragment shader can work in world units.
precision highp float;

attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;

varying vec2 v_vTexcoord;
varying vec4 v_vColour;
varying vec2 pos;

void main() {
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(in_Position.xy, 0.0, 1.0);
    pos = in_Position.xy;
    v_vTexcoord = in_TextureCoord;
    v_vColour = in_Colour;
}
