shader_type spatial;
render_mode cull_disabled;

uniform float phase;

// A downstroke travels along the back to the flukes. The narrow peduncle
// flexes before the blade pitches, keeping the head steady during a glide.
vec3 stroke(vec3 p) {
	float tail = max(0.0, -p.z);
	float bend = tail * tail * 0.025;
	float wave = phase - tail * 0.36;
	p.y += bend * sin(wave);
	p.z += 0.12 * bend * sin(wave) * sin(wave);
	float reach = max(abs(p.x) - 1.46, 0.0);
	float fin = smoothstep(-4.0, -2.0, p.z);
	p.y += reach * fin * (0.23 * sin(phase * 0.5 - reach * 0.27) + 0.04 * sign(p.x));
	return p;
}

void vertex() {
	vec3 n = normalize(NORMAL);
	vec3 t = normalize(cross(n, abs(n.z) < 0.96 ? vec3(0,0,1) : vec3(0,1,0)));
	vec3 p = stroke(VERTEX);
	NORMAL = normalize(cross(stroke(VERTEX + t * 0.02) - p, stroke(VERTEX + cross(n,t) * 0.02) - p));
	VERTEX = p;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(COLOR.rgb) : COLOR.rgb;
	ROUGHNESS = 0.48;
	SPECULAR = 0.27;
	RIM = 0.28;
	RIM_TINT = 0.55;
}
