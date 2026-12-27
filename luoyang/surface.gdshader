shader_type spatial;
render_mode cull_disabled, fog_disabled;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float strength=0.;
uniform int kind=0;
uniform bool daylight;
uniform bool arid;
uniform bool village;
uniform bool autumn;
uniform bool south;
uniform float roof_hue;
varying vec3 point;
varying vec3 norm;
void vertex(){
    if(kind==4) VERTEX.x+=sin(VERTEX.z*2.+TIME*1.6+VERTEX.y)*.063*UV.y;
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 p=point;
    vec3 v=normalize(CAMERA_POSITION_WORLD-p);
    vec3 n=normalize(norm);
    vec4 tex=texture(detail,UV);
    vec3 base=pow(max(COLOR.rgb,vec3(.00001)),vec3(.455));
    base*=mix(vec3(1.),tex.rgb*2.06,strength);
    if(arid && kind==0) base*=vec3(1.21,1.07,.77);
    if(south && kind==0) base=mix(base,vec3(dot(base,vec3(.27,.6,.13)))*vec3(.88,1.,1.07),.57);
    float dist=length(CAMERA_POSITION_WORLD-p);
    float wall=abs(p.x);
    float height=smoothstep(0.,8.,p.y);
    if (kind==0) {
        base*=mix(vec3(1.),vec3(.81,.9,1.12),roof_hue*3.);
        base*=.81+.19*smoothstep(.0,.8,fract(p.y*.74)+float(p.y>1.4));
    }
    float sky=clamp(.62+.35*n.y+.18*height-.12*smoothstep(3.,6.,wall),.25,1.);
    float rim=pow(1.-abs(dot(v,n)),3.);
    float sun=max(0.,dot(n,normalize(vec3(.31,.32,-.93))));
    float direct=clamp(.34+height*.9-wall*.064+.29*sin(p.z*.57),.04,1.);
    float t=mod(p.z+4.,8.);
    float z=min(abs(t-1.07),abs(t-6.93));
    vec3 d=vec3(wall-4.,p.y-2.42,z);
    float lantern=2.2/(.74+dot(d,d));
    d.y-=3.27;
    lantern+=1.96/(1.+dot(d,d));
    vec3 fill=vec3(.37,.54,.78)*sky+vec3(1.,.69,.41)*(direct*sun*.89+.014);
    float eaves= smoothstep(2.9,5.3,wall)*(1.-smoothstep(6.2,7.3,p.y));
    vec3 col=base*(fill+vec3(1.,.46,.14)*lantern*.32)+vec3(1.,.67,.35)*rim*.13*sun;
    col*=mix(.26,1.,smoothstep(.0,.64,p.y));
    col*=1.-eaves*.32;
    col*=.93-.21*(1.-smoothstep(0.,.38,abs(p.y-.8)))*smoothstep(2.3,3.6,wall);
    col+=vec3(.97,.51,.25)*pow(rim,1.3)*.25*(1.-smoothstep(2.,3.,wall))*max(0.,n.y+.29);

    if(kind==1) col=base*((.72+.15*sin(2.15*p.y)+.14*cos(2.63*p.z))*(.87+.13*sin(4.*p.z)));
    if(kind==2) col=vec3(1.,.41,.075)+vec3(.55,.58,.39)*pow(abs(dot(n,v)),2.);
    if(kind==3) col+=rim*vec3(.12,.11,.09)+vec3(.24,.16,.069)*lantern*pow(max(.0,dot(reflect(-v,n),normalize(vec3(-.45,.84,.58)))),17.);
    if(kind==6) col+=base*vec3(.38,.29,.21)*(.52+.48*n.y);
    if(wall<2.1 && p.y<2.05) col+=base*vec3(.77,.41,.19)*(.34+.29*n.y+.33*max(0.,n.x*sign(p.x)))+rim*vec3(.16,.1,.06);
    if(kind==4){
        if(tex.a<.43) discard;
        col=tex.rgb*base*vec3(1.43,1.23,1.37)*(.32+.17*n.y+.52*height);
    }
    if(kind==5) col*=.93+.07*sin(UV.x*670.)*sin(UV.y*710.);
    float mist=1.-exp(-pow(dist*.0153,1.56));
    if(kind==4 && !autumn) base=tex.rgb*vec3(1.,1.07,.78);
    if(kind==8) {
        base=vec3(.09,.156,.179);
        mist=clamp(.26+dist*.0023,.4,.82);
    }
    vec3 haze=mix(vec3(.47,.52,.59),vec3(.99,.66,.46),height*.75);
    if(daylight) haze=arid ? vec3(.88,.734,.56) : vec3(.65,.73,.77);
    if(kind==1 || kind==2){
        if(daylight) col=kind==2 ? vec3(.86,.41,.19) : vec3(.27,.21,.17);
        EMISSION=mix(col,haze,mist*.85);
        ALBEDO=vec3(0.);
    }else{
        float shade=daylight?.87:.41;
        float occlusion=mix(.52,1.,smoothstep(.0,.52,p.y));
        ALBEDO=base*shade*occlusion*(1.-mist*.85);
        EMISSION=mix(daylight?base*.035:col*.53,haze,mist*.85);
        if(kind==4 && daylight) EMISSION+=base*.14;
    }
    ROUGHNESS=kind==3?.36:.83;
    SPECULAR=kind==3?.41:.19;
}
