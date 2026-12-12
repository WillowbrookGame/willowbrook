shader_type spatial;
render_mode unshaded, shadows_disabled;

void fragment() {
	ALBEDO = vec3(.16,.11,.18);
	ALPHA = .42 * (1. - smoothstep(.12,.5,length(UV-.5)));
}
