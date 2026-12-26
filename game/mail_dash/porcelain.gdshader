shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec3 haze : source_color;
uniform float night;
uniform float sundown;
uniform float enamel = 0.0;

void vertex() {
	vec3 paint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) paint = max(1.055 * pow(paint,vec3(0.41667)) - 0.055, vec3(0.0));
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float d = length(eye);
	float l = dot(n, vec3(-0.51,0.78,0.36));
	float key = smoothstep(-0.48,0.76,l);
	float rim = 1.0 - abs(dot(n, normalize(eye)));
	vec3 shadow = vec3(0.67,0.70,0.84) + 0.075*n.y;
	vec3 light = mix(vec3(1.16,1.08,0.99),vec3(1.26,0.95,0.87),sundown);
	vec3 value = paint*mix(shadow,light,key) + vec3(0.028,0.024,0.055);
	value += vec3(1.0,0.84,0.64) * (0.055+0.14*key)*rim*rim;
	float warm = smoothstep(0.78,1.0,paint.r) * smoothstep(0.38,0.89,paint.g);
	value = mix(value,value*vec3(0.61,0.62,0.98)+vec3(0.05,0.024,0.13),night*(1.0-warm));
	value = mix(value,paint*1.055+vec3(0.02,0.012,0.02),enamel*0.8);
	value += warm*(night*0.16+enamel*0.08)*vec3(1.0,0.82,0.24);
	float fog = 0.19*smoothstep(6.0,37.0,d) + 0.81*smoothstep(24.0,99.0,d);
	COLOR.rgb = mix(value, haze, fog);
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
