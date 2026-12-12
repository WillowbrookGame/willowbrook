shader_type sky;

void sky() {
	vec3 sun = normalize(vec3(.09,.263,-1.0));
	float r = distance(EYEDIR,sun);
	vec3 blue = mix(vec3(.77,.924,.955), vec3(.095,.52,.92), sqrt(clamp(EYEDIR.y*1.36,0.,1.)));
	blue += vec3(.43,.19,.036) * (1.0-smoothstep(0.,.49,r));
	COLOR = mix(blue,vec3(1.,.99,.84),1.0-smoothstep(.052,.056,r));
}
