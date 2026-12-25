shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/terrain_detail.gdshaderinc"
uniform sampler2D meadow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_height : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float snow;
uniform float wet;
uniform float river_phase;
uniform float dry;
uniform bool walled = true;
uniform vec4 city_bounds = vec4(-65.,-49.,65.,49.);
uniform float market_lane_length = 24.;
varying vec3 p;
void vertex(){p=VERTEX;}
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
floor_color=mix(floor_color,field,farm*border*(1.-road)*.8);
// Distant slopes resolve as broad massings of woodland and exposed earth.
float ridge_weight=smoothstep(1050.,2700.,length(uv))*(1.-yard);
float woods=smoothstep(.31,.67,n(uv*.0018)*.72+n(uv*.008)*.28);
vec3 upland=mix(vec3(.29,.30,.21),vec3(.145,.21,.17),woods);
floor_color=mix(floor_color,upland,ridge_weight*.78);
vec2 eye_offset=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xz;
vec2 eye_ground=INV_VIEW_MATRIX[3].xz;
float footprint=max(length(dFdx(eye_offset)),length(dFdy(eye_offset)));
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
float shelter=(1.-.76*smoothstep(.30,.81,grade))*(1.-.30*road-.43*road*ruts);
vec3 pack=terrain_snow(eye_offset+mod(eye_ground,256.),footprint,snow,shelter);
float depressions=smoothstep(.55,.84,wet)*smoothstep(.55,.80,n(uv*.90))*(1.-smoothstep(.18,.36,grit));
float broad_bump=(grit*.063-ruts*.024*road)*smoothstep(.00025,.003,footprint);
float height=(broad_bump+flecks*.003*fine+gravel*.00062+sand*.00013)*(1.-pack.x)*(1.-depressions)+pack.y;
NORMAL=terrain_bump(NORMAL,VERTEX,height);
ALBEDO=mix(floor_color*(1.-wet*.28-depressions*.13),snow_reflectance(pack.z),pack.x);
ROUGHNESS=mix(mix(.94-wet*.28,.18,depressions),.90,pack.x);
SPECULAR=mix(.14,.58,max(wet*.55,depressions)*(1.-pack.x));
}

