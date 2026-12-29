shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;
uniform sampler2D droplets : filter_nearest, repeat_disable;
uniform int texture_size=128;
uniform float particle_radius=0.009;
varying float live;
varying float speed;
void vertex(){
    int idx=INSTANCE_ID;
    vec4 p=texelFetch(droplets,ivec2(idx%texture_size,idx/texture_size),0);
    live=step(0.001,p.w);speed=p.w;
    vec3 bill=INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y;
    VERTEX=p.xyz+bill*particle_radius*(1.0+speed*0.25);
    if(live<0.5)VERTEX=vec3(0,-100,0);
}
void fragment(){
    vec2 d=(UV-0.5)*2.0;
    float rr=dot(d,d);
    if(live<0.5||rr>1.0)discard;
    float edge=sqrt(max(0.0,1.0-rr));
    float spec=pow(max(0.0,1.0-length(d-vec2(-0.25,-0.27))),12.0);
    ALBEDO=mix(vec3(0.42,0.65,0.72),vec3(0.95),spec);
    ALPHA=edge*0.52+spec*0.28;
}
