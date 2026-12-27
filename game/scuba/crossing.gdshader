shader_type spatial;
render_mode unshaded;
uniform vec2 stern;
uniform bool night=false;
uniform vec2 heading;
varying vec2 uv;

void vertex() {
	uv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 offset = uv - stern;
	float back = -dot(offset, heading);
	float side = abs(dot(offset, vec2(-heading.y, heading.x)));
	float dist = length(uv - CAMERA_POSITION_WORLD.xz);
	float swell = sin(uv.x * 0.8 + uv.y + TIME * 1.3);
	float crest = sin(uv.y * 5.5 + 2.85 * swell + TIME);
	float chop = sin(uv.x * 2.9 + uv.y * 3.4 + 2.3 * sin(uv.x + uv.y * 1.42) - TIME * 2.6);
	float sparkle = smoothstep(1.44, 1.97, crest + chop);
	float near = 1.0 - smoothstep(12.0, 48.0, dist);
	vec3 sea = mix(vec3(0.03, 0.44, 0.68), vec3(0.04, 0.81, 0.80), near);
	sea += near * (vec3(0.1, 0.6, 0.65) * (swell * 0.09 + crest * 0.05) + 0.31 * sparkle);
	float wake = 1.0 - smoothstep(0.04, 0.54, abs(side - 1.12 - 0.31 * back + 0.17 * chop));
	wake += (0.34 + sparkle) * (1.0 - smoothstep(0.85, 1.6, side - 0.2 * back));
	wake *= smoothstep(-1.5, 0.0, back) * (1.0 - smoothstep(0.5, 11.5, back));
	sea = mix(sea, vec3(0.87, 1.0, 0.98), min(1.0, wake));
	ALBEDO = mix(sea, vec3(0.61, 0.85, 0.94), smoothstep(65.0, 169.0, dist));
	if(night){
		vec3 swells=mix(vec3(.063,.095,.25),vec3(.015,.21,.31),near);
		swells+=vec3(.026,.054,.1)*(crest*.44+chop*.56);
		swells+=vec3(.33,.58,.87)*sparkle*(.3+.7*near);
		ALBEDO=mix(swells,vec3(.22,1.,.91),min(1.,wake)) + vec3(.02,.35,.57)*exp(-side*.42)*near;
	}
}
