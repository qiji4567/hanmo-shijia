shader_type spatial;
render_mode cull_disabled;
uniform float snow=0.;
void vertex(){
	float bend=VERTEX.y*VERTEX.y;
	VERTEX.x+=sin(TIME*1.85+MODEL_MATRIX[3].x*.23+MODEL_MATRIX[3].z*.29)*.17*bend;
}
void fragment(){ALBEDO=mix(COLOR.rgb*.79,vec3(.63,.67,.65),snow*.72);ROUGHNESS=.96;SPECULAR=.1;}

