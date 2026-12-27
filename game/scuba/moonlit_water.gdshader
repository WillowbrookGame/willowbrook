shader_type sky;
uniform vec3 horizon : source_color;
uniform vec3 surface : source_color;
uniform bool above_water = false;
uniform float storm = 0.;
uniform vec3 moon = vec3(0.20,0.16,-1.0);

void sky(){
	vec3 ray=EYEDIR;
	float up=max(0.,ray.y);
	if(above_water){
		float m=length(ray-normalize(moon));
		vec2 p=ray.xy*140.0+ray.zz*21.0;
		float seed=fract(sin(dot(floor(p),vec2(74.3,37.9)))*721.242);
		float star=step(.984,seed)*(1.-smoothstep(.018,.185,length(fract(p)-.5)));
		vec3 blue=mix(vec3(.24,.24,.52),vec3(.015,.028,.13),smoothstep(0.,.54,up));
		float arc=ray.y-.13-.037*sin(5.*ray.x+TIME*.08+ray.z*4.);
		blue+=vec3(.04,.19,.21)*exp(-14.*abs(arc))*(.7+.3*sin(ray.x*43.+ray.z*31.));
		blue+=vec3(.63,.92,1.)*star*smoothstep(.01,.2,up)*(.77+.23*sin(seed*410.+TIME));
		blue+=vec3(.28,.59,.85)*exp(-m*10.);
		COLOR=mix(blue,vec3(.88,1.,.99),1.-smoothstep(.055,.057,m));
	}else{
		float angle=17.*(ray.x+ray.z*.4)/max(.35,1.-ray.y);
		float rays=sin(angle+sin(angle*.57+TIME*.28)+TIME*.35);
		COLOR=mix(horizon,surface,smoothstep(-.38,.88,ray.y))+vec3(.023,.084,.15)*up*rays*rays;
	}
	if(storm>0.){
		vec2 cloud=ray.xz/max(.15,ray.y+.22)*3.6+TIME*.28;
		float bank=sin(cloud.x+.7*sin(cloud.y))+cos(1.74*cloud.y+sin(cloud.x));
		vec3 gray=mix(vec3(.08,.14,.26),vec3(.39,.52,.63),.44+.16*bank);
		COLOR=mix(COLOR,above_water?gray*.38:COLOR*vec3(.56,.59,.73),storm);
	}
}
