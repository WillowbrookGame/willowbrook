// Both camera worlds supply Reef-local metres. Keep time, highlights,
// moonlight and the clear viewing angle identical across the waterline.
float reef_height(vec2 p, float t) {
	return .042*sin(1.4*p.y+.75*p.x+t*1.8)+.025*cos(1.1*p.x-p.y-t*1.4);
}

vec3 reef_waves(vec2 p, float t) {
	float swell=sin(p.x*.72+p.y*.55+t*1.8);
	float wave=sin(p.y*4.4+2.45*swell+t);
	float chop=sin(p.x*3.6+2.6*sin(p.y*2.8-t)-1.21*t);
	return vec3(swell,wave,chop);
}

float reef_glint(vec3 waves, float detail) {
	return smoothstep(1.51,1.97,waves.y+waves.z)*detail;
}

vec3 reef_color(vec3 waves, float detail, float moon, float glow, float foam, float storm_mix) {
	vec3 ocean=mix(vec3(.02,.44,.68),vec3(.02,.82,.81),detail+.06*waves.x);
	ocean+=.032*detail*(waves.y+waves.z);
	if(moon>0.) {
		vec3 dusk=mix(vec3(.07,.08,.22),vec3(.008,.15,.28),detail);
		dusk+=vec3(.035,.062,.11)*detail*(waves.y+waves.z)*.45;
		dusk+=vec3(.05,.59,.57)*glow+vec3(.06,.44,.42)*foam;
		ocean=mix(ocean,dusk,moon);
	}
	return mix(ocean,ocean*vec3(.56,.52,.67)+vec3(.015,.025,.045),storm_mix);
}

float reef_window(float radius, float overhead) {
	return (1.-smoothstep(10.,20.,radius))*smoothstep(.27,.61,overhead);
}
