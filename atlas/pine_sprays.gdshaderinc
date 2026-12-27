// Coarse foliage atlas mips fill the gaps between needles at arm's length.
// Split the four near shoots into staggered lateral sprays in rest UVs.
// UV2.y < -1 only on the near pine mesh. A distant crown keeps its atlas.
vec2 pine_outline(vec2 atlas_uv, float phase, float opacity) {
	vec2 p = (atlas_uv-vec2(.75,.009))/vec2(.224,.477);
	float footprint = max(fwidth(p.y),.48*fwidth(p.x));
	float close = 1.-smoothstep(.032,.119,footprint);
	if (phase >= -1. || close<=0.) return vec2(opacity,1.);
	float x = abs(p.x);
	float side = p.x<0. ? .41 : .0;
	float skew = .47 + .105*sin(phase+side*6.);
	float plane = p.y + x*(skew+.12*x);
	float rank = 8.5*plane+.16*sin(9.*plane+phase)+side;
	float row = floor(rank);
	float random_bud = fract(sin(row*13.27+phase*2.9+side)*487.53);
	float along = x / (.066+.47*plane);
	float band = abs(fract(rank)-.5);
	float flank = smoothstep(.02,.17,along);
	float blade = fract(30.*x-2.18*band+row*.31+side);
	float tip = 1.-abs(blade*2.-1.);
	float detail = 1.-smoothstep(.004,.016,footprint);
	float teeth = mix(.72,tip,detail);
	float spread = mix(.10,.31+.22*teeth,flank);
	spread *= 1.-smoothstep(.52,.79+.24*random_bud,along);
	float twig = 1.-smoothstep(spread-.025,spread+.035,band);
	twig *= 1.-smoothstep(.92,1.03,plane);
	float heart = 1.-smoothstep(.026,.062+.052*p.y,x);
	float alpha = max(heart,twig);
	float value = .82+.18*random_bud+.28*teeth*flank-.28*heart;
	return vec2(mix(opacity,alpha,close),mix(1.,value,close));
}
