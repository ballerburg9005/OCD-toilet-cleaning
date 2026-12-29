shader_type canvas_item;
render_mode unshaded;
uniform int mode=0;
void fragment(){
    vec2 p=(UV-0.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
    float radius=length(p);
    if(mode==1){
        float edge=smoothstep(0.39,0.50,radius);
        float glass=0.07+0.07*sin(UV.y*660.0);
        COLOR=vec4(0.015,0.045,0.035,max(edge*0.94,glass));
    }else if(mode==2){
        COLOR=vec4(0.20,0.015,0.26,smoothstep(0.35,0.91,radius)*0.46);
    }else if(mode==3){
        COLOR=vec4(0.015,0.035,0.13,smoothstep(0.35,0.95,radius)*0.5);
    }else COLOR=vec4(0.0);
}
