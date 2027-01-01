shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled;
#include "res://game/scuba/reef_swell.gdshaderinc"
uniform vec2 dry_pool = vec2(9000.);
uniform bool bay = false;
uniform float night = 0.;
varying vec3 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	if (all(lessThan(abs(world.xz-dry_pool),vec2(14.,18.)))) discard;
	// The existing bay has a separate owner during a ferry crossing.
	if (!bay && abs(world.x)<250. && world.z>58.75 && world.z<330.75) discard;
	vec2 delta = world.xz - vec2(-48.503626,287.23208);
	vec2 p = vec2(dot(delta,vec2(-.76604444,-.64278761)),dot(delta,vec2(.64278761,-.76604444)));
	float dist = distance(world,CAMERA_POSITION_WORLD);
	float detail = 1.-smoothstep(10.,40.,dist);
	vec3 waves = reef_waves(p,TIME);
	vec3 water = reef_color(waves,detail,night,0.,0.,0.);
	float glint = reef_glint(waves,detail);
	ALBEDO = water + vec3(.34,.24,.19)*glint*(1.-night);
	// Looking across water hides the far edge of the shelf. Keep the
	// clear view into nearby sand and the view up from underneath.
	float overhead = (CAMERA_POSITION_WORLD.y-world.y)/max(dist,.01);
	float clarity = overhead < 0. ? detail : reef_window(dist,overhead)*smoothstep(.42,.72,overhead);
	ALPHA = min(1.,mix(.99,.37,clarity)+.18*glint);
}
