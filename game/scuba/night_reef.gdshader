shader_type spatial;
render_mode unshaded,cull_disabled;
#include "reef_glow.gdshaderinc"

void vertex(){
	colony = light_polyps((MODEL_MATRIX*vec4(VERTEX,1.)).xyz, COLOR.rgb);
}

void fragment(){
	ALBEDO=mix(COLOR.rgb,colony,moonlight);
}
