shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 timber;
varying vec3 side;
void vertex(){
	timber=VERTEX;
	side=abs(NORMAL);
}
void fragment(){
	vec2 local=side.z>.67 ? timber.xy : (side.x>.67 ? timber.zy : timber.zx);
	vec3 scan=texture(wood,local*vec2(1.15,.29)).rgb;
	float fibre=dot(scan,vec3(.29,.56,.15));
	float dust=1.-smoothstep(.41,.79,timber.y);
	vec3 tint=COLOR.rgb*vec3(.65,.64,.61)*(.53+1.14*fibre);
	ALBEDO=mix(tint,vec3(.17,.103,.054),dust*.27);
	ROUGHNESS=.84+.08*dust-.16*fibre;
	SPECULAR=.19;
}
