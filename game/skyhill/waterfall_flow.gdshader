shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float motion = 0.0;
uniform int part = 0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float height = local_pos.y;
	float width = local_pos.z;
	if (part == 0) {
		// On the lip the streaks run outward; below it everything runs downward.
		float down = 9.08 - height + max(local_pos.x - 3.12, 0.0) * -1.0;
		float column = width + sin(down * .55 + width * 2.1) * .09;
		float main_stream = 0.5 + 0.5 * sin(column * 4.1 + sin(column * 1.7) * 2.0);
		float threads = pow(0.5 + 0.5 * sin(column * 13.1 + sin(column * 5.2)), 5.0);
		float slip = .65 + .35 * sin(down * 1.8 - motion * 8.0 + column * 4.2);
		float fast = .72 + .28 * sin(down * 3.5 - motion * 13.0 - column * 2.5);
		float breaking = smoothstep(12.6, 17.1, down);
		vec3 deep = vec3(.13, .40, .48);
		vec3 sheet = vec3(.29, .62, .67);
		vec3 whitewater = vec3(.89, .97, .96);
		vec3 face = mix(deep, sheet, main_stream * .85 + .12);
		face = mix(face, whitewater, threads * slip * .73 + breaking * fast * .44);
		ALBEDO = face;
	} else if (part == 1) {
		// The original pool is offset west of the curtain's impact.
		vec2 from_impact = vec2(local_pos.x - 3.05, local_pos.z * .80);
		float r = length(from_impact);
		float ripple = pow(.5 + .5 * sin(r * 5.1 - motion * 5.9), 7.0);
		float edge = smoothstep(.65, 1.0, length(local_pos.xz / vec2(7.8, 6.0)));
		float foam = (1.0 - smoothstep(.25, 4.5, r)) * .39 + (1.0 - smoothstep(.4, 6.8, r)) * ripple * .28;
		vec3 basin = mix(vec3(.11, .37, .42), vec3(.27, .55, .53), edge);
		ALBEDO = mix(basin, vec3(.85, .96, .93), foam);
	} else {
		float sparkle = .5 + .5 * sin(motion * 5.0 + height * 5.0 + width * 2.4);
		ALBEDO = mix(vec3(.59, .80, .79), vec3(.91, .98, .96), sparkle);
	}
}
