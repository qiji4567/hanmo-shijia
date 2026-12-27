shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform bool donkey;
uniform float variation;
uniform float blink;
uniform float winter;
uniform float soaked;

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
	if(zone>2.5) {
		float lid=0.;
		if(zone>3.5) lid=smoothstep(.022-.028*blink,.026-.028*blink,abs(p.y-(donkey?1.912:2.047)));
		base=mix(base,donkey ? vec3(.36,.33,.28) : vec3(.28,.15,.10),lid);
		rough=.18+.45*lid;
		spec=.62-.40*lid;
	}
	if(zone>.5 && zone<2.5) {
		if (fibre) base*=mix(.70,1.28,COLOR.a);
		else base*=undercoat(p,variation,donkey?1.:.77,soaked);
		float value=dot(base,vec3(.29,.57,.14));
		base=mix(base,value*vec3(1.12,1.04,1.),winter*.34);
		// Shorter wet clumps pick up a narrow highlight along the grain.
		float streak=sin(p.y*181.+23.*p.z+3.*sin(8.*p.x));
		float wet=soaked*(.84+.13*streak*(1.-smoothstep(.004,.019,length(fwidth(p)))));
		base*=1.-.27*wet;
		rough=mix(.70+.14*winter,.31,wet);
		spec+=.26*wet;
	}
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ROUGHNESS=rough;
	SPECULAR=spec;
}
