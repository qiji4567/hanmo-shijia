shader_type spatial;
render_mode cull_disabled,blend_mix,depth_prepass_alpha;
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float dust(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=UV-.5;
	float broad=dust(UV*vec2(7.,4.))*.56+dust(UV*vec2(24.,19.))*.27+dust(UV*88.)*.17;
	float radius=length(p*vec2(1.02,1.12));
	float border=1.-smoothstep(.35,.485,radius+(broad-.5)*.17);
	float smear=sin(p.x*19.+p.y*8.+broad*4.)*.065;
	float flour=smoothstep(.37,.63,broad+smear-.29*radius);
	ALBEDO=vec3(.74,.67,.55);
	ROUGHNESS=1.;
	SPECULAR=.08;
	ALPHA=clamp((.13+.67*flour)*border,0.,.84);
}
