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

vec3 parched_soil(vec3 original, vec2 p, float dryness, float fleck, float footprint) {
	if (dryness <= .001) return original;
	vec2 warped = p * 1.7 + .19 * vec2(sin(p.y*4.1 + sin(p.x)), cos(p.x*4.3+p.y));
	vec2 seam = abs(fract(warped) - .5);
	float cracks = (1. - smoothstep(.012, .053, min(seam.x, seam.y))) * (1. - smoothstep(.02, .20, footprint));
	vec3 dusty = mix(original, vec3(.40,.31,.17) * (.80+.35*fleck), .63);
	return mix(original, dusty * (1. - .57*cracks), dryness);
}

float blighted_rows(vec2 p) {
	return smoothstep(-.30,.33,sin(p.y*.11 + .7*sin(p.x*.13)) + .64*cos(p.x*.27+p.y*.02));
}
