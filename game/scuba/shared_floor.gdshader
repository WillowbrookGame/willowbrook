shader_type spatial;
render_mode unshaded, cull_disabled;
#include "reef_glow.gdshaderinc"

// One program on the shared route. The mode is constant for the whole draw.
// 0 = outer shelf, 1 = Reef sand, 2 = coral.
uniform int surface_kind = 0;
uniform float night = 0.;
varying vec3 floor_position;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	floor_position = surface_kind == 0 ? VERTEX : world;
	if (surface_kind == 2) {
		colony = light_polyps(world, COLOR.rgb);
	}
}

void fragment() {
	if (surface_kind == 0) {
		float depth = smoothstep(.4,12.,-floor_position.y);
		float bars = sin(floor_position.x*1.74+sin(floor_position.z*1.5+TIME*.5));
		float light = .95+.047*bars+.05*sin(floor_position.z*3.1+floor_position.x);
		vec3 sand = mix(COLOR.rgb*light,vec3(.035,.39,.51),.09+.79*depth);
		sand *= mix(vec3(1.),vec3(.18,.36,.66),night);
		ALBEDO = OUTPUT_IS_SRGB ? pow(sand,vec3(.4545)) : sand;
	} else if (surface_kind == 1) {
		// Match the moving lattice on the authored sand with a soft diffuse tint.
		vec2 bed = floor_position.xz * 2.25;
		float t = TIME * .61;
		vec2 wave = sin(bed.yx * 1.19 + vec2(t, -t));
		vec2 cell = sin(bed + wave + vec2(-t, t * .34));
		float line = 1. - smoothstep(0., .26, abs(cell.x + cell.y));
		float strength = .09 + .21 * smoothstep(-17., -6., floor_position.y);
		vec3 sand = COLOR.rgb * mix(vec3(.66,.84,.92), vec3(.95,.96,.92), cell.y * .5 + .5);
		ALBEDO = sand * vec3(.74,.81,.94) * mix(vec3(1.), vec3(.12,.26,.53), night);
		ALBEDO += vec3(.64,.98,1.) * line * (.27 * strength) * mix(vec3(1.), vec3(.05,.46,.61), night);
	} else {
		ALBEDO = mix(COLOR.rgb, colony, moonlight);
	}
}
