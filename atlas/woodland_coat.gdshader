shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool wolf;
uniform int cervid=0;
uniform vec3 wolf_family=vec3(0.);
uniform vec2 puppy_coat=vec2(0.);
uniform float variation;
uniform vec3 pelt_tone=vec3(1.);
uniform vec2 mark_scale=vec2(1.);
uniform float spots;
uniform float blink;
uniform float nasal_flare;
uniform vec3 head_up=vec3(0.,1.,0.);
uniform vec3 head_side=vec3(0.,0.,1.);
uniform vec3 eye_center;
uniform float look_ahead;
uniform float winter;
uniform float soaked;


// Bind-space coordinates keep markings attached to the skin in flexion.
float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
#include "res://atlas/fur_flow.gdshaderinc"
// Broken locks span several hairs at a time. The two sides of a coat
// sweep away from the spine before turning down over the shoulder.
float flank_locks(vec3 p, float footprint, float seed, bool canine, float wet) {
	float fade=1.-smoothstep(.006,.021,footprint);
	if(fade<=0.)return 0.;
	vec2 field=coat_rows(p,seed)/(canine?1.06:.92);
	float split=fur_noise(field*vec2(16.,27.),seed+16.);
	field.y+=.006*split+.0018*sin(p.x*48.+p.y*24.+seed);
	float roots=fur_noise(field*vec2(19.,87.),seed-9.);
	float light=fur_noise(field*vec2(27.,133.)+vec2(.31,.15),seed+8.);
	float clear=1.-smoothstep(.002,.009,footprint);
	float locks=.078*split+.157*roots+.132*light*clear;
	if(clear>0.){
		vec2 uv=field*vec2(43.,374.);
		uv.y+=1.36*roots;
		uv.x+=hash(vec2(floor(uv.y),seed))*12.;
		vec2 cell=fract(uv);
		float dye=hash(floor(uv)+seed);
		float shaft=abs(cell.y-.5+(cell.x-.5)*(.74*dye-.37));
		float taper=1.-smoothstep(.04,.19+.24*cell.x,shaft);
		float tip=smoothstep(.01,.26,cell.x)*(1.-smoothstep(.49,1.,cell.x));
		locks+=clear*(dye-.5)*taper*tip*(canine?.65:.48);
	}
	return fade*locks*(1.+.28*wet);
}

varying vec3 coat_rest;
void vertex(){
	coat_rest=CUSTOM0.xyz;
	if (UV2.y>2.5 && UV2.y<3.5) {
		VERTEX+=NORMAL*COLOR.a*nasal_flare;
	} else if (UV2.y>4.25 && UV2.y<4.75) {
		VERTEX+=blink*(head_up*UV.x+head_side*UV.y);
	} else if (UV2.y>5.) {
		float d=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
		float h=COLOR.a;
		float short_hair=1.-.71*smoothstep(.52,.87,UV.x);
		if(puppy_coat.x>0.){
			// Lift the fine tips along the shoulders and flanks, never over
			// the cornea, pads or muzzle. Wet down lies much flatter.
			float loft=smoothstep(.36,.69,UV.y)*(1.-smoothstep(.52,.74,UV.x));
			float tuft=.68+.23*sin(63.*UV.x+17.*UV.y)+.09*sin(93.*UV2.x);
			VERTEX+=NORMAL*(.018*loft*tuft*puppy_coat.x*h*(1.-.85*soaked));
			short_hair*=1.+.42*loft*puppy_coat.x;
		}
		VERTEX+=comb_wind(MODEL_MATRIX,NORMAL,vec3(UV,UV2.x),h,TIME,soaked,short_hair*(wolf?1.:.54));
		VERTEX+=NORMAL*h*((.007*winter-.004*soaked)-.037*smoothstep(3.65,5.1,d));
	}
}
void fragment() {
	vec3 p=vec3(UV,UV2.x);
	vec3 base=COLOR.rgb;
	bool fibre=UV2.y>5.;
	float zone=UV2.y-(fibre?5.:0.);
	if(zone>4.25 && zone<4.75){
		p=vec3(UV2.x,eye_center.y+(COLOR.a-.5)/12.,eye_center.z);
		zone=2.;
	}
	bool limb=zone>1.2 && zone<1.3;
	vec3 skin=limb?coat_rest:p;
	float rough=.82;
	float spec=.15;
	float footprint=length(fwidth(p));
	float detail=1.-smoothstep(.002,.011,footprint);
	if(zone<-.5) {
		// Seam-free cylindrical coordinates. Suppress fine grooves when
		// rings become narrower than their screen-space footprint.
		float angle=atan(UV.y,UV.x+.00001);
		float grain=sin(16.*angle+variation+1.3*sin(UV2.x*24.));
		float ridge=sin(9.*angle+UV2.x*7.)+.55*grain;
		float fade=1.-smoothstep(.045,.26,length(fwidth(UV)));
		base*=1.+fade*(.095*ridge+.05*hash(floor(vec2(angle*48.,UV2.x*247.))));
		rough=.68-.19*soaked;
		spec=.23;
	}
	if (zone>.5) {
		// Limit guard-hair contrast below the pixel footprint.
		vec2 fur=vec2(skin.x+skin.y*.43,skin.y-skin.x*.24+.09*sin(skin.x*11.)+skin.z*.67);
		float grain=hash(floor(fur*vec2(136.,440.)));
		float fleck=hash(floor(fur*vec2(42.,115.)));
		base*=1.+variation*.11+(grain-.5)*.055*detail+(fleck-.5)*.018*detail;
		if(!wolf && zone<2.5){
			// Retain the pale throat, white belly, muzzle and hard hooves.
			float pigment=smoothstep(.015,.18,base.r-base.b);
			base*=mix(vec3(1.),pelt_tone,pigment*(1.-.44*winter));
		}
		if (zone>1.5 && zone<2.5) {
			// Pigment follows the face and the lid instead of a raised tube.
			vec2 tear=p.xy-eye_center.xy;
			float line=abs(tear.y+.004+.52*tear.x+.003*(grain-.5));
			float taper=smoothstep(.014,.027,tear.x)*(1.-smoothstep(.029,.062,tear.x));
			base*=1.-.38*taper*(1.-smoothstep(.0015,.012,line));
			if(!fibre && abs(tear.x)<.155 && abs(tear.y)<.11){
				vec2 lid=vec2(tear.x,tear.y+.10*tear.x);
				float ring=length(lid/vec2(.052,.032));
				float bone=exp(-abs(ring-1.14)*2.65);
				float brow=smoothstep(-.006,.026,lid.y);
				float streak=fur_noise(vec2(lid.x*86.,(lid.y+.31*lid.x)*491.),variation);
				float veil=bone*(.47+.42*brow+.25*streak)*smoothstep(.026,.065,abs(p.z));
				base=mix(base,vec3(.94,.81,.63),veil*(wolf?.18:.27));
				base*=1.-.23*(1.-smoothstep(.57,1.,ring));
			}
			if(wolf) {
				float saddle=smoothstep(.61,.94,p.y+.075*cos(p.x*8.)+.05*fleck+.14*wolf_family.y);
				base*=1.-(.44+.16*wolf_family.y)*saddle*(1.-smoothstep(.18,.56,p.x));
				float bib=smoothstep(.25,.49,p.x)*(1.-smoothstep(.49,.77,p.x))
					*(1.-smoothstep(.79,.94,p.y+.10*(fleck-.5)-wolf_family.z*.071));
				base=mix(base,vec3(.83,.77,.67),bib*.61);
				float mask=exp(-length((p.xy-vec2(.728,1.023))*vec2(6.,15.)));
				base*=1.-(.51+.21*wolf_family.y)*mask*smoothstep(.04,.095,abs(p.z));
				float brow=exp(-length((p.xy-vec2(.742,1.06))*vec2(17.,32.)));
				base=mix(base,vec3(.86,.82,.71),.70*brow);
				float cheek=smoothstep(.63,.70,p.x)*(1.-smoothstep(.74,.91,p.x))
					*(1.-smoothstep(.94,1.012,p.y-.12*(p.x-.65)+.018*grain-.028*wolf_family.z));
				base=mix(base,vec3(.85,.80,.72),.72*cheek);
			} else {
				if(cervid>0){
					float rump=1.-smoothstep(.12,.21,length((p.xy-vec2(-.65,.91))*vec2(1.2,.91))+.022*fleck);
					base=mix(base,cervid==1?vec3(.96,.91,.84):vec3(.76,.61,.45),rump*.88);
					if(cervid==2){
						float neck=smoothstep(.14,.48,p.x)*(1.-smoothstep(.57,.75,p.x));
						base*=1.-.41*neck;
					}
				}
				vec2 cell=vec2(p.x*9.,(p.y+.028*sin(7.*p.x))*19.);
				cell*=vec2(mark_scale.x,.84+.16*mark_scale.x);
				cell.x+=mod(floor(cell.y),2.)*.5+variation*.78;
				cell+=.38*vec2(hash(floor(cell)),hash(floor(cell)+3.))-.08;
				float rand=hash(floor(cell));
				float edge=length((fract(cell)-.5)*vec2(1.58,1.));
				// Break the spot edge in the direction of the flank hair.
				float strays=fur_noise(vec2(p.x*77.,(p.y-.31*p.x)*495.),variation);
				edge+=detail*(strays*.16+.068*(grain-.5));
				float dots=1.-smoothstep(.17+rand*.12,.28+rand*.12,edge);
				float band=smoothstep(.78,.875,p.y)*(1.-smoothstep(1.065,1.135,p.y))
					*(1.-smoothstep(.08,.31,p.x))*smoothstep(.018,.105,abs(p.z));
				base=mix(base,vec3(.98,.86,.65),dots*band*spots*(.46+.54*rand)*(1.-winter*.83));
				base*=1.-.25*(1.-smoothstep(.012,.046*mark_scale.y,abs(p.z)))*smoothstep(1.,1.10,p.y);
			}
		}
		if (zone<2.5) {
			if(wolf) {
				float pale=smoothstep(.62,.83,base.b);
				base*=mix(pelt_tone,vec3(1.),pale*.86);
				if(puppy_coat.x>0.){
					float neck=smoothstep(.47,.74,skin.y)*(1.-smoothstep(.79,.89,skin.x));
					float mask=1.-smoothstep(.05,.16,length(skin.xy-eye_center.xy));
					float chin=1.-smoothstep(.84,.975,skin.y-.034*fleck);
					vec3 down=base*vec3(.72,.70,.68)+vec3(.034,.029,.026);
					down*=1.-.26*mask;
					down=mix(down,base,chin*.77);
					base=mix(base,down,neck*puppy_coat.x);
				}
			}
			float value=dot(base,vec3(.28,.57,.15));
			base=mix(base,vec3(value)*vec3(1.05,1.,.93),winter*(wolf?.43:.56));
			base*=1.+winter*(wolf?.14:-.11);
			base*=1.-soaked*.21;
			float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
			base+=rim*mix(vec3(.066,.047,.023),vec3(.09,.086,.078),winter)*(1.-soaked);
			rough=mix(.84,.54,soaked);
			spec+=soaked*.14;
		}
		if (zone>2.5 && zone<3.5) {
			// Bind the wet skin to the unexpanded nose. Only the exposed
			// wing catches sky light, never the recessed airway.
			float wing=smoothstep(.05,.18,base.r);
			vec2 pad=vec2(p.z+.57*p.x,p.y-.38*p.x);
			float pores=fur_noise(pad*534.,variation)*detail;
			float pebble=fur_noise(pad*278.,variation+1.3)*detail;
			float grain_pad=.12*pores+.14*pebble;
			float sheen=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
			float roof=smoothstep(-.018,.023,p.y);
			base*=.74+grain_pad;
			base+=wing*vec3(.026,.031,.041)*(.21+.51*roof+.77*sheen+.36*COLOR.a);
			rough=clamp(.66-wing*(.17+.089*roof+.11*soaked+.34*grain_pad),.23,.78);
			spec=.025+wing*(.12+.085*COLOR.a);
		}
	}
	if(zone>.01 && zone<.5) {
		float fold=hash(floor(vec2(p.y+p.z*.41,p.x)*vec2(123.,377.)));
		base*=.953+.1*fold;
	}
	if (zone>3.5) {
		// Gaze shifts before the skull during a turn. Keep the highlight
		// on the cornea when the iris moves behind it.
		vec2 pos=UV-vec2(.065+look_ahead*sign(UV2.x),0.);
		vec2 iris=pos*(wolf?vec2(1.64,1.07):vec2(1.37,1.19));
		float radius=length(iris);
		float aa=clamp(length(fwidth(iris)),.02,.28);
		float spoke=sin(atan(iris.y,iris.x+.00001)*61.+radius*4.);
		vec3 amber=wolf?vec3(.67,.386,.135):vec3(.49,.267,.107);
		if(wolf){
			amber*=vec3(1.+.12*wolf_family.x,1.+.27*wolf_family.z,1.+.26*wolf_family.y);
			amber=mix(amber,vec3(.297,.36,.395),puppy_coat.y);
		}
		float radial=hash(vec2(floor(atan(iris.y,iris.x+.00001)*20.),variation));
		amber*=1.06-.59*smoothstep(-.62,.46,iris.y)+(.16*spoke+.24*(radial-.5))*(1.-smoothstep(.03,.12,aa));
		base=mix(amber,vec3(.105,.073,.061),smoothstep(.78,1.08,radius));
		float pupil=length(pos*(wolf?vec2(3.22,1.98):vec2(1.94,3.91)));
		base=mix(vec3(.038,.026,.018),base,smoothstep(.90-aa,1.12+aa,pupil));
		// Soft sky reflection recedes into a dark lower wet line. Keep
		// highlights clear of the lashes during a partial blink.
		float sky=smoothstep(.025,.21,UV.y+.24*UV.x*UV.x)*(1.-smoothstep(.41,.81,UV.y));
		float edge=1.-smoothstep(.69,1.03,length(UV));
		base=mix(base,vec3(.41,.53,.67),.26*sky*edge);
		float shine=length((UV-vec2(.23,.22))/vec2(.071,.112));
		base=mix(base,vec3(.95,.94,.86),1.-smoothstep(.52,1.24,shine));
		float gleam=length((UV-vec2(.094,.156))/vec2(.033,.047));
		base+=vec3(.36,.41,.46)*(1.-smoothstep(.42,1.24,gleam));
		base*=1.-.72*smoothstep(.58,.91,blink);
		rough=.22;
		spec=.32;
	}
	if(zone>.5 && zone<2.5) {
		if (fibre) {
			float tip=COLOR.a;
			float band=smoothstep(.32,.65,tip)*(1.-smoothstep(.72,.89,tip));
			float lift=puppy_coat.x*(1.-smoothstep(.53,.73,p.x))*(1.-soaked);
			base*=mix(.84,1.22+.22*lift,tip)*(1.-(wolf?.20:.08)*band);
			rough=mix(rough,.49,tip*.51);
		}
		else {
			// The flank fans down the shoulder and thigh before reaching the
			// cylindrical shin. Use the same field on both sides of the seam.
			float slope=skin.x<-.1?-.46:.31;
			float drop=(wolf?.75:.91)-skin.y;
			float x0=(skin.x<-.1?-.43:.28)-slope*drop;
			float fan=(1.-smoothstep(.055,.224,abs(skin.x-x0)))*smoothstep(.028,.215,drop);
			fan*=smoothstep(.045,.14,abs(skin.z));
			if(limb)fan=max(fan,smoothstep(.04,.33,p.x));
			vec3 combed=vec3(-skin.y,skin.x-(slope+.23)*skin.y,skin.z*.6);
			// Fan the guard layer and short undercoat along the same
			// shoulder. The smooth parting flattens over the upper back.
			vec3 nap=skin;
			if(!limb && zone>1.5){
				float side=smoothstep(.027,.139,abs(skin.z));
				float shoulder=smoothstep(-.04,.42,skin.x)*(1.-smoothstep(.42,.69,skin.x));
				float flank=(1.-smoothstep(-.51,-.18,skin.x));
				nap.y-=side*((wolf?.145:.102)*shoulder+.039*flank);
			}
			float soft=undercoat(nap,variation,wolf?1.06:.92,soaked);
			if(fan>0.)soft=mix(soft,undercoat(combed,variation,.89,soaked),fan);
			if(limb){
				vec2 ring=normalize(p.yz+.000001)*.052;
				float flow=ring.x+.003*sin(15.*p.x+variation);
				float tufts=fur_noise(vec2(p.x*39.,flow*281.),variation);
				float hairs=fur_noise(vec2(p.x*96.,(ring.y+.002*tufts)*734.),variation);
				float close=1.-smoothstep(.001,.0045,length(fwidth(p)));
				float shin=1.+.13*tufts*detail+.18*hairs*close;
				soft=mix(soft,shin,smoothstep(.258,.462,p.x));
			}
			// Around the brow use the arc across the skull. Planar stripes
			// otherwise converge into rings above each eye.
			float mask=smoothstep(.50,.69,p.x)*smoothstep(wolf?.72:1.18,wolf?.96:1.42,p.y);
			if(!limb && mask>0.) {
				float arc=atan(abs(p.z)+.0001,p.y-(wolf?.98:1.47));
				vec2 comb=vec2(p.x,.102*arc+.011*sin(12.*p.x+arc*1.2));
				comb.y+=.004*fur_noise(comb*vec2(21.,65.),variation);
				float tufts=fur_noise(comb*vec2(51.,327.),variation);
				float wisps=fur_noise(comb*vec2(94.,877.),variation);
				float fine=facial_nap(p,eye_center.xy,variation,length(fwidth(p)));
				soft=mix(soft,1.+(.17*tufts+.25*wisps+.64*fine)*detail,mask);
			}
			if(!limb && zone>1.5 && mask<1.){
				float body=(1.-mask)*smoothstep(wolf?.41:.58,wolf?.58:.75,p.y);
				float tuft=flank_locks(nap,footprint,variation,wolf,soaked)*body*(1.-fan);
				soft+=tuft;
				rough=clamp(rough-.35*tuft,.38,.98);
			}
			base*=soft;
		}
	}
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ROUGHNESS=rough;
	SPECULAR=spec;
}
