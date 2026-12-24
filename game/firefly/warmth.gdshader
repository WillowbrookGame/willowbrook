shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint = vec3(1.,.3,.052);
uniform float strength = .48;
void fragment(){
	float d = length(UV-.5)*2.;
	float pulse = .94+.07*sin(TIME*6.2)+.05*sin(TIME*11.1);
	ALBEDO = tint;
	ALPHA = strength * pow(max(0.,1.-d),2.6)*pulse;
}
