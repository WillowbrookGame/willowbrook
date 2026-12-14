shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 coat : source_color;
uniform vec3 trim : source_color;
uniform vec3 spot : source_color;
uniform float gleam = 0.0;
uniform float gloss = 0.0;
varying float lit;

void vertex() {
	// Mask index lives in vertex alpha, never in the transparency pipeline.
	float a = COLOR.a;
	lit = a > 0.62 && a < 0.88 ? 1.0 : 0.0;
	vec3 c = COLOR.rgb;
	if (OUTPUT_IS_SRGB) c = pow(c,vec3(0.454545));
	if (a < 0.125) c = coat;
	else if (a < 0.375) c = trim;
	else if (a < 0.625) c = spot;
	COLOR=vec4(c,1.0);
}
void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	vec3 sun=normalize(vec3(-.44,.78,.51));
	float rim=pow(1.-abs(dot(n,VIEW)),3.);
	float light=.78+.31*dot(n,sun);
	float shine=pow(max(0.,dot(n,normalize(VIEW+sun))),18.);
	vec3 base=COLOR.rgb;
	vec3 sheen=vec3(1.,.97,.86)*shine*(.075+.33*gloss);
	ALBEDO=mix(base*light+sheen+rim*base*.29,base*(1.05+gleam),lit);
}
