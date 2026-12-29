shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform bool use_coast_distance = false;
uniform vec3 sky_tint = vec3(1.0);
varying float inland;
varying vec2 point;

void vertex() {
	// The streamed beach carries distance from the curved waterline in UV.x.
	inland = use_coast_distance ? UV.x : VERTEX.z;
	point = VERTEX.xz;
}

void fragment() {
	float light = texture(grain, point * .104).g;
	float fleck = texture(grain, point.yx * .34).g;
	float wet = 1.0 - smoothstep(.2,2.2,inland + (light-.6)*2.6);
	vec3 sand = mix(vec3(.993,.849,.617), vec3(.86,.67,.47), wet);
	ALBEDO = (sand + .28*(light-.61) + .12*(fleck-.61)) * sky_tint;
}
