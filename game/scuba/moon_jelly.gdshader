shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float phase=0.0;
uniform float bloom=0.0;
varying float moving;
void vertex(){
	float t=TIME*2.9+phase;
	float tail=max(0.,-VERTEX.y);
	float pump=sin(t+.7*VERTEX.y);
	float d=1.0+.096*pump+.09*bloom;
	VERTEX.xz*=d;
	VERTEX.y*=1.0-.085*pump;
	VERTEX.x+=.145*tail*sin(t*.67+tail*2.1);
	VERTEX.z+=.095*tail*cos(t+tail*1.7);
	moving=1.07+.22*cos(3.*VERTEX.y+t)+.44*bloom;
}
void fragment(){
	ALBEDO=pow(max(vec3(0.),COLOR.rgb),vec3(.65))*moving;
	ALBEDO+=COLOR.rgb*pow(1.-abs(dot(NORMAL,VIEW)),2.)*.29;
}
