shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/blade_droplets.gdshaderinc"
uniform float blade_water;
uniform float snow=0.;
uniform float dormancy=0.;
varying vec3 stem;
void vertex(){
	stem=VERTEX;
	float bend=VERTEX.y*VERTEX.y;
	VERTEX.x+=sin(TIME*1.85+MODEL_MATRIX[3].x*.23+MODEL_MATRIX[3].z*.29)*.17*bend;
}
void fragment(){
	float beads=blade_beads(stem,blade_water,max(length(dFdx(stem)),length(dFdy(stem))))*(1.-snow);
	float luma=dot(COLOR.rgb,vec3(.21,.72,.07));
	vec3 blade=mix(COLOR.rgb,vec3(1.22,1.02,.70)*luma,dormancy)*.79;
	ALBEDO=mix(mix(blade,vec3(.63,.67,.65),snow*.72),vec3(.54,.65,.64),beads*.65);
	ROUGHNESS=mix(.96,.12,beads);
	SPECULAR=mix(.1,.76,beads);
}

