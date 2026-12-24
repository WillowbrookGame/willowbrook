shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;

void vertex() {
    // Only the bottom tip of each triangle moves. UV.x is zero on the cord.
    float wave = sin(TIME * 2.6 + VERTEX.x * 1.75);
    VERTEX.z += UV.x * (.14 + .12 * wave);
    VERTEX.y += UV.x * (.024 + .024 * wave);
}

void fragment() {
    ALBEDO = COLOR.rgb;
}
