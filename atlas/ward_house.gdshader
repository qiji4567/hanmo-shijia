shader_type spatial;
render_mode cull_disabled;
uniform sampler2D earth_plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_wet = 0.;
uniform float surface_snow = 0.;
varying vec3 local_pos;
varying vec3 local_normal;
varying vec2 address;
void vertex(){
	local_pos=VERTEX;
	local_normal=NORMAL;
	address=fract(MODEL_MATRIX[3].xz*.017);
}
void fragment(){
	vec3 paint=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	float height=0.;
	float roughness=.92;
	if(COLOR.a<.3){
		// Roll and lap patterns follow the pitch on the hip as well as the long slope.
		vec2 course=abs(local_normal.x)>abs(local_normal.z)?local_pos.zx:local_pos.xz;
		course/=vec2(.26,.39);
		float resolved=1.-smoothstep(.19,.85,max(fwidth(course.x),fwidth(course.y)));
		float pan=cos(course.x*TAU);
		float lap=exp(-pow((fract(course.y)-.13)*12.,2.));
		float firing=fract(sin(dot(floor(course)+address,vec2(37.2,79.6)))*4375.3);
		paint*=1.+resolved*(.13*pan-.12*lap+.14*(firing-.5));
		height=resolved*(pan*.018-lap*.009);
		float snow=surface_snow*smoothstep(.4,.85,local_normal.y)*(.92-.08*pan*resolved);
		paint=mix(paint*(1.-.19*surface_wet),vec3(.78,.84,.91),snow);
		roughness=mix(.77-.32*surface_wet,.89,snow);
		height*=1.-.55*snow;
	}else if(COLOR.a<.7){
		vec2 wall=abs(local_normal.x)>.7?local_pos.zy:local_pos.xy;
		vec3 earth=texture(earth_plaster,wall*.49+address).rgb;
		float plaster=dot(earth,vec3(.29,.55,.16));
		float footing=1.-smoothstep(.11,.53,local_pos.y+.09*plaster);
		float eave=smoothstep(2.55,3.04,local_pos.y);
		paint=mix(paint,earth,.35)*(1.-.25*footing-.14*eave);
		height=.021*plaster;
	}else if(COLOR.a<.88){
		vec2 slope=abs(local_normal.x)>abs(local_normal.z)?local_pos.zy:local_pos.xy;
		float fibre=sin(slope.x*42.+address.x*6.);
		float course=fract(slope.y*3.4);
		float lap=1.-smoothstep(.0,.16,course);
		float fade=1.-smoothstep(.1,.65,max(fwidth(slope.x*42.),fwidth(slope.y*3.4)));
		paint*=1.+fade*(fibre*.14-lap*.16);
		paint*=1.-.15*surface_wet;
		float snow=surface_snow*smoothstep(.35,.82,local_normal.y);
		paint=mix(paint,vec3(.78,.84,.91),snow);
		height=fade*(fibre*.007-lap*.011);
		roughness=mix(.94-.16*surface_wet,.90,snow);
	}else{
		vec2 wood_uv=vec2(local_pos.y,local_pos.x+local_pos.z)*vec2(.33,.47)+address;
		float grain=dot(texture(timber_grain,wood_uv).rgb,vec3(.29,.55,.16));
		paint*=.83+.65*grain;
		height=.010*grain;
	}
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX),u=cross(dy,NORMAL),v=cross(NORMAL,dx);
	float determinant=dot(dx,u);
	NORMAL=normalize((abs(determinant)+.000001)*NORMAL-sign(determinant)*(dFdx(height)*u+dFdy(height)*v));
	ALBEDO=paint;
	ROUGHNESS=roughness;
	SPECULAR=.16;
}
