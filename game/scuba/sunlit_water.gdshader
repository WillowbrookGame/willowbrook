shader_type sky;
// The view up through the surface. The sky renders behind opaque terrain.
uniform vec3 horizon : source_color;
uniform vec3 surface : source_color;
uniform bool above_water = false;
uniform float storm = 0.;
uniform float moonlight = 0.;

void sky() {
	vec3 ray = EYEDIR;
	float up = smoothstep(-0.46, 0.60, ray.y);
	float phase = TIME * 0.35;
	float bearing = 19.0 * (ray.x + ray.z * 0.4) / max(0.35, 1.0 - ray.y);
	float band = sin(bearing + sin(bearing * 0.63 + phase) + phase);
	float light = smoothstep(-0.1, 1.0, band) * (0.6 + 0.4 * sin(2.5 * bearing - phase));
	vec2 p = ray.xz * 7.0 / max(ray.y, 0.08);
	float ripple = sin(p.x + 1.6 * sin(p.y + phase)) + sin(1.8 * p.y - phase);
	float foam = smoothstep(0.9, 1.9, ripple) * smoothstep(0.08, 0.55, ray.y);
	COLOR = mix(horizon, surface, up) + vec3(0.47, 0.92, 0.92) * (light * up * 0.22 + foam * 0.35);
	if (above_water) {
		COLOR = mix(vec3(.68,.92,1.),vec3(.11,.52,.9),smoothstep(0.,.54,ray.y));
	}
	if(moonlight>0.){
		vec3 lit;
		float altitude=max(0.,ray.y);
		if(above_water){
			float m=length(ray-normalize(vec3(.20,.16,-1.)));
			vec2 stars=ray.xy*140.0+ray.zz*21.0;
			float seed=fract(sin(dot(floor(stars),vec2(74.3,37.9)))*721.242);
			float star=step(.984,seed)*(1.-smoothstep(.018,.185,length(fract(stars)-.5)));
			vec3 blue=mix(vec3(.24,.24,.52),vec3(.015,.028,.13),smoothstep(0.,.54,altitude));
			float arc=ray.y-.13-.037*sin(5.*ray.x+TIME*.08+ray.z*4.);
			blue+=vec3(.04,.19,.21)*exp(-14.*abs(arc))*(.7+.3*sin(ray.x*43.+ray.z*31.));
			blue+=vec3(.63,.92,1.)*star*smoothstep(.01,.2,altitude)*(.77+.23*sin(seed*410.+TIME));
			blue+=vec3(.28,.59,.85)*exp(-m*10.);
			lit=mix(blue,vec3(.88,1.,.99),1.-smoothstep(.055,.057,m));
		}else{
			float angle=17.*(ray.x+ray.z*.4)/max(.35,1.-ray.y);
			float rays=sin(angle+sin(angle*.57+TIME*.28)+TIME*.35);
			lit=mix(horizon,surface,smoothstep(-.38,.88,ray.y))+vec3(.023,.084,.15)*altitude*rays*rays;
		}
		COLOR=mix(COLOR,lit,moonlight);
	}
	if(storm>0.){
		vec2 cloud=ray.xz/max(.15,ray.y+.22)*3.6+TIME*.28;
		float bank=sin(cloud.x+.7*sin(cloud.y))+cos(1.74*cloud.y+sin(cloud.x));
		vec3 gray=mix(vec3(.08,.14,.26),vec3(.39,.52,.63),.44+.16*bank);
		COLOR=mix(COLOR,above_water?gray*mix(1.,.38,moonlight):COLOR*vec3(.56,.59,.73),storm);
	}
}
