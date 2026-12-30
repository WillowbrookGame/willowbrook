shader_type sky;

// A painted gradient with a soft band of light at the horizon.
uniform vec3 horizon : source_color = vec3(1.0, 0.94, 0.82);
uniform vec3 zenith : source_color = vec3(0.11, 0.61, 0.94);
uniform float moonlight = 0.0;

void sky() {
	float height = clamp(EYEDIR.y * 1.8, 0.0, 1.0);
	COLOR = mix(horizon, zenith, height * (2.0 - height));
	if (moonlight > 0.001 && EYEDIR.y > 0.0) {
		vec3 ray = EYEDIR;
		float d = distance(ray, normalize(vec3(.28,.245,-1.)));
		float disk = 1.0 - smoothstep(.053,.056,d);
		vec2 cell = ray.xz * (73.0 / (.38 + ray.y));
		float seed = fract(sin(dot(floor(cell),vec2(23.17,91.52)))*2147.15);
		float stars = smoothstep(.965,1.,seed)*(1.-smoothstep(.01,.14,length(fract(cell)-.5)));
		float night = smoothstep(.45,1.,moonlight)*smoothstep(.01,.19,ray.y);
		COLOR += vec3(.64,.8,1.) * night * (.2*exp(-8.*d)+stars*.8);
		COLOR = mix(COLOR,vec3(.94,.98,1.),disk*night);
	}
}
