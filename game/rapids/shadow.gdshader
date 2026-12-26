shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	ALBEDO = vec3(0.014, 0.027, 0.09);
	ALPHA = .44*(1.-smoothstep(.08,.49,length(UV-.5)));
}
