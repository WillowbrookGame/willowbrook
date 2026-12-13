shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform int batch;
uniform float concert = 0.0;
varying vec3 p;
void vertex(){
	p=VERTEX;
	if(batch==6){
		float seed=round(VERTEX.x*0.25);
		VERTEX.xz+=vec2(0.58*cos(TIME*1.2+seed),0.26*sin(TIME*.8-seed));
		VERTEX.y=mod(VERTEX.y+7.-TIME*.55,7.);
	}
}
void fragment(){
	vec3 col = COLOR.rgb;
	// GLB colors are in linear light. Match both Compatibility and Forward+.
	if(OUTPUT_IS_SRGB) col=pow(col,vec3(0.4545));
	if(batch==0 || batch==2){
		vec3 n=normalize(cross(dFdx(p),dFdy(p)));
		float sun=abs(dot(n,normalize(vec3(.48,.85,.35))));
		float dapple=sin(p.z*1.25+sin(p.x*3.0))+sin(p.x*1.37+p.z*.61+TIME*.36);
		col*=.71+.31*sun+.045*dapple;
		if(batch==2) col*=mix(.74,1.08,smoothstep(-.1,1.35,p.y));
		// Soft pools of evening light between the beds, with contact shade at each trunk.
		float endbed = length(vec2(abs(p.x)-6.6,abs(p.z)-9.));
		float sidebed = length(vec2(abs(p.x)-9.,p.z));
		float dist = min(endbed,sidebed);
		float canopy = .63+.37*smoothstep(1.65,3.97,dist);
		float warm = .25*exp(-.14*dot(p.xz-vec2(0.,5.4),p.xz-vec2(0.,5.4)));
		float occlusion = mix(canopy,1.,smoothstep(.1,1.85,p.y));
		col*=mix(vec3(.8,.85,1.),vec3(1.01,.99,.94),occlusion)*occlusion+warm;
		col*=1.-.28*concert;
	} else if(batch==3 || batch==4){
		vec2 uv=batch==3?p.xz:p.xy;
		float wave=sin(uv.y*14.+TIME*(batch==3?2.5:8.)+1.3*sin(uv.x*5.+TIME))+sin(uv.x*9.+uv.y);
		col=mix(col*.62,col*1.12,wave*.23+.48);
		col+=vec3(.32,.57,.66)*smoothstep(1.62,1.99,wave);
	} else if(batch==5){
		col*=1.03+.095*sin(p.x*2.+TIME*2.4);
	}else if(batch==1){
		col*=.93+.07*cos(p.y*.81+p.x*.4-TIME*.14)-concert*.2;
	}
	ALBEDO=mix(col,vec3(.34,.32,.53),.25*smoothstep(12.,48.,length(VERTEX)));
}
