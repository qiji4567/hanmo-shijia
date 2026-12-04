// At arm's length a turning aggregate has six irregular lobes. Its silhouette
// filters down to a soft fleck once it occupies only one or two pixels.
float snowflake_alpha(vec2 p, float spin) {
	float radius = length(p);
	float pixel = max(fwidth(p.x), fwidth(p.y));
	float angle = atan(p.y, p.x + .00001) + spin;
	float arms = .5 + .5*cos(6.*angle);
	float outline = .60 + (.27*arms*arms + .08*sin(3.*angle))*(1.-smoothstep(.11,.55,pixel));
	float feather = clamp(pixel*.65, .085, .36);
	return 1.-smoothstep(outline-feather, outline+feather, radius);
}
