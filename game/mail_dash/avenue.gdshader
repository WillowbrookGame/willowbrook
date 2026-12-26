shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D paving : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color;
uniform vec3 haze : source_color;
uniform vec3 kerb : source_color;
uniform vec3 line : source_color;
uniform float offset;
uniform float planks;
uniform float shade;
uniform float asphalt;
varying vec2 road;
void vertex() {
	road = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	float x = abs(road.x);
	float z = road.y-offset;
	vec3 tex = texture(paving, vec2(road.x/12.0+0.5,z/24.0)).rgb;
	float edge = smoothstep(3.45,3.99,x);
	float aa = min(0.12,0.004+0.65*fwidth(x));
	float face = mix(mix(tex.r,tex.g,planks),0.82+tex.g*0.04,asphalt);
	vec3 col = tint*(1.0+(face-0.84)*0.92);
	col *= 1.0 - 0.09*smoothstep(2.6,4.0,x);
	float gutter = smoothstep(3.71-aa,3.71+aa,x);
	float stripe = 1.0-smoothstep(0.035-aa,0.035+aa,abs(x-3.65));
	float join = abs(fract(z*0.5)-0.5);
	float studs = smoothstep(0.35,0.38,join)*(1.0-smoothstep(0.028-aa,0.028+aa,abs(x-3.84)));
	float dash = 1.0-smoothstep(0.045-aa,0.045+aa,abs(x-1.275));
	dash *= 1.0-smoothstep(0.245,0.27,abs(fract(z/3.0)-0.5));
	col = mix(col,kerb*(face+0.04),gutter);
	col = mix(col,line,max(max(stripe,studs),dash));
	col *= 1.0 - 0.32*edge;
	if(x>3.99) {
		float side = mix(1.0,0.84,smoothstep(0.47,0.495,join));
		col = mix(kerb*1.16,line,0.49)*side*(0.91+0.11*face);
		if(x<4.28) col = mix(line,kerb,step(0.5,fract(z/3.0)))*side;
	}
	col = mix(col,col*vec3(0.61,0.68,0.84)+vec3(0.015,0.022,0.05),tex.b*shade);
	ALBEDO = mix(col,haze,smoothstep(14.0,81.0,-road.y));
}
