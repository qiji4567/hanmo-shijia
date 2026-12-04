shader_type spatial;
render_mode cull_disabled;

#include "res://atlas/earth_curvature.gdshaderinc"
#include "res://atlas/terrain_detail.gdshaderinc"

uniform sampler2D road_soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float view_distance = 0.0;
uniform float snow = 0.;
uniform float wet = 0.;
varying vec3 world_point;

void vertex() {
	world_point = VERTEX;
	curve_surface(VERTEX, NORMAL);
}

void fragment() {
	vec3 soil = texture(road_soil, world_point.xz*.39).rgb;
	float grit = dot(soil, vec3(.30,.56,.14));
	float detail = 1.0-smoothstep(60.0, 480.0, view_distance);
	float ruts = smoothstep(.07,.12,abs(abs(UV.x)-.61));
	float edge = 1.0-smoothstep(.67,1.0,abs(UV.x));
	// Small variations along the shoulder follow the ground. Independent
	// screen-sized cut-outs left bright rectangular teeth in grazing views.
	float verge=terrain_noise(world_point.xz*.93)*.11+.022*terrain_noise(world_point.xz*4.);
	if(abs(UV.x)>1.-verge*detail) { discard; }
	vec2 eye_offset=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xz;
	vec2 local_m=eye_offset+mod(INV_VIEW_MATRIX[3].xz,256.);
	float footprint=max(length(dFdx(eye_offset)),length(dFdy(eye_offset)));
	vec3 pack=terrain_snow(local_m,footprint,snow,.32+.37*ruts+.31*(1.-edge));
	float sand=mineral_grain(local_m,footprint);
	vec3 clay=mix(COLOR.rgb*vec3(.92,.85,.78),soil*vec3(1.07,1.,.93),.48);
	vec3 track=mix(COLOR.rgb,clay*(.76+.73*grit)*(.77+.23*ruts),detail)*(1.-wet*.23);
	track*=1.-.20*(1.-edge)*detail;
	ALBEDO = mix(track*(1.+vec3(.24,.29,.35)*sand),snow_reflectance(pack.z),pack.x);
	NORMAL = terrain_bump(NORMAL,VERTEX,pack.y+(grit*.013+sand*.00013)*(1.-pack.x)*detail);
	ROUGHNESS = mix(.91-wet*.16,.9,pack.x);
	SPECULAR = .16;
}
