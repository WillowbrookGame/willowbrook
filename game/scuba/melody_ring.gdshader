shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform bool lead = false;
uniform bool passed = false;
varying float shine;
varying float fade;

void vertex() {
	fade = smoothstep(0.9, 2.4, length((MODELVIEW_MATRIX * vec4(VERTEX,1.0)).xyz));
	vec2 pos = VERTEX.xy;
	shine = smoothstep(1.2, 1.57, dot(pos, vec2(sin(TIME * 2.6), cos(TIME * 2.6))));
}

void fragment() {
	float bead = step(0.7, COLOR.b);
	float edge = abs(dot(NORMAL, VIEW));
	vec3 base = lead ? vec3(1.0, 0.53, 0.04) : vec3(0.22, 0.84, 0.98);
	vec3 gleam = lead ? vec3(1.0, 1.0, 0.67) : vec3(0.88, 1.0, 1.0);
	ALBEDO = mix(base, gleam, max(bead, 0.6 * shine + 0.27 * edge));
	ALPHA = fade * (passed ? 0.08 : (lead ? 1.0 : 0.36 + 0.20 * bead));
}
