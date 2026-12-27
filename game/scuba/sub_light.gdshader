shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
varying float reach;
void vertex() { reach = UV.y; }
void fragment() {
	ALBEDO=vec3(.54,.92,1.);
	ALPHA=.23*pow(1.-reach,1.6)*(.45+.55*abs(dot(NORMAL,VIEW)));
}
