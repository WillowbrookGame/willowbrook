shader_type spatial;
render_mode unshaded,cull_disabled;
void vertex() {
	float r = length(VERTEX.xz);
	float phase = TIME*2.7 - r*2.1 + dot(VERTEX.xz,vec2(1.8,0.6));
	float bend = smoothstep(0.8,2.9,r);
	VERTEX.y += bend*(0.32*sin(phase)+0.12*cos(TIME*4.0-r));
	VERTEX.xz *= 1.0+0.094*bend*cos(phase);
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
