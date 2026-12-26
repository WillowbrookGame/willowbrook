shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// One program covers all opaque climb artwork. The draw-wide selection keeps
// the dynamic branches uniform across a draw call.
uniform bool deck = false;
uniform bool equipment = false;
uniform sampler2D treads : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 mist : source_color;
uniform int movement = 0;
void vertex() {
	if (!deck) {
		// Local-space animation. The cabin and the crew stay steady.
		if (movement == 1) {
			float tail = smoothstep(1.6, 10.0, -VERTEX.x);
			VERTEX.z += 1.55 * tail * sin(TIME * 2.2 + VERTEX.x * 0.41);
			VERTEX.y += 0.78 * tail * sin(TIME * 1.8 + VERTEX.x * 0.3);
		} else if (movement == 2) {
			float strand = smoothstep(0.1, 8.5, -VERTEX.y);
			VERTEX.xz *= 1.0 + 0.05 * sin(TIME * 2.3 + VERTEX.y * 0.36);
			VERTEX.x += strand * 1.1 * sin(TIME * 2.5 + VERTEX.y * 0.52);
		} else if (movement == 3) {
			VERTEX.y += smoothstep(4.8, 9.0, -VERTEX.y) * 0.7 * sin(TIME*11.0);
		}
		vec3 ink = COLOR.rgb;
		if (OUTPUT_IS_SRGB) { ink = max(1.055 * pow(ink, vec3(0.416667)) - 0.055, vec3(0.0)); }
		float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		COLOR.rgb = equipment ? ink : mix(ink, mist, 0.045 + 0.84 * smoothstep(35.0, 108.0, d));
	}
}
void fragment() {
	vec3 ink = COLOR.rgb;
	if (deck && UV.x > 0.0) {
		ink = mix(ink, texture(treads, UV, -0.5).rgb, COLOR.a);
	}
	ALBEDO = ink;
}
