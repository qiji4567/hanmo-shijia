shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D views : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local_point;
varying flat vec3 local_eye;

void vertex(){
	// This plane is centred just aft of the body, where the wake persists.
	local_point=VERTEX+vec3(-.08,0.,0.);
	local_eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz+vec3(-.08,0.,0.);
}

void fragment(){
	vec2 p=UV-.5;
	float radius=length(p*vec2(.86,1.17));
	float crest=radius*32.-TIME*1.65+sin(atan(p.y,p.x)*5.+TIME*.5)*.16;
	float ridge=pow(max(0.,cos(crest*2.)),8.);
	float fade=smoothstep(.065,.17,radius)*(1.-smoothstep(.26,.46,radius));
	float rings=fade*ridge*.105;
	// A ray reflected in the water intersects the drake's virtual image
	// below its waterline. Ripples displace and attenuate this local reflection.
	vec2 towards=normalize(local_eye.xz+vec2(.00001));
	vec2 across=vec2(towards.y,-towards.x);
	float along=dot(local_point.xz,towards);
	float distance_xz=length(local_eye.xz);
	float depth=along*local_eye.y/max(.02,distance_xz-along);
	float angle=acos(clamp(towards.x,-1.,1.));
	int frame=int(clamp(round(angle/(PI*.25)),0.,4.));
	float width=length(vec2(.62*sin(angle),.27*cos(angle)));
	float wave=sin(along*102.+TIME*2.9+sin(dot(local_point.xz,vec2(17.,9.))))*.5+.5;
	float level=clamp(depth/.30,0.,1.);
	vec2 uv=vec2(.5+dot(local_point.xz,across)/width,1.-level);
	uv+=vec2((wave-.5)*(.045+level*.12),.014*sin(along*81.+TIME*2.));
	if(towards.y<0.) uv.x=1.-uv.x;
	vec4 reflection=vec4(0.);
	if(depth>=-.003 && depth<.315 && all(greaterThan(uv,vec2(0.))) && all(lessThan(uv,vec2(1.)))){
		vec2 tile=vec2(float(frame%4),float(frame/4));
		reflection=texture(views,(tile+(8.+uv*496.)/512.)/vec2(4.,3.));
	}
	float strength=reflection.a*(.53-.27*level)*(.50+.50*wave)*(1.-smoothstep(.58,.79,length(local_point.xz)));
	strength*=1.-smoothstep(.86,.99,normalize(local_eye).y);
	ALPHA=max(.001,strength+rings*(1.-strength));
	ALBEDO=(reflection.rgb*vec3(.72,.81,.78)*strength+vec3(.57,.65,.66)*rings*(1.-strength))/ALPHA;
	ROUGHNESS=.86;
	SPECULAR=.06;
}
