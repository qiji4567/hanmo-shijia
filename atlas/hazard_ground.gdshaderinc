// Centre/radius use atlas coordinates on the regional mesh. A settlement
// uses a unit disk at its origin for the events affecting that settlement.
uniform vec4 drought_zone;
uniform vec4 flood_zone;
uniform vec4 snowstorm_zone;
uniform vec4 pests_zone;
uniform vec4 locust_zone;
uniform vec4 quake_zone;
uniform vec4 landslide_zone;

float impact(vec4 zone, vec2 site) {
	return zone.w * (1. - smoothstep(zone.z * .92, max(.001, zone.z), distance(zone.xy, site)));
}

// Follow the boundaries between irregular clods. Both rotated axes repeat
// after 64 m so changing the atlas detail origin leaves the pattern in place.
float soil_fissures(vec2 p, float footprint) {
	if (footprint >= .045) return 0.;
	vec2 uv = mod(p,64.)/64.;
	float exposed = snow_drift_noise(uv,vec2(42.));
	vec2 q = vec2(3.*uv.x+2.*uv.y,3.*uv.y-2.*uv.x)*64.;
	q += .09*vec2(sin(TAU*(195.*uv.y+82.*uv.x)),cos(TAU*(177.*uv.x-64.*uv.y)));
	vec2 base = floor(q), local = fract(q);
	vec2 nearest = vec2(10.);
	for (int y=-1;y<=1;y++) {
		for (int x=-1;x<=1;x++) {
			vec2 offset = vec2(float(x),float(y));
			vec2 cell = mod(base+offset,64.);
			vec2 centre = .14+.72*vec2(terrain_grain_hash(cell),terrain_grain_hash(cell+vec2(93.,71.)));
			vec2 delta = offset+centre-local;
			float d = dot(delta,delta);
			nearest.y = min(nearest.y,max(d,nearest.x));
			nearest.x = min(nearest.x,d);
		}
	}
	float gap = sqrt(nearest.y)-sqrt(nearest.x);
	float width = .029+footprint*3.;
	float coverage = (1.-smoothstep(.0,width,gap))*.029/width;
	return coverage*smoothstep(.18,.72,exposed)*(1.-smoothstep(.014,.045,footprint));
}

vec3 parched_soil(vec3 original, vec2 p, float dryness, float fleck, float footprint) {
	if (dryness <= .001) return original;
	float cracks = soil_fissures(p,footprint);
	vec3 dusty = mix(original, vec3(.40,.31,.17) * (.80+.35*fleck), .63);
	return mix(original, dusty * (1. - .37*cracks), dryness);
}

float blighted_rows(vec2 p) {
	return smoothstep(-.30,.33,sin(p.y*.11 + .7*sin(p.x*.13)) + .64*cos(p.x*.27+p.y*.02));
}
