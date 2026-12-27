shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
uniform float beat = 0.;
varying vec2 p;
varying float spray;

// Drops and wave fronts use the same clock as the animal, including on pause.
void vertex() {
	p = VERTEX.xz;
	spray = 0.;
	if (UV2.x > .5) {
		float k = UV2.x;
		float launch = UV2.y;
		float a = 2.39996*k;
		float t = beat-launch;
		float up = 1.1+.79*fract(k*.618);
		float h = (up-4.9*t)*t;
		VERTEX += vec3(.09+.9*launch + (.38+.53*cos(a))*t,h,.7*sin(a)*t);
		spray = h>0. ? 1. : -1.;
	}
}
float rings(vec2 q, float t) {
	float r = length(q);
	float d = r-.09-.52*t;
	float wave = exp(-abs(d)*85.)+.53*exp(-abs(d+.084)*70.)+.16*exp(-abs(d+.156)*65.);
	float arc = .70+.30*sin(28.*q.x+6.*sin(q.y*15.)-t*2.);
	return wave*arc*smoothstep(0.,.13,t)*(1.-smoothstep(.55,2.46,t));
}
void fragment() {
	if (spray<0.) discard;
	float t = min(beat,1.);
	float arc = sin(3.14159*t);
	vec2 trail = p-vec2(.90*t,0.);
	float crest = rings(p-vec2(.18,0.),beat-.09)+rings(p-vec2(.76,0.),beat-.78);
	float wake = exp(-abs(abs(trail.y)-.064+trail.x*.37)*80.)*smoothstep(-.56,-.1,trail.x)*(1.-smoothstep(-.1,.02,trail.x));
	float glint = clamp(crest+.7*arc*wake+spray,0.,1.);
	float shadow = exp(-dot(trail*vec2(4.,9.),trail*vec2(4.,9.)))*arc;
	float a = glint*.69 + .3*shadow;
	if (a<.009) discard;
	ALBEDO=mix(vec3(.012,.06,.054),vec3(.69,.84,.81),smoothstep(.03,.45,glint));
	ALPHA=a;
	ROUGHNESS=.16;
	SPECULAR=.83;
}
