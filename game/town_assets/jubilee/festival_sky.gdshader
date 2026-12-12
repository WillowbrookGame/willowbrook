shader_type sky;

// A painted gradient with a soft band of light at the horizon.
uniform vec3 horizon : source_color = vec3(1.0, 0.94, 0.82);
uniform vec3 zenith : source_color = vec3(0.11, 0.61, 0.94);

void sky() {
	float height = clamp(EYEDIR.y * 1.8, 0.0, 1.0);
	COLOR = mix(horizon, zenith, height * (2.0 - height));
}
