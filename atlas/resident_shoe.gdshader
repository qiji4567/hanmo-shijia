shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D linen : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloth_color : source_color = vec4(.34,.29,.24,1.);
uniform vec4 welt_color : source_color = vec4(.41,.34,.25,1.);
uniform bool soft = false;

void vertex(){
	if (soft) {
		VERTEX.z += max(0., -VERTEX.z-.061)*.25;
	}
}

void fragment(){
	float height = UV.y;
	float weave = dot(texture(linen,UV*vec2(5.,16.)).rgb,vec3(.29,.59,.12));
	float sole = 1.-smoothstep(.010,.015,height);
	float binding = smoothstep(.005,.009,height)*(1.-smoothstep(.018,.022,height));
	binding = max(binding,smoothstep(.108,.115,height));
	float seam = 1.-smoothstep(.001,.0025,abs(height-.018));
	float gaps = 1.-smoothstep(.15,.36,abs(fract(UV.x*72.)-.5));
	float stitch = seam*gaps*(1.-smoothstep(.22,.62,fwidth(UV.x)*72.));
	float toe = -sin(UV.x*6.28318);
	float vamp_seam = abs(height-(.049+.015*toe));
	float thread = (1.-smoothstep(.001,.0038,vamp_seam))*smoothstep(.35,.84,toe);
	vec3 cloth = cloth_color.rgb*(.77+.45*weave-.17*thread);
	if (soft) {
		cloth *= vec3(1.20,1.13,1.02);
		sole *= .47;
		binding *= .74;
	}
	vec3 base = mix(cloth,cloth*.57,sole);
	ALBEDO = mix(base,welt_color.rgb*(.81+.29*weave),binding)*(1.+.45*stitch);
	ROUGHNESS = .94;
	SPECULAR = .23;
}
