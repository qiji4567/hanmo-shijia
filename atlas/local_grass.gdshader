shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/land_wind.gdshaderinc"
uniform float snow=0.;
void vertex(){
	float bend=VERTEX.y*VERTEX.y;
	VERTEX.xz += foliage_sway(MODEL_MATRIX[3].xz,MODEL_MATRIX,TIME,VERTEX.y)*.29*bend;
}
void fragment(){
	vec3 blade=mix(COLOR.rgb*.79,vec3(.63,.67,.65),snow*.72);
	ALBEDO=OUTPUT_IS_SRGB ? blade : pow(blade,vec3(2.2));
	ROUGHNESS=.96;
	SPECULAR=.1;
}

