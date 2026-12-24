shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
uniform vec3 pull;
uniform vec3 tint : source_color;
uniform float opacity;
uniform float flex;

void vertex() {
	float w = clamp(VERTEX.z / 0.55, 0.0, 1.0);
	VERTEX.xy *= 1.0 + flex * sin(w * PI);
	VERTEX += pull * w * (0.4 + 0.6 * w);
}

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint + vec3(0.1) * edge;
	ALPHA = opacity * (0.74 + 0.26 * edge);
}
