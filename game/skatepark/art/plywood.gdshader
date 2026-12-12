shader_type spatial;
render_mode specular_disabled;

// Local coordinates of the one-metre Mini Skate source meshes. The original
// palette UVs distinguish steel parts from timber even on curved rails.
uniform bool pipe = false;
uniform bool bank = false;
uniform bool flat_bottom = false;
uniform sampler2D scene : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D badge : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 edge : source_color;
uniform vec3 blue : source_color = vec3(.08,.22,.31);
uniform vec3 honey : source_color = vec3(.88,.625,.35);
uniform vec3 cream : source_color = vec3(1.0,.938,.76);
varying vec3 pos;
varying vec3 normal_local;
void vertex() {
    pos = VERTEX;
    normal_local = NORMAL;
}

void fragment() {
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
    if (!pipe && !flat_bottom && UV.x>.16) c = normal_local.y>.82 ? edge : blue;
    if (!flat_bottom && UV.x<.055) c = edge;
    if (flat_bottom) {
        float mark = abs(p.z)+abs(p.x)*.45;
        if (abs(mark-.117)<.016 && x<.19) c = cream;
        if (abs(mark-.167)<.015 && x<.19) c = edge;
    }
    ALBEDO = c;
    ROUGHNESS = .91;
}
