// Stagger every row in rest space. Cubic interpolation across the roots
// and tips avoids visible rectangular patches when the head turns.
float fur_noise(vec2 q,float seed) {
	vec2 cell=floor(q);
	vec2 uv=smoothstep(vec2(0.),vec2(1.),fract(q));
	return mix(mix(hash(cell+seed),hash(cell+vec2(1.,0.)+seed),uv.x),
		mix(hash(cell+vec2(0.,1.)+seed),hash(cell+vec2(1.,1.)+seed),uv.x),uv.y)-.5;
}
float undercoat(vec3 p, float seed, float coarseness, float wet) {
	float width=length(fwidth(p));
	float fine=1.-smoothstep(.00065,.0038,width);
	float mid=1.-smoothstep(.003,.012,width);
	float coat=1.;
	if(mid>0.){
		float cheek=smoothstep(.48,.78,p.x);
		float bend=.026*sin(6.4*p.x+.53*seed)+.013*sin(p.y*10.6-p.z*8.);
		float strand=p.y-.23*p.x+bend+.33*abs(p.z)+.12*cheek*p.x;
		vec2 uv=vec2(p.x+.41*p.y, strand)/coarseness;
		float part=fur_noise(uv*vec2(12.,39.),seed);
		uv.y+=.004*part;
		float tufts=fur_noise(uv*vec2(28.,234.),seed);
		coat+=mid*((.11+.09*wet)*tufts+.056*part);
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
			coat+=fine*((shade-.39)*.44*length_mask*taper+.14*fur_noise(uv*vec2(83.,1190.),seed));
		}
	}
	return coat;
}
