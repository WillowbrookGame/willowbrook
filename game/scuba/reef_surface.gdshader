shader_type spatial;
render_mode world_vertex_coords, cull_disabled, unshaded, fog_disabled, depth_draw_never;

#include "res://game/scuba/reef_swell.gdshaderinc"

uniform vec4 charter = vec4(0.);
uniform float wash = 0.;
uniform bool open_sea = false;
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
	VERTEX.y += reef_height(VERTEX.xz,TIME);
	VERTEX.y += storm*.15*sin(VERTEX.z*1.1+VERTEX.x*.48+TIME*2.2);
	sea = VERTEX;
}

void fragment() {
	vec2 p = sea.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - sea);
	float dist = distance(p,CAMERA_POSITION_WORLD.xz);
	float near = 1.0 - smoothstep(12.0,42.0,dist);
	vec3 waves = reef_waves(p,TIME);
	float swell = waves.x;
	float wave = waves.y;
	float chop = waves.z;
	float sparkle = reef_glint(waves,near);
	vec2 rel = p - launch;
	vec2 local = vec2(dot(rel,starboard),dot(rel,vec2(-starboard.y,starboard.x)));
	float beam = 1.74 - 1.5*smoothstep(1.8,5.0,local.y);
	float hull = max(abs(local.x)-beam,abs(local.y)-4.74);
	float buoy = length(local-vec2(-3.42,-5.13))-.66;
	float edge = platform ? abs(length(local+vec2(0.,8.))-7.92) : min(abs(hull),abs(buoy));
	float foam = (1.0-smoothstep(.045,.27,edge+.07*wave))*(.65+.35*chop);
	// Reuse the existing waves and foam on both faces of the water.
	if (wash > 0.) {
		vec2 offset = p - charter.xy;
		float aft = -dot(offset, charter.zw) - 3.25;
		float side = abs(dot(offset, vec2(charter.w, -charter.z)));
		float ridge = abs(side - 1.28 - .29*aft + .13*wave);
		float trail = smoothstep(0.,.65,aft)*(1.-smoothstep(1.,8.,aft));
		float froth = 1.-smoothstep(.06,.53,ridge);
		foam = max(foam, wash*trail*froth*(.62+.25*chop));
	}
	if (CAMERA_POSITION_WORLD.y > 0.0) {
		float radius = length(p-swimmer);
		float glow = night>0. ? exp(-radius*.91) : 0.;
		vec3 ocean = reef_color(waves,near,night,glow,foam,storm);
		foam=max(foam,storm*near*smoothstep(1.43,1.95,wave+chop));
		ALBEDO = mix(ocean,vec3(.91,1.,1.),max(foam,.86*sparkle));
		float close = 1.0-smoothstep(.45,2.3,radius);
		float clear = 1.-smoothstep(5.,9.,dist);
		float through = clear*(.08+.47*close);
		if (open_sea) through=max(through,reef_window(radius,abs(view.y))*(.73-.22*sparkle));
		ALPHA = min(1.,1.-through+foam+.18*sparkle);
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
