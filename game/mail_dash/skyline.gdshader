shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float night;
uniform float sundown;

void fragment() {
	vec2 p = (UV-vec2(0.5))*vec2(3.17,-1.45);
	float height = clamp((p.y+0.03)*3.3,0.0,1.0);
	vec3 tint = mix(horizon,zenith,smoothstep(-0.26,1.0,height));
	vec2 disc = (p - vec2(0.088,0.164))*12.3;
	float r = dot(disc,disc);
	vec3 sun = mix(vec3(1.0,0.98,0.77),vec3(0.92,0.98,1.0),night);
	tint = mix(tint,sun,(0.46+0.21*sundown)/(1.0+2.0*r));
	tint = mix(tint,sun,1.0-smoothstep(0.19,0.21,r));
	tint += vec3(0.044,0.043,0.03)*(1.0-smoothstep(0.52,0.54,r));
	if(night>0.03) {
		vec2 pos=p*38.0;
		vec2 cell=floor(pos);
		vec2 hash=fract(sin(vec2(dot(cell,vec2(14.77,75.2)),dot(cell,vec2(73.3,11.7))))*1444.5);
		vec2 delta=abs(fract(pos)-0.1-0.8*hash);
		float spark=1.0-smoothstep(0.015,0.071,delta.x+delta.y);
		tint+=night*spark*hash.x;
	}
	ALBEDO=tint;
}
