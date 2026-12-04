shader_type spatial;
render_mode cull_disabled;
uniform vec2 stride = vec2(0.);
varying vec3 point;

float grain(vec3 p){
	p = fract(p*.1031);
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p){
	vec3 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(mix(grain(i),grain(i+vec3(1,0,0)),f.x),mix(grain(i+vec3(0,1,0)),grain(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(grain(i+vec3(0,0,1)),grain(i+vec3(1,0,1)),f.x),mix(grain(i+vec3(0,1,1)),grain(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){
	point=VERTEX;
	if (UV2.x>.5) {
		float joint=clamp(1.-VERTEX.y/max(.01,UV2.y),0.,1.);
		float beat=stride.x+(UV2.x>1.5 ? 3.14159 : 0.);
		VERTEX.x+=sin(beat)*stride.y*joint;
		VERTEX.y+=max(0.,cos(beat))*stride.y*.58*joint*joint;
	}
}
void fragment(){
	// The axis follows the lay of the coat from the nape towards the rump.
	float slope=.2*sin(point.x*7.)+.2;
	vec3 hair=vec3(point.x*85.,(point.y+slope*point.x)*590.,point.z*570.);
	float tuft=noise3(point*vec3(14.,23.,24.));
	float micro=mix(.52,noise3(hair),1.-smoothstep(.26,1.9,length(fwidth(hair))));
	float guard=smoothstep(.69,.90,micro)*smoothstep(.4,.77,tuft);
	vec3 locks=vec3(point.x*33.,(point.y+slope*point.x)*140.,point.z*120.);
	float groom=mix(.5,noise3(locks),1.-smoothstep(.5,1.6,length(fwidth(locks))));
	vec3 pigment=COLOR.rgb*(.81+.15*tuft+.17*groom+.10*micro-.11*guard);
	ALBEDO=OUTPUT_IS_SRGB ? pigment : pow(max(pigment,vec3(0.)),vec3(2.2));
	ROUGHNESS=.94;
	SPECULAR=.11;
}
