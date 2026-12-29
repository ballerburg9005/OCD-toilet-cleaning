shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 base_color : source_color=vec3(0.13,0.06,0.19);
uniform vec3 accent : source_color=vec3(0.70,0.31,0.98);
uniform int theme=0;
varying vec3 wp;
varying vec3 wn;
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    wn=normalize(mat3(MODEL_MATRIX)*NORMAL);
}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
    vec3 n=abs(wn);
    vec2 p=n.y>0.6?wp.xz:(n.x>n.z?wp.zy:wp.xy);
    vec2 tiled=p*1.6;
    vec2 cell=floor(tiled);
    vec2 f=fract(tiled)-0.5;
    float edge=max(abs(f.x),abs(f.y));
    float seam=smoothstep(0.44,0.49,edge);
    float rad=length(f);
    float phase=hash(cell)*6.2831853;
    float glow=0.0;
    vec3 color=base_color;
    if(theme==0){
        // Ceramics inscribed with impossible, gently moving civic sigils.
        float a=atan(f.y,f.x);
        float petal=0.24+0.07*sin(a*6.0+phase+TIME*0.45);
        float ink=1.0-smoothstep(0.008,0.042,abs(rad-petal));
        float ring=1.0-smoothstep(0.008,0.035,abs(rad-0.37));
        float vein=0.5+0.5*sin(p.x*11.0+sin(p.y*8.0+TIME*0.2));
        color=base_color*(0.62+0.37*vein+0.25*hash(cell));
        color=mix(color,accent*0.65,clamp((ink*0.66+ring*0.35)*(1.0-seam),0.0,1.0));
        glow=(ink*0.28+ring*0.1)*(1.0-seam);
    }else if(theme==1){
        // Cellular membrane cross-sections, each with a nucleus and cilia.
        float membrane=1.0-smoothstep(0.008,0.055,abs(rad-(0.34+0.035*sin(atan(f.y,f.x)*8.0+phase+TIME))));
        float nucleus=1.0-smoothstep(0.065,0.13,rad);
        color=mix(base_color*0.6,accent*0.52,membrane*0.8+nucleus*0.48);
        glow=membrane*0.38+nucleus*0.12;
    }else{
        // Alien porcelain instrumentation and circuit paths.
        float stripe=step(0.465,abs(f.x))*step(0.1,abs(f.y));
        float target=1.0-smoothstep(0.01,0.028,abs(rad-0.26));
        float node=(1.0-smoothstep(0.025,0.045,length(f-vec2(0.28,0.26))))*step(0.5,hash(cell));
        color=mix(base_color*0.55,accent*0.55,stripe*0.55+target*0.35+node*0.6);
        glow=stripe*0.4+node*0.8;
    }
    float detail=1.0-smoothstep(0.13,0.55,length(fwidth(p))*1.6);
    ALBEDO=mix(base_color*0.85,mix(color,base_color*0.18,seam*0.7),detail);
    EMISSION=accent*glow*0.5*detail;
    ROUGHNESS=0.48;
    METALLIC=0.12;
}
