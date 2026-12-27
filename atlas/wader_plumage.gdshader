shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

float grain(vec2 p){
	vec3 h=fract(p.xyx*vec3(.1031,.103,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z)-.5;
}

float down(vec2 uv){
	vec2 p=floor(uv);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(uv));
	return mix(mix(grain(p),grain(p+vec2(1.,0.)),f.x),
		mix(grain(p+vec2(0.,1.)),grain(p+1.),f.x),f.y);
}

void fragment(){
	float zone=UV2.y;
	vec3 base=COLOR.rgb;
	vec3 p=vec3(UV,UV2.x);
	vec3 footprint=fwidth(p);
	float detail=1.-smoothstep(.0008,.006,length(footprint));
	float rough=.88;
	float spec=.13;
	if(zone>.5 && zone<1.5){
		// Follow the curl of the S-neck without projecting the chest onto
		// the back. Thin, broken dark streaks under the throat.
		float rise=smoothstep(.10,.28,p.x);
		float y=p.y-.017-.127*rise;
		float arc=atan(abs(p.z)+.0001,y);
		float flow=.072*arc+.009*sin(19.*p.x+arc);
		float coverts=down(vec2(p.x*37.,flow*183.));
		float fibres=down(vec2(p.x*81.,(flow+coverts*.004)*507.));
		float collar=smoothstep(.01,.12,p.x)*(1.-smoothstep(.20,.30,p.x))*smoothstep(1.38,2.48,arc);
		float streak=smoothstep(.02,.41,coverts+.35*fibres)*collar;
		base=mix(base*.81,vec3(.19,.22,.24),streak*.85);
		base*=1.+(.24*coverts+.26*fibres)*detail;
	}else if(zone>1.5 && zone<2.5){
		float side=abs(UV.x);
		float fan=UV.y-.135*side-.037*side*side;
		float density=1.-smoothstep(.012,.053,fwidth(fan));
		float barbs=down(vec2(side*5.,fan*74.));
		float shaft=1.-smoothstep(.0,.095,side);
		float rim=smoothstep(.72,1.,side);
		base*=.84+.105*UV.y+density*(.30*barbs+.17*shaft-.16*rim);
		rough=.78;
		spec=.18;
	}else if(zone>2.5){
		float eye=length((vec3(p.xy,abs(p.z))-vec3(.347,.157,.046))/vec3(.014,.012,.012));
		if(eye<1. && zone<3.5){
			rough=.20;
			spec=.44;
		}else if(zone>3.5 || (p.x>.36 && base.r>base.b*1.45)){
			float groove=1.-smoothstep(.0003,.0022,abs(p.y-(.137-.015*(p.x-.40))));
			base*=.82+.15*smoothstep(.38,.54,p.x)-.31*groove;
			rough=.57;
		}else{
			float flow=p.y+.61*abs(p.z)+.007*sin(p.x*51.);
			base*=.82+.23*down(vec2(p.x*86.,flow*456.))*detail;
		}
	}
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(max(base,vec3(0.)),vec3(2.2));
	ROUGHNESS=rough;
	SPECULAR=spec;
}
