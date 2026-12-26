shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec4 mist : source_color;
uniform bool garden;
uniform bool cave;
uniform bool sways;
uniform bool moving;
#include "clearance.gdshaderinc"
#include "insect.gdshaderinc"
varying vec3 world;

void vertex() {
	if (bug>0) VERTEX=articulate(VERTEX,UV);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	if (sways) {
		float sway = .65 * sin(TIME*1.53 + pos.z*.26) + .35 * sin(TIME*.88 + pos.x*.74);
		VERTEX.x += .0135 * VERTEX.y * VERTEX.y * sway;
	}
	world = sways ? (MODEL_MATRIX * vec4(VERTEX,1.)).xyz : pos;
	vec3 eye = CAMERA_POSITION_WORLD - pos;
	vec3 v = normalize(eye);
	vec3 c = COLOR.rgb;
	if (OUTPUT_IS_SRGB) c = max(1.055*pow(c,vec3(.4166667))-.055, vec3(0.));
	vec3 sun = vec3(-.523,.775,.347);
	float light = smoothstep(-.27,.9,dot(sun,n));
	float edge = 1.-abs(dot(n,v));
	float gleam = max(0.,dot(n, normalize(sun+v)));
	gleam *= gleam;
	gleam *= gleam;
	float base = moving ? 1. : smoothstep(-.37,1.86,pos.y);
	vec3 sky = mix(vec3(.46,.49,.72), vec3(.74,.81,.95), .5+.5*n.y);
	vec3 lit = c*mix(sky,vec3(1.16,1.09,.98),light);
	lit += vec3(1.,.95,.77)*(.106*gleam*gleam*gleam + .137*edge*edge);
	lit *= mix(vec3(.56,.58,.74),vec3(1.),base);
	if (garden) {
		lit *= .965+.066*sin(.76*pos.x+.45*pos.z+.28*pos.y);
		if(sways) lit *= 1.08;
		lit += smoothstep(.54,.95,dot(n,vec3(.36,.52,-.77)))*vec3(.21,.205,.061);
	}
	if (cave) {
		float amber = smoothstep(.73,1.,c.r)*smoothstep(.41,.79,c.g);
		lit = mix(lit*vec3(.82,.67,.95)+vec3(.039,.014,.069), c*1.26,amber);
	}
	float fog = .15*smoothstep(8.,25.,length(eye))+.82*smoothstep(19.,64.,length(eye));
	COLOR.rgb = mix(lit,mist.rgb, fog);
}
void fragment(){
	if (!moving && covers_rider(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	ALBEDO=COLOR.rgb;
}
