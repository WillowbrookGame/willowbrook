shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float motion = 0.0;
uniform float offset_phase = 0.0;
varying float ribbon_height;

void vertex() {
	ribbon_height = (VERTEX.y + 1.6) / 3.55;
}

void fragment() {
	float h = clamp(ribbon_height, 0.0, 1.0);
	float rising = pow(.5 + .5 * sin(h * 12.56637 - motion * 4.2 + offset_phase), 3.0);
	float taper = smoothstep(0.0, .19, h) * (1.0 - smoothstep(.72, 1.0, h));
	ALBEDO = mix(vec3(.025, .36, .60), vec3(.61, 1.0, 1.0), rising);
	ALPHA = taper * (.47 + rising * .53);
}
