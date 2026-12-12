shader_type spatial;
render_mode specular_disabled;

// In metres on the local XZ plane of the original paving boxes.
uniform int zone = 0;
uniform vec2 half_span;
uniform vec3 base : source_color;
uniform vec3 paint : source_color;
uniform vec3 chalk : source_color = vec3(1.0,0.94,0.79);
uniform sampler2D badge : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 pos;

void vertex() {
    pos = VERTEX.xz;
}

float mask(float d) {
    float aa = max(fwidth(d), 0.002);
    return 1.0 - smoothstep(-0.55*aa, 0.55*aa, d);
}

float panel(vec2 q, vec2 span, float radius) {
    vec2 v = abs(q) - span + radius;
    return length(max(v,vec2(0.0))) + min(max(v.x,v.y),0.0) - radius;
}

float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x+q.y)*q.z);
}

float arrows(vec2 p) {
    float v = p.y - abs(p.x)*.48;
    return mask(max(abs(p.x)-.68,min(abs(v+.46),abs(v))-.115));
}

void fragment() {
    vec2 p = pos;
    vec3 c = base;
    vec2 logo = vec2(10.0);
    float edge = -panel(p,half_span-0.12,1.6);
    if (zone == 4) {
        // Cedar boardwalk beneath the benches.
        vec2 plank = p / vec2(3.7,.31);
        plank.x += mod(floor(plank.y),3.0)*.33;
        c += (hash(floor(plank))-.5)*.072;
        vec2 gap = abs(fract(plank+.5)-.5)*vec2(3.7,.31);
        c *= 1.0-.22*mask(min(gap.x,gap.y)-.009);
    } else {
        if (zone != 0) {
            c = mix(paint,c,mask(.35-edge));
            c = mix(c,chalk,mask(abs(edge-.54)-.055));
        }
        if (zone == 1) {
            // Three approach lanes into the practice bank.
            vec2 lane = vec2(mod(p.x+1.5,3.0)-1.5,p.y);
            float stripes = max(abs(abs(lane.x)-1.46)-.04,max(abs(p.x)-4.55,abs(p.y-2.0)-6.5));
            c = mix(c,chalk,mask(stripes));
            c = mix(c,chalk,arrows(lane-vec2(0.0,5.6))*mask(abs(p.x)-4.3));
            c = mix(c,paint,mask(max(abs(p.x)-4.54,abs(p.y-8.4)-.22)));
        } else if (zone == 2) {
            // A centre stripe leads straight to the long rail.
            vec2 q = p - vec2(-.7,.5);
            float strip = panel(q,vec2(1.18,9.35),1.17);
            c = mix(c,paint,.67*mask(strip));
            c = mix(c,chalk,mask(abs(strip)-.055));
            c = mix(c,chalk,arrows(q-vec2(0,8.32)));
            c = mix(c,chalk,arrows(-q-vec2(0,8.32)));
            logo = (q-vec2(0,12.0))/3.9+.5;
        } else if (zone == 3) {
            float d = abs(length(p)-5.84);
            c = mix(c,chalk,mask(d-.072));
            c = mix(c,chalk,mask(max(abs(abs(p.x)-6.)-.65,abs(p.y)-.07)));
        } else if (zone == 5) {
            vec2 q = abs(p-vec2(-.25,-5.5));
            float street = panel(vec2(q.x-5.75,q.y),vec2(3.65,7.1),1.8);
            c = mix(c,paint,mask(street)*.84);
            c = mix(c,chalk,mask(abs(street+.26)-.06));
            c = mix(c,chalk,arrows(vec2(q.x-5.75,q.y-5.25)));
            float ring = length(p-vec2(-.5,7.5));
            c = mix(c,chalk,mask(abs(ring-4.)-.06));
            c = mix(c,paint,mask(abs(ring-4.34)-.16));
        } else if (zone == 6) {
            // Anchor the checkerboard to the plaza end of the entry path.
            float threshold = p.y + half_span.y - 1.08;
            vec2 square = floor(vec2(p.x,threshold)/.34);
            vec3 check = mix(chalk,paint,mod(square.x+square.y,2.0));
            c = mix(c,check,mask(max(abs(p.x)-3.06,abs(threshold)-.34)));
            c = mix(c,paint,mask(abs(abs(p.x)-3.57)-.07));
        }
        if (zone == 2) {
            vec4 stamp = texture(badge,logo);
            c = mix(c,stamp.rgb,stamp.a);
        }
        vec2 gap = abs(fract(p/3.2+.5)-.5)*3.2;
        c += (hash(floor(p/3.2))-.5)*.019;
        c *= 1.0-.145*mask(min(gap.x,gap.y)-.013);
        c += (hash(floor(p*30.0))-.5)*.026;
    }
    ALBEDO = c;
    ROUGHNESS = 1.0;
}
