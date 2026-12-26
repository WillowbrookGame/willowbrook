shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
varying vec3 hue;
varying float pulse;
void vertex(){
	vec3 c=MODEL_MATRIX[3].xyz;
	float p=c.x*17.+c.z*13.;
	c+=vec3(sin(TIME*.63+p),cos(TIME+p)*.63,sin(TIME*.41+p));
	pulse=.66+.33*sin(p+TIME*2.);
	hue=COLOR.rgb;
	POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(c,1.)+vec4(VERTEX.xy*pulse,0.,0.));
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=hue*(1.06+2.2*(1.-smoothstep(.04,.18,r)));
	ALPHA=clamp(pow(max(0.,1.-r),3.)*1.34,0.,1.);
}
