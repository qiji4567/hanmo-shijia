shader_type spatial;
render_mode cull_disabled;

uniform float fall_run;
uniform float runoff;
varying vec3 bed_position;

void vertex() {
	bed_position = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

void fragment() {
	// Distance increases uphill. Positive time carries the crests towards the mouth.
	float t=TIME*(0.9+1.2*runoff);
	float bend=noise2(bed_position.xz*0.51)*2.2;
	float ripple=noise2(vec2(UV.y*3.2+t*2.0,bed_position.z*1.25+bend));
	float small=noise2(vec2(UV.y*9.1+t*5.2,bed_position.z*2.5));
	float curtain=1.0-smoothstep(0.9,2.1,abs(UV.y-fall_run));
	float pool=1.0-smoothstep(1.0,11.5,abs(UV.y-fall_run+3.0));
	float threads=noise2(vec2(bed_position.z*5.8,bed_position.y*0.55+t*2.6));
	float spray=smoothstep(0.57-0.10*runoff,0.78,0.65*ripple+0.35*small);
	float foam=clamp(curtain*(0.24+0.52*threads)+pool*spray*0.73,0.0,1.0);
	float shallows=smoothstep(0.48,1.0,abs(UV.x*2.0-1.0));
	vec3 water=mix(vec3(0.075,0.19,0.18),vec3(0.16,0.24,0.20),shallows)+vec3(0.052)*(ripple+small-0.8);
	ALBEDO=mix(water,vec3(0.52,0.62,0.61),foam);
	SPECULAR=0.35;
	ROUGHNESS=mix(0.34,0.65,foam);
}
