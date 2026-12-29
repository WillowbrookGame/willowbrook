shader_type spatial;
render_mode world_vertex_coords, cull_disabled, unshaded, fog_disabled, depth_draw_never;

// One moving waterline. The launch, ladder, buoy and diver all cross this plane.
uniform vec2 launch;
uniform bool platform=false;
uniform vec2 starboard;
uniform vec2 swimmer;
uniform float depth_t;
uniform float night=0.;
uniform float storm=0.;
varying vec3 sea;

void vertex() {
	VERTEX.y += 0.042*sin(1.4*VERTEX.z + 0.75*VERTEX.x + TIME*1.8)
		+ 0.025*cos(1.1*VERTEX.x - VERTEX.z - TIME*1.4);
	VERTEX.y += storm*.15*sin(VERTEX.z*1.1+VERTEX.x*.48+TIME*2.2);
	sea = VERTEX;
}

void fragment() {
	vec2 p = sea.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - sea);
	float dist = distance(p,CAMERA_POSITION_WORLD.xz);
	float near = 1.0 - smoothstep(12.0,42.0,dist);
	float swell = sin(p.x*.72 + p.y*.55 + TIME*1.8);
	float wave = sin(p.y*4.4 + 2.45*swell + TIME);
	float chop = sin(p.x*3.6 + 2.6*sin(p.y*2.8 - TIME) - 1.21*TIME);
	float sparkle = smoothstep(1.51,1.97,wave+chop)*near;
	vec2 rel = p - launch;
	vec2 local = vec2(dot(rel,starboard),dot(rel,vec2(-starboard.y,starboard.x)));
	float beam = 1.74 - 1.5*smoothstep(1.8,5.0,local.y);
	float hull = max(abs(local.x)-beam,abs(local.y)-4.74);
	float buoy = length(local-vec2(-3.42,-5.13))-.66;
	float edge = platform ? abs(length(local+vec2(0.,8.))-7.92) : min(abs(hull),abs(buoy));
	float foam = (1.0-smoothstep(.045,.27,edge+.07*wave))*(.65+.35*chop);
	if (CAMERA_POSITION_WORLD.y > 0.0) {
		vec3 ocean = mix(vec3(.02,.44,.68),vec3(.02,.82,.81),near+.06*swell);
		ocean += .032*near*(wave+chop);
		if(night>0.){
			vec3 dusk=mix(vec3(.07,.08,.22),vec3(.008,.15,.28),near);
			dusk+=vec3(.035,.062,.11)*near*(wave+chop)*.45;
			dusk+=vec3(.05,.59,.57)*exp(-length(p-swimmer)*.91);
			dusk+=vec3(.06,.44,.42)*foam;
			ocean=mix(ocean,dusk,night);
		}
		ocean=mix(ocean,ocean*vec3(.56,.52,.67)+vec3(.015,.025,.045),storm);
		foam=max(foam,storm*near*smoothstep(1.43,1.95,wave+chop));
		ALBEDO = mix(ocean,vec3(.91,1.,1.),max(foam,.86*sparkle));
		float close = 1.0-smoothstep(.45,2.3,length(p-swimmer));
		float clear = 1.-smoothstep(5.,9.,dist);
		ALPHA = min(1.,1.-clear*(.08+.47*close)+foam+.18*sparkle);
	} else {
		// At shallow sight angles the underside reflects water. Looking straight
		// up gives a brighter window, with the hull silhouetted against it.
		float window = smoothstep(.68,.86,-view.y+.035*chop);
		vec3 water = mix(vec3(.13,.74,.81),vec3(.03,.28,.49),depth_t);
		float angle = -19.*(view.x+.4*view.z)/max(.35,1.+view.y);
		float band = sin(angle+sin(angle*.63+TIME*.35)+TIME*.35);
		float rays = smoothstep(-.1,1.,band)*(.6+.4*sin(2.5*angle-TIME*.35));
		ALBEDO = water + vec3(.06,.20,.18)*window + .035*near*(swell+wave)
			+ vec3(.13,.25,.25)*rays + vec3(.55,.84,.82)*max(.50*sparkle,foam);
		if(night>0.){
			ALBEDO=mix(ALBEDO,mix(vec3(.025,.17,.31),vec3(.028,.044,.138),depth_t)
				+vec3(.025,.094,.15)*rays+.016*near*(swell+wave)
				+vec3(.08,.82,.98)*max(.42*sparkle,foam)+vec3(.02,.06,.11)*window,night);
		}
		ALBEDO *= mix(vec3(1.),vec3(.46,.54,.72),storm);
		ALPHA = (1.-.58*window)*(1.-smoothstep(22.,68.,dist));
	}
}
