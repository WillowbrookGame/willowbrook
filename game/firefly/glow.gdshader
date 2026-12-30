shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float festival = 0.0;
uniform float firefly_light = 1.0;
uniform vec3 wheel = vec3(4., 6.47, -1.2);
uniform vec3 across = vec3(1.,0.,0.);
varying vec4 tint;
varying float spark;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.r*6.283;
	float speed = INSTANCE_CUSTOM.g;
	float t = TIME*speed;
	if (speed > 0.) {
		p += vec3(sin(t+phase),.44*sin(t*1.6+phase),cos(.7*t-phase))*.77;
	}
	if (INSTANCE_CUSTOM.a > .5) {
		// The swarm folds into a four-lobed butterfly above the turning wheel.
		float a = phase;
		float r = 1.75-.98*cos(4.*a)+.54*sin(a);
		vec3 wing = vec3(cos(a)*r*1.35,sin(a)*r,0.);
		float flap = .66+.51*sin(TIME*3.4);
		wing.z = abs(wing.x)*sin(flap);
		wing.x *= cos(flap);
		if (INSTANCE_CUSTOM.a > 1.5) {
			float s = INSTANCE_CUSTOM.r;
			if (s < .5) {
				wing = vec3(0.,s*3.6-.88,.24);
			} else {
				float u = fract(4.*s);
				wing = vec3((s < .75 ? -1. : 1.)*u*u*.65,.89+.85*u,.25);
			}
		}
		p = mix(p, wheel + across*wing.x + vec3(0.,wing.y+.34*sin(TIME*1.7),0.) + cross(across,vec3(0.,1.,0.))*wing.z,festival);
	}
	vec3 view = (VIEW_MATRIX*vec4(p,1.)).xyz;
	float flicker = speed>0. ? .61+.36*sin(t*2.5+phase*3.) : .84+.08*sin(TIME*2.6+phase);
	view.xy += VERTEX.xy*INSTANCE_CUSTOM.b*(.83+.25*flicker);
	POSITION = PROJECTION_MATRIX*vec4(view,1.);
	tint = vec4(COLOR.rgb,flicker);
	spark = speed;
}

void fragment() {
	vec2 uv = abs(UV-.5)*2.;
	float d = length(uv);
	float halo = pow(max(0.,1.-d),3.);
	float core = spark>0. ? 1.-smoothstep(.043,.10,d) : 0.;
	ALBEDO = tint.rgb*(halo*.63+core)+vec3(.92,.89,.61)*core;
	ALPHA = tint.a * (spark > 0. ? max(firefly_light,festival) : 1.);
}
