shader_type spatial;
render_mode diffuse_burley;
uniform vec4 tone : source_color;
uniform bool floured;
varying vec3 hand;
void vertex(){hand=VERTEX;}
float grains(vec3 p){
	p=fract(p*vec3(.1031,.0973,.1099));
	p+=dot(p,p.yxz+31.71);
	return fract((p.x+p.y)*p.z);
}
void fragment(){
	float crease=abs(sin(hand.y*435.+hand.x*19.));
	float folds=(1.-smoothstep(.04,.22,crease))*.08;
	float dust=.23+.32*sin(hand.x*122.+hand.y*44.)+.14*sin(hand.z*310.+hand.y*90.);
	float pixels=1.-smoothstep(.0005,.0025,max(length(dFdx(hand)),length(dFdy(hand))));
	float grit=(grains(floor(hand*1250.))-.5)*pixels;
	float flour=floured ? clamp(dust-.1+grit*.26,0.,.51):0.;
	ALBEDO=mix(tone.rgb*(1.-folds),vec3(.69,.61,.48),flour);
	ROUGHNESS=.71+flour*.36;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH=.07;
#endif
	SPECULAR=.23;
}
