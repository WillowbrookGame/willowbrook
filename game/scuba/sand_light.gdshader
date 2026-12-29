shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Project a moving lattice of sunlight onto the existing sand mesh.
uniform float night=0.;
varying vec2 bed;
varying float strength;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bed = world.xz * 2.25;
	strength = 0.09 + 0.21 * smoothstep(-17.0, -6.0, world.y);
}

void fragment() {
	float t = TIME * 0.61;
	vec2 wave = sin(bed.yx * 1.19 + vec2(t, -t));
	vec2 cell = sin(bed + wave + vec2(-t, t * 0.34));
	float line = 1.0 - smoothstep(0.0, 0.26, abs(cell.x + cell.y));
	ALBEDO = COLOR.rgb * mix(vec3(0.66, 0.84, 0.92), vec3(0.95, 0.96, 0.92), cell.y * 0.5 + 0.5);
	EMISSION = vec3(0.64, 0.98, 1.0) * line * strength;
	ALBEDO*=mix(vec3(1.),vec3(.31,.49,.76),night);
	EMISSION*=mix(vec3(1.),vec3(.05,.46,.61),night);
}
