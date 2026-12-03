shader_type spatial;
render_mode cull_disabled;

uniform int finish;
uniform vec4 pigment:source_color=vec4(.65,.42,.23,1.);
uniform sampler2D fabric:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D baked_earth:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wheat_crust:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 local;
varying vec3 world;

float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void vertex(){
	if(finish==3){
		float free_edge=UV.y*UV.y;
		float phase=MODEL_MATRIX[3].x*.16+MODEL_MATRIX[3].z*.12;
		VERTEX.y+=free_edge*(.024*sin(8.*UV.x+TIME*1.8+phase)+.015*sin(16.*UV.x-TIME*2.6));
		VERTEX.z+=free_edge*.023*sin(12.*UV.x+TIME*2.3+phase);
	}
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 base=pigment.rgb;
	float roughness=.87;
	float spec=.25;
	float porous=grain(world.xz*8.6+world.y*.35);
	float micro=0.;
	if(finish==1){
		// Graduated bands of kiln glaze, and narrow throwing lines around the body.
		float streak=grain(vec2(UV.x*27.,local.y*2.7));
		float glaze=smoothstep(.31,.38,local.y+(streak-.5)*.12);
		base=mix(base*.86,base*vec3(.71,.92,1.03),glaze);
		float turning=cos(local.y*164.)*(1.-smoothstep(.009,.037,fwidth(local.y)));
		base*=.84+.24*porous+.06*turning;
		micro=.0009*turning;
		roughness=mix(.83,.30,glaze);
		spec=.43;
	}else if(finish==2){
		vec2 strand=UV*vec2(54.,17.);
		float u=cos(TAU*strand.x),v=cos(TAU*strand.y);
		float over=mod(floor(strand.x)+floor(strand.y),2.);
		float weave=mix(u,v,over);
		float resolve=1.-smoothstep(.18,.85,max(fwidth(strand.x),fwidth(strand.y)));
		float hoops=smoothstep(.60,.85,cos(local.y*TAU*4.));
		base*=(.55+.23*hoops+.28*weave*resolve+.27*porous);
		base=mix(base,base*vec3(.59,.63,.59),.44*smoothstep(.65,.96,v)*resolve);
		micro=.0045*weave*resolve;
	}else if(finish==3){
		float seams=abs(fract(UV.x*5.)-.5);
		float selvedge=min(UV.x,1.-UV.x);
		float trim=(1.-smoothstep(.004,.012,abs(selvedge-.035)))+float(UV.y>.91 && UV.y<.945);
		float weave=dot(texture(fabric,vec2(UV.x*4.,UV.y*1.9)).rgb,vec3(.30,.55,.15));
		base*=.77+.60*weave+.16*smoothstep(.35,.45,seams);
		base=mix(base,vec3(.58,.43,.24),clamp(trim,0.,1.)*.77);
	}else if(finish==6){
		vec2 fibres=vec2(UV.x*3.,UV.y*1.4);
		float strands=dot(texture(fabric,fibres).rgb,vec3(.30,.55,.15));
		float folds=cos(TAU*(UV.x*12.+.08*sin(UV.y*7.)));
		base*=.58+.62*strands+.13*folds*smoothstep(.33,.92,local.y);
	}else if(finish==4){
		vec2 p=local.xz+world.xz*.13;
		float blister=grain(p*18.)*.57+grain(p*55.)*.26+grain(p*6.5)*.17;
		float charred=smoothstep(.52,.77,blister);
		vec3 crust=texture(wheat_crust,local.xz*.92+vec2(.50)+.15*fract(MODEL_MATRIX[3].xz)).rgb;
		base=crust*mix(vec3(1.10,1.04,.97),vec3(.83,.74,.69),charred);
		vec2 sesame=fract(p*23.)-.5;
		float seed=(1.-smoothstep(.09,.19,length(sesame*vec2(.75,1.7))))*step(.68,hash(floor(p*23.)));
		base=mix(base,vec3(.67,.51,.28),seed*.83);
		micro=.0018*blister+.0024*dot(crust,vec3(.32,.55,.13));
	}else if(finish==5){
		float charcoal=grain(local.xz*9.)*.72+grain(local.xz*24.)*.28;
		float fissure=1.-smoothstep(.018,.080,abs(charcoal-.49));
		float live=fissure*(.84+.13*sin(TIME*2.4+local.x*8.));
		base=mix(base*.26,vec3(.12,.076,.050),charcoal);
		EMISSION=vec3(1.,.126,.008)*live*2.;
	}else if(finish==7 || finish==8){
		vec3 world_n=abs(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec2 uv=world_n.y>max(world_n.z,world_n.x)?world.xz:(world_n.x>world_n.z?world.zy:world.xy);
		vec3 clay=texture(baked_earth,uv*.77).rgb;
		float grit=dot(clay,vec3(.3,.55,.15));
		float coarse=grain(uv*5.3)*.58+grain(uv*17.)*.42;
		base*=.49+1.55*grit+.34*coarse;
		base=mix(base,base*vec3(.66,.69,.69),smoothstep(.48,.75,coarse)*.63);
		micro=.013*grit+.0038*coarse;
		if(finish==8){
			base=mix(base,clay,.53);
			float soot=smoothstep(.47,1.03,local.z+.29*coarse)*smoothstep(.30,1.13,local.y);
			float cracks=1.-smoothstep(.011,.047,abs(grain(uv*7.2+coarse*.73)-.39));
			float patch=smoothstep(.38,.67,.42*coarse+.58*grit);
			base=mix(base,vec3(.26,.194,.139),patch*.49);
			base*=1.-.49*soot-.20*cracks;
			micro-=.004*cracks;
		}
		roughness=.93;
	}else{
		base*=.85+.22*porous;
	}
	if(micro!=0.){
		vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX),across=cross(dy,NORMAL),along=cross(NORMAL,dx);
		float det=dot(dx,across);
		NORMAL=normalize((abs(det)+.000001)*NORMAL-sign(det)*(across*dFdx(micro)+along*dFdy(micro)));
	}
	ALBEDO=base;
	ROUGHNESS=roughness;
	SPECULAR=spec;
}
