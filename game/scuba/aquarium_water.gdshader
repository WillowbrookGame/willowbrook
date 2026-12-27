shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int lamp = 0;

void fragment() {
	vec2 p = vec2(UV.x,1.0-UV.y);
	float t = TIME * .38;
	float ripple = sin(p.x*48.0+t*2.0)+sin(p.x*71.0-t);
	float ray = p.x - p.y*.18 + .009*sin(p.y*4.0+t) + .016*sin(p.x*13.0-t);
	float sun = pow(max(0.0,sin(ray*22.0+t*.24)),4.0)*.15+
				pow(max(0.0,sin(ray*73.0-t*.36)),8.0)*.085;
	vec3 water = mix(vec3(.011,.113,.26),vec3(.02,.69,.72),pow(p.y,1.9));
	if (lamp==1) water = mix(vec3(.09,.025,.19),vec3(1.,.42,.22),pow(p.y,1.55));
	if (lamp==2) water = mix(vec3(.009,.014,.09),vec3(.23,.18,.85),pow(p.y,1.4));
	water += vec3(.52,.94,1.0)*sun*(.25+p.y*.8);
	water += .11*vec3(.62,.96,1.0)*smoothstep(.78,1.,p.y)*ripple;
	for (int i=0;i<3;i++) {
		float a = float(i);
		float x = p.x*22.0+a*51.0;
		float height = .38-.067*a+.056*sin(x)+.048*sin(x*2.3)+.033*sin(x*4.)+.021*sin(x*13.);
		water=mix(water,vec3(.012,.134-a*.032,.224-a*.045),.7*(1.0-smoothstep(height,height+.01,p.y)));
	}
	if (lamp==3) {
		water = mix(vec3(.01,.055,.10),vec3(.22,.93,.57),p.y*p.y)+vec3(.95,1.,.49)*sun;
		for (int i=0;i<2;i++) {
			float layer = float(i);
			float sway = .10*p.y*sin(6.*p.y+t+layer);
			float row = p.x*(9.+3.*layer)+sway+layer*.47;
			float h = .63+.34*cos(floor(row)*4.2+layer);
			float x = fract(row)-.5;
			float y = p.y/h;
			float leaf = fract(6.*y-.43*abs(x)+step(0.,x)*.5);
			float blade = (1.-smoothstep(.42,.49,abs(x)+.3*y))*(1.-smoothstep(.03,.18,abs(leaf-.5)));
			float stem = 1.-smoothstep(.014,.046,abs(x));
			water = mix(water,vec3(.008,.27-layer*.16,.18-layer*.08),max(blade,stem)*(1.-smoothstep(.87,1.,y)));
		}
	}
	if (lamp==4) {
		water = mix(vec3(.009,.008,.08),vec3(.19,.05,.51),p.y);
		water += vec3(.12,.72,.85)*exp(-12.*abs(p.y-.69-.14*sin(8.*p.x+t)))*(.4+sun);
		vec2 grid = p*vec2(26.,12.);
		float seed = fract(sin(dot(floor(grid),vec2(13.7,78.3)))*812.77);
		vec2 star = abs(fract(grid)-.25-.5*vec2(seed,fract(seed*17.)));
		float glow = .56+.43*sin(t*5.+seed*30.);
		water += vec3(.66,.94,1.)*glow*(1.-smoothstep(.013,.135,length(star))) * step(.46,seed);
		water += glow*step(.9,seed)*max(0.,1.-length(star)*4.-min(star.x,star.y)*27.);
	}
	ALBEDO = water;
}
