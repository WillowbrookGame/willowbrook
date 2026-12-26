shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float phase;
void vertex() {
	float d = -VERTEX.x;
	float t = phase * 4.0 - d * 3.7;
	VERTEX.y += d * (.08 + .102 * sin(t) + .044 * sin(t * 2.0 + phase));
	VERTEX.z += d * (.09 * cos(t + phase) - .1);
	if (OUTPUT_IS_SRGB) COLOR.rgb = max(1.055*pow(COLOR.rgb,vec3(.416667))-.055,vec3(0.0));
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
