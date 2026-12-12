shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 deep : source_color = vec3(0.09, 0.48, 0.76);
uniform vec3 shoal : source_color = vec3(0.16, 0.83, 0.81);
varying float depth_tint;

// Compute the wave pattern per vertex even when the sea fills the screen.
void vertex() {
	vec2 p = VERTEX.xz;
	depth_tint = 0.48 + 0.26*sin(p.x*0.076 + TIME*0.36) + 0.22*cos(p.y*0.119 + p.x*0.021 + TIME*0.33);
}

void fragment() {
	ALBEDO = mix(deep, shoal, depth_tint);
}
