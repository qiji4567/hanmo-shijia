shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D faces:source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 eyes;
uniform vec4 features;
uniform vec4 levels;
uniform vec4 complexion:source_color;
uniform vec4 iris;
uniform float blink;
uniform float variation;
varying vec2 position_mm;
varying vec2 lid;
varying float vertical;
varying float brightness;

void vertex(){
	float u=UV.x;
	float v=UV.y;
	float zone=UV2.x;
	float s=UV2.y;
	vec2 travel=s<0.?iris.xy:iris.zw;
	float span=pow(max(0.,1.-u*u),.77);
	float drop=clamp(-travel.y*233.,0.,1.);
	float open=span*(.96+.1*variation);
	float meeting=-.0014*span;
	float upper=mix((.00494-.00255*drop-.00039*u)*open,meeting,blink);
	float lower=mix((-.00421-.00052*drop+.00028*u)*open,meeting,blink);
	float dy=mix(lower,upper,v);
	if(zone>.5)dy=mix(upper,.0136,v);
	if(zone<-.5)dy=mix(lower,-.0122,v);
	// CUSTOM0 anchors every column to the face at the bridge, centre and
	// cheek. Both lids share the corneal rim and meet on a single curve.
	float z=mix(CUSTOM0.y,dy>.0?CUSTOM0.z:CUSTOM0.w,abs(dy)/(dy>.0?.0136:.0122));
	float roundness=pow(max(0.,1.-.85*u*u),.80);
	float recess=(.00065+.00315*roundness)-.00112*pow(dy/.0054,2.);
	if(abs(zone)>.5){
		float support=smoothstep(.0,.17,v)*(1.-smoothstep(.17,.63,v));
		recess=mix(recess,-.0006,smoothstep(.0,.91,v))+.00076*support;
	}
	float margin=length(vec2(u*.81,dy*89.));
	recess=mix(recess,-.00155,smoothstep(.78,1.155,margin));
	VERTEX=vec3(VERTEX.x,CUSTOM0.x+dy,z-recess);
	NORMAL=normalize(NORMAL+vec3(s*u*.43*roundness,dy*63.,0.)*(abs(zone)>.5?1.-v:1.));
	position_mm=vec2(s*u*15.1,(VERTEX.y-levels.y)*1000.);
	vertical=VERTEX.y;
	lid=vec2(lower,upper)*1000.;
	brightness=span;
}

float line(float distance_to_edge,float width) {
	float aa=clamp(fwidth(distance_to_edge)*.64,.075,1.4);
	return 1.-smoothstep(width-aa,width+aa,abs(distance_to_edge));
}

void fragment(){
	vec2 edge=position_mm;
	float u=UV.x;
	float v=UV.y;
	float zone=UV2.x;
	float s=UV2.y;
	vec2 travel=1000.*(s<0.?iris.xy:iris.zw);
	float dy=edge.y-1.1*u+.35;
	if(abs(zone)<.5){
		// Convex sclera, darker limbus, warm inner corner and a recessed
		// iris. The small specular return follows the view on the cap.
		vec2 p=edge-travel;
		float radius=6.10+.24*variation;
		p.x*=1.+.19*abs(travel.x)/5.4;
		p.y*=1.+.10*abs(travel.y)/4.35;
		float r=length(p)/radius;
		float a=atan(p.y,p.x+.00001);
		float aa=clamp(.7*fwidth(r),.025,.21);
		float border=1.-smoothstep(1.-aa,1.+aa,r);
		float pupil=1.-smoothstep(.454-aa,.454+aa,r);
		float fibre=sin(55.*a+.82*sin(13.*a)+2.4*r)+.56*cos(38.*a-3.*r)+.52*sin(21.*a+4.1*r);
		float detail=1.-smoothstep(.14,.77,fwidth(a));
		vec3 brown=mix(vec3(.081,.043,.023),vec3(.170,.088,.039),variation);
		brown*=.83+.13*fibre*detail-.29*clamp(p.y/radius,-1.,1.);
		brown=mix(brown,vec3(.013,.006,.004),smoothstep(.76,1.,r));
		brown=mix(brown,vec3(.004,.003,.003),pupil);
		float corner=smoothstep(.60,1.,abs(u));
		float pink=smoothstep(.74,.97,-u);
		vec3 white=mix(vec3(.635,.555,.49),vec3(.334,.193,.165),corner);
		white=mix(white,vec3(.305,.094,.060),pink);
		float vein=dy-.5*sin(edge.x*1.83)-.23*sin(edge.x*3.5);
		white*=1.-vec3(.01,.14,.15)*line(vein,.19)*corner;
		float blocked=mix(.38,1.,smoothstep(.0,4.45,lid.y-dy));
		blocked*=.79+.21*smoothstep(.0,1.72,dy-lid.x);
		vec3 eye=mix(white,brown,border);
		ALBEDO=eye*blocked;
		ROUGHNESS=.22+.24*corner;
		SPECULAR=.26;
		float wet=line(dy-lid.x,.18);
		vec2 catchment=edge-.61*travel-vec2(-1.85,1.63);
		float bright=exp(-dot(catchment,catchment)*1.18);
		float sky=exp(-pow((catchment.y+.24)/.62,2.)-pow((catchment.x-1.5)/2.25,2.));
		ALBEDO+=vec3(.91,.945,1.)*(.67+.33*blocked)*(bright+.22*sky+.093*wet);
		AO=blocked;
	} else {
		// Pull the moving skin from the resident's own upper and lower
		// orbital margins, outside the photographic iris and white.
		float sample_x=mix(eyes.y,s>0.?eyes.x:eyes.z,1.+.43143*u);
		float fade=smoothstep(.53,1.02,length(vec2(u*.86,dy*88.)));
		float y=mix(zone>.0?.0084+.0052*v:-.0072-.005*v,vertical-levels.y,fade);
		float sample_y=y>.0?mix(eyes.w,features.x,y/(levels.x-levels.y)):
			mix(eyes.w,features.y,-y/(levels.y-levels.z));
		vec2 coord=vec2(sample_x,sample_y);
		vec3 source=texture(faces,coord).rgb;
		source=clamp(source+.24*(source-textureLod(faces,coord,3.1).rgb),vec3(.0),vec3(1.));
		vec2 cheek_x=eyes.y+(vec2(eyes.x,eyes.z)-eyes.y)*1.18;
		float cheek_y=mix(features.y,features.z,.12);
		vec3 base=.5*(texture(faces,vec2(cheek_x.x,cheek_y)).rgb+texture(faces,vec2(cheek_x.y,cheek_y)).rgb);
		vec3 skin=mix(base,complexion.rgb,.16);
		float distance_to_eye=zone>.0?dy-lid.y:lid.x-dy;
		float edge_line=line(distance_to_eye,zone>.0?.68:.34)*(1.-smoothstep(.95,1.19,abs(u)));
		float fold=line(distance_to_eye-2.31-.77*brightness,.48)*brightness;
		float root=smoothstep(.0,.45,v);
		vec3 grade=clamp(skin/max(base,vec3(.08)),vec3(.52),vec3(1.62));
		vec3 dermis=mix(source*grade,skin,(1.-root)*.27*(1.-fade));
		dermis*=mix(vec3(.86,.73,.68)+root*vec3(.14,.27,.32),vec3(1.),fade);
		if(zone>.0)dermis*=1.-.28*fold*(1.-.54*blink);
		float lash=zone>.0?.91:.41+.34*blink;
		ALBEDO=mix(dermis,vec3(.039,.014,.009),edge_line*lash);
		ALBEDO*=vec3(.91,.905,.89)/(vec3(1.)+.175*ALBEDO);
		SPECULAR=.22;
		ROUGHNESS=.71-.15*edge_line;
		BACKLIGHT=vec3(.038,.017,.010);
	}
}
