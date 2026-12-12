shader_type spatial;
render_mode cull_disabled, shadows_disabled;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	vec2 p = point;
	float edge = smoothstep(0.48, 1.00, length(p / vec2(4.45, 3.7)));
	float wave = sin(4.7 * p.x + 5.1 * p.y - TIME * 0.85 + sin(p.y * 4.0 + TIME * 0.35));
	float cross_wave = sin(9.5 * p.y - 2.4 * p.x + TIME * 0.65 + cos(p.x * 1.7));
	float shimmer = smoothstep(1.05, 1.9, wave + cross_wave) * 0.07;
	vec3 deep = vec3(0.11, 0.39, 0.36);
	vec3 shallow = vec3(0.27, 0.55, 0.43);
	ALBEDO = mix(deep, shallow, edge) + shimmer * vec3(0.6, 0.85, 0.8);
	ROUGHNESS = 0.32;
	SPECULAR = 0.27;
}
