shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform int surface_style; // 0 terrazzo floor, 1 woven runner, 2 Village Green glass, 3 ceiling boards, 4 entry doors
varying vec3 local_point;
void vertex() { local_point = VERTEX; }

float noise_cell(vec2 at) {
	return fract(sin(dot(at,vec2(127.1,311.7))) * 43758.5453);
}

vec3 terrazzo(vec2 at) {
	vec2 tile = at/.73 + .5;
	vec2 f = fract(tile);
	float seed = noise_cell(floor(tile));
	vec3 base = mix(vec3(.52,.396,.27),vec3(.69,.555,.395),seed*.76+.18);
	float vein = .022 * sin(f.x*21. + sin(f.y*13.) + seed);
	vec2 fleck = at * 10.;
	float speckle = distance(fract(fleck),vec2(.54,.46));
	float soften = max(.028,length(fwidth(fleck))*.65);
	if(noise_cell(floor(fleck))>.69)
		base = mix(base,vec3(.81,.70,.54),(1.0-smoothstep(.09,.13+soften,speckle))*.29);
	float line = smoothstep(.006,.014,min(min(f.x,1.-f.x),min(f.y,1.-f.y)));
	return mix(vec3(.502,.409,.314),base+vec3(vein),line);
}

vec3 runner(vec2 at) {
	vec3 base = vec3(.105,.31,.278);
	float band = abs(at.x);
	if(band>1.38) base = vec3(.665,.446,.169);
	if(band>1.42) base = vec3(.06,.215,.185);
	vec2 pattern = abs(fract(at * vec2(1.32,1.25))-.5);
	float diamond = smoothstep(.235,.275,pattern.x+pattern.y);
	base += .049 * (1.-diamond);
	return base * (.967+.033*sin(at.x*73.)*sin(at.y*66.));
}

vec3 glass(vec2 p) {
	vec3 color = mix(vec3(.48,.72,.75),vec3(.85,.86,.67),p.y*.86);
	float sun=length(p-vec2(.70,.25));
	color = mix(color,vec3(.99,.94,.67),1.-smoothstep(.125,.132,sun));
	if(p.y>.60+.08*sin(p.x*6.)) color=vec3(.42,.65,.49);
	if(p.y>.72+.075*cos(p.x*7.)) color=vec3(.58,.71,.43);
	if(p.y>.895+.025*sin(p.x*4.)) color=vec3(.38,.62,.64);
	float tree=abs(fract(p.x*5.1)-.5);
	if(p.x<.57 && p.y>.58+tree*.32 && p.y<.82) color=vec3(.25,.54,.42);
	float shine=abs((p.x+p.y*.26)-.12);
	return mix(color,vec3(.93,.96,.87),.22*(1.-smoothstep(.018,.041,shine)));
}

vec3 doors(vec2 p) {
	vec2 leaf = vec2(fract(p.x*2.),p.y);
	vec3 cedar = vec3(.245,.408,.320);
	vec3 deep = vec3(.094,.22,.187);
	vec3 brass = vec3(.822,.578,.23);
	float edge=min(min(leaf.x,1.-leaf.x),min(leaf.y,1.-leaf.y));
	vec3 color = mix(deep,cedar,smoothstep(.022,.046,edge));
	color *= .967+.028*sin(leaf.x*120. + cos(p.y*15.));
	vec2 glass_d=abs(leaf-vec2(.5,.33));
	if(glass_d.x<.339&&glass_d.y<.19) color=deep;
	if(glass_d.x<.298&&glass_d.y<.165) {
		vec3 view=glass(vec2(leaf.x,leaf.y));
		color=mix(view*.80,vec3(.20,.39,.37),.41);
		if(abs(leaf.y-.34)<.007) color=vec3(.79,.75,.58);
	}
	vec2 inset=abs(leaf-vec2(.5,.766));
	if(inset.x<.342&&inset.y<.153) color=deep;
	if(inset.x<.301&&inset.y<.126) color=cedar*.83;
	vec2 grip=abs(vec2(abs(p.x-.5),p.y)-vec2(.067,.613));
	if(grip.x<.020 && grip.y<.048) color=deep;
	if(grip.x<.010 && grip.y<.038) color=brass;
	return color;
}

void fragment() {
	vec3 color;
	if(surface_style==0) color = terrazzo(local_point.xz);
	else if(surface_style==1) color = runner(local_point.xz);
	else if(surface_style==2) color = glass(UV);
	else if(surface_style==4) color = doors(UV);
	else {
		float seam = smoothstep(.446,.482,abs(fract(local_point.x*2.5)-.5));
		color = mix(vec3(.89,.82,.68),vec3(.69,.61,.50),seam*.52);
	}
	ALBEDO = color;
	ROUGHNESS = .94;
	if(surface_style==2) EMISSION = color*.15;
}
