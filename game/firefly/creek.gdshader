shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool cascade = false;
uniform float festival = 0.0;
uniform vec2 feet = vec2(0.);
uniform float step_time = 2.;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (!cascade) {
		VERTEX.y += .023*sin(world.x*3.4-TIME*2.2 + world.z*2.);
	}
}

void fragment() {
	vec2 p = world.xz;
	float t = TIME;
	if (cascade) {
		float ribbon = sin(world.z*11.+.2*sin(t*2.+world.y))+sin(world.z*21.);
		float splash = sin(world.y*6.+t*10.+ribbon*7.);
		ALBEDO = mix(vec3(.22,.62,.83),vec3(.71,.98,1.),.51+.22*ribbon+.1*splash);
	} else {
		float ripple = sin(22.*p.y+sin(3.*p.x-t*2.1)+t)+sin(24.*p.y+sin(4.*p.x+t*2.));
		float bank = smoothstep(1.2,3.4,abs(p.y)+ripple*.12);
		vec3 water = mix(vec3(.09,.32,.51), vec3(.18,.76,.76),bank);
		water += vec3(.15,.11,.2)*sin(p.x*.59+ripple*.56)*.38;
		float glint = smoothstep(1.69,1.98,ripple)*smoothstep(.35,.89,sin(2.6*p.x-t*1.7+p.y));
		float gold = exp(-abs(p.x-4.+ripple*.34)*1.21)*(.3+festival*.6);
		water += vec3(1.,.54,.1)*gold*(.5+.4*ripple);
		float wake = length(p-feet)-step_time*1.7;
		float foam = (1.-smoothstep(.0,.067,abs(wake)))*max(0.,1.-step_time);
		foam += smoothstep(2.83,3.,abs(p.y)+ripple*.072);
		foam += 1.-smoothstep(.0,.56,abs(p.x+26.+.13*ripple));
		ALBEDO = mix(water, vec3(.71,1.,.96),clamp(glint+foam,0.,1.));
	}
}
