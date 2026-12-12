shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// A single lightweight surface per existing wall; the two sides of a
// partition always take their pattern from the room they face.
uniform int paper;
uniform int other_paper;
uniform int kind; // 0 wall, 1 plank floor, 2 view from the window
uniform vec3 center;
varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX + center;
	n = NORMAL;
}

float disc(vec2 st, float radius) {
	return 1.0 - smoothstep(radius-.012, radius+.012, length(st));
}

vec3 vista(vec2 q) {
	vec3 sky = mix(vec3(.95,.91,.70),vec3(.27,.68,.91), q.y*.78+.5);
	sky = mix(sky,vec3(1.,.91,.49),disc(q-vec2(.83,.38),.21));
	if(q.y < -.12 + .19*sin(q.x*2.6)) sky = vec3(.28,.63,.54);
	if(q.y < -.32 + .13*cos(q.x*2.3)) sky = vec3(.55,.76,.36);
	float tree = abs(fract(q.x*2.) - .5);
	if(q.y<.13-.93*tree && q.y>-.43 && q.x<-.6) sky=vec3(.08,.35,.28);
	if(q.y<-.53+.01*sin(42.*q.y+q.x)) sky=vec3(.25,.61,.74);
	if(abs(q.x)>1.605||abs(q.y)>.755) sky=vec3(1.,.94,.81);
	return sky;
}

vec3 oak(vec2 at) {
	at.y *= 2.65;
	at.x = at.x*.36 + mod(floor(at.y),3.)*.333;
	vec2 cell = fract(at);
	vec2 edge = abs(cell-.5);
	float seed = fract(dot(floor(at),vec2(.724,.429)));
	float grain = .025 * sin(cell.y*43.+2.*sin(cell.x*6.+seed*31.));
	vec3 color = vec3(.71,.41,.21) * (.91+.18*seed+grain);
	return color * (1.-.24*smoothstep(.48,.50,max(edge.y,(edge.x-.5)*5.+.5)));
}

vec3 pattern(int id,vec2 q) {
	vec3 base = vec3(.95,.84,.66);
	vec3 ink = vec3(1.,.96,.83);
	vec2 row = q * vec2(1.6,1.85);
	row.x += mod(floor(row.y),2.)*.5;
	vec2 tile = fract(row) - .5;
	float mark = 0.;
	if(id==1) {
		base=vec3(.18,.56,.67);
		float wave=q.y*3.+.20*cos(q.x*8.);
		mark=.5*smoothstep(.36,.43,abs(fract(wave)-.5));
	} else if(id==2) {
		base=vec3(.26,.56,.39);
		vec2 leaf = vec2(abs(tile.x)-.13,tile.y);
		mark = disc(vec2((leaf.x+leaf.y)*1.5,leaf.y-leaf.x),.21);
		mark += disc(vec2(tile.x*1.5,tile.y-.22),.095);
	} else if(id==3) {
		base=vec3(.97,.58,.16);
		vec2 tape=abs(fract(q*2.)-.5);
		mark=.33*step(.30,tape.x)+.33*step(.30,tape.y);
	} else if(id==4) {
		base=vec3(.094,.135,.33);
		ink=vec3(1.,.80,.32);
		vec2 t=abs(tile);
		mark=1.-smoothstep(.235,.27,max(t.x,t.y)+2.4*min(t.x,t.y));
		mark+=disc(t-vec2(.33,.29),.026);
	} else if(id==5) {
		base=vec3(.86,.39,.38);
		mark=max(disc(vec2(abs(tile.x)-.11,tile.y),.094),disc(vec2(tile.x,abs(tile.y)-.11),.094));
		if(length(tile)<.065) return vec3(1.,.68,.18);
	} else {
		mark=.26*step(.35,abs(fract(q.x*4.)-.5));
	}
	return mix(base,ink,mark*.86);
}

void fragment() {
	float x = abs(n.x) > .5 ? p.z : p.x;
	vec3 color;
	if(kind==1) {
		color = n.y>.5 ? oak(p.xz) : vec3(.32,.15,.08);
	} else if(kind==2) {
		color = vista(vec2(p.x,p.y-2.36));
	} else if(p.y<.13 || p.y>3.86 || abs(p.y-.91)<.06 || abs(n.y)>.5) {
		color=vec3(.98,.88,.69);
	} else if(p.y<.85) {
		color=mix(vec3(.75,.66,.53),vec3(.94,.85,.73),smoothstep(.025,.045,abs(fract(x*1.8)-.5)));
	} else {
		color=pattern(n.x>.5 ? other_paper : paper,vec2(x,p.y));
	}
	ALBEDO = color;
	ROUGHNESS = .95;
}
