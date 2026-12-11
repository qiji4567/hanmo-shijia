shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform sampler2D linen:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint:source_color;
uniform float flour;
void fragment(){
	float yarn=dot(texture(linen,UV*vec2(16.0,22.0)).rgb,vec3(.29,.59,.12));
	float cloud=sin(11.0*UV.x+3.0*sin(UV.y*8.6))*.16+sin(UV.y*19.1+4.2*UV.x)*.09;
	float dust=flour*smoothstep(.38,.70,yarn+cloud)*(.08+.30*(1.-smoothstep(.14,.75,UV.y)));
	float seam=min(min(UV.x,1.-UV.x),1.-UV.y);
	float hem=1.-smoothstep(.008,.024,seam);
	float stitch=hem*step(.45,fract(UV.y*62.+UV.x*44.));
	ALBEDO=mix(tint.rgb*(.72+.51*yarn),vec3(.71,.64,.50),dust)*(.96-.15*hem+.09*stitch);
	ROUGHNESS=.94;
	SPECULAR=.24;
}
