shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
#include "res://atlas/plant_wind.gdshaderinc"
#include "res://atlas/pine_sprays.gdshaderinc"
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D broadleaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 season_tint : source_color;
uniform float snow;
uniform float damp;
varying float crown_light;
varying vec3 crown_normal;
void vertex(){
	vec2 p = MODEL_MATRIX[3].xz;
	float edge = (1.-UV.y*2.) * (UV.x>.5 ? .42 : 1.);
	VERTEX.xz += bough_sway(MODEL_MATRIX,VERTEX,UV2,edge,TIME,snow);
	vec3 dome = normalize((VERTEX - vec3(0.,.88,0.)) * vec3(1.,.7,1.) + vec3(0.,.5,0.));
	NORMAL = normalize(mix(NORMAL,dome,.73));
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	crown_light = COLOR.r * (.82 + .18*fract(sin(dot(p,vec2(.081,.094)))*4813.48));
}
void fragment(){
	bool pine=UV.x>=.5;
	vec2 uv=clamp(UV*2.-vec2(pine ? 1. : 0.,0.),vec2(.001),vec2(.999));
	vec4 leaf=pine ? texture(needles,uv) : texture(broadleaf,uv);
	vec2 spray = pine_outline(UV,UV2.y,leaf.a);
	float vein = dot(leaf.rgb,vec3(.22,.61,.17));
	// The bent leaf cards represent a volume of foliage. Both sides share
	// its outward normal so a back-facing card cannot turn a whole bough black.
	NORMAL = normalize(crown_normal);
	vec3 pigment = leaf.rgb / max(vein,.045);
	ALBEDO = pine ? leaf.rgb : season_tint * (.36+1.2*vein) * mix(vec3(1.),pigment,.22);
	ALBEDO *= mix(.46,1.07,crown_light) * (1.-.13*damp) * spray.y;
	float retention=smoothstep(.04,.27,vein)*smoothstep(.32,.86,crown_light);
	ALBEDO = mix(ALBEDO,vec3(.70,.76,.79),snow*retention*.95);
	ALPHA = spray.x;
	ALPHA_SCISSOR_THRESHOLD = .40;
	ALPHA_ANTIALIASING_EDGE = .25;
	ALPHA_TEXTURE_COORDINATE = uv*(pine ? vec2(textureSize(needles,0)) : vec2(textureSize(broadleaf,0)));
	BACKLIGHT = ALBEDO * vec3(.34,.46,.18) * (1.-snow*.7);
	ROUGHNESS = mix(.92,.46,damp);
	SPECULAR = mix(.08,.28,damp);
}
