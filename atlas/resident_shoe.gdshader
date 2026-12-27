shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D linen : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloth_color : source_color = vec4(.219,.188,.163,1.);
uniform vec4 welt_color : source_color = vec4(.48,.361,.237,1.);
uniform bool soft = false;

void vertex(){
	if (soft) {
		VERTEX.z += max(0., -VERTEX.z-.061)*.25;
	}
}

void fragment(){
	float height = UV.y;
	float fuzzy = max(.00004,fwidth(height));
	vec2 threads = texture(linen,UV*vec2(3.,9.)).rg;
	float weave = clamp(.55*threads.x+.45*threads.y,.02,.9);
	float high = smoothstep(.014,.019,height);
	float footbed = 1.-smoothstep(.004,.007,height);
	float piping = smoothstep(.100,.105,height)*(1.-smoothstep(.112,.116,height));
	float crease = exp(-pow((height-.019)/.0017,2.));
	float sole_yarn = .5+.5*sin(height*2050.+.45*cos(UV.x*134.));
	float fiber = clamp(1.-fwidth(height)*510.,.0,1.);
	sole_yarn = mix(.5,sole_yarn,fiber);
	float edge = max(1.-high,piping);
	vec3 base = cloth_color.rgb*(.71+weave*.89)*(1.-crease*.4);
	if (soft) base *= vec3(1.25,1.15,1.06);
	vec3 sole = welt_color.rgb*(.64+.51*weave+.34*sole_yarn);
	base = mix(base,sole,edge*(1.-.32*piping));
	base *= 1.-.52*footbed;
	float toe = -sin(UV.x*TAU);
	float vamp = abs(height-(.039+.011*toe));
	float rib = (1.-smoothstep(.0006,.0014+fuzzy,vamp))*smoothstep(.16,.80,toe);
	base *= 1.-.36*rib;
	float holes = abs(fract(UV.x*74.+height*13.)-.5);
	float cord = abs(height-.0136);
	float lock = (1.-smoothstep(.0006,.0011+fuzzy,cord))*(1.-smoothstep(.15,.29,holes));
	float stitch = lock*(1.-smoothstep(.28,.79,fwidth(UV.x)*74.));
	base = mix(base,vec3(.61,.462,.241),stitch);
	// Folded linen tapes. UV2 is independent of the vamp UV and can be
	// reused on either shoe while the instep bends during push-off.
	float tape = UV2.x;
	float rim = smoothstep(.45,.85,abs(UV2.y));
	vec3 hemp = mix(welt_color.rgb*vec3(.55,.57,.59),cloth_color.rgb*.82,rim);
	base = mix(base,hemp*(.77+.93*weave),tape);
	float relief = (.00044*stitch+.00025*sole_yarn*edge-.00042*crease+.00034*weave-.00029*rib);
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL), v=cross(NORMAL,dx);
	float d=dot(dx,u);
	NORMAL=normalize(abs(d)*NORMAL-sign(d)*(dFdx(relief)*u+dFdy(relief)*v)+NORMAL*.0000001);
	ALBEDO=base;
	ROUGHNESS=.79+.1*weave;
	SPECULAR=.18;
}
