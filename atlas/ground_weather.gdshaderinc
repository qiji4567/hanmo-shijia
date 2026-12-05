// At low snowpack only sheltered patches hold snow. Their edges retreat as
// warmth thaws the pack; exposed ground can collect the resulting moisture.
float snow_on_ground(float pack, float shelter) {
	float threshold = .06 + .66 * (1. - clamp(shelter, 0., 1.));
	return smoothstep(threshold, threshold + .24, pack);
}

float pooled_water(float wetness, float hollow, float flatness) {
	return smoothstep(.28, .92, wetness) * smoothstep(.53, .80, hollow) * flatness;
}

float rain_rings(vec2 metres, float rain, float time, float footprint) {
	if (rain <= .01 || footprint > .045) return 0.;
	vec2 grid = metres * 3.;
	vec2 cell = floor(grid);
	float seed = fract(dot(fract(cell * vec2(.1031,.11369)),vec2(12.9898,78.233)));
	vec2 centre = .5 + .28 * vec2(sin(seed * 31.), cos(seed * 49.));
	float age = fract(time * (.8 + rain + seed * .4) + seed);
	float edge = abs(length(fract(grid) - centre) - .30 * age);
	return rain * (1. - smoothstep(.018,.048,edge)) * (1. - age) * (1. - smoothstep(.012,.045,footprint));
}
