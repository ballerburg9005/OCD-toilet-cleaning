shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D surface : filter_linear, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.07,0.34,0.36);
uniform vec2 extent = vec2(0.695,0.543);
uniform float resolution = 192.0;
varying float speed;
varying vec2 fluid_uv;
void vertex(){
    fluid_uv=UV;
    vec4 h=texture(surface,UV);
    VERTEX.y=h.x;
    vec2 e=vec2(1.0/resolution);
    float dx=(texture(surface,UV+vec2(e.x,0)).x-texture(surface,UV-vec2(e.x,0)).x)/(2.0*extent.x*e.x);
    float dz=(texture(surface,UV+vec2(0,e.y)).x-texture(surface,UV-vec2(0,e.y)).x)/(2.0*extent.y*e.y);
    NORMAL=normalize(vec3(-clamp(dx,-2.5,2.5),1.0,-clamp(dz,-2.5,2.5)));
    speed=h.z;
}
void fragment(){
    vec4 f=texture(surface,fluid_uv);
    if(f.y<0.3)discard;
    float foam=smoothstep(0.65,1.65,speed);
    vec3 n=normalize(NORMAL);
    float fresnel=pow(1.0-abs(dot(normalize(VIEW),n)),4.0);
    vec2 offset=n.xy*0.018*(1.0-foam);
    vec3 refracted=textureLod(screen_tex,SCREEN_UV+offset,0.2).rgb;
    vec3 water_tint=mix(tint,vec3(0.42,0.29,0.12),clamp(f.w,0.0,1.0)*0.6);
    ALBEDO=mix(mix(refracted,water_tint,0.20+0.20*f.w),vec3(0.82,0.94,0.91),foam*0.62);
    METALLIC=0.05;
    ROUGHNESS=mix(0.055,0.38,foam);
    SPECULAR=0.86;
    ALPHA=clamp(0.48+fresnel*0.36+foam*0.22,0.0,0.97);
}
