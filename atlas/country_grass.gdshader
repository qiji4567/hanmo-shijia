shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(.32,.39,.22);
#include "res://atlas/blade_droplets.gdshaderinc"
#include "res://atlas/plant_wind.gdshaderinc"
#include "res://atlas/meadow_bend.gdshaderinc"
uniform float blade_water;
uniform float snow;
varying vec3 stem;
uniform float damp;
uniform bool flowers = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex(){
	stem=VERTEX;
	vec3 gust=bend_grass(MODEL_MATRIX,stem,TIME,snow);
	if(all(lessThan(abs(MODEL_MATRIX[3].xz-meadow_origin-vec2(64.,40.)),vec2(64.4,40.4)))){
		float h=max(stem.y,0.);
		vec4 marks=meadow_load(MODEL_MATRIX,flowers ? vec2(0.) : UV2,h);
		VERTEX+=meadow_offset(MODEL_MATRIX,h,marks,gust,snow);
	}else{
		VERTEX+=gust;
	}
	VERTEX=meadow_edge(VERTEX,INSTANCE_CUSTOM,MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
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
	EMISSION=ALBEDO*(.08+.08*smoothstep(.08,.4,stem.y));
	BACKLIGHT=ALBEDO*vec3(.30,.42,.16)*(1.-snow*.6);
	ROUGHNESS=mix(mix(.96,.50,damp),.12,beads);
	SPECULAR=mix(mix(.07,.30,damp),.76,beads);
}
