shader_type spatial;
render_mode cull_disabled;

#include "res://atlas/earth_curvature.gdshaderinc"

uniform sampler2D road_soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float view_distance = 0.0;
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
	if (edge < .15 && fract(dot(floor(world_point.xz*11.0),vec2(.618,.381))) < detail*.64) discard;
	ALBEDO = COLOR.rgb * mix(1.0, (.73+.63*grit)*(.77+.23*ruts), detail);
	ROUGHNESS = .91;
	SPECULAR = .16;
}
