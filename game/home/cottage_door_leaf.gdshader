shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform bool entry;
uniform bool handle_left;

bool inset(vec2 p,vec2 low,vec2 high) {
	return all(greaterThan(p,low)) && all(lessThan(p,high));
}

vec3 groove(vec2 p,vec2 low,vec2 high,vec3 face) {
	vec2 edge=min(p-low,high-p);
	float bevel=min(edge.x,2.4*edge.y);
	if(bevel<.012) return face*.55;
	if(bevel<.021) return face*1.43;
	return face;
}

void fragment() {
	vec2 p=UV;
	vec3 walnut=vec3(.32,.14,.07);
	vec3 brass=vec3(.80,.45,.16);
	vec3 cream=vec3(.93,.75,.45);
	vec3 teal=entry ? vec3(.095,.31,.27) : vec3(.16,.41,.38);
	float grain=.015*sin(p.x*220.+sin(p.y*27.)*1.3);
	vec3 color=groove(p,vec2(.0),vec2(1.),walnut+.075+grain);
	for(int i=0;i<2;i++){
		vec2 lo=vec2(.13+float(i)*.40,.12);
		vec2 hi=lo+vec2(.34,.41);
		if(inset(p,lo,hi)){
			color=groove(p,lo,hi,teal);
			if(inset(p,lo+vec2(.043,.022),hi-vec2(.043,.022))){
				vec2 lead=(p-lo)/(hi-lo);
				bool shadow=lead.y>.53;
				color=shadow ? vec3(.36,.56,.49) : vec3(.41,.71,.63);
				if(abs(lead.x-.50)<.033||abs(lead.y-.53)<.019) color=cream;
				vec2 diamond=abs(lead-vec2(.50,.22));
				if(diamond.x*1.5+diamond.y<.236) color = brass;
			}
		}
		lo=vec2(.13+float(i)*.40,.64);
		hi=lo+vec2(.34,.22);
		if(inset(p,lo,hi)) color=groove(p,lo,hi,teal);
	}
	float x=handle_left ? .13 : .87;
	vec2 lockpos=abs(p-vec2(x,.567));
	if(lockpos.x<.062 && lockpos.y<.040) color=walnut*.76;
	if(lockpos.x<.049 && lockpos.y<.032) color=brass;
	if(lockpos.x<.108 && lockpos.y<.008) color=cream;
	if(lockpos.x<.012 && abs(p.y-.587)<.008) color=walnut;
	ALBEDO=color;
	ROUGHNESS=.77;
}
