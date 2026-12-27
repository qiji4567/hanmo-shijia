shader_type spatial;
render_mode fog_disabled;
uniform sampler2D stones : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normals : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heightmap : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform sampler2D soil : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool rural;
uniform bool dry;

varying vec3 point;
void vertex(){point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec3 p=point;
    vec3 v=normalize(CAMERA_POSITION_WORLD-p);
    vec2 u=p.xz/4.;
    float bump=texture(heightmap,u).r;
    float r=texture(rough,u).r;
    vec3 diff=texture(stones,u).rgb;
    vec2 n=texture(normals,u).rg-.5;
    float w=abs(p.x);
    float pool=smoothstep(.53,.76,texture(heightmap,u*.42).r*.48+texture(rough,u*.19).r*.59+.09*sin(1.8*p.z+p.x)-.11*bump);
    float depth=mix(.34,.016,pool);
    float fres=pow(1.-v.y,3.);
    vec2 st=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+n*depth*vec2(.75,1.);
    st.y+=.002*sin(p.x*21.+p.z*42.);
    vec2 b=vec2(.0025,.011)*(1.-pool);
    vec3 refl=texture(mirror,st).rgb*.4+.15*(texture(mirror,st+b).rgb+texture(mirror,st-b).rgb+texture(mirror,st+vec2(b.x,-b.y)).rgb+texture(mirror,st+vec2(-b.x,b.y)).rgb);
    float light=1.-smoothstep(1.,6.,w);
    float t=mod(p.z+4.,8.);
    float z=min(abs(t-1.07),abs(t-6.93));
    vec3 ground=diff*(.18+light*.42)*(.58+.58*bump)*vec3(.84,.89,1.)+vec3(.23,.09,.025)*exp(-.44*((w-4.)*(w-4.)+z*z));
    float shine=clamp(.015+fres*.68+(1.-r)*.11+pool*.33,.04,.89);
    vec3 col=mix(ground,refl,shine)*(.51+.49*light);
    float mist=1.-exp(-pow(length(p-CAMERA_POSITION_WORLD)*.017,1.6));
    if(rural||dry) {
        vec3 dirt=texture(soil,u*.86).rgb;
        vec3 weeds=texture(grass,u*.57).rgb*vec3(.87,1.08,.86);
        float edge=smoothstep(1.2,3.7,w+sin(p.z*1.2)*.28+1.6*(bump-.5));
        float track=exp(-45.*pow(abs(w-.89),2.));
        vec3 base=dirt*(1.-.31*track);
        base=mix(base,weeds,edge*(dry?.14:.9));
        if(dry && !rural) base=mix(base,diff,.58);
        ALBEDO=base*(1.-mist);
        EMISSION=mix(refl*(dry?.006:.13)*pool*(1.-edge),vec3(.72,.71,.64),mist);
    } else {
        ALBEDO=diff*.135*(1.-mist)*(1.-.61*shine);
        EMISSION=mix(col*.96,vec3(.48,.5,.56),mist);
    }
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(n.x,.65,-n.y)),0.)).xyz);
    SPECULAR=(rural||dry)?.035:.026;
    ROUGHNESS=(rural||dry)?.91:mix(.57,.22,pool);
}
