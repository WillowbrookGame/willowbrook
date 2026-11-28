shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

varying vec2 pool_pos;

void vertex() {
	pool_pos = VERTEX.xz;
}

float ripple(vec2 pos, vec2 impact, float phase) {
	float d = distance(pos, impact);
	float wave = cos(d * 37.0 - TIME * 4.0 + phase);
	return smoothstep(0.70, 0.97, wave) * (1.0 - smoothstep(0.04, 0.58, d));
}

void fragment() {
	vec2 p = pool_pos;
	float foam = max(ripple(p, vec2(0.85, -0.34), 0.0),
		max(ripple(p, vec2(-0.71, -0.56), 1.6), ripple(p, vec2(-0.14, 0.90), 2.9)));
	float shimmer = 0.5 + 0.5 * sin(p.x * 9.0 + p.y * 6.0 + TIME * 1.2);
	ALBEDO = mix(vec3(0.085, 0.42, 0.42), vec3(0.37, 0.76, 0.72), foam * 0.7 + shimmer * 0.13);
	ROUGHNESS = 0.45;
	SPECULAR = 0.24;
}
