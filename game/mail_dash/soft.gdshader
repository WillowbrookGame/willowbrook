shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;
uniform bool sparkle;
uniform vec3 tint : source_color;
uniform float night;
void fragment() {
	vec2 p = abs(UV*2.0-1.0);
	float r=dot(p,p);
	if (sparkle) {
		float star = 1.0 - smoothstep(0.13,0.34,min(p.x,p.y)*3.1+max(p.x,p.y)*0.46);
		ALBEDO = tint;
		ALPHA = min(1.0, star+night*0.55*(1.0-smoothstep(0.0,1.0,r)));
	} else {
		ALBEDO=vec3(0.12,0.055,0.22);
		ALPHA=0.35*(1.0-smoothstep(0.04,0.94,r))+0.18*(1.0-smoothstep(0.02,0.34,r));
	}
}
