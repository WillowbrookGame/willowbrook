shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D paving : filter_linear_mipmap, repeat_enable;
uniform vec3 before : source_color;
uniform vec3 after : source_color;
uniform vec3 haze : source_color;
uniform float offset;
uniform float boundary;
uniform float shore;
varying vec2 ground;
void vertex() {
	ground=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	vec2 p=vec2(abs(ground.x),ground.y-offset);
	vec3 mask=texture(paving,p*vec2(0.0833333,0.0416667)).rgb;
	float edge=1.0-smoothstep(5.4,7.3,p.x);
	// Sample the district at the scenery, not at the camera. Dry sand
	// separates the water from palms and the two neighbouring districts.
	float local=boundary-ground.y;
	vec3 tint=mix(before,after,smoothstep(-1.3,1.3,local));
	float water=smoothstep(1.6,2.3,local*shore)*smoothstep(6.58,7.12,p.x);
	vec3 land=tint*(0.99-0.23*mask.b-0.18*edge+0.16*(mask.r-0.84));
	if(water>0.01){
		float wave=sin(p.y*4.712+1.93*sin(p.x*1.7+TIME)+TIME);
		float foam=smoothstep(0.91,0.99,wave)*smoothstep(0.25,0.98,sin(p.x*2.7-p.y*1.57));
		vec3 sea=mix(vec3(0.15,0.87,0.83),vec3(0.11,0.58,0.85),smoothstep(6.0,20.0,p.x));
		land=mix(land,sea*(0.96-0.2*edge+0.052*wave)+vec3(0.42,0.48,0.31)*foam,water);
	}
	ALBEDO=mix(land,haze,smoothstep(11.0,76.0,length(ground)));
}
