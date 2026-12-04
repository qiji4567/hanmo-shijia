vec3 terrain_bump(vec3 normal, vec3 view_position, float height) {
	vec3 dx=dFdx(view_position),dy=dFdy(view_position);
	vec3 u=cross(dy,normal),v=cross(normal,dx);
	float det=dot(dx,u);
	return normalize(normal-sign(det)*(dFdx(height)*u+dFdy(height)*v)/max(abs(det),1e-20));
}

float terrain_grain_hash(vec2 cell) {
	// Hash integer lattice coordinates so both sides of a cell always agree,
	// including at large map coordinates where float hashes show square seams.
	uvec2 ij=uvec2(ivec2(cell));
	uint h=(ij.x*1597334677u)^(ij.y*3812015801u);
	h=(h^(h>>16u))*2246822519u;
	h=(h^(h>>13u))*3266489917u;
	return float((h^(h>>16u))>>8u)*(1.0/16777216.0);
}

float terrain_noise(vec2 p) {
	vec2 cell=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(terrain_grain_hash(cell),terrain_grain_hash(cell+vec2(1.,0.)),f.x),
		mix(terrain_grain_hash(cell+vec2(0.,1.)),terrain_grain_hash(cell+1.),f.x),f.y);
}

// Fine sand and silt live below the larger scanned clods. Skip each band
// when its grains merge within a pixel so a moving camera doesn't sparkle.
float mineral_grain(vec2 local_m, float footprint) {
	float sand=1.-smoothstep(.00012,.00048,footprint);
	if(sand<=0.) { return 0.; }
	vec2 m=mod(local_m,8.);
	float grains=(terrain_noise(m*1800.)-.5)*sand;
	float silt=1.-smoothstep(.000024,.00009,footprint);
	if(silt>0.) { grains+=(terrain_noise(m*11200.)-.5)*silt*.38; }
	return grains;
}

// Coverage, surface height (m) and diffuse reflectance variation. A shallow
// fall fills sheltered pockets first. The hummocks merge under a deep pack.
float snow_drift_noise(vec2 uv, vec2 cells) {
	vec2 p=fract(uv)*cells, i=floor(p), f=fract(p);
	vec2 next=mod(i+1.,cells);
	f=f*f*(3.-2.*f);
	return mix(mix(terrain_grain_hash(i),terrain_grain_hash(vec2(next.x,i.y)),f.x),
		mix(terrain_grain_hash(vec2(i.x,next.y)),terrain_grain_hash(next),f.x),f.y);
}

vec3 terrain_snow(vec2 local_m, float footprint, float amount, float retention) {
	if(amount<=.001 || retention<=.001) { return vec3(0.); }
	float pack=clamp(amount,0.,1.)*retention;
	float resolved=1.-smoothstep(.25,2.2,footprint);
	if(resolved<=0.) { return vec3(pack,0.,.5); }
	vec2 tile=mod(local_m,256.)/128.;
	vec2 axis=vec2(tile.x+tile.y*.5,tile.y-tile.x*.5);
	float drift=snow_drift_noise(axis,vec2(34.,104.))*.68+snow_drift_noise(axis,vec2(13.))*.32;
	float crust=snow_drift_noise(axis,vec2(282.,730.));
	float margin=pack*1.25-.14+(drift-.5)*1.16+(crust-.5)*.20;
	float coverage=mix(pack,smoothstep(.11,.84,margin)*smoothstep(0.,.085,pack),resolved);
	// Centimetre-scale wind lips between the metre-scale drifts. Their phase
	// is periodic on an eight-metre patch so the camera-relative origin can wrap.
	vec2 local=mod(local_m,8.);
	float phase=TAU*(1.875*local.x+3.125*local.y)+4.*crust+TAU*drift;
	float lip=pow(.5+.5*sin(phase),3.)*(1.-smoothstep(.023,.11,footprint));
	float grain=0.;
	if(footprint<.002) { grain=(terrain_noise(local*520.)-.5)*(1.-smoothstep(.0004,.002,footprint)); }
	float depth=coverage*(.071*drift+.019*crust+.006*lip+.0012*grain)*resolved;
	return vec3(coverage,depth,clamp(.02+.60*drift+.24*crust+.22*lip+.28*grain,0.,1.));
}

vec3 snow_reflectance(float grain) {
	return mix(vec3(.53,.625,.715),vec3(.96,.968,.975),grain);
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
