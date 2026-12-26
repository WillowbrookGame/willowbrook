shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec4 mist : source_color;
uniform float stop_at = 64.0;
uniform int area;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
#include "clearance.gdshaderinc"
varying vec3 world;

void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

vec3 field(vec3 c, vec2 p) {
	vec3 s = texture(grain,p*vec2(.109,.069)).rgb;
	vec3 t = texture(grain,p*.035+.7).rgb;
	float sun = .5+.28*sin(.93*p.x+.48*p.y)+.22*sin(1.23*p.y-.4*p.x);
	float shade = .22*t.b+.17*s.b+.12*sun;
	float edge = smoothstep(3.,12.,abs(p.x));
	float edge2 = smoothstep(.41,.88,s.g);
	float d = abs(p.x-1.94*sin((10.-p.y)*.192));
	float path = 1.-smoothstep(2.34,2.89,d+1.2*(s.g-.81)+.69*(t.g-.78)+.18*sin(3.4*p.y+.29*p.x));
	if (area==5) path = 1.-smoothstep(1.52,1.79,abs(p.x)+.52*(s.g-.81));
	vec3 grass = mix(vec3(.56,.81,.217), vec3(.055,.48,.29),edge*.91+.21*t.b);
	grass += vec3(.091,.055,.018)*edge2;
	vec3 trail = mix(vec3(.87,.53,.235),vec3(1.,.842,.493),.59*s.g+.41*s.r);
	trail *= .86+.2*s.g;
	vec3 soil = mix(grass,trail,path);
	soil *= mix(vec3(1.085,1.05,.96),vec3(.45,.54,.84),shade*1.6);
	return soil;
}
vec3 water(vec2 p) {
	vec2 uv=p*.22;
	float a=sin(p.x*2.+sin(p.y*2.-TIME*2.)+.68*TIME);
	float b=sin(p.y*4.-TIME*1.51+.61*a);
	float r=length(vec2(p.x,p.y+42.));
	vec3 pool=mix(vec3(.028,.56,.78),vec3(.28,.898,.93),.54+.22*a+.18*b);
	float wake=smoothstep(.86,1.,sin(5.*r-3.6*TIME))*max(0.,1.-r*.15);
	pool+=vec3(.43,.31,.25)*(wake+smoothstep(1.58,1.91,a+b));
	return pool;
}
void fragment(){
	vec3 rel = world - CAMERA_POSITION_WORLD;
	if (covers_rider(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float d = smoothstep(11.0,stop_at,-rel.z);
	vec3 paint = COLOR.rgb;
	vec2 p=world.xz;
	if (area==0 && world.y>.024 && world.y<.032 && p.y < -42. && p.y> -76.) {
		paint=water(p+vec2(0.,17.));
	} else if(world.y<.008 && world.y>-.025 && (area==0||area==5)) {
		paint=field(paint,p);
	} else if(area==2 || area==3){
		if (area==2 && world.y<.008 && p.y< -26. && p.y> -51.) paint=water(p);
		else if (world.y<.008 && world.y>-.025) {
			vec3 grain1=texture(grain,vec2(p.x*.064,p.y*.03)).rgb;
			float w=.885+.15*grain1.g+.021*sin(18.*p.x+sin(p.y));
			float shade=smoothstep(3.,12.,abs(p.x));
			paint*=w*mix(vec3(1.03,1.,.97),vec3(.65,.54,.72),shade);
		}
	} else if(area==1 || area==4){
		float edge=smoothstep(1.,12.,abs(p.x));
		float v=.5+.5*cos(.5236*(p.y+2.));
		float light=(1.-edge)*(.79+.21*v);
		if(world.y<.018) {
			vec3 tex=texture(grain,p*vec2(.134,.092)).rgb;
			paint*=.79+.29*tex.r-.14*tex.b;
		}
		paint*=mix(vec3(.54,.46,.71),vec3(1.14,.95,1.02),light);
		paint+=vec3(.14,.044,.006)*light*v;
		if (area==4) paint=paint*vec3(.72,.85,1.14)+vec3(.04,.02,.108)*edge;
	}
	ALBEDO = mix(paint,mist.rgb,.91*d);
}
