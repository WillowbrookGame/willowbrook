shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 pane : source_color;
void fragment() {
	float edge = 1.0 - abs(dot(NORMAL,VIEW));
	float flash = pow(0.5 + 0.5*cos(13.0*edge + 7.0*VERTEX.x), 4.0);
	ALBEDO = mix(pane, vec3(0.88, 1.0, 0.96), 0.62*flash);
	ALPHA = 0.58 + 0.31*flash;
}
