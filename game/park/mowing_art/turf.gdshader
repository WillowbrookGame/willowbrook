shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cut_mask : filter_nearest, repeat_disable;
uniform vec4 base_color : source_color;
uniform vec4 short_color : source_color = vec4(.44,.61,.30,1.0);
uniform vec4 map_bounds;
uniform bool tufts = false;
varying vec2 ground_xz;
varying float shade;
void vertex() {
	ground_xz = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	if (tufts) {
		vec2 xz = MODEL_MATRIX[3].xz;
		vec2 uv = clamp((xz-map_bounds.xy)/map_bounds.zw,vec2(0.0),vec2(1.0));
		VERTEX.y *= mix(1.0,.16,texture(cut_mask,uv).r);
		shade = fract(sin(dot(xz,vec2(12.9898,78.233))) * 43758.5453);
	}
}
void fragment() {
	if (tufts) {
		ALBEDO = mix(vec3(.18,.31,.095),vec3(.35,.50,.16),shade);
		ROUGHNESS = 1.0;
	} else {
		vec2 mask_uv = clamp((ground_xz-map_bounds.xy)/map_bounds.zw,vec2(0.0),vec2(1.0));
		float cut = texture(cut_mask,mask_uv).r;
		float fibers = sin(ground_xz.x*44.8+sin(ground_xz.y*53.0)) * sin(ground_xz.y*21.9);
		float lines = mod(floor(ground_xz.x/1.7),2.0)*.067;
		vec3 long_grass = base_color.rgb*(.79+fibers*.048);
		vec3 cut_grass = short_color.rgb* (0.94+lines+fibers*.017);
		ALBEDO = mix(long_grass,cut_grass,cut);
		ROUGHNESS = .95;
	}
}
