shader_type spatial;
render_mode cull_disabled;
uniform sampler2D linen : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float transmitted=0.;
void fragment(){
	vec3 fibre=texture(linen,UV*vec2(1.65,2.0)).rgb;
	float light=dot(fibre,vec3(.27,.6,.13));
	float x=abs(fract((UV.x-.5)*6.38+.5)-.5);
	float y=abs(fract((UV.y-.5)*3.0+.5)-.5);
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float frame=(.59+.41*smoothstep(.0,.072,edge))*(.76+.24*smoothstep(.0,.14,min(x,y*2.2)));
	vec3 base=vec3(.94,.79,.56)*(.36+.64*light);
	ALBEDO=base*frame;
	EMISSION=base*frame*transmitted;
	ROUGHNESS=.91;
	SPECULAR=.14;
}
