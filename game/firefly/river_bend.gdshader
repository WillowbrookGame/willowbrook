shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x measures distance along the stream, UV.y runs from bank to bank.
// Keep wakes in forest space even when the entire map rotates at the gate.
uniform bool cascade = false;
uniform float festival = 0.;
uniform vec2 feet = vec2(0.);
uniform float step_time = 2.;
varying vec3 local;

void vertex(){
	local = VERTEX;
	if (!cascade) {
		VERTEX.y += .026*sin(UV.x*2.6-TIME*2.2+UV.y*1.9);
	}
}
void fragment(){
	float t = TIME;
	if (cascade) {
		float ribbon = sin(local.z*11.+.2*sin(t*2.+local.x))+sin(local.z*21.);
		float splash = sin(local.x*6.+t*10.+ribbon*7.);
		ALBEDO = mix(vec3(.22,.62,.83),vec3(.71,.98,1.),.51+.22*ribbon+.1*splash);
	} else {
		vec2 p = UV;
		float flow = p.x-t*1.8;
		float ripple = sin(22.*p.y+sin(3.*flow)+t)+sin(24.*p.y+sin(4.*p.x+t*2.));
		float bank = smoothstep(1.2,3.4,abs(p.y)+ripple*.12);
		vec3 water = mix(vec3(.07,.27,.49),vec3(.16,.76,.72),bank);
		water += vec3(.14,.11,.2)*sin(flow*.59+ripple*.56)*.38;
		float glint = smoothstep(1.69,1.98,ripple)*smoothstep(.35,.89,sin(2.6*flow+p.y));
		float gold = exp(-abs(local.x-4.+ripple*.34)*1.21)*(.3+festival*.6);
		water += vec3(1.,.54,.1)*gold*(.5+.4*ripple);
		float wake = length(local.xz-feet)-step_time*1.7;
		float foam = (1.-smoothstep(.0,.067,abs(wake)))*max(0.,1.-step_time);
		foam += smoothstep(2.76,3.1,abs(p.y)+ripple*.11);
		foam += 1.-smoothstep(.0,.71,abs(local.x+51.+.14*ripple));
		foam += smoothstep(57.,70.,local.x)*smoothstep(.57,.98,sin(flow*3.+ripple*1.7));
		ALBEDO = mix(water,vec3(.81,1.,.98),clamp(glint+foam,0.,1.));
	}
}
