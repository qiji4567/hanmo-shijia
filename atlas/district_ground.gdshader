shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/terrain_detail.gdshaderinc"
uniform sampler2D meadow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_height : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://atlas/ground_weather.gdshaderinc"
#include "res://atlas/near_turf.gdshaderinc"
#include "res://atlas/hazard_ground.gdshaderinc"
#define DISTRICT_FOOTSTEPS
#include "res://atlas/meadow_contact.gdshaderinc"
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
uniform vec4 city_bounds = vec4(-65.,-49.,65.,49.);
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
float grass_luma=dot(grass,vec3(.26,.56,.18));
grass=mix(grass,grass_luma*mix(vec3(.74,1.04,.80),vec3(1.06,.99,.72),patch),.64);
grass*=mix(vec3(.81,.95,.79),vec3(.94,.93,.76),clamp(patch*.7+dry*.5,0.,1.));
grass=mix(grass,vec3(1.21,1.01,.71)*dot(grass,vec3(.21,.72,.07)),dormancy*.79);
// A fine layer breaks up the repeated turf scan at the hoof and eye scale.
float blade_patch=n(uv*.78+vec2(fleck,-fleck));
float pale=smoothstep(.36,.91,blade_patch*.68+patch*.32);
vec3 thatch=texture(meadow,rot*.75+vec2(.23,.56)).rgb;
grass*=mix(vec3(.69,.89,.84),vec3(1.05,.99,.91),pale);
grass*=.86+.33*thatch;
vec3 dust=texture(soil,uv*.26).rgb*.62+texture(soil,rot*.087).rgb*.38;
dust=mix(dust*vec3(1.18,1.12,1.03),vec3(.37,.282,.165),.12+.07*patch);
float track=abs(p.x-(sin(p.z*.006)*22.+sin(p.z*.016)*3.)*smoothstep(60.,220.,abs(p.z)));
float road=1.-smoothstep(4.7,6.8,track+fleck*.7);
float ferry_lane=(1.-smoothstep(2.1,3.8,abs(p.z+65.)+fleck))*(1.-smoothstep(420.,640.,abs(p.x-220.)));
road=max(road,ferry_lane);
vec2 to_wall=max(city_bounds.xy-uv,uv-city_bounds.zw);
float walls=max(to_wall.x,to_wall.y);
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
float farm=smoothstep(330.,440.,length(uv))*(1.-smoothstep(1100.,1450.,length(uv)))*(1.-bank)*(1.-yard)*smoothstep(.36,.65,patch);
vec2 plots=rot/vec2(65.,27.);
float border=smoothstep(.02,.09,min(min(fract(plots.x),1.-fract(plots.x)),min(fract(plots.y),1.-fract(plots.y))));
float row_phase=rot.y*5.;
float row_visibility=1.-smoothstep(.8,3.,fwidth(row_phase));
vec3 field=mix(vec3(.20,.24,.14),vec3(.38,.33,.20),hash(floor(plots)))*(.92+.08*sin(row_phase)*row_visibility);
if(crop_stage == 4) field=mix(vec3(.36,.24,.075),vec3(.54,.39,.12),hash(floor(plots)));
if(crop_stage == 0 || crop_stage == 1 || crop_stage == 5) field=mix(dust*.78,field,crop_stage==1 ? .25 : .06);
if(rice) field=mix(field,vec3(.12,.21,.19),field_water*(crop_stage <= 2 ? .48 : .12));
float eaten=max(pests_zone.w,locust_zone.w)*blighted_rows(uv);
field=mix(field,dust*.85,eaten);
floor_color=mix(floor_color,field,farm*border*(1.-road)*.8);
// Distant slopes resolve as broad massings of woodland and exposed earth.
float ridge_weight=smoothstep(1050.,2700.,length(uv))*(1.-yard);
float woods=smoothstep(.31,.67,n(uv*.0018)*.72+n(uv*.008)*.28);
vec3 upland=mix(vec3(.29,.30,.21),vec3(.145,.21,.17),woods);
floor_color=mix(floor_color,upland,ridge_weight*.78);
vec2 eye_offset=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xz;
vec2 eye_ground=INV_VIEW_MATRIX[3].xz;
float footprint=max(length(dFdx(eye_offset)),length(dFdy(eye_offset)));
float deposit_grit=n(uv*5.3)*.6+fleck*.4;
vec3 deposit_gravel=mix(vec3(.21,.20,.16),vec3(.42,.43,.37),deposit_grit);
floor_color=mix(floor_color,deposit_gravel,deposits.g*.93);
vec3 deposit_sand=mix(vec3(.42,.33,.21),vec3(.66,.55,.37),deposit_grit);
floor_color=mix(floor_color,deposit_sand,deposits.r);
if (landslide_zone.w>0.) {
	vec2 delta=uv-slide_path.xy;
	float run=dot(delta,slide_path.zw);
	float cross_slope=abs(dot(delta,vec2(-slide_path.w,slide_path.z)));
	float width=4.+.15*(run+18.)+2.3*fleck;
	float scar=smoothstep(-25.,-16.,run)*(1.-smoothstep(25.,33.,run))*(1.-smoothstep(width-2.,width,cross_slope));
	floor_color=mix(floor_color,mix(dust,deposit_gravel,.23+.34*fleck),scar*landslide_zone.w);
}
floor_color=parched_soil(floor_color,uv,drought_zone.w*(1.-bank*.65),patch,footprint);
vec2 pressed=meadow_contact(uv).rg;
floor_color=mix(floor_color,dust,pressed.g*.32);
floor_color*=1.-pressed.r*(.16+.17*wet);
float fine=1.-smoothstep(.008,.13,footprint);
float grit=mix(dot(grass,vec3(.30,.56,.14)),texture(soil_height,uv*.26).r,max(road,yard));
vec2 rot_eye=mat2(vec2(.8,.6),vec2(-.6,.8))*eye_ground;
vec2 rot_offset=mat2(vec2(.8,.6),vec2(-.6,.8))*eye_offset;
float granules=texture(soil_height,(rot_offset+mod(rot_eye,.093))/.093).r;
float straw=texture(meadow,(eye_offset+mod(eye_ground,.27))/.27).g;
float flecks=mix(straw,granules,max(road,yard));
float gravel=terrain_granules(eye_offset+mod(eye_ground,8.),footprint);
float sand=mineral_grain(eye_offset+mod(eye_ground,8.),footprint)*max(road,max(yard,bank));
floor_color*=1.+(flecks-.45)*fine*.28+gravel*.25+vec3(.24,.29,.35)*sand;
float grade=length((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xz);
float shelter=(1.-.76*smoothstep(.30,.81,grade))*(1.-.30*road-.43*road*ruts)*(1.-.46*pressed.r);
vec3 pack=terrain_snow(eye_offset+mod(eye_ground,256.),footprint,max(snow,snowstorm_zone.w*smoothstep(.48,.74,patch)),shelter);
float depressions=smoothstep(.55,.84,wet)*smoothstep(.55,.80,n(uv*.90))*(1.-smoothstep(.18,.36,grit));
depressions=max(depressions,pooled_water(wet,.7*fleck+.3*patch+.22*ruts*road,smoothstep(.94,.997,upward)))*(1.-pack.x);
float broad_bump=(grit*.063-ruts*.024*road)*smoothstep(.00025,.003,footprint);
float height=(broad_bump+flecks*.003*fine+gravel*.00062+sand*.00013)*(1.-pack.x)*(1.-depressions)+pack.y;
NORMAL=terrain_bump(NORMAL,VERTEX,height);
near_turf(floor_color,NORMAL,mat3(VIEW_MATRIX),uv,footprint,(1.-pack.x)*(1.-depressions),(1.-max(road,yard))*(1.-pressed.r)*(1.-bank),soil,meadow);
floor_color=mix(floor_color*(1.-wet*.28),vec3(.09,.14,.15),depressions*.65);
ALBEDO=mix(floor_color,snow_reflectance(pack.z),pack.x)+rain_rings(uv,rain_rate,TIME,footprint)*depressions*.20;
ROUGHNESS=mix(mix(.94-wet*.28,.18,depressions),.90,pack.x);
SPECULAR=mix(.14,.58,max(wet*.55,depressions)*(1.-pack.x));
}

