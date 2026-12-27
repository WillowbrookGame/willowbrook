shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float awake = 0.0;
uniform float phase = 0.0;

void vertex() {
	float wing = abs(VERTEX.x) / 8.2;
	float tail = smoothstep(4.0,11.0,-VERTEX.z);
	VERTEX.y += awake * (sin(phase - 2.3*wing + VERTEX.z*.19)*3.1*wing*wing + tail*cos(phase-1.4)*.84);
	VERTEX.x += awake * tail * sin(phase*.69 + VERTEX.z*.38)*1.34;
}
void fragment() {
	vec3 carved = vec3(.29,.44,.55)*(.67 + COLOR.g*.88);
	ALBEDO = mix(carved, COLOR.rgb*1.21, awake);
}
