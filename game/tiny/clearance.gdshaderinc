// Protect a tapered, rounded sightline from the chase camera to the rider.
// Keep the floor and everything beyond the player solid.
uniform vec3 subject = vec3(0., 0., 1000.);
bool covers_rider(vec3 pos, vec3 eye, vec2 pixel) {
	vec3 ray = eye - subject;
	vec3 delta = pos - subject;
	if (delta.z <= .24 || delta.y < .048 || delta.z >= ray.z) return false;
	float t = delta.z / max(ray.z, .01);
	vec2 offset = delta.xy - ray.xy * t;
	offset.y -= 1.08 * (1. - t);
	offset /= mix(vec2(1.58, 2.32), vec2(.43, .54), t);
	float d = dot(offset, offset);
	if (d < .73) return true;
	if (d > 1.) return false;
	float stipple = fract(52.982 * fract(dot(floor(pixel), vec2(.06711, .00584))));
	return d < .73 + .27 * stipple;
}
