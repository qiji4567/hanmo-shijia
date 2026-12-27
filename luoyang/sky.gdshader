shader_type sky;
uniform bool daylight;
uniform sampler2D sky_map : filter_linear_mipmap, repeat_enable;
float hash(vec2 p) {
    vec3 p3=fract(p.xyx*.1031);
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p) {
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float cloud(vec2 p) {
    float t=0.;
    float amp=.55;
    for(int i=0;i<6;i++) {
        t+=amp*noise(p);
        p=mat2(vec2(1.59,-1.27),vec2(1.27,1.59))*p+27.;
        amp*=.52;
    }
    return smoothstep(.38,.79,t);
}
void sky(){
    vec3 e=EYEDIR;
    vec3 c=texture(sky_map,SKY_COORDS+vec2(.57,.045)).rgb;
    c=pow(c/(.28+c),vec3(.57));
    float sun=distance(e,normalize(vec3(.175,.36,-1.)));
    vec2 p=e.xz/max(.06,e.y+.11)*vec2(1.68,3.5)+vec2(8.,4.);
    float s=cloud(p);
    float h=smoothstep(.12,.67,e.y);
    vec3 sky=mix(vec3(1.,.68,.385),c*vec3(.34,.52,.83),h);
    vec3 mass=mix(vec3(1.15,.68,.39),vec3(.26,.25,.36),smoothstep(.08,1.2,h*.71+s*.42));
    if(daylight){ sky=mix(vec3(.94,.84,.69),vec3(.22,.51,.79),smoothstep(.0,.48,e.y));mass=mix(vec3(.89,.9,.91),vec3(1.),s); }
    COLOR=mix(sky,mass,s)+vec3(1.,.54,.19)*exp(-sun*7.5);
}
