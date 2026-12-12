shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D cut_mask : filter_nearest, repeat_disable;
uniform vec4 map_bounds;
varying float cut;
varying float shade;
void vertex() {
	vec2 xz = MODEL_MATRIX[3].xz;
	vec2 mask_uv = clamp((xz-map_bounds.xy)/map_bounds.zw,vec2(0.0),vec2(1.0));
	cut = texture(cut_mask,mask_uv).r;
	shade = fract(sin(dot(xz,vec2(12.9898,78.233))) * 43758.5453);
	VERTEX.y *= mix(1.0,.16,cut);
}
void fragment() {
	ALBEDO = mix(vec3(.18,.31,.095),vec3(.35,.50,.16),shade);
	ROUGHNESS = 1.0;
}
