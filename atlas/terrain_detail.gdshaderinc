vec3 terrain_bump(vec3 normal, vec3 view_position, float height) {
	vec3 dx=dFdx(view_position),dy=dFdy(view_position);
	vec3 u=cross(dy,normal),v=cross(normal,dx);
	float det=dot(dx,u);
	return normalize(normal-sign(det)*(dFdx(height)*u+dFdy(height)*v)/max(abs(det),1e-20));
}

float terrain_grain_hash(vec2 cell) {
	vec3 p=fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float terrain_granules(vec2 sample_position, float footprint) {
	float resolve=1.-smoothstep(.0004,.003,footprint);
	if(resolve<=0.) { return 0.; }
	vec2 coords=mod(sample_position,8.)*278.;
	vec2 cell=floor(coords),f=fract(coords)-.5;
	float pebble=terrain_grain_hash(cell);
	vec2 shift=vec2(terrain_grain_hash(cell+17.),terrain_grain_hash(cell-23.))-.5;
	vec2 skew=vec2(f.x+.24*f.y,f.y-.24*f.x)-shift*.36;
	float rise=1.-smoothstep(.04,.29+.13*pebble,length(skew));
	return rise*(.38+.62*pebble)*resolve;
}
