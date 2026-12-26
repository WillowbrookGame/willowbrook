shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX,1.0)).y;
}

void fragment() {
	float facing = max(0.0, dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, 1.55);
	float highlight = smoothstep(0.82, 0.97, dot(normalize(NORMAL), normalize(vec3(-0.42, 0.63, 0.62))));
	ALBEDO = mix(vec3(0.56, 0.81, 0.88), vec3(0.96, 1.0, 1.0), max(rim, highlight));
	ALPHA = min(0.88, 0.17 + 0.63 * rim + 0.62 * highlight) * (1.0-smoothstep(-.14,0.,height));
}
