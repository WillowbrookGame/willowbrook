shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float phase;
uniform bool balloon = false;
void vertex() {
	// Move the central suspension cable behind the pilot, as on the climb.
	if (balloon) {
		if (abs(VERTEX.x)<.05 && ((abs(VERTEX.y+5.25)<.03 && abs(VERTEX.z-1.39)<.05)
			|| (abs(VERTEX.y+.51)<.03 && abs(VERTEX.z-3.71)<.05))) VERTEX.z = -VERTEX.z;
	} else if (VERTEX.x < -.58 && VERTEX.y > 1.8 && abs(VERTEX.z) > .7) {
		float a = .48 * sin(phase*21.) * smoothstep(1.8,3.6,VERTEX.y);
		vec2 p = vec2(abs(VERTEX.z)-.84, VERTEX.y-1.7);
		VERTEX.z = sign(VERTEX.z)*(.84+cos(a)*p.x+sin(a)*p.y);
		VERTEX.y = 1.7-sin(a)*p.x+cos(a)*p.y;
	}
	if (OUTPUT_IS_SRGB) COLOR.rgb = max(1.055*pow(COLOR.rgb,vec3(.416667))-.055,vec3(0.0));
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
