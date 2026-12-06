shader_type spatial;
render_mode cull_back, specular_disabled;

varying vec2 pad_position;

void vertex() {
	pad_position = VERTEX.xz;
}

float rounded_pad(vec2 at, vec2 center, vec2 span, float radius) {
	vec2 edge = abs(at - center) - span + radius;
	return length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - radius;
}

void fragment() {
	vec2 p = pad_position;
	vec3 color = vec3(0.55, 0.45, 0.32);
	float slide = rounded_pad(p, vec2(-4.85, -1.37), vec2(1.86, 3.35), 0.88);
	float swing = rounded_pad(p, vec2(3.0, -3.0), vec2(2.85, 2.68), 1.18);
	float seesaw = rounded_pad(p, vec2(-4.0, 5.0), vec2(1.35, 2.40), 0.83);
	color = mix(color, vec3(0.295, 0.43, 0.375), 1.0 - smoothstep(-0.055, 0.055, slide));
	color = mix(color, vec3(0.37, 0.48, 0.37), 1.0 - smoothstep(-0.055, 0.055, swing));
	color = mix(color, vec3(0.58, 0.37, 0.26), 1.0 - smoothstep(-0.055, 0.055, seesaw));
	float edge = min(10.5 - abs(p.x), 8.0 - abs(p.y));
	float border = smoothstep(0.04, 0.075, edge) - smoothstep(0.17, 0.205, edge);
	color = mix(color, vec3(0.32, 0.34, 0.22), border * 0.77);
	vec2 cell = floor(p * 25.0);
	float speckle = fract(sin(dot(cell, vec2(13.71, 78.23))) * 43758.5453);
	color += (speckle - 0.5) * 0.034;
	ALBEDO = color;
	ROUGHNESS = 0.96;
}
