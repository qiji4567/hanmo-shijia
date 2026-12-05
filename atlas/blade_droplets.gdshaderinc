// Sample on the blade itself so the beads move with a swaying stem.
float blade_beads(vec3 stem, float film, float footprint) {
	if (film < .02 || footprint > .004) return 0.;
	vec2 pattern = vec2(stem.x + .65 * stem.z, stem.y) * 47.;
	vec2 cell = floor(pattern);
	float seed = fract(sin(dot(cell,vec2(92.7,57.3))) * 127.1);
	vec2 drop = fract(pattern) - (.31 + .36 * vec2(seed, fract(seed * 17.)));
	float shape = length(drop * vec2(1.1,.79));
	return (1. - smoothstep(.045,.15,shape)) * step(1.-film*.70, seed) *
		(1.-smoothstep(.001,.004,footprint));
}
