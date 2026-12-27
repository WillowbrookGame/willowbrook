shader_type spatial;
render_mode unshaded, cull_disabled;

// Thin the fronds between the camera and diver. Keep distant cover opaque.
void fragment() {
	float cover = smoothstep(2.1, 5.8, length(VERTEX));
	cover *= smoothstep(1.5, 2.2, length(VERTEX.xy)) + smoothstep(5.7, 7.3, -VERTEX.z);
	float grain = fract(dot(floor(FRAGCOORD.xy), vec2(.754877, .56984)));
	if (cover < grain) discard;
	ALBEDO = COLOR.rgb;
}
