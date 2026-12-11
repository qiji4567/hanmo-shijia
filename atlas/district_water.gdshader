shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/water_optics.gdshaderinc"
uniform float flood;
uniform float river_phase;
varying vec2 bank;
void vertex(){
	float center=450.+70.*sin(VERTEX.z/280.+river_phase);
	VERTEX.x+=sign(VERTEX.x-center)*flood*17.;
	VERTEX.y+=flood*1.36;
	bank=VERTEX.xz;
}
void fragment(){
	float footprint=max(length(dFdx(bank)),length(dFdy(bank)));
	float drift=sin(bank.x*.35+bank.y*.09)+1.7*cos(bank.y*.17-bank.x*.10);
	float from_axis=abs(bank.x-(450.+70.*sin(bank.y/280.+river_phase)));
	float shallows=smoothstep(15.,32.,from_axis+drift*.55);
	vec3 n=water_normal(bank,footprint,drift,.74,TIME);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float fresnel=.034+.89*pow(1.-clamp(dot(n,eye),0.,1.),4.);
	NORMAL=(VIEW_MATRIX*vec4(n,0.)).xyz;
	vec3 bed=mix(vec3(.24,.27,.19),vec3(.35,.30,.20),.5+.5*sin(drift));
	vec3 channel=mix(vec3(.054,.15,.148),vec3(.094,.20,.17),.5+.5*sin(drift*.6));
	vec3 river_color=mix(channel,bed,shallows*.85);
	river_color=mix(river_color,vec3(.26,.205,.109)*(.89+.1*sin(drift)),flood*.8);
	if (!OUTPUT_IS_SRGB) river_color=pow(river_color,vec3(2.2));
	ALBEDO=river_color*(1.-fresnel);
	EMISSION=sky_on_water(reflect(-eye,n),fresnel);
	ROUGHNESS=.16+.18*water_rain;
	SPECULAR=.36;
}
