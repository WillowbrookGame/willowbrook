shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear;
varying vec2 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = texture(grain, point * .104).g;
	float fleck = texture(grain, point.yx * .34).g;
	float wet = 1.0 - smoothstep(.2,2.2,point.y + (light-.6)*2.6);
	vec3 sand = mix(vec3(.993,.849,.617), vec3(.86,.67,.47), wet);
	ALBEDO = sand + .28*(light-.61) + .12*(fleck-.61);
}
