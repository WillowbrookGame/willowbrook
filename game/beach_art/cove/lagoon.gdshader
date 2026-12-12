shader_type spatial;
render_mode unshaded, shadows_disabled;

// Two drifting samples of one small mipmapped noise tile. The surface stays
// exactly at the fishing waterline, including the wave crests and swash.
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
varying vec2 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = point;
	vec2 uv = p * vec2(.059,.139);
	float a = texture(ripples, uv + TIME * vec2(.015,-.028)).r;
	float b = texture(ripples, uv.yx * vec2(-.68,.44) + TIME * vec2(.021,.009)).r;
	float wave = a + b - 1.0;
	float range = length(CAMERA_POSITION_WORLD.xz - p);
	float detail = 1.0 - smoothstep(21.0,64.0,range);
	vec2 bank = max(abs(p - vec2(0.,21.)) - vec2(58.,21.), vec2(0.));
	float shore = length(bank);
	float depth = shore + wave * min(shore*.5, 2.8);
	vec3 sea = mix(vec3(.58,.94,.82),vec3(.055,.775,.757), smoothstep(0.,9.,depth));
	sea = mix(sea, vec3(.04,.53,.74), smoothstep(6.,34.,depth));
	sea = mix(sea, vec3(.135,.39,.67), smoothstep(31.,74.,depth));
	sea += vec3(.14,.15,.14) * (wave + .14) * detail;
	// Broken sun paths and scattered, short facets of reflected sky.
	float glint = smoothstep(.335,.52,wave) * smoothstep(.44,.63,a);
	float sliver = 1.0 - smoothstep(.0,.055,abs(wave-.26));
	sea += (vec3(.51,.47,.39)*glint + vec3(.06,.12,.09)*sliver) * detail;
	float path = abs((p.x-CAMERA_POSITION_WORLD.x) + .09*(p.y-CAMERA_POSITION_WORLD.z));
	sea += vec3(.63,.48,.29) * smoothstep(.05,.42,wave) *
		(1.0-smoothstep(1.,range*.18 + 1.1,path)) * smoothstep(1.,10.,CAMERA_POSITION_WORLD.z-p.y);
	float swash = shore - 1.18 - .43*sin(p.x*.51 + p.y*.23 + TIME) - .46*sin(TIME*1.56) + wave*.57;
	float foam = 1.0 - smoothstep(.035,.21,abs(swash));
	foam += (1.0-smoothstep(.06,.38,abs(swash-.55)))*smoothstep(.33,.75,b);
	sea = mix(sea, vec3(.96,1.,.95), clamp(foam,0.,1.));
	// Feather the deck shadows so fish still read along the edge of the pier.
	float beam = mix(2.2,3.25,smoothstep(22.,24.,-p.y));
	float under = max(abs(p.x-.32)-beam,-p.y-35.);
	float dock = max(abs(p.x-32.3)-mix(2.1,7.,smoothstep(5.,7.,-p.y)),-p.y-11.);
	float shade = 1.0-smoothstep(-.4,1.,min(under,dock)+wave*.45);
	sea *= 1.0-.34*shade*step(p.y,1.);
	ALBEDO = mix(sea,vec3(.77,.924,.955),smoothstep(57.,183.,range));
}
