// Keep the original vertex palette and pick out the colored polyps on the
// existing coral. A slow band of light rolls across neighbouring colonies.
uniform vec3 diver;
uniform float tide;
uniform float moonlight=1.;
uniform vec3 celebration;
uniform float radius = -20.;
varying vec3 colony;

vec3 light_polyps(vec3 world, vec3 pigment){
	float peak=max(pigment.r,max(pigment.g,pigment.b));
	float chroma=peak-min(pigment.r,min(pigment.g,pigment.b));
	float polyp=smoothstep(.12,.49,chroma)*smoothstep(.31,.8,peak);
	float wave=dot(world,vec3(.47,.17,.28));
	float ripple=sin(wave-tide*.93+sin(world.z*.72));
	float lit=1.-smoothstep(1.8,10.,distance(world,diver));
	float ring=1.-smoothstep(0.,3.2,abs(length(world-celebration)-radius));
	float warm=smoothstep(-.13,.23,pigment.r-pigment.b);
	vec3 hue=mix(vec3(.07,.98,.95),vec3(1.,.28,.68),warm);
	hue=mix(hue,vec3(.48,.32,1.),.48+.46*cos(wave*.66));
	vec3 rock_color=pigment*vec3(.24,.33,.54)+vec3(.008,.023,.065);
	vec3 glow_color=hue*polyp*(.34+.84*pow(.5+.5*ripple,4.)+.72*lit+1.2*ring);
	rock_color+=vec3(.04,.32,.37)*(lit*.65+ring)*peak;
	return rock_color+glow_color;
}
