shader_type sky;
uniform float festival = 0.0;

void sky() {
	vec3 ray = EYEDIR;
	float h = max(0.0, ray.y);
	vec3 col = mix(vec3(.72,.47,.68),vec3(.19,.19,.47),smoothstep(-.08,.48,h));
	col = mix(col,vec3(.047,.066,.22),smoothstep(.36,1.,h));
	float d = distance(ray,normalize(vec3(.20,.39,-1.0)));
	col += vec3(.28,.19,.08)*exp(-7.*d);
	col = mix(col,vec3(1.,.956,.7),1.-smoothstep(.072,.074,d));
	if (h > .05) {
		vec2 grid = ray.xz/(h+.37)*148.;
		float star = fract(sin(dot(floor(grid),vec2(41.37,79.42)))*3671.13);
		float r = length(fract(grid)-.5);
		col += smoothstep(.98,1.,star)*(1.-smoothstep(.0,.18,r))*(.68+.32*sin(TIME+star*600.));
		float band = h-.4-.09*sin(ray.x*5.+TIME*.22)-.06*sin(ray.z*9.+TIME*.3);
		float glow = smoothstep(-.05,.03,band)*exp(-abs(band)*6.);
		col += mix(vec3(.03,.8,.61),vec3(.39,.11,.54),sin(ray.x*6.)*.5+.5)*glow*(.15+.79*festival);
	}
	COLOR = col;
}
