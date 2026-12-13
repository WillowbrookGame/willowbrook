shader_type spatial;
render_mode unshaded, cull_disabled;
varying float heat;
varying float height;
void vertex() {
	float seed = COLOR.r * 39.0;
	float t = TIME * 4.7 + seed;
	float h = VERTEX.y;
	float sway = sin(t + h*4.) + .45*sin(t*1.64 - h*7.);
	float lick = sin(t*1.67)+.62*sin(t*2.76);
	VERTEX.xz += h * vec2(.081*sway+.06,.062*cos(t*1.06+h*3.));
	VERTEX.y *= 1. + (lick*.12 + sin(TIME*6.2)*.05)*smoothstep(.02,.88,h);
	height = h;
	heat = .54*length(VERTEX.xz)+.52*h+.045*sway;
}
void fragment() {
	float v = heat + .053*sin(height*13. - TIME*8.);
	vec3 color = mix(vec3(1.,.98,.63),vec3(1.,.65,.052),smoothstep(.21,.52,v));
	color = mix(color,vec3(1.,.094,.014),smoothstep(.50,.93,v));
	ALBEDO = color;
}
