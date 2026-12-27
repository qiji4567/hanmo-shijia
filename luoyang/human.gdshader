shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform int mode;
uniform float maturity=0.;
uniform float jaw=0.;
uniform vec4 expression=vec4(0.);
uniform mat4 collar=mat4(1.);
uniform vec3 sleeve_shift=vec3(0.);
uniform vec3 sleeve_low=vec3(0.);
uniform vec3 sleeve_high=vec3(0.);
uniform float sleeve_pressure=0.;
uniform vec3 dye=vec3(1.);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 cloth[50];
uniform vec3 leg_axes[6];
uniform bool raised_ground=false;
uniform float floor_ring[10];
uniform float hem;
uniform bool lanterns=false;
varying vec3 wp;
varying vec3 local;
// The CPU mesh carries inertia. Keep the fine woven pleats between
// lattice nodes outside each trouser leg on the final rendered surface.
vec3 repel(vec3 p, vec3 a, vec3 b, float radius, vec3 fallback){
    vec3 v=b-a;
    float t=clamp(dot(p-a,v)/max(dot(v,v),.000001),0.,1.);
    vec3 delta=p-(a+t*v);
    float dist=length(delta);
    return p+max(0.,radius-dist)*(dist>.00001 ? delta/dist : fallback);
}
void vertex(){
    local=VERTEX;
    // Eyelid compression around the horizontal axis of the eye socket.
    if(mode==1 || mode==2 || mode==8){
        float blink=expression.z;
        float band=(1.-smoothstep(.011,.022,abs(VERTEX.y-.119)))*(1.-smoothstep(.014,.025,abs(abs(VERTEX.x)-.031)))*smoothstep(.071,.09,VERTEX.z);
        VERTEX.y-=blink*band*(VERTEX.y-.118)*.96;
        if(mode==2) VERTEX.z-=blink*.015;
    }
    if(mode==1){
        // A quiet change of expression, weighted at the corners of the lips.
        float lips=length(vec2(abs(local.x)-.022,local.y-.046));
        float smile=.5+.48*expression.w;
        // Weight the base of the neck to the ribcage, keeping the chin free.
        float neck=(1.-smoothstep(-.032,.027,local.y))*(1.-smoothstep(.044,.073,local.z));
        vec3 base_neck=local;
        base_neck.xz*=1.-.48*(1.-smoothstep(-.055,-.012,local.y));
        VERTEX=mix(VERTEX,(collar*vec4(base_neck,1.)).xyz,neck);
        NORMAL=normalize(mix(NORMAL,mat3(collar)*NORMAL,neck));
        VERTEX.y+=(.0021+.0024*smile)*(1.-smoothstep(.001,.021,lips))*smoothstep(.078,.1,local.z);
    }
    if(mode==1 && jaw>0.){
        float lower=(1.-smoothstep(.034,.052,local.y))*smoothstep(-.027,.006,local.y);
        lower*=smoothstep(.012,.084,local.z)*(1.-smoothstep(.025,.066,abs(local.x)));
        VERTEX.y-=.0068*jaw*lower;
        VERTEX.x+=.0019*jaw*lower;
        VERTEX.z-=.0026*jaw*lower;
    }
    if(mode==10){
        // Raise the front edge of the woven brim without moving its crown.
        float rim_weight=smoothstep(.104,.296,length(local.xz));
        VERTEX.y+=rim_weight*(local.z*.136+.0035*sin(41.*local.x+9.*local.z));
        NORMAL.z-=.136*rim_weight*NORMAL.y;
        NORMAL=normalize(NORMAL);
    }
    if(mode==8 && local.y>.127){
        float brow=smoothstep(.127,.134,local.y);
        VERTEX.y+=brow*(.0026*expression.w+.0015-.0048*smoothstep(.011,.039,abs(local.x)));
        VERTEX.z+=.0011*brow;
    }
    if(mode==4 || mode==5){
        float y=VERTEX.y;
        // UV2.x stores the weight across the cuff, shared by both trim strips.
        float tension=dot(sleeve_shift,NORMAL);
        VERTEX+=sleeve_shift*UV2.x + NORMAL*(UV2.x*.112*tension*sin(UV2.y*101.+UV.x*7.));

        if(sleeve_high.y>0. && UV2.x>.001){
            float t=clamp((VERTEX.y-sleeve_low.y)/max(.1,sleeve_high.y-sleeve_low.y),0.,1.);
            vec3 center=mix(sleeve_low,sleeve_high,t);
            vec3 radii=vec3(.18+.028*t,.165,.148+.009*t);
            vec3 p=(VERTEX-center)/radii;
            float r=max(.0001,length(p));
            float touch=1.-smoothstep(.98,1.32,r);
            float crease=sin(119.*UV2.y+7.*UV.x);
            VERTEX+=max(0.,1.-r)*radii*p/r*smoothstep(.0,.3,UV2.x);
            VERTEX+=NORMAL*.0042*crease*sleeve_pressure*touch*UV2.x;
            NORMAL=normalize(NORMAL+(p/r)*.15*crease*touch*sleeve_pressure);
        }
        float wrinkle=(.0027*sin(y*87.+VERTEX.x*19.)+.0014*cos(y*154.-VERTEX.z*42.));
        float weight=smoothstep(1.024,1.087,y)*(1.-smoothstep(1.21,1.35,y));
        if(y<0.)weight=smoothstep(-.25,-.14,y);
        VERTEX+=NORMAL*wrinkle*weight;
    }
    if(mode==7){
        float level=clamp(4.*(1.021-VERTEX.y)/(1.021-hem),0.,3.99999);
        float angle=fract(UV.x*.5)*10.;
        int j=int(level)*10;
        int a=j+int(angle);
        int b=j+((int(angle)+1)%10);
        vec3 upper=mix(cloth[a],cloth[b],fract(angle));
        vec3 lower=mix(cloth[a+10],cloth[b+10],fract(angle));
        VERTEX+=mix(upper,lower,fract(level));
        if(level>.4){
            vec3 start=VERTEX;
            for(int i=0;i<6;i+=3){
                VERTEX=repel(VERTEX,leg_axes[i],leg_axes[i+1],.109,NORMAL);
                VERTEX=repel(VERTEX,leg_axes[i+1],leg_axes[i+2],.091,NORMAL);
            }
            VERTEX=mix(start,VERTEX,smoothstep(.4,.96,level));
        }
        if(raised_ground && level>2.6){
            float ground=mix(floor_ring[int(angle)],floor_ring[(int(angle)+1)%10],fract(angle));
            VERTEX.y=max(VERTEX.y,ground);
        }
        vec3 tangent=vec3(cos(angle*.62831853),0.,-sin(angle*.62831853));
        vec3 stretch=mix(cloth[b]-cloth[a],cloth[b+10]-cloth[a+10],fract(level));
        NORMAL-=tangent*clamp(dot(NORMAL,stretch)/(.08+.016*level),-.68,.68);
        NORMAL.y+=dot(NORMAL.xz,lower.xz-upper.xz)*4./(1.021-hem);
        NORMAL=normalize(NORMAL);
    }
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    vec3 view=normalize(CAMERA_POSITION_WORLD-wp);
    float rim=pow(1.-abs(dot(n,view)),3.);
    vec3 base=pow(max(COLOR.rgb,vec3(.00002)),vec3(.4545));
    vec3 map=texture(tex,UV).rgb;
    float gloss=.78;
    if(mode==1){
        base=map*vec3(.94,.83,.76);
        float cheek=length(vec2(abs(local.x)-.043,local.y-.094));
        base*=mix(vec3(1.03,.89,.87),vec3(1.),smoothstep(0.,.032,cheek));
        float near_face=smoothstep(.036,.093,local.z);
        float hollow=length(vec2((abs(local.x)-.032)*.63,local.y-.121));
        float ao=1.-.15*(1.-smoothstep(.004,.023,hollow))*near_face;
        ao*=1.-.17*(1.-smoothstep(0.,.018,length(vec2(local.x*.72,local.y-.071))))*near_face;
        ao*=1.-.25*smoothstep(.151,.202,local.y);
        base*=ao;
        base*=mix(vec3(1.),vec3(1.02,.91,.91),near_face*(1.-smoothstep(.006,.014,length(vec2(local.x*.44,local.y-.045)))));
        vec2 d=vec2(abs(local.x),local.y);
        float fold=abs(d.x-(.016+(.081-d.y)*.32));
        float cheek_fold=(1.-smoothstep(.001,.004,fold))*smoothstep(.036,.05,d.y)*(1.-smoothstep(.069,.083,d.y));
        float lid_fold=(1.-smoothstep(.0003,.003,abs(d.y-.104-8.*(d.x-.031)*(d.x-.031))))*(1.-smoothstep(.012,.023,abs(d.x-.031)));
        float forehead=smoothstep(.137,.149,d.y)*(1.-smoothstep(.159,.171,d.y))*(1.-smoothstep(.035,.06,d.x));
        float crease=pow(.5+.5*cos(697.*d.y+1450.*d.x*d.x),6.);
        base*=mix(vec3(1.),vec3(.89,.84,.81),maturity);
        base*=1.-maturity*near_face*(.21*cheek_fold+.26*lid_fold+.115*forehead*crease);
        gloss=.52+.09*maturity;
        base*=.69+.31*smoothstep(-.045,.04,local.y);
    }else if(mode==2){
        if(texture(tex,UV).a<.5) discard;
        vec2 pupil=vec2(abs(local.x-expression.x)-.0312,local.y-.119-expression.y);
        float r=length(pupil);
        float edge=max(.00042,.47*fwidth(r));
        vec3 iris=mix(vec3(.18,.098,.055),vec3(.035,.019,.016),smoothstep(.004,.0058,r));
        iris*=.25+.75*smoothstep(.003-edge,.003+edge,r);
        float lid=.58+.42*smoothstep(-.004,.003,-pupil.y);
        base=mix(iris,vec3(.71,.65,.58),smoothstep(.0061-edge,.0061+edge,r))*lid;
        vec2 glint=pupil-vec2(.0016*sign(local.x),.0014);
        base+=.82*exp(-dot(glint,glint)*1050000.);
        gloss=.4;
    }else if(mode==8 || mode==9){
        float alpha=texture(tex,UV).a;
        if(alpha<(mode==9?.28:.49)) discard;
        base=map*(mode==9?.41:.88)+vec3(.036,.023,.018);
        if(mode==8)base=mix(vec3(.32,.175,.123),base,.34+.47*smoothstep(.48,1.,alpha));
        gloss=.63;
    }else if(mode==3){
        base*=.88+.11*sin(UV.x*330.+11.*sin(UV.y*43.));
        gloss=.46;
    }else if(mode==4 || mode==5 || mode==7){
        base*=dye;
        float grain=dot(texture(tex,UV*vec2(.54,.51)).rgb,vec3(.26,.6,.14));
        base*=clamp(.26+grain*1.52,.72,1.27);
        float stitch=sin(UV.x*451.+sin(UV.y*35.))*sin(UV.y*565.);
        base*=1.+.143*stitch*(1.-smoothstep(.0007,.009,length(fwidth(UV))));
        if(mode==5){
            vec2 tile=fract(UV*vec2(11.,8.))-.5;
            float d=abs(tile.x)+abs(tile.y);
            float knot=abs(d-.36);
            float edge=1.-smoothstep(.014,.044,knot);
            float flower=1.-smoothstep(.029,.066,abs(d-.128));
            float trim=(edge+.72*flower)*(1.-smoothstep(.003,.024,length(fwidth(UV))));
            base=mix(base,base*vec3(1.19,1.17,1.14)+vec3(.073,.051,.023),.57*trim);
        }
        gloss=mode==5?.56:.92;
    }else if(mode==10){
        float radius=length(local.xz);
        float a=atan(local.x,local.z+.00001);
        float weft=radius*712.+.58*cos(76.*a);
        float strand=sin(weft)*cos(a*76.);
        float fiber=cos(a*177.+1.2*sin(radius*131.));
        float fade=1.-smoothstep(.0015,.009,length(fwidth(local.xz)));
        base*=vec3(.52,.437,.339)*(.88+.078*fiber*fade+.136*strand*fade);
        base*=1.-.32*smoothstep(.343,.351,radius);
        gloss=.91;
    }else if(mode==6){
        gloss=.32;
        METALLIC=.46;
    }
    if(mode==3 || mode==9 || mode==8){
        float temples=smoothstep(.042,.071,abs(local.x))*(1.-smoothstep(.126,.195,local.y));
        float streak=smoothstep(.02,.76,sin(local.x*2138.+local.z*702.+local.y*179.));
        base=mix(base,vec3(.49,.455,.408),maturity*(.16+.37*temples+.29*streak));
    }
    if(!OUTPUT_IS_SRGB) base=pow(base,vec3(2.2));
    ALBEDO=base;
    ROUGHNESS=gloss;
    SPECULAR=mode==2?.18:.27;
    if(lanterns){
        float light=.45+.5*max(0.,n.y)+.22*abs(n.x);
        vec3 bounce=vec3(.31,.26,.24)*light+vec3(.24,.119,.044)*max(dot(n,normalize(vec3(sign(wp.x),.41,0.))),0.);
        EMISSION=base*bounce+rim*vec3(.12,.066,.028)*smoothstep(.22,1.28,wp.y);
    }
}
