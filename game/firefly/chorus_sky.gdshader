shader_type canvas_item;
render_mode unshaded;
uniform float seconds;
uniform float bloom;
uniform float fade;
uniform vec3 accent : source_color = vec3(.1, .9, .8);
float rand(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898,78.233))) * 43758.5453);
}
void fragment() {
	vec2 p = UV;
	float t = seconds;
	float u = p.x * 5.0 + t * .41;
	float y = p.y + .10 * sin(u) + .08 * cos(1.81*u - t*.97);
	float ribbon = smoothstep(.04,.61,y)*(1.0-smoothstep(.4,.66,y));
	float rays = .43 + .26 * sin(u*14. + y + sin(u*9.)) + .21*cos(27.*u + y*3. + sin(u*11.));
	vec3 sky = mix(vec3(.014,.027,.105),vec3(.12,.055,.24),p.y);
	vec3 light = mix(vec3(.09,.36,.98),accent,.54+.44*sin(1.61*u));
	light = mix(light,vec3(.81,.24,.68),.5+.47*cos(.81*u - t*.25));
	sky += light * ribbon * (.21 + rays * .41) * (.64 + .36*bloom);
	vec2 grid = vec2(p.x*71.,p.y*44. + .34*t);
	float seed = rand(floor(grid));
	float star = (1.0-smoothstep(.01,.13,length(fract(grid)-.5))) * step(.89,seed);
	sky += star * (.61 + .32*sin(1.8*t + seed*81.));
	sky += vec3(.10,.29,.44) * bloom * (1.0-smoothstep(.0,.57,distance(p,vec2(.5,.43))));
	sky += vec3(.10,.04,.15) * smoothstep(.58,1.,p.y);
	float opacity = 1.0;
	COLOR = vec4(sky,opacity*fade);
}
