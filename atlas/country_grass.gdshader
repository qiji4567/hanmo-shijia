shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/land_wind.gdshaderinc"
uniform vec3 tint : source_color = vec3(.32,.39,.22);
#include "res://atlas/blade_droplets.gdshaderinc"
uniform float blade_water;
uniform float snow;
varying vec3 stem;
uniform float damp;
uniform bool flowers = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex(){
	stem=VERTEX;
	vec2 p=MODEL_MATRIX[3].xz;
	VERTEX.xz += foliage_sway(p,MODEL_MATRIX,TIME,VERTEX.y)*.38*VERTEX.y*VERTEX.y;
	NORMAL=normalize(NORMAL+vec3(0.,.8,0.));
}
void fragment(){
	float blade = COLOR.r;
	vec3 grass = tint*(.24+.46*blade)*(1.-.14*damp);
	if(flowers) {
		vec4 tuft=texture(atlas,UV);
		if(tuft.a<.46) discard;
		float petal=smoothstep(.04,.25,tuft.r-tuft.g);
		grass=mix(grass*(.7+tuft.g*.5),tuft.rgb*.42,petal);
	}
	ALBEDO=mix(grass,vec3(.46,.49,.44),snow*.60*blade);
	float beads=blade_beads(stem,blade_water,max(length(dFdx(stem)),length(dFdy(stem))))*(1.-snow);
	ALBEDO=mix(ALBEDO,vec3(.54,.65,.64),beads*.65);
	ROUGHNESS=mix(.99,.12,beads);
	SPECULAR=mix(.055,.76,beads);
}
