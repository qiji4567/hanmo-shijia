shader_type spatial;
uniform sampler2D pavers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_clay : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 dimensions = vec2(12.0,8.0);
uniform float paved = 0.0;
uniform bool bakery = false;
uniform vec2 hearth;
uniform vec2 bench;
varying vec2 local_metres;

void vertex() {
	local_metres = VERTEX.xz;
}
void fragment() {
	vec2 p = local_metres;
	vec2 clay_uv = p * .41;
	vec3 clay = texture(floor_clay, clay_uv).rgb;
	float variation = texture(floor_clay, p.yx * .146 + .28).r;
	vec3 brick = texture(pavers, p / vec2(1.76,1.47)).rgb;
	float entry = smoothstep(dimensions.y*.5-.92,dimensions.y*.5-.86,p.y);
	float brickwork = max(paved,entry);
	if (bakery) {
		float apron = max(abs(p.x-hearth.x)*.52,abs(p.y-hearth.y)*.59);
		brickwork = max(brickwork,1.0-smoothstep(.98,1.02,apron));
	}
	vec3 albedo = mix(clay * (.84 + .34*variation),brick,brickwork);
	if (bakery) {
		float ash = (1.0-smoothstep(.66,1.95,distance(p,hearth))) * (.52+variation);
		float flour = (1.0-smoothstep(.03,1.12,length((p-bench)*vec2(.85,1.38)))) * smoothstep(.19,.57,clay.r + variation*.30);
		albedo = mix(albedo,vec3(.115,.098,.082),ash*.48);
		albedo = mix(albedo,vec3(.65,.53,.36),flour*.44);
	}
	float h = dot(mix(clay,brick,brickwork),vec3(.3,.55,.15));
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 a = cross(dy,NORMAL), b = cross(NORMAL,dx);
	float det = dot(dx,a);
	NORMAL = normalize(max(abs(det),.000001)*NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))*.014);
	ALBEDO = albedo;
	ROUGHNESS = mix(.94,.82,brickwork);
	SPECULAR = .24;
}
