shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform bool donkey;
uniform float variation;
uniform float blink;
uniform float nasal_flare;
uniform vec3 head_up=vec3(0.,1.,0.);
uniform vec3 head_side=vec3(0.,0.,1.);
uniform float winter;
uniform float soaked;
uniform vec2 mane_lag;

float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
#include "res://atlas/fur_flow.gdshaderinc"
void vertex(){
	if(UV2.y>1.5 && UV2.y<2.5 && UV.x>(donkey?1.105:1.181)){
		vec3 forward=cross(head_up,head_side);
		vec3 outward=head_side*sign(UV2.x);
		vec3 along=.52*forward-.76*head_up-.44*outward;
		vec3 across=-.57*forward-.51*head_up+.51*outward;
		float roll=COLOR.a*2.-1.;
		VERTEX+=nasal_flare*(along*(UV2.y-2.)*3.1+across*roll);
	}else if (UV2.y>2.5 && UV2.y<3.5) {
		VERTEX+=blink*(head_up*UV.x+head_side*UV.y);
	} else if (UV2.y<-.5) {
		float h=UV.y;
		vec3 wind=vec3(coat_wind.x,0.,coat_wind.y);
		vec3 breeze=vec3(dot(wind,normalize(MODEL_MATRIX[0].xyz)),0.,dot(wind,normalize(MODEL_MATRIX[2].xyz)));
		float wave=.68+.25*sin(3.1*TIME+UV2.x*13.-h*2.)+.07*sin(TIME*8.+UV2.x*36.-h*4.);
		float free_tip=h*h*(donkey?.25:1.);
		vec3 follow=vec3(-mane_lag.x,mane_lag.x,-mane_lag.y)*.158;
		VERTEX+=free_tip*((breeze*.0042*wave+follow)*(1.-.72*soaked)-vec3(0.,.027*soaked,0.));
	} else if (UV2.y>5.) {
		float d=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
		float h=COLOR.a;
		float short_hair=1.-.71*smoothstep(.52,.87,UV.x);
		VERTEX+=comb_wind(MODEL_MATRIX,NORMAL,vec3(UV,UV2.x),h,TIME,soaked,short_hair*(donkey?.46:.32));
		VERTEX+=NORMAL*h*(.006*winter-.004*soaked-.037*smoothstep(3.65,5.1,d));
	}
}
void fragment(){
	vec3 p=vec3(UV,UV2.x);
	bool fibre=UV2.y>5.;
	float zone=UV2.y-(fibre?5.:0.);
	vec3 base=COLOR.rgb;
	float rough=.67;
	float spec=.21;
	if(zone<-.5){
		float grain=hash(vec2(floor(UV.x*12.),UV2.x));
		float fine=1.-smoothstep(.024,.14,fwidth(UV.x));
		base*=(.74+.4*UV.y+.47*(grain-.5)*fine)*(1.-.24*soaked);
		rough=.53-.24*soaked;
		spec=.26+.14*soaked;
	}
	if(zone>.5 && zone<2.5){
		vec2 hairs=vec2(p.x+.31*p.y,p.y-.27*p.x+.053*sin(p.x*9.)+.57*p.z);
		float grain=hash(floor(hairs*vec2(135.,412.)));
		float detail=1.-smoothstep(.002,.014,length(fwidth(p)));
		base*=1.+variation*.094+(grain-.5)*detail*.08;
		if(zone>1.5) {
			// Narrow dorsal stripe and donkey shoulder cross, in bind space.
			float stripe=1.-smoothstep(.019,.053,abs(p.z));
			if(donkey) stripe=max(stripe,1.-smoothstep(.023,.061,abs(p.x-.19+.32*(p.y-1.42))));
			base*=1.-stripe*.32*smoothstep(1.22,1.53,p.y)*(1.-smoothstep(.28,.51,p.x));
		}
	}
	vec2 orbit=donkey?vec2(.931,1.912):vec2(.982,2.047);
	if(zone>2.5 && zone<3.5){
		p=vec3(UV2.x,(donkey?1.912:2.047)+(COLOR.a-.5)/12.,donkey?.15:.141);
		zone=1.;
	}
	if(zone>3.5) {
		// One smooth cornea. The iris, horizontal pupil and small
		// catchlight sit under the moving lids in bind coordinates.
		vec2 eye=p.xy-orbit;
		eye.x-=.003;
		vec2 iris=eye/vec2(.026,.019);
		float radius=length(iris);
		float angle=atan(iris.y,iris.x+.00001);
		float streak=sin(47.*angle+radius*6.)+.56*sin(81.*angle-3.*radius)+.28*sin(107.*angle);
		float aa=clamp(length(fwidth(iris)),.03,.32);
		vec3 amber=mix(vec3(.39,.22,.105),vec3(.17,.099,.061),smoothstep(-.7,.42,iris.y));
		amber*=1.+.13*streak*(1.-smoothstep(.03,.11,aa));
		amber*=1.-.44*smoothstep(.62,.95,radius);
		base=mix(amber,base,smoothstep(.78,1.08,radius));
		float pupil=length(eye/vec2(.018,.007));
		base=mix(vec3(.048,.039,.033),base,smoothstep(.89-aa,1.13+aa,pupil));
		float shine=length((eye-vec2(.009,.005))/vec2(.0036,.0019));
		base=mix(base,vec3(.78,.84,.88),1.-smoothstep(.42,1.36,shine));
		float sky=smoothstep(-.13,.45,iris.y+.16*iris.x)*(1.-smoothstep(.8,1.26,radius));
		base+=vec3(.074,.095,.123)*sky*(1.-blink);
		rough=.215;
		spec=.39;
	}
	if(zone>.5 && zone<2.5) {
		if (fibre) base*=mix(.70,1.28,COLOR.a);
		else {
			float slope=p.x<-.12?-.46:.31;
			float drop=(p.x<-.12?1.326:1.255)-p.y;
			float centre=(p.x<-.12?-.536:.472)-slope*drop;
			float fan=(1.-smoothstep(.09,.305,abs(p.x-centre)))*smoothstep(.02,.297,drop);
			fan*=smoothstep(.08,.224,abs(p.z))*(1.-smoothstep(.42,.73,drop));
			float coat=undercoat(p,variation,donkey?1.:.77,soaked);
			if(fan>0.){
				vec3 comb=vec3(-p.y,p.x-(slope+.23)*p.y,p.z*.6);
				coat=mix(coat,undercoat(comb,variation,donkey?.96:.78,soaked),fan);
			}
			if(p.x>.81 && p.y>1.53){
				// Lay the short nap along the inclined bridge, then fan
				// around the eyelid. Sample only in undeformed skin space.
				vec2 along=mat2(vec2(.73,.683),vec2(-.683,.73))*(p.xy-orbit);
				float bridge=smoothstep(-.05,.185,p.x-orbit.x);
				vec3 comb=vec3(orbit+along,p.z);
				coat=mix(coat,undercoat(comb,variation,donkey?.76:.65,soaked),bridge*.79);
				coat+=.55*facial_nap(p,orbit,variation,length(fwidth(p)));
			}
			float leather=smoothstep(donkey?1.111:1.19,donkey?1.195:1.274,p.x);
			base*=mix(coat,1.+.12*(hash(floor(p.xy*1100.))-.5)*(1.-smoothstep(.00056,.002,length(fwidth(p)))),leather);
		}
		float value=dot(base,vec3(.29,.57,.14));
		base=mix(base,value*vec3(1.12,1.04,1.),winter*.34);
		// Shorter wet clumps pick up a narrow highlight along the grain.
		float streak=sin(p.y*181.+23.*p.z+3.*sin(8.*p.x));
		float wet=soaked*(.84+.13*streak*(1.-smoothstep(.004,.019,length(fwidth(p)))));
		base*=1.-.27*wet;
		rough=mix(.70+.14*winter,.31,wet);
		spec+=.26*wet;
		float nose=smoothstep(donkey?1.13:1.209,donkey?1.18:1.259,p.x);
		float ridge=smoothstep(.07,.29,value);
		rough=mix(rough,.68-.12*ridge,nose);
		spec=mix(spec,.07+.13*ridge,nose);
		AO=mix(1.,.76+.24*ridge,nose);
	}
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ROUGHNESS=rough;
	SPECULAR=spec;
}
