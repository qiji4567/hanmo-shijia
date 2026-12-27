shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/plant_wind.gdshaderinc"
uniform sampler2D bark_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float damp=0.;
uniform float snow=0.;
void vertex(){
	VERTEX.xz+=plant_flow(MODEL_MATRIX,TIME,UV2.y)*UV2.x*.067*(1.-snow*.52);
}
void fragment(){
	vec3 bark=texture(bark_map,UV).rgb*COLOR.rgb;
	ALBEDO=mix(bark*(1.-.21*damp),vec3(.86,.88,.89),snow*smoothstep(.48,.98,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y));
	ROUGHNESS=.97-.16*damp;
	SPECULAR=.11;
}
