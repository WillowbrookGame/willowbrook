// Joints arrive in UV0 from art/tiny/bake.py. A shared stride phase keeps
// all three legs in a tripod in contact while the other three recover.
uniform int bug = 0;
uniform vec4 motion; // local animation time, gait, vertical speed, dash
uniform float gaze;
mat2 hinge(float a) {
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
vec3 articulate(vec3 p, vec2 joints) {
	int part=int(round(joints.x*32.0));
	float t=motion.x;
	float gait=motion.y;
	float flying=step(.65,abs(motion.z));
	float breath=sin(t*3.53)*.043;
	float cycle=t*(bug==2?12.0:18.0);
	float bob=breath+gait*.077*abs(sin(cycle));
	float side=sign(p.x);
	if (bug==3) bob+=.14+.093*sin(t*5.);
	if (bug==2) bob+=clamp(motion.z/46.,-.125,.19);
	if (part>=1 && part<=6) {
		int leg=(part-1)%3;
		float a=cycle+float((part-1)%2)*3.141593;
		float lift=max(0.,sin(a))*gait;
		float stroke=cos(a)*gait;
		float knee=1.-abs(2.*joints.y-1.);
		float foot=max(0.,2.*joints.y-1.);
		float fold=bug==3 ? .83 : flying;
		float wave=leg==0 ? pow(max(0.,sin(t*1.53+side*1.3)),6.)*(1.-gait) : 0.;
		p.z+=.31*stroke*(foot+.57*knee)+foot*(.49*fold-.31*wave);
		p.x+=side*(.106*lift*knee+foot*(-.33*fold+.27*wave*sin(t*14.)));
		p.y+=bob*(1.-foot)+(.29*lift+.28*fold+.82*wave)*foot;
		p.y+=knee*(.14*lift+.3*wave);
		if (bug==2 && leg==2) {
			p.y-=knee*clamp(motion.z*.064,-.22,.81);
			p.z+=foot*clamp(motion.z*.046,0.,.68);
		}
		return p;
	}
	if (part==10) {
		float blink=1.-smoothstep(.024,.10,abs(mod(t+.43,3.15)-.43));
		p.y=.86+(p.y-.86)*(1.-.93*blink);
	}
	if (part==12) {
		float h=max(0.,p.y-1.02);
		p.x+=side*h*.27*sin(t*6.5+side*1.2);
		p.z+=h*(.19*sin(t*9.4+side)+.39*gait);
	}
	if (part==10 || part==12 || part==13) {
		p.z+=.55;
		p.xz=hinge(gaze+.102*sin(t*2.09)*(1.-gait))*p.xz;
		p.z-=.55;
		p.y+=.047*cos(t*4.7)+.03*gait*sin(cycle);
	}
	if (part==15) {
		p.x+=.113*p.z*sin(t*6.-p.z*2.2);
		p.y+=.09*p.z*sin(t*4.4-p.z*1.4);
	}
	if (part==16 || part==17) {
		if (bug==1) p=vec3(0.,.58,0.)+motion.w*(p-vec3(0.,.58,0.));
		vec2 pivot=vec2(.21*side,.74);
		p.xy=pivot+hinge(side*(.17+.68*sin(t*42.+float(part)*1.77)))*(p.xy-pivot);
	}
	if (part==18 || part==19) {
		p.xz=hinge(side*(.42+.73*sin(t*8.+float(part)*.76)))*p.xz;
		p.xy=hinge(side*.155*sin(t*8.+float(part)*.87))*p.xy;
	}
	p.y+=bob;
	return p;
}
