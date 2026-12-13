shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform int finish;
uniform float pulse=0.;
varying vec3 at;
void vertex(){
	at=VERTEX;
	if(finish==4){
		float swell=.024*sin(TIME*2.8+at.x*7.+at.z*6.);
		VERTEX.y+=swell;
	}
}
void fragment(){
	vec3 c=COLOR.rgb;
	if(OUTPUT_IS_SRGB) c=pow(c,vec3(.454545));
	vec3 n=normalize(cross(dFdx(at),dFdy(at)));
	float sun=abs(dot(n,normalize(vec3(.39,.8,.49))));
	float shade=.672+.37*sun;
	if(finish==0 || finish==1){
		float y=smoothstep(.1,3.,at.y);
		float halo=1.+.093*cos(at.z*1.44+sin(at.x*1.34))+.08*y;
		shade*=halo;
		if(finish==1){
			float radius=length(at.xz);
			float floorShade=mix(.53,1.,smoothstep(3.4,5.92,radius));
			float tree=length(abs(at.xz)-vec2(11.2,7.15));
			floorShade*=mix(.59,1.,smoothstep(1.53,3.45,tree));
			shade*=mix(floorShade,1.,y);
			c*=mix(vec3(.72,.85,1.07),vec3(1.08,1.,.96),smoothstep(.02,.58,sun));
		}
	} else if(finish==2){
		float sheen=.5+.5*cos(at.x*2.+at.z+at.y*3.+sin(TIME*.53));
		shade=.94+.135*sheen+.1*sun;
	} else if(finish==3){
		shade=1.07+.12*sin(at.x+at.y+TIME*2.)+pulse*.23;
	} else if(finish==4){
		float ripple=sin(22.*length(at.xz)-TIME*4.)+.84*cos(at.y*24.+TIME*7.+5.*at.x)+.71*sin(13.*at.z+TIME*2.);
		c=mix(vec3(.06,.49,.63),vec3(.35,.96,.91),.45+.26*ripple);
		c+=vec3(.3,.25,.2)*smoothstep(1.14,1.8,ripple)+.22*smoothstep(.6,.78,at.y);
		shade=1.;
	} else if(finish==5){
		shade*=mix(.66,1.08,smoothstep(0.,1.7,at.y));
	} else {
		float gleam=pow(.5+.5*cos(6.*at.x+2.*at.y+TIME*2.),7.);
		shade=.91+.18*sun+.12*pulse;
		c+=vec3(.24,.2,.14)*gleam;
	}
	ALBEDO=mix(c*shade,vec3(.38,.46,.63),.24*smoothstep(12.,43.,length(VERTEX)));
}
