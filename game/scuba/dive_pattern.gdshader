shader_type spatial;
render_mode cull_disabled;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform bool aurora;
uniform bool fins;
varying vec3 part;

void vertex() {
	part = VERTEX;
}

void fragment() {
	vec3 color = texture(palette,UV).rgb;
	if (fins) {
		float blade = part.z - abs(part.x)*.76;
		float bars = step(.62,fract(blade*16.));
		color = aurora ? vec3(.27,.022,.60) : vec3(.94,.102,.015);
		if (blade > .065 && bars > .5 || abs(part.x) > .057)
			color = aurora ? vec3(1.,.12,.68) : vec3(1.,.65,.016);
		if (blade > .205) color = aurora ? vec3(.12,1.,.98) : vec3(1.,.94,.52);
	} else if (UV.y < .125 && UV.x > .5 && UV.x < .875) {
		// The suit has dedicated palette swatches. UV2 stays fixed to the cloth as joints bend.
		float x = abs(UV2.x);
		float y = UV2.y;
		if (aurora) {
			float wave = .5+.5*cos(93.*y+2.4*sin(35.*x+17.*y));
			color = mix(vec3(.055,.007,.23),vec3(.56,.044,.91),wave);
			color = mix(color,vec3(.13,1.,.91),smoothstep(.9,.99,wave));
			if (UV.x > .625) color = vec3(.14,.98,.90);
		} else {
			float stripe = cos(126.*y+33.*x+sin(83.*x));
			color = mix(vec3(1.,.20,.016),vec3(.028,.012,.041),smoothstep(.08,.26,stripe+.32*sin(65.*x)));
			if (UV.x > .625) color = vec3(1.,.69,.045);
		}
	}
	ALBEDO = color;
	ROUGHNESS = .76;
}
