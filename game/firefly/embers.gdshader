shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
varying vec4 color;
void vertex(){
	float seed = INSTANCE_CUSTOM.r;
	float s = fract(seed + TIME * (.25+INSTANCE_CUSTOM.g*.36));
	float h = s*(1.9+INSTANCE_CUSTOM.b*1.72);
	float a = seed*90. + s*4.7;
	float r = .13+INSTANCE_CUSTOM.g*.38;
	vec3 p = MODEL_MATRIX[3].xyz;
	p += vec3(r*cos(a)+.23*h+.09*sin(h*6.),h,r*sin(a)+.07*cos(h*5.));
	vec3 v = (VIEW_MATRIX * vec4(p,1.)).xyz;
	v.xy += VERTEX.xy * (.023+.05*INSTANCE_CUSTOM.b) * vec2(1.,1.85)*(1.-s*.7);
	POSITION = PROJECTION_MATRIX * vec4(v,1.);
	color = vec4(1.,.26+.58*(1.-s),.054,smoothstep(0.,.16,s)*(1.-smoothstep(.53,1.,s)));
}
void fragment(){
	ALBEDO=color.rgb;
	ALPHA=(1.-smoothstep(.14,.5,length(UV-.5)))*color.a;
}
