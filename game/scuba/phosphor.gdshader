shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform bool drift=false;
varying vec4 tint;

uniform float strength=1.;
void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float phase=dot(center,vec3(.64,.37,1.15));
	if(drift){
		center=CAMERA_POSITION_WORLD+mod(center-CAMERA_POSITION_WORLD+vec3(18.,11.,18.),vec3(36.,22.,36.))-vec3(18.,11.,18.);
		center+=vec3(.64*sin(clock*.74+phase),.52*cos(clock*.9+phase),.36*cos(clock*.49-phase));
	}
	float dist=distance(center,CAMERA_POSITION_WORLD);
	float fade=smoothstep(1.45,3.28,dist)*(1.-smoothstep(27.,54.,dist));
	if(drift){
		vec3 offset=abs(center-CAMERA_POSITION_WORLD);
		fade*=(1.-smoothstep(14.,17.2,max(offset.x,offset.z)))*(1.-smoothstep(8.,10.,offset.y))*(1.-smoothstep(-1.,-.2,center.y));
	}
	float flicker=drift ? .57+.43*sin(phase*6.7+clock*2.) : .92+.08*sin(phase+clock*3.);
	tint=vec4(COLOR.rgb,COLOR.a*fade*flicker*strength);
	// Camera-facing quads at the instance's own position, with real depth tests.
	POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(center,1.)+vec4(VERTEX.xy*length(MODEL_MATRIX[0].xyz),0.,0.));
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	float rim=max(0.,1.-d);
	float core=1.-smoothstep(.002,.024,d);
	ALBEDO=mix(tint.rgb,vec3(1.),.34*core);
	ALPHA=tint.a*(.90*core+.35*rim*rim*rim+.26*max(0.,1.-d*10.));
}
