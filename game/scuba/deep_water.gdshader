shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform bool ink = false;
uniform bool membrane = false;
varying vec3 local;
void vertex(){
	local = VERTEX;
	if (ink) {
		VERTEX *= 1.0 + 0.085*sin(TIME*2.0+VERTEX.y*5.0+VERTEX.z*3.0);
	} else if (membrane) {
		VERTEX.y += 0.056*sin(VERTEX.x*2.0+TIME*2.3)+0.04*cos(VERTEX.z*3.0+TIME);
	}
}
void fragment(){
	float edge = pow(1.0-abs(dot(NORMAL,VIEW)),2.0);
	if (ink) {
		float cloud = sin(local.x*7.0+TIME)*cos(local.z*6.0+TIME*0.6)*sin(local.y*4.0+TIME);
		ALBEDO = mix(vec3(0.012,0.003,0.056),vec3(0.24,0.058,0.44),edge+0.12*cloud);
		ALPHA = (1.0-edge)*(0.83+0.16*cloud);
	} else {
		float glint = 0.5+0.5*cos(local.x*3.0+sin(local.z*3.0+TIME)*2.0+TIME);
		ALBEDO = mix(vec3(0.018,0.59,0.68),vec3(0.68,1.0,0.88),edge+0.29*glint);
		ALPHA = membrane ? 0.21+glint*0.22 : 0.09+edge*0.72;
	}
}
