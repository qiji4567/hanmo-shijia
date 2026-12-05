shader_type spatial;
render_mode cull_disabled;
uniform sampler2D meadow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://atlas/ground_weather.gdshaderinc"
#include "res://atlas/hazard_ground.gdshaderinc"
uniform float snow;
uniform float rain_rate;
uniform float wet;
uniform float river_phase;
uniform int crop_stage=2;
uniform bool rice=false;
uniform float field_water=.35;
uniform vec4 slide_path;
uniform float dry;
uniform float dormancy=0.;
uniform bool walled = true;
uniform float market_lane_length = 24.;
uniform vec2 poultry_yard_center = vec2(1000000.,1000000.);
varying vec3 p;
varying float upward;
varying vec2 deposits;
void vertex(){p=VERTEX; upward=NORMAL.y; deposits=COLOR.rg;}
float hash(vec2 v){return fract(sin(dot(v,vec2(91.3,39.7)))*43758.545);}
float n(vec2 v){vec2 i=floor(v),f=fract(v);f=f*f*(3.-2.*f);
return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);}
void fragment(){
vec2 uv=p.xz; float fleck=n(uv*.43);
vec2 rot=mat2(vec2(.8,.6),vec2(-.6,.8))*uv;
float patch=n(uv*.005)*.75+n(uv*.048)*.25;
vec3 grass=mix(texture(meadow,uv*.17).rgb,texture(meadow,rot*.087).rgb,.42);
grass*=mix(vec3(.78,.91,.71),vec3(.96,.90,.66),clamp(patch*.7+dry*.5,0.,1.));
grass=mix(grass,vec3(1.21,1.01,.71)*dot(grass,vec3(.21,.72,.07)),dormancy*.79);
vec3 dust=texture(soil,uv*.26).rgb*.62+texture(soil,rot*.087).rgb*.38;
dust=mix(dust,vec3(.37,.282,.165),.31);
float track=abs(p.x-(sin(p.z*.006)*22.+sin(p.z*.016)*3.)*smoothstep(60.,220.,abs(p.z)));
float road=1.-smoothstep(4.7,6.8,track+fleck*.7);
float ferry_lane=(1.-smoothstep(2.1,3.8,abs(p.z+65.)+fleck))*(1.-smoothstep(420.,640.,abs(p.x-220.)));
road=max(road,ferry_lane);
float walls=max(abs(p.x)-65.,abs(p.z)-49.);
float yard=1.-smoothstep(.0,2.8,walls+fleck);
if (!walled) {
	float clearing=length((p.xz-vec2(0.,5.))/vec2(26.,17.));
	yard=1.-smoothstep(.45,1.12,clearing+.16*n(uv*.10));
	vec2 yard_uv=p.xz-poultry_yard_center;
	if(max(abs(yard_uv.x),abs(yard_uv.y))<5.) {
		float coop=length((yard_uv+vec2(1.72,1.07))/vec2(2.45,1.65));
		float run=length((yard_uv-vec2(.86,.15))/vec2(2.48,1.75));
		float scuffed=min(coop,run)+.33*(n(uv*1.6)-.5)+.13*(n(uv*5.2)-.5);
		yard=max(yard,(1.-smoothstep(.39,1.15,scuffed))*(.76+.21*n(uv*2.15)));
	}
	float lane=abs(p.z-5.-1.1*sin(p.x*.09));
	float ends=1.-smoothstep(market_lane_length*.76,market_lane_length,abs(p.x));
	road=max(road,(1.-smoothstep(1.3,3.4,lane+fleck*.9))*ends);
}
float edge=abs(p.x-(450.+70.*sin(p.z/280.+river_phase)));
float bank=1.-smoothstep(21.,48.,edge);
vec3 floor_color=mix(grass,texture(loam,uv*.13).rgb,bank*.65);
float ruts=1.-smoothstep(.08,.28,abs(track-1.04));
floor_color=mix(floor_color,dust*(1.-ruts*.13),max(road,yard*.93));
float farm=smoothstep(330.,440.,length(uv))*(1.-smoothstep(1100.,1450.,length(uv)))*(1.-bank)*smoothstep(.36,.65,patch);
vec2 plots=rot/vec2(65.,27.);
float border=smoothstep(.02,.09,min(min(fract(plots.x),1.-fract(plots.x)),min(fract(plots.y),1.-fract(plots.y))));
vec3 field=mix(vec3(.19,.22,.08),vec3(.38,.32,.14),hash(floor(plots)))*(.85+.15*sin(rot.y*5.));
if(crop_stage == 4) field=mix(vec3(.36,.24,.075),vec3(.54,.39,.12),hash(floor(plots)));
if(crop_stage == 0 || crop_stage == 1 || crop_stage == 5) field=mix(dust*.78,field,crop_stage==1 ? .25 : .06);
if(rice) field=mix(field,vec3(.12,.21,.19),field_water*(crop_stage <= 2 ? .48 : .12));
float eaten=max(pests_zone.w,locust_zone.w)*blighted_rows(uv);
field=mix(field,dust*.85,eaten);
floor_color=mix(floor_color,field,farm*border*(1.-road)*.8);
float grit=n(uv*5.3)*.6+fleck*.4;
vec3 gravel=mix(vec3(.21,.20,.16),vec3(.42,.43,.37),grit);
floor_color=mix(floor_color,gravel,deposits.g*.93);
vec3 sand=mix(vec3(.42,.33,.21),vec3(.66,.55,.37),grit);
floor_color=mix(floor_color,sand,deposits.r);
if (landslide_zone.w>0.) {
	vec2 delta=uv-slide_path.xy;
	float run=dot(delta,slide_path.zw);
	float cross_slope=abs(dot(delta,vec2(-slide_path.w,slide_path.z)));
	float width=4.+.15*(run+18.)+2.3*fleck;
	float scar=smoothstep(-25.,-16.,run)*(1.-smoothstep(25.,33.,run))*(1.-smoothstep(width-2.,width,cross_slope));
	floor_color=mix(floor_color,mix(dust,gravel,.23+.34*fleck),scar*landslide_zone.w);
}
float footprint=max(length(dFdx(uv)),length(dFdy(uv)));
floor_color=parched_soil(floor_color,uv,drought_zone.w*(1.-bank*.65),patch,footprint);
float cover=snow_on_ground(snow,.55*patch+.45*fleck-.25*road);
cover=max(cover,snowstorm_zone.w*smoothstep(.48,.74,patch)*(1.-road*.66));
float pool=pooled_water(wet,.7*fleck+.3*patch+.22*ruts*road,smoothstep(.94,.997,upward))*(1.-cover);
float ripple=rain_rings(uv,rain_rate,TIME,footprint)*pool;
floor_color=mix(floor_color*(1.-wet*.28),vec3(.09,.14,.15),pool*.65);
ALBEDO=mix(floor_color,vec3(.82,.86,.87),cover)+ripple*.20;
ROUGHNESS=mix(.95-wet*.16,.18,pool);
SPECULAR=mix(.13,.62,pool);
}

