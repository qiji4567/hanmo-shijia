shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(.32,.39,.22);
uniform float snow;
uniform float damp;
uniform bool flowers = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex(){
	vec2 p=MODEL_MATRIX[3].xz;
	VERTEX.x += sin(TIME*1.4+p.x*.28+p.y*.14+VERTEX.y)*.12*VERTEX.y*VERTEX.y;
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
	ROUGHNESS=.99;
	SPECULAR=.055;
}
