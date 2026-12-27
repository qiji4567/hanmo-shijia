shader_type spatial;
render_mode cull_disabled;
uniform bool spots = false;
uniform vec3 regional_tint = vec3(1.);
varying vec3 coat_point;

float seed2(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float fleck(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(seed2(i),seed2(i+vec2(1,0)),t.x),
		mix(seed2(i+vec2(0,1)),seed2(i+vec2(1)),t.x),t.y);
}

void vertex() { coat_point = VERTEX; }

void fragment() {
	vec3 p = coat_point;
	vec2 grain = vec2(p.x,p.y+.32*p.z+.09*sin(p.x*4.3));
	float tufts = fleck(grain*vec2(14.,29.));
	vec2 strands = grain*vec2(125.,790.)+tufts*2.1;
	float resolved = 1.-smoothstep(.4,1.4,max(fwidth(strands.x),fwidth(strands.y)));
	float fibre = mix(.5,fleck(strands),resolved);
	vec3 srgb = COLOR.rgb*(.85+.23*tufts+.13*(fibre-.5));
	if (spots) {
		vec2 uv = vec2((p.x+.72)*10.,(p.y+.035*sin(7.*p.x))*19.);
		uv.x += mod(floor(uv.y),2.)*.5;
		vec2 cell = floor(uv);
		vec2 centre = .5+(vec2(seed2(cell),seed2(cell+21.))-.5)*.38;
		float edge = length((fract(uv)-centre)*vec2(.83,1.18));
		float aa = min(.09,fwidth(edge))+.025;
		float patch = 1.-smoothstep(.22-aa,.22+aa,edge+.035*(fibre-.5));
		float band = smoothstep(.79,.93,p.y)*(1.-smoothstep(1.07,1.16,p.y))*(1.-smoothstep(.12,.38,p.x));
		srgb = mix(srgb,vec3(.83,.75,.60),patch*band*(.45+.46*seed2(cell+7.)));
	}
	srgb *= regional_tint;
	ALBEDO = OUTPUT_IS_SRGB ? srgb : pow(max(srgb,vec3(0.)),vec3(2.2));
	ROUGHNESS = .90+.065*tufts;
	SPECULAR = .18;
}
