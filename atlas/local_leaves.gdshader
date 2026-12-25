shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/land_wind.gdshaderinc"
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool willow=false;
uniform sampler2D broadleaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow=0.;
uniform float damp=0.;
uniform vec3 season_tint : source_color = vec3(.31,.46,.235);
void vertex(){
	vec3 world = MODEL_MATRIX[3].xyz;
	VERTEX.xz += foliage_sway(world.xz,MODEL_MATRIX,TIME,VERTEX.y)*.045*max(VERTEX.y,0.);
}
void fragment(){
	vec4 texel=texture(sprigs,willow ? clamp(UV*2.,.001,.999) : UV);
	if(!willow && UV.x<.5 && UV.y<.5){texel=texture(broadleaf,clamp(UV*2.,vec2(.001),vec2(.999)));}
	bool pine=!willow && UV.x>=.5 && UV.y<=.5;
	if(pine){texel=texture(needles,clamp(UV*2.-vec2(1.,0.),vec2(.001),vec2(.999)));}
	float green=dot(texel.rgb,vec3(.22,.66,.12));
	ALBEDO=mix(vec3(.025,.045,.015),season_tint,clamp(green*1.65+.04,0.,1.)) * mix(.78,1.08,COLOR.r);
	if(pine){ALBEDO=texel.rgb*mix(.53,1.08,COLOR.r);}
	ALBEDO=mix(ALBEDO*(1.-.15*damp),vec3(.70,.76,.79),snow*.88*smoothstep(.04,.27,green));
	EMISSION=ALBEDO*.04;
	ALPHA=texel.a;
	ALPHA_SCISSOR_THRESHOLD=.40;
	BACKLIGHT=ALBEDO*vec3(.42,.55,.22)*(1.-snow*.7);
	ROUGHNESS=mix(.90,.42,damp);
	SPECULAR=mix(.16,.38,damp);
}



