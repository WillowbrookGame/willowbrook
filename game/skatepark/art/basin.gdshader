shader_type spatial;
render_mode specular_disabled;

uniform sampler2D badge : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 coping : source_color = vec3(.085,.227,.345);
uniform vec3 plaster : source_color = vec3(.235,.586,.65);
uniform vec3 foam : source_color = vec3(.98,.93,.765);
varying vec3 pos;

void vertex() {
    pos = VERTEX;
}

void fragment() {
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
    ALBEDO = c;
    ROUGHNESS = .91;
}
