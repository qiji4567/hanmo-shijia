shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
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
	float pixel=length(fwidth(hand));
	float lod=1.-smoothstep(.00018,.0013,pixel);
	float pore=pow(.5+.5*sin(hand.x*2800.)*sin(hand.y*3300.)*sin(hand.z*2500.),3.0);
	float phase=hand.x*860.+hand.z*710.;
	float lane=abs(fract(phase)-.5);
	float aa=max(fwidth(phase),.001);
	float strand=(1.-smoothstep(.032,.032+aa,lane))*smoothstep(.4,.95,abs(sin(hand.y*1200.+phase)));
	float crease=pow(abs(sin(hand.y*86.+hand.x*14.)),18.);
	float knuckle=1.-smoothstep(.0,.004,abs(fract(hand.y*13.5+.12)-.5)-.455);
	vec3 skin=tone.rgb*(1.-crease*.08-knuckle*.06);
	skin*=1.-pore*.07*lod;
	skin=mix(skin,skin*vec3(1.14,1.06,.95)+vec3(.02,.012,.006),strand*lod*.7);
	float dust=.23+.32*sin(hand.x*122.+hand.y*44.)+.14*sin(hand.z*310.+hand.y*90.);
	float grit=(grains(floor(hand*1800.))-.5)*lod;
	float flour=floured ? clamp(dust-.1+grit*.26,0.,.51):0.;
	ALBEDO=mix(skin,vec3(.69,.61,.48),flour);
	float height=pore*.00004*lod-crease*.0001-knuckle*.00007;
	vec3 dpdx=dFdx(VERTEX), dpdy=dFdy(VERTEX);
	vec3 u=cross(dpdy,NORMAL), v=cross(NORMAL,dpdx);
	float det=dot(dpdx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(height)*u+dFdy(height)*v)+NORMAL*.0000001);
	ROUGHNESS=mix(.58,.34,strand*lod)+flour*.28;
	SPECULAR=.3;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH=.14;
	SSS_TRANSMITTANCE_COLOR=vec4(.95,.4,.3,1.);
#endif
}
