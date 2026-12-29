shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform mat4 coast_inverse = mat4(1.0);
uniform vec3 sky_tint = vec3(1.0);

// Bake the daylight per vertex, with a little blue air between the islands.
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	p = (coast_inverse * vec4(p,1.)).xyz;
	vec3 paint = sqrt(COLOR.rgb);
	float haze = smoothstep(48.,180.,length(p.xz));
	COLOR.rgb = mix(paint,vec3(.68,.875,.98),haze*.6);
	if (p.y > 2.5 && length(p.xz) < 61.) {
		float sway = sin(p.x*.91 + p.z*.38 + TIME*1.8);
		VERTEX.x += (p.y - 2.5)*.016*sway;
		VERTEX.y += .048*sway;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * sky_tint;
}
