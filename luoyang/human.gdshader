shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform int mode;
uniform vec2 warmth=vec2(0.);
uniform bool lash_card=false;
uniform float maturity=0.;
uniform float jaw=0.;
uniform vec4 expression=vec4(0.);
uniform mat4 collar=mat4(1.);
uniform vec3 sleeve_shift=vec3(0.);
uniform vec3 sleeve_low=vec3(0.);
uniform vec3 sleeve_high=vec3(0.);
uniform float sleeve_pressure=0.;
uniform vec4 haft_start=vec4(0.);
uniform vec3 haft_end=vec3(0.);
uniform vec3 tray_origin=vec3(0.);
uniform vec3 tray_axis=vec3(0.);
uniform vec3 tray_up=vec3(0.);
uniform bool tied=false;
uniform vec3 tail_shift[7];
uniform bool ear_jewels=false;
uniform mat3 drop_left=mat3(1.);
uniform mat3 drop_right=mat3(1.);
uniform bool woad=false;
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
varying float lid_distance;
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
    lid_distance=1.;
    // Blend the back locks onto the simulated centreline. The forehead,
    // temples, crown and tied knot retain their original positions.
    if(tied && local.z<-.056 && local.y<.12){
        float t=clamp((.12-local.y)/.046,0.,5.9999);
        int i=int(t);
        float mask=smoothstep(.056,.098,-local.z)*(1.-smoothstep(.057,.12,local.y));
        vec3 delta=mix(tail_shift[i],tail_shift[i+1],fract(t));
        vec3 slope=mix(tail_shift[i+1]-tail_shift[max(0,i-1)],tail_shift[min(6,i+2)]-tail_shift[i],fract(t));
        VERTEX+=mask*delta;
        NORMAL.y+=mask*dot(NORMAL.xz,slope.xz)/.092;
        NORMAL=normalize(NORMAL);
    }
    // Only the wire and bead use these overrides. Exclude the hairpin.
    if(ear_jewels && local.y<.10) {
        vec3 socket=vec3(sign(local.x)*.083,.085,.019);
        mat3 swing=local.x<0. ? drop_left : drop_right;
        VERTEX=socket+swing*(local-socket);
        NORMAL=swing*NORMAL;
    }
    // Keep the eyebrow cards and globe out of the eyelid deformation.
    // A slightly curved closing line follows the lower edge of the iris.
    if(mode==1 || lash_card){
        float blink=expression.z;
        float span=abs(local.x)-.031;
        float band=(1.-smoothstep(.0065,.015,abs(local.y-.118)))*(1.-smoothstep(.013,.021,abs(span)))*smoothstep(.076,.095,local.z);
        float seam=.1161+.0011*span/.014+8.*span*span;
        float upper=smoothstep(.115,.121,local.y);
        float down=smoothstep(.0004,.0041,-expression.y);
        if(lash_card && local.y<.115){
            VERTEX.y=mix(local.y,.1148,.49);
            VERTEX.z-=.00085;
        }
        VERTEX.y+=.00132*warmth.y*band*(1.-upper)*(1.-blink);
        VERTEX.y-=.0035*down*upper*band*(1.-blink);
        VERTEX.y=mix(VERTEX.y,seam,band*blink);
        if(lash_card) VERTEX.y-=blink*band*.0014*smoothstep(.121,.126,local.y);
        lid_distance=VERTEX.y-seam;
        VERTEX.z+=band*blink*upper*.0008;
        NORMAL=normalize(mix(NORMAL,vec3(0.,0.,1.),band*blink*.53));
    }
    if(mode==2)VERTEX.z-=.006*smoothstep(.86,.997,expression.z);
    if(mode==1){
        // A quiet change of expression, weighted at the corners of the lips.
        float lips=length(vec2(abs(local.x)-.022,local.y-.046));
        float smile=.5+.22*expression.w;
        float corner=(1.-smoothstep(.003,.03,lips))*smoothstep(.074,.104,local.z);
        float lip_centre=(1.-smoothstep(.0,.019,abs(local.x)))*(1.-smoothstep(.006,.026,abs(local.y-.045)))*smoothstep(.084,.104,local.z);
        float pull=corner*warmth.x*(1.+sign(local.x)*.072);
        VERTEX.y+=.0037*pull+.0024*lip_centre*(.48+.52*warmth.x);
        VERTEX.x+=smoothstep(0.,.01,abs(local.x))*sign(local.x)*.0023*pull;
        VERTEX.z-=.0011*pull;
        // Weight the base of the neck to the ribcage, keeping the chin free.
        float neck=(1.-smoothstep(-.032,.027,local.y))*(1.-smoothstep(.044,.073,local.z));
        vec3 base_neck=local;
        base_neck.xz*=1.-.48*(1.-smoothstep(-.055,-.012,local.y));
        VERTEX=mix(VERTEX,(collar*vec4(base_neck,1.)).xyz,neck);
        NORMAL=normalize(mix(NORMAL,mat3(collar)*NORMAL,neck));
        VERTEX.y+=(.00145+.0031*smile)*(1.-smoothstep(.001,.021,lips))*smoothstep(.078,.1,local.z);
        float cheek_lift=length(vec2(abs(local.x)-.041,local.y-.09));
        float cheek_mask=(1.-smoothstep(.006,.038,cheek_lift))*smoothstep(.064,.097,local.z);
        VERTEX.y+=(.0014*max(expression.w,0.)+.0038*warmth.y)*cheek_mask;
        VERTEX.z+=.0014*warmth.y*cheek_mask;
    }
    if(mode==1 && maturity>0.){
        float front=smoothstep(.05,.10,local.z);
        float lower_cheek=(1.-smoothstep(.012,.048,length(vec2(abs(local.x)-.045,local.y-.068))))*front;
        VERTEX.y-=.006*maturity*lower_cheek;
        VERTEX.z-=.003*maturity*lower_cheek;
        VERTEX.x+=sign(local.x)*.0025*maturity*lower_cheek;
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
    if(mode==8 && !lash_card && local.y>.127){
        float brow=smoothstep(.127,.134,local.y);
        VERTEX.y+=brow*((.0028+.00055*sign(local.x))*expression.w+.0043-.008*smoothstep(.011,.039,abs(local.x)));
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
        // Resolve cloth against the finished prop pose after inertial and
        // wrinkle offsets. Keep the elbow seam on its skinning anchors.
        if(haft_start.w>0. && UV2.x>.001) {
            vec3 safe=repel(VERTEX,haft_start.xyz,haft_end,haft_start.w,NORMAL);
            vec3 pressure=safe-VERTEX;
            VERTEX+=pressure*smoothstep(.0,.25,UV2.x);
            NORMAL=normalize(NORMAL+pressure*11.);
        }
        // Follow the tilted tray in bind-space units. Only the free cloth
        // can slide around the lip. Leave its elbow anchors undisturbed.
        if(dot(tray_axis,tray_axis)>.1 && UV2.x>.001) {
            vec3 delta=VERTEX-tray_origin;
            vec3 z=cross(normalize(tray_axis),tray_up);
            float y=dot(delta,tray_up);
            vec2 radial=vec2(dot(delta,tray_axis)/dot(tray_axis,tray_axis),dot(delta,z));
            float distance_axis=max(length(radial),.0001);
            float radius=.155+.0624*clamp((y+.009)/.054,0.,1.)+.014;
            float edge=smoothstep(-.046,-.009,y)*(1.-smoothstep(.064,.118,y));
            vec3 normal_out=(tray_axis*radial.x+z*radial.y)/distance_axis;
            float push=max(0.,radius-distance_axis)*edge*smoothstep(.0,.24,UV2.x);
            VERTEX+=normal_out*push;
            NORMAL=normalize(NORMAL+normal_out*push*8.);
        }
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
    if(mode==0){
        base*=.85+.17*clamp(n.y*.67+n.z*.25+.48,0.,1.);
        base+=vec3(.048,.022,.012)*rim;
        gloss=.55;
    }else if(mode==1){
        base=map*vec3(.94,.83,.76);
        float cheek=length(vec2(abs(local.x)-.043,local.y-.094));
        base*=mix(vec3(1.03,.89,.87),vec3(1.),smoothstep(0.,.032,cheek));
        float near_face=smoothstep(.036,.093,local.z);
        float border=1.-smoothstep(.00023,.00074+min(.0007,fwidth(lid_distance)),abs(lid_distance));
        float canthus_mask=1.-smoothstep(.010,.0145,abs(abs(local.x)-.031));
        base*=1.-.81*border*canthus_mask*near_face*smoothstep(.61,.99,expression.z);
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
        // Fine folds follow the eye corners and soften below pixel size.
        float end_eye=smoothstep(.042,.05,d.x)*(1.-smoothstep(.052,.067,d.x));
        float fan=d.y-.118+(.05-d.x)*.19;
        float softness=max(.00055,fwidth(fan));
        float crow=abs(abs(fan)-.0042-.22*(d.x-.05));
        float canthus=1.-smoothstep(.0002,.00095+softness,min(crow,abs(fan)));
        float beneath=1.-smoothstep(.002,.011,abs(d.y-.104));
        float pouch=beneath*(1.-smoothstep(.007,.023,abs(d.x-.032)));
        base*=1.-maturity*near_face*(.23*end_eye*canthus*(1.-smoothstep(.001,.004,softness))+.15*pouch+.12*cheek_fold);
        base*=1.-warmth.y*near_face*(.09*end_eye*canthus+.052*cheek_fold+.078*lid_fold);
        base*=mix(vec3(1.),vec3(1.042,.98,.962),warmth.y*near_face*(1.-smoothstep(.009,.038,cheek)));
        gloss=.52+.09*maturity;
        base*=.69+.31*smoothstep(-.045,.04,local.y);
        // The chin is skinned separately above. Evaluate the opening in
        // rest coordinates so the lower lip stays anchored during speech.
        float across=clamp(abs(local.x)/(.021-.003*jaw),0.,1.);
        float arch=1.-across*across;
        float seam=local.y-.0476+.0026*across*across+.00042*cos(local.x*311.);
        float aa=max(.00064,.76*fwidth(seam));
        float gap=(.00049+.0045*jaw)*arch;
        float mouth=(1.-smoothstep(gap-aa,gap+aa,abs(seam+.32*gap)))*smoothstep(.0,.22,arch)*near_face;
        // The inner lip, tongue and shaded upper teeth emerge progressively.
        float depth=seam/max(.0009,gap);
        float teeth=smoothstep(.22,.54,jaw)*smoothstep(-.16,.33,depth)*(1.-smoothstep(.52,.91,across));
        vec3 inner=mix(vec3(.24,.089,.072),vec3(.47,.198,.162),1.-smoothstep(-1.36,-.34,depth));
        inner=mix(inner,vec3(.76,.65,.545),teeth);
        base=mix(base,inner,mouth*(.52+.4*smoothstep(.0,.25,jaw)));
        float sheen=1.-smoothstep(.0,.0013+aa,abs(seam+1.32*gap+.002));
        base+=vec3(.074,.046,.039)*near_face*sheen*arch*arch;
    }else if(mode==2){
        if(texture(tex,UV).a<.5) discard;
        vec2 pupil=vec2(abs(local.x-expression.x)-.0312,local.y-.119-expression.y);
        float r=length(pupil);
        float edge=max(.00042,.47*fwidth(r));
        vec3 iris=mix(vec3(.305,.175,.099),vec3(.061,.032,.023),smoothstep(.0039,.0058,r));
        iris*=.16+.84*smoothstep(.0027-edge,.0027+edge,r);
        float lid=.42+.53*smoothstep(-.0044,.002,.119-local.y+.42*expression.y-.003*expression.z);
        float spoke=atan(pupil.y,pupil.x+.000001);
        float veins=sin(31.*spoke+.37*sin(spoke*17.))+cos(64.*spoke+1200.*r);
        iris*=1.+.083*veins*smoothstep(.0027,.004,r)*(1.-smoothstep(.0005,.0012,edge));
        float corner=smoothstep(.007,.016,abs(abs(local.x)-.0312));
        base=mix(iris,mix(vec3(.67,.63,.57),vec3(.53,.39,.32),corner),smoothstep(.0061-edge,.0061+edge,r))*lid;
        vec2 glint=pupil-vec2(.00165,.00145);
        float size=.00000115+edge*edge;
        base+=.71*exp(-dot(glint,glint)/size)*(.00000115/size);
        gloss=.4;
    }else if(mode==8 || mode==9){
        float alpha=texture(tex,UV).a;
        float cutoff=mode==9?.28:lash_card?.34:.4;
        if(alpha<cutoff) discard;
        base=map*(mode==9?.41:.88)+vec3(.036,.023,.018);
        if(mode==8)base=mix(vec3(.32,.175,.123),base,.34+.47*smoothstep(.48,1.,alpha));
        if(lash_card){
            float lower=1.-smoothstep(.114,.117,local.y);
            base=mix(vec3(.28,.155,.10),vec3(.092,.051,.031),smoothstep(.34,.96,alpha)*(1.-.61*lower));
        }
        gloss=mode==8?.91:.63;
    }else if(mode==3){
        base*=.88+.11*sin(UV.x*330.+11.*sin(UV.y*43.))*(1.-smoothstep(.85,2.7,330.*fwidth(UV.x)));
        if(local.y>.15 && local.z<.0){
            float lock=UV.x*301.5929+sin(UV.y*9.)*.31;
            float fibers=lock*4.+.66*sin(lock*2.);
            float fade=1.-smoothstep(.9,2.7,fwidth(fibers));
            base*=1.+.077*sin(lock)+.19*fade*cos(fibers);
        }
        gloss=.46;
    }else if(mode==4 || mode==5 || mode==7){
        if(woad){
            float red=smoothstep(.025,.17,base.r-base.g)*smoothstep(-.02,.035,base.b-base.g+.034);
            base=mix(base,vec3(.28,.61,.68)*dot(base,vec3(.82,.55,.3)),red);
        }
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
        if(ear_jewels && local.y<.10 && base.g>base.r) {
            METALLIC=.063;
            gloss=.24;
            base=mix(base,vec3(.39,.78,.69),rim*.58);
        }
    }
    if(mode==3 || mode==9 || mode==8){
        float temples=smoothstep(.042,.071,abs(local.x))*(1.-smoothstep(.126,.195,local.y));
        float lock=local.x*268.+local.z*129.+local.y*65.+2.5*sin(local.x*112.+local.y*29.);
        float strand=local.x*2253.+local.z*702.+local.y*179.+2.6*sin(lock);
        float fine=1.-smoothstep(.85,2.7,fwidth(strand));
        float streak=mix(.37,smoothstep(.02,.76,sin(strand)),fine);
        float strand_b=local.x*710.+local.z*638.+local.y*119.+4.*sin(lock*.67);
        float secondary=smoothstep(.6,.97,sin(strand_b))*(1.-smoothstep(.7,2.6,fwidth(strand_b)));
        float streaks=.19+.44*temples+.032*sin(lock)+.106*streak+.094*secondary;
        if(mode==8)streaks*=lash_card?.04:.37;
        base=mix(base,vec3(.61,.593,.55),clamp(maturity*streaks,0.,.93));
    }
    if(!OUTPUT_IS_SRGB) base=pow(base,vec3(2.2));
    ALBEDO=base;
    ROUGHNESS=gloss;
    SPECULAR=mode==2?.18:mode==8?.015:.27;
    if(lanterns){
        float light=.45+.5*max(0.,n.y)+.22*abs(n.x);
        vec3 bounce=vec3(.31,.26,.24)*light+vec3(.24,.119,.044)*max(dot(n,normalize(vec3(sign(wp.x),.41,0.))),0.);
        EMISSION=base*bounce+rim*vec3(.12,.066,.028)*smoothstep(.22,1.28,wp.y);
    }
}
