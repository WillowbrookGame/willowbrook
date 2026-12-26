shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
void fragment(){
	vec2 uv = UV*2.-1.;
	float radial = dot(uv,uv);
	ALBEDO=vec3(.108,.061,.175);
	ALPHA=COLOR.a*(1.-smoothstep(.0,1.,radial));
}
