shader_type spatial;
render_mode cull_disabled;
uniform sampler2D meadow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float snow;
uniform float wet;
uniform float river_phase;
uniform float dry;
uniform bool walled = true;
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
grass*=mix(vec3(.78,.91,.71),vec3(.96,.90,.66),clamp(patch*.7+dry*.5,0.,1.));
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
floor_color=mix(floor_color,field,farm*border*(1.-road)*.8);
floor_color=mix(floor_color,vec3(.82,.86,.87),snow*(.65+.35*fleck)*(1.-road*.35));
ALBEDO=floor_color*(1.-wet*.28);ROUGHNESS=.95-wet*.22;SPECULAR=.13;
}

