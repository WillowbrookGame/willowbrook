shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 shallows:source_color = vec3(0.13,0.93,0.81);
uniform vec3 deep:source_color = vec3(0.008,0.31,0.65);
uniform float flow = 1.0;
varying vec3 world;
float hash(vec2 p) {
	return fract(sin(dot(mod(p,211.0),vec2(35.51,97.23)))*2415.73);
}
float noise2(vec2 p) {
	vec2 f=fract(p);
	vec2 i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
			mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=.095*sin(world.z*1.83+TIME*4.8*flow+world.x*.5)+.037*cos(2.*world.x+TIME*3.);
}
void fragment(){
	float t=TIME*flow;
	vec2 q=world.xz;
	vec2 p=vec2(q.x*.59,(q.y+t*4.)*.21);
	float n=noise2(p+sin(p.yx*2.1)*.24);
	float edge=abs(UV.x*2.-1.);
	float foam=smoothstep(.84,.99,edge+n*.139);
	float rapids=UV.y;
	float front=sin(q.y*2.9+t*9.+n*13.+sin(q.x*4.-t));
	float swell=sin(p.x*7.+n*10.+cos(q.y+3.*t));
	float threads=smoothstep(1.51,1.96,swell+front);
	float glass=smoothstep(.14,.95,.22+.37*n+.19*edge+.11*front+.14*rapids);
	vec3 water=mix(deep,shallows,glass);
	water+=vec3(.044,.063,.093)*sin(2.*q.x-3.*n);
	float lace=smoothstep(.78,.96,n+.085*front+.23*rapids);
	float spray=clamp(foam*.87+lace+.33*threads+rapids*(.32+.2*swell+.23*front),0.,1.);
	water=mix(water,vec3(.82,1.,1.),spray);
	// The riverbed was a solid layer of deep water. Tint directly so
	// the surface can write depth and occlude the submerged geometry.
	ALBEDO=mix(deep,water,.94+.06*spray)+vec3(.25,.21,.12)*step(1.89,swell+front);
}
