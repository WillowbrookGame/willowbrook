shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float twilight;

void vertex() {
	vec3 pigment = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		pigment = max(1.055 * pow(pigment, vec3(0.41667)) - 0.055, vec3(0.0));
	}
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD-p);
	vec3 sun = normalize(vec3(-0.53,0.8,0.33));
	float diffuse = smoothstep(-0.6,0.8,dot(n,sun));
	float gloss = pow(max(0.0,dot(n,normalize(eye+sun))),20.0);
	float rim = pow(1.0-abs(clamp(dot(n,eye),-1.0,1.0)),3.0);
	vec3 lit = pigment * mix(vec3(0.59,0.64,0.82),vec3(1.17,1.1,1.03),diffuse);
	lit += vec3(0.025,0.028,0.044) + gloss*vec3(0.34,0.29,0.19)+rim*vec3(.09,.12,.14);
	float window = smoothstep(.72,.96,pigment.r)*smoothstep(.6,.93,pigment.g);
	COLOR.rgb = mix(lit,lit*vec3(.69,.70,.93)+vec3(.05,.03,.097)+window*vec3(.42,.29,.04),twilight);
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
