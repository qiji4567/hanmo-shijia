// Stagger every row in rest space. Cubic interpolation across the roots
// and tips avoids visible rectangular patches when the head turns.
float fur_noise(vec2 q,float seed) {
	vec2 cell=floor(q);
	vec2 uv=smoothstep(vec2(0.),vec2(1.),fract(q));
	return mix(mix(hash(cell+seed),hash(cell+vec2(1.,0.)+seed),uv.x),
		mix(hash(cell+vec2(0.,1.)+seed),hash(cell+vec2(1.,1.)+seed),uv.x),uv.y)-.5;
}
vec2 coat_rows(vec3 p,float seed){
	float cheek=smoothstep(.48,.78,p.x);
	float bend=.026*sin(6.4*p.x+.53*seed)+.013*sin(p.y*10.6-p.z*8.);
	float strand=p.y-.23*p.x+bend+.33*abs(p.z)+.12*cheek*p.x;
	float throat=smoothstep(.18,.42,p.x)*(1.-smoothstep(.56,.82,p.x));
	strand-=.38*(p.x-.46)*throat+.016*throat*sin(12.*p.y+2.8*abs(p.z));
	return vec2(p.x+.41*p.y, strand);
}
float undercoat(vec3 p, float seed, float coarseness, float wet) {
	float width=length(fwidth(p));
	float fine=1.-smoothstep(.00065,.0038,width);
	float mid=1.-smoothstep(.003,.012,width);
	float coat=1.;
	if(mid>0.){
		vec2 uv=coat_rows(p,seed)/coarseness;
		float part=fur_noise(uv*vec2(12.,39.),seed);
		uv.y+=.004*part;
		float tufts=fur_noise(uv*vec2(28.,234.),seed);
		coat+=mid*((.21+.10*wet)*tufts+.074*part);
		if(fine>0.){
			vec2 at=uv*vec2(53.,838.);
			float row=floor(at.y);
			at.x+=hash(vec2(row,seed))*19.;
			vec2 cell=floor(at);
			float shade=hash(cell+seed);
			float tip=fract(at.x);
			float length_mask=smoothstep(0.,.29,tip)*(1.-smoothstep(.61,1.,tip));
			float shaft=abs(fract(at.y)-.5+(tip-.5)*(.46*shade-.23));
			float taper=1.-smoothstep(.04,.41-.15*tip,shaft);
			coat+=fine*((shade-.39)*.57*length_mask*taper+.14*fur_noise(uv*vec2(83.,1190.),seed));
		}
	}
	return coat;
}

// Use the same weather as the grass. Wind is horizontal in world space,
// projected onto the rotated coat, then along the skin at each follicle.
uniform vec2 coat_wind=vec2(0.);
vec3 comb_wind(mat4 model,vec3 n,vec3 root,float h,float clock,float wet,float softness) {
	float strength=min(1.,length(coat_wind)*.116);
	vec3 wind=vec3(coat_wind.x,0.,coat_wind.y)/max(.1,length(coat_wind));
	vec3 flow=vec3(dot(wind,normalize(model[0].xyz)),dot(wind,normalize(model[1].xyz)),dot(wind,normalize(model[2].xyz)));
	vec3 tangent=flow-n*dot(n,flow);
	float wave=dot(model[3].xz,wind.xz)*.28-clock*1.74+dot(root,flow)*6.;
	float flick=sin(clock*7.3+root.x*16.+root.y*12.+abs(root.z)*9.);
	float force=(.60+.26*sin(wave)+.14*flick)*strength*(1.-.76*wet);
	return tangent*(.008*softness*force*h*h);
}

// Streaming rows of short facial fibres. Warp both sides of the part
// in head space so the hair grows around the eyelid and along the nose.
float facial_nap(vec3 p, vec2 eye, float seed, float footprint) {
	float resolved=1.-smoothstep(.00061,.0025,footprint);
	if(resolved<=0.)return 0.;
	float bridge=p.y-eye.y+.32*(p.x-eye.x);
	float turn=atan(bridge,.0001+abs(p.z));
	float radial=.089*turn;
	float brow=exp(-abs(p.x-eye.x)*17.);
	radial+=.009*brow*sin(6.*turn)+.002*sin(42.*p.x+5.*turn);
	vec2 uv=vec2(p.x-.34*bridge,radial);
	uv.y+=.002*fur_noise(uv*vec2(49.,157.),seed);
	vec2 q=uv*vec2(103.,1080.);
	q.x+=hash(vec2(floor(q.y),seed));
	float tuft=hash(floor(q)+seed);
	vec2 cell=fract(q);
	float stalk=abs(cell.y-.5+(cell.x-.5)*(.6*tuft-.3));
	float shaft=1.-smoothstep(.04,.16+.21*cell.x,stalk);
	float taper=smoothstep(.0,.28,cell.x)*(1.-smoothstep(.76,1.,cell.x));
	return resolved*(tuft-.44)*shaft*taper;
}
