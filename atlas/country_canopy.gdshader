shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/land_wind.gdshaderinc"
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D broadleaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 season_tint : source_color;
uniform float snow;
uniform float damp;
varying float crown_light;
void vertex(){
	vec2 p = MODEL_MATRIX[3].xz;
	VERTEX.xz += foliage_sway(p,MODEL_MATRIX,TIME,VERTEX.y)*.045*max(VERTEX.y,0.);
	vec3 dome = normalize((VERTEX - vec3(0.,.88,0.)) * vec3(1.,.7,1.) + vec3(0.,.5,0.));
	NORMAL = normalize(mix(NORMAL,dome,.73));
	crown_light = COLOR.r * (.82 + .18*fract(sin(dot(p,vec2(.081,.094)))*4813.48));
}
void fragment(){
	vec4 leaf = UV.x<.5 ? texture(broadleaf,clamp(UV*2.,vec2(.001),vec2(.999))) : texture(sprigs,UV);
	float vein = dot(leaf.rgb,vec3(.22,.61,.17));
	ALBEDO = season_tint * (.26+vein*.81) * mix(.48,1.,crown_light) * (1.-.16*damp);
	ALBEDO = mix(ALBEDO,vec3(.45,.47,.45),snow*.6*crown_light);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = .40;
	ROUGHNESS = .96;
	SPECULAR = .07;
}
