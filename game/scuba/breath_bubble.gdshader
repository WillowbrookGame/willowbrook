shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;

void fragment() {
	float facing = max(0.0, dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, 2.25);
	float highlight = smoothstep(0.82, 0.97, dot(normalize(NORMAL), normalize(vec3(-0.42, 0.63, 0.62))));
	ALBEDO = mix(vec3(0.35, 0.68, 0.74), vec3(0.89, 1.0, 1.0), max(rim, highlight));
	ALPHA = min(0.80, 0.12 + 0.48 * rim + 0.53 * highlight);
}
