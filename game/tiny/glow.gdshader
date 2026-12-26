shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_add;
#include "clearance.gdshaderinc"
varying float strength;
void vertex(){
	strength = smoothstep(-1.75,.5,subject.z - MODEL_MATRIX[3].z);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float s=max(0.,1.-dot(p,p));
	ALBEDO=COLOR.rgb;
	ALPHA=s*s*s*COLOR.a*strength;
}
