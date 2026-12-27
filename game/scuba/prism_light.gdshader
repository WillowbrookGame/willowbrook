shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform bool glow = false;

void vertex() {
	if (glow) {
		float w = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz*w,0.0),
			vec4(INV_VIEW_MATRIX[1].xyz*w,0.0),vec4(INV_VIEW_MATRIX[2].xyz*w,0.0),MODEL_MATRIX[3]);
	}
}

void fragment() {
	float fade = smoothstep(.5,1.9,length(VERTEX)) * (1.0-smoothstep(22.,44.,length(VERTEX)));
	float brightness;
	if (glow) {
		vec2 p = UV * 2.0 - 1.0;
		float radius = length(p);
		float star = exp(-abs(p.x*p.y)*95.) * .38;
		brightness = pow(max(0.,1.-radius),2.6)*(.68+.09*sin(TIME*3.))+star*max(0.,1.-radius);
	} else {
		float ridge = pow(abs(dot(normalize(NORMAL),VIEW)),4.0);
		float spark = pow(.5+.5*cos(UV.y*26.+TIME*8.),10.0);
		brightness = (.12+.21*spark)*ridge;
	}
	ALBEDO = tint.rgb;
	ALPHA = fade*brightness;
}
