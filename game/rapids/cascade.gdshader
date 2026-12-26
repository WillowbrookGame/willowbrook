shader_type spatial;
render_mode cull_disabled, unshaded;

void vertex() {
	VERTEX.z += .045 * sin(19.0 * UV.x + 2.0 * TIME + 7.0 * UV.y);
}

void fragment() {
	float t = TIME * 1.9;
	float x = UV.x * 24.0 + .11*sin(21.*UV.y-t);
	float lane = floor(x);
	float fall = UV.y - t * (.77 + .14*cos(lane));
	float stream = smoothstep(.28,.49,abs(fract(x)-.5));
	float ripple = .54 + .21*sin(lane*2.71) + .12*sin(12.0*fall);
	float streak = smoothstep(.64,.97,sin(10.*fall+lane*3.21))*stream;
	float foam = smoothstep(.81,.995,UV.y+.06*cos(x*2.13-t*5.))
		+ 1.-smoothstep(.015,.156,UV.y);
	vec3 blue = mix(vec3(.012,.24,.81),vec3(.15,.97,1.),ripple);
	ALBEDO = mix(blue,vec3(.91,1.,1.),clamp(streak*.75+foam+.28*stream,0.,1.));
}
