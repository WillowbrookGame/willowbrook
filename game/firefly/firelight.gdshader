shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 pit;
varying float amount;

void vertex() {
	vec3 dir = pit - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float falloff = 1.0 - smoothstep(0.2, 4.7, length(dir));
	float facing = dot(normalize(dir), normalize(MODEL_NORMAL_MATRIX * NORMAL));
	amount = falloff * (0.14 + 0.73 * max(0.0, facing));
}

void fragment() {
	float flicker = 0.87 + 0.10 * sin(TIME*6.2) + 0.065 * sin(TIME*11.1);
	ALBEDO = COLOR.rgb + vec3(0.61, 0.245, 0.046) * amount * flicker;
}
