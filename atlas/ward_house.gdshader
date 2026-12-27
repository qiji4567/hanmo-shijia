shader_type spatial;
render_mode cull_disabled;
uniform sampler2D earth_plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fired : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D straw : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	float spec=.16;
	vec3 n=abs(local_normal);
	vec2 flat_uv=n.y>max(n.x,n.z)?local_pos.xz:(n.x>n.z?local_pos.zy:local_pos.xy);
	float ground=1.-smoothstep(.02,.38,local_pos.y);
	vec3 tint=vec3(.29,.55,.16);
	if(COLOR.a<.3){
		// Roll and lap patterns follow the pitch on the hip as well as the long slope.
		vec2 course=abs(local_normal.x)>abs(local_normal.z)?local_pos.zx:local_pos.xz;
		course/=vec2(.26,.39);
		float resolved=1.-smoothstep(.19,.85,max(fwidth(course.x),fwidth(course.y)));
		float pan=cos(course.x*TAU);
		float lap=exp(-pow((fract(course.y)-.13)*12.,2.));
		float firing=fract(sin(dot(floor(course)+address,vec2(37.2,79.6)))*4375.3);
		vec3 fired_tile=texture(fired,flat_uv*.42+address).rgb;
		float clay=dot(fired_tile,tint);
		paint=mix(paint,vec3(.70,.72,.745)*clay,.37);
		paint*=.82+resolved*(.11*pan-.15*lap+.14*(firing-.5));
		height=resolved*(pan*.008-lap*.005)+.007*dot(fired_tile,tint);
		float snow=surface_snow*smoothstep(.4,.85,local_normal.y)*(.92-.08*pan*resolved);
		paint=mix(paint*(1.-.19*surface_wet),vec3(.78,.84,.91),snow);
		roughness=mix(.77-.32*surface_wet,.89,snow);
		height*=1.-.55*snow;
	}else if(COLOR.a<.39){
		vec3 brick=texture(masonry,flat_uv*.68+address).rgb;
		float grit=dot(brick,tint);
		paint=mix(paint,brick,.86)*(.81-.27*ground-.17*surface_wet);
		height=.029*grit;
		roughness=.85-.24*surface_wet;
	}else if(COLOR.a<.57){
		vec2 wall=flat_uv;
		vec3 earth=texture(earth_plaster,wall*.49+address).rgb;
		vec3 dust=texture(patches,wall*vec2(.37,.27)+address.yx).rgb;
		float plaster=dot(earth,tint);
		float grain=dot(dust,tint);
		float yard=step(5.22,abs(local_pos.z))+step(6.67,abs(local_pos.x));
		float top=mix(3.04,1.84,min(1.,yard));
		float footing=1.-smoothstep(.26,.77,local_pos.y+.3*(grain-.5)+.19*(plaster-.54));
		float eave=smoothstep(top-.55,top+.06,local_pos.y);
		vec2 soil=wall*vec2(.064,.116)+address;
		float wear=texture(earth_plaster,soil).r;
		float courses=local_pos.y*4.3+.107*grain+.32*wear;
		float joint=1.-smoothstep(.0,.084,abs(fract(courses)-.45));
		float mark=(.5-grain)*.76+.014*sin(courses*TAU)+(.51-wear)*.392;
		paint=mix(mix(paint,dust,.35),earth,.39)*(.89-.35*footing-.22*eave-.21*surface_wet-mark-.023*joint);
		paint*=mix(vec3(1.),vec3(.84,.89,.76),footing*surface_wet);
		height=.018*plaster+.016*grain-.0009*joint;
	}else if(COLOR.a>.65&&COLOR.a<.70){
		vec2 fibre=flat_uv*vec2(117.,154.);
		float fade=1.-smoothstep(.38,2.,max(fwidth(fibre.x),fwidth(fibre.y)));
		float scrim=sin(fibre.x)*cos(fibre.y);
		paint*=.52+.073*scrim*fade+.22*texture(patches,flat_uv+address).r;
		height=.0011*scrim*fade;
	}else if(COLOR.a>=.70&&COLOR.a<.88){
		vec2 slope=flat_uv;
		float fibre=sin(slope.x*42.+address.x*6.);
		float course=fract(slope.y*3.4);
		float lap=1.-smoothstep(.0,.16,course);
		float fade=1.-smoothstep(.1,.65,max(fwidth(slope.x*42.),fwidth(slope.y*3.4)));
		vec3 reed=texture(straw,slope*.66+address).rgb;
		paint=mix(paint,reed,.67)*(.89+fade*(fibre*.14-lap*.16));
		paint*=1.-.15*surface_wet;
		float snow=surface_snow*smoothstep(.35,.82,local_normal.y);
		paint=mix(paint,vec3(.78,.84,.91),snow);
		height=fade*(fibre*.007-lap*.011)+dot(reed,tint)*.021;
		roughness=mix(.94-.16*surface_wet,.90,snow);
	}else if(COLOR.a>.88&&COLOR.a<.94){
		float patina=dot(texture(masonry,flat_uv*2.13+address).rgb,tint);
		paint*=vec3(.92,.86,.76)*(.66+.67*patina);
		spec=.62;
		roughness=.36+.14*patina;
		METALLIC=.63;
		height=.002*patina;
	}else{
		vec2 along=COLOR.a<.65?flat_uv.yx:flat_uv;
		vec2 wood_uv=along*vec2(.63,.29)+address;
		float warp=texture(patches,wood_uv*.83).r;
		wood_uv.x+=.018*warp;
		vec3 timber=texture(timber_grain,wood_uv).rgb;
		float grain=dot(timber,tint);
		float stripe=wood_uv.x*194.+warp*3.;
		float resolve=1.-smoothstep(.33,1.89,fwidth(stripe));
		float line=pow(.5+.5*cos(stripe),9.)*resolve;
		paint=mix(paint,timber*vec3(.85,.66,.52),.42)*(.74+.40*grain-.23*line-.28*ground-.13*surface_wet);
		height=.019*grain-.0016*line;
		roughness=.77-.21*surface_wet;
	}
	if(COLOR.a>=.3 && (COLOR.a<.70 || COLOR.a>=.88)){
		float cover=surface_snow*smoothstep(.63,.97,local_normal.y);
		paint=mix(paint,vec3(.78,.84,.91),cover);
	}
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX),u=cross(dy,NORMAL),v=cross(NORMAL,dx);
	float determinant=dot(dx,u);
	NORMAL=normalize((abs(determinant)+.000001)*NORMAL-sign(determinant)*(dFdx(height)*u+dFdy(height)*v));
	ALBEDO=paint;
	ROUGHNESS=roughness;
	SPECULAR=spec;
}
