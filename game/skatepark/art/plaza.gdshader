shader_type spatial;
// The sun is directional. Interpolate lighting across the mesh while keeping
// paint, seams, decals and the shadow map at fragment resolution.
render_mode specular_disabled, vertex_lighting;

uniform sampler2D badge : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Surface values match ParkArt.Surface. This branch is uniform per draw.
uniform int surface : hint_enum("Plaza", "Ramp", "Basin") = 0;
const int RAMP = 1;
const int BASIN = 2;
varying vec3 pos;
varying vec3 normal_local;

void vertex() {
    pos = VERTEX;
    normal_local = NORMAL;
}

// In metres on the local XZ plane of the original paving boxes.
uniform int zone = 0;
uniform vec2 half_span;
uniform vec3 base : source_color;
uniform vec3 paint : source_color;
uniform vec3 chalk : source_color = vec3(1.0,0.94,0.79);

// Local coordinates of the one-metre Mini Skate source meshes. The original
// palette UVs distinguish steel parts from timber even on curved rails.
uniform bool pipe = false;
uniform bool bank = false;
uniform bool flat_bottom = false;
uniform sampler2D scene : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 edge : source_color;
uniform vec3 blue : source_color = vec3(.08,.22,.31);
uniform vec3 honey : source_color = vec3(.88,.625,.35);
uniform vec3 cream : source_color = vec3(1.0,.938,.76);

uniform vec3 coping : source_color = vec3(.085,.227,.345);
uniform vec3 plaster : source_color = vec3(.235,.586,.65);
uniform vec3 foam : source_color = vec3(.98,.93,.765);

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

vec3 plaza_color() {
    vec2 p = pos.xz;
    vec3 c = base;
    vec2 logo = vec2(10.0);
    float border = -panel(p,half_span-0.12,1.6);
    if (zone == 4) {
        // Cedar boardwalk beneath the benches.
        vec2 plank = p / vec2(3.7,.31);
        plank.x += mod(floor(plank.y),3.0)*.33;
        c += (hash(floor(plank))-.5)*.072;
        vec2 gap = abs(fract(plank+.5)-.5)*vec2(3.7,.31);
        c *= 1.0-.22*mask(min(gap.x,gap.y)-.009);
    } else {
        if (zone != 0) {
            c = mix(paint,c,mask(.35-border));
            c = mix(c,chalk,mask(abs(border-.54)-.055));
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
    return c;
}

vec3 plywood_color(vec2 uv) {
    vec3 p = flat_bottom ? pos/8.0 : pos;
    float x = abs(p.x);
    float run = flat_bottom ? p.z : (p.z-p.y*.52);
    vec2 panel = vec2(p.x*4.0,run*8.);
    panel.x += mod(floor(panel.y),2.)*.5;
    vec2 seam = abs(fract(panel+.5)-.5);
    float dist = min(seam.x*2.,seam.y);
    float aa = max(fwidth(dist),.001);
    float tint = fract(dot(floor(panel),vec2(.412,.735)));
    vec3 c = honey + (tint-.5)*.052 - .115*(1.-smoothstep(.006-aa,.006+aa,dist));
    float edge_at = pipe || flat_bottom ? .45 : .39;
    if (x > edge_at) c = blue;
    if (x > edge_at-.034 && x < edge_at-.014) c = edge;
    if (x > edge_at-.055 && x < edge_at-.044) c = cream;

    if (abs(normal_local.x)>.92 || normal_local.z<-.92) {
        // Screen-printed waves and speed stripes on the cheek panels.
        float s = p.z + p.y*.8;
        c = blue;
        if (s>-.16 && s<.02) c = edge;
        if (s>-.066 && s<-.044) c = cream;
        if (s>.06 && s<.094) c = honey;
        if (p.y<.026) c = blue;
    }
    if ((bank || pipe) && !flat_bottom) {
        vec4 sticker = texture(badge,vec2(p.z+.307,p.y-(pipe?.202:.146)) *
                              vec2(sign(normal_local.x),-1.0)/(pipe?.275:.217)+.5);
        if (abs(normal_local.x)>.92 && pipe) c = mix(c,sticker.rgb,sticker.a);
        vec3 print_color = texture(scene,vec2(.5-p.x,1.-p.y/.30)).rgb;
        if (normal_local.z<-.92) {
            c = print_color;
            if (bank) {
                float track = .318 - p.y - abs(p.x)*.36;
                c = blue;
                if (abs(track-.084)<.036) c = edge;
                if (abs(track-.162)<.017) c = cream;
            }
        }
        if (pipe && p.z<-.136 && p.z>-.298 && p.y>.322 && abs(normal_local.x)<.9) c = blue;
        if (bank && normal_local.y>.6 && p.z>.01 && x<.39) {
            vec4 sun = texture(badge,vec2(p.x/.33,(p.z-.24)/.283)+.5);
            c = mix(c,sun.rgb,sun.a);
        }
    }
    if (!pipe && !flat_bottom && uv.x>.16) c = normal_local.y>.82 ? edge : blue;
    if (!flat_bottom && uv.x<.055) c = edge;
    if (flat_bottom) {
        float mark = abs(p.z)+abs(p.x)*.45;
        if (abs(mark-.117)<.016 && x<.19) c = cream;
        if (abs(mark-.167)<.015 && x<.19) c = edge;
    }
    return c;
}

vec3 basin_color() {
    float h = -pos.y;
    vec2 uv = (pos.xz+vec2(.7,1.55))/8.1+.5;
    vec4 art = texture(badge,uv);
    vec3 c = mix(plaster,foam,.46*smoothstep(1.15,3.8,h));
    c = mix(c,art.rgb,art.a);
    if (h<.83) {
        // A continuous double row of tiles tapers out at the walk-out.
        float tile = atan(pos.z/1.35,pos.x)*18.46197;
        float row = (h-.09)*3.2;
        vec3 check = mix(coping,foam,mod(floor(tile)+floor(row),2.));
        vec3 band = h>.09 && h<.715 ? check : coping;
        c = mix(c,band,1.-smoothstep(7.7,9.9,pos.z));
    }
    // Point back out of the bowl where the checkered coping stops.
    vec2 exit_lane = pos.xz-vec2(1.55,11.3);
    float v = exit_lane.y+abs(exit_lane.x)*.54;
    if (abs(exit_lane.x)<1.25 && min(abs(v),abs(v-.72))<.18) c = foam;
    return c;
}

void fragment() {
    ROUGHNESS = .91;
    if (surface == RAMP) {
        ALBEDO = plywood_color(UV);
    } else if (surface == BASIN) {
        ALBEDO = basin_color();
    } else {
        ALBEDO = plaza_color();
        ROUGHNESS = 1.0;
    }
}
