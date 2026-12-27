shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool wolf;
uniform float variation;
uniform vec3 pelt_tone=vec3(1.);
uniform vec2 mark_scale=vec2(1.);
uniform float spots;
uniform float blink;
uniform float winter;
uniform float soaked;


// Bind-space coordinates keep markings attached to the skin in flexion.
float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
#include "res://atlas/fur_flow.gdshaderinc"
void vertex(){
	if (UV2.y>5.) {
		float d=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
		float h=COLOR.a;
		VERTEX+=NORMAL*h*((.007*winter-.004*soaked)-.037*smoothstep(3.65,5.1,d));
	}
}
void fragment() {
	vec3 p=vec3(UV,UV2.x);
	vec3 base=COLOR.rgb;
	bool fibre=UV2.y>5.;
	float zone=UV2.y-(fibre?5.:0.);
	float rough=.82;
	float spec=.15;
	float detail=1.-smoothstep(.002,.011,length(fwidth(p)));
	if (zone>.5) {
		// Limit guard-hair contrast below the pixel footprint.
		vec2 fur=vec2(p.x+p.y*.43,p.y-p.x*.24+.09*sin(p.x*11.)+p.z*.67);
		float grain=hash(floor(fur*vec2(136.,440.)));
		float fleck=hash(floor(fur*vec2(42.,115.)));
		base*=1.+variation*.11+(grain-.5)*.055*detail+(fleck-.5)*.018*detail;
		if(!wolf && zone<2.5){
			// Retain the pale throat, white belly, muzzle and hard hooves.
			float pigment=smoothstep(.015,.18,base.r-base.b);
			base*=mix(vec3(1.),pelt_tone,pigment*(1.-.44*winter));
		}
		if (zone>1.5 && zone<2.5) {
			if(wolf) {
				float saddle=smoothstep(.61,.94,p.y+.075*cos(p.x*8.)+.05*fleck);
				base*=1.-.44*saddle*(1.-smoothstep(.18,.56,p.x));
				float bib=smoothstep(.25,.49,p.x)*(1.-smoothstep(.49,.77,p.x))
					*(1.-smoothstep(.79,.94,p.y+.10*(fleck-.5)));
				base=mix(base,vec3(.83,.77,.67),bib*.61);
				float mask=exp(-length((p.xy-vec2(.728,1.023))*vec2(6.,15.)));
				base*=1.-.51*mask*smoothstep(.04,.095,abs(p.z));
				float brow=exp(-length((p.xy-vec2(.742,1.06))*vec2(17.,32.)));
				base=mix(base,vec3(.86,.82,.71),.70*brow);
				float cheek=smoothstep(.63,.70,p.x)*(1.-smoothstep(.74,.91,p.x))
					*(1.-smoothstep(.94,1.012,p.y-.12*(p.x-.65)+.018*grain));
				base=mix(base,vec3(.85,.80,.72),.72*cheek);
			} else {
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
			float value=dot(base,vec3(.28,.57,.15));
			base=mix(base,vec3(value)*vec3(1.05,1.,.93),winter*(wolf?.43:.56));
			base*=1.+winter*(wolf?.14:-.11);
			base*=1.-soaked*.21;
			float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
			base+=rim*mix(vec3(.066,.047,.023),vec3(.09,.086,.078),winter)*(1.-soaked);
			rough=mix(.84,.54,soaked);
			spec+=soaked*.14;
		}
		if (zone>2.5) {
			rough=.22;
			spec=.6;
		}
	}
	if(zone>.01 && zone<.5) {
		float fold=hash(floor(vec2(p.y+p.z*.41,p.x)*vec2(123.,377.)));
		base*=.953+.1*fold;
	}
	if (zone>3.5) {
		float from_center=abs(UV.y-(wolf ? 1.011 : 1.495));
		float lid=smoothstep(.017-.020*blink,.022-.020*blink,from_center);
		// Shade the upper iris under the rim, leaving the corneal glint.
		float upper=UV.y-(wolf ? 1.011 : 1.495);
		float iris=smoothstep(.09,.21,base.r)*(1.-smoothstep(.53,.87,base.g));
		base*=1.-iris*.68*smoothstep(-.011,.013,upper);
		base+=vec3(.15,.067,.012)*iris*(1.-smoothstep(.001,.008,abs(upper+.008)));
		vec3 closed=wolf ? vec3(.37,.31,.26) : vec3(.39,.19,.11);
		closed*=.4+.60*smoothstep(.0004,.0026,from_center);
		base=mix(base,closed,lid);
		rough=mix(rough,.82,lid);
	}
	if(zone>.5 && zone<2.5) {
		if (fibre) {
			float tip=COLOR.a;
			float band=smoothstep(.32,.65,tip)*(1.-smoothstep(.72,.89,tip));
			base*=mix(.77,1.21,tip)*(1.-(wolf?.20:.08)*band);
			rough=mix(rough,.49,tip*.51);
		}
		else {
			float soft=undercoat(p,variation,wolf?1.06:.92,soaked);
			// Around the brow use the arc across the skull. Planar stripes
			// otherwise converge into rings above each eye.
			float mask=smoothstep(.50,.69,p.x)*smoothstep(wolf?.72:1.18,wolf?.96:1.42,p.y);
			if(mask>0.) {
				float arc=atan(abs(p.z)+.0001,p.y-(wolf?.98:1.47));
				vec2 comb=vec2(p.x,.102*arc+.011*sin(12.*p.x+arc*1.2));
				comb.y+=.004*fur_noise(comb*vec2(21.,65.),variation);
				float tufts=fur_noise(comb*vec2(51.,327.),variation);
				float wisps=fur_noise(comb*vec2(94.,877.),variation);
				soft=mix(soft,1.+(.15*tufts+.17*wisps)*detail,mask);
			}
			base*=soft;
		}
	}
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ROUGHNESS=rough;
	SPECULAR=spec;
}
