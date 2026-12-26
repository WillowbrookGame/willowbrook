shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float beat;
void vertex(){
	float t = beat + INSTANCE_CUSTOM.a;
	if(COLOR.a<.32){
		VERTEX.y += (abs(VERTEX.x)-.21)*(.32+.88*sin(t*36.));
	} else if(COLOR.a<.7){
		COLOR.rgb *= mix(INSTANCE_CUSTOM.rgb,vec3(1.),.24+.21*sin(t*6.));
	}
}
void fragment(){
	ALBEDO = COLOR.rgb;
}
