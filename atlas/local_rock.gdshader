shader_type spatial;
render_mode cull_disabled;
uniform float snow=0.;
uniform float damp=0.;
varying vec3 p;
varying float up;
void vertex(){p=VERTEX+MODEL_MATRIX[3].xyz;up=(MODEL_NORMAL_MATRIX*NORMAL).y;}
float hash3(vec3 x){return fract(sin(dot(x,vec3(45.91,77.72,123.19)))*43758.545);}
float noise3(vec3 x){
	vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
	return mix(mix(mix(hash3(i),hash3(i+vec3(1.,0.,0.)),f.x),mix(hash3(i+vec3(0.,1.,0.)),hash3(i+vec3(1.,1.,0.)),f.x),f.y),
	mix(mix(hash3(i+vec3(0.,0.,1.)),hash3(i+vec3(1.,0.,1.)),f.x),mix(hash3(i+vec3(0.,1.,1.)),hash3(i+1.),f.x),f.y),f.z);
}
void fragment(){
	float grain=noise3(p*11.)*.62+noise3(p*44.)*.38;
	float moss=smoothstep(.52,.75,noise3(p*4.));
	ALBEDO=mix(mix(vec3(.16,.15,.13),vec3(.36,.35,.31),grain),vec3(.13,.17,.094),moss*.62);
	ALBEDO=mix(ALBEDO*(1.-damp*.24),vec3(.71,.75,.74),snow*smoothstep(.12,.85,up));
	ROUGHNESS=.96-.23*damp;
}

