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
	float digit=step(2.,UV.x);
	float arm=1.-step(0.,UV.x);
	float u=(fract(UV.x)-.071)/.87;
	float v=UV.y;
	float nail_width=mix(.128,.151,step(6.,UV.x));
	vec2 bed=vec2((v-.75)/nail_width,(u-.833)/.129);
	float nail_distance=length(max(abs(bed)-vec2(.47,.52),vec2(0.)))-.47;
	float fade=1.-smoothstep(.09,.35,max(fwidth(u),fwidth(v)));
	float nail=digit*(1.-smoothstep(-.09,.1,nail_distance))*fade;
	float rim=digit*(1.-smoothstep(0.,.164,abs(nail_distance)))*fade;
	float back=.5-.5*sin(v*TAU);
	float fold=min(abs(u-.38+.01*sin(3.*v*TAU)),abs(u-.708+.014*cos(2.*v*TAU)));
	float crease=digit*(1.-smoothstep(.003,.021,fold))*fade;
	float knuckle=digit*(1.-smoothstep(.018,.112,fold))*back;
	float wrist=arm*(1.-smoothstep(.0015,.013,abs(UV.x+.967+.006*sin(v*TAU*2.))));
	vec3 skin=tone.rgb*(1.-crease*.113-wrist*.065);
	skin*=mix(vec3(1.),vec3(1.10,.923,.89),knuckle*.54);
	// UV2 lies on the rest surface. Tendons, skin variation and tiny
	// vessels follow the spreading fingers without swimming over the mesh.
	float tissue=0.;
	if(arm<.5) {
		vec2 p=UV2*1000.;
		float end=smoothstep(6.,60.,-p.y);
		float upper=back*(1.-smoothstep(68.,87.,-p.y));
		float ridge=0.;
		float joint=0.;
		for(int i=0;i<4;i++){
			float n=float(i)-1.5;
			float x=p.x-n*mix(7.,18.,end);
			float h=p.y+63.-abs(n+.44)*3.;
			ridge+=exp(-x*x*.13);
			joint+=exp(-.014*x*x-.034*h*h);
		}
		float blue=p.x+7.+5.*sin(.08*p.y)+1.8*sin(.214*p.y+1.3);
		float vessel=exp(-blue*blue*.42)*upper*smoothstep(5.,18.,-p.y);
		float tint=sin(.54*p.x+.21*p.y)*sin(.35*p.y)*.018;
		float nail_root=smoothstep(.715,.75,u)*(1.-smoothstep(.75,.8,u))*nail;
		skin*=vec3(1.+tint,1.,.977-tint)-vec3(.105,.04,.025)*vessel;
		skin*=1.+upper*(vec3(.103,-.032,-.054)*joint+vec3(.035)*ridge);
		skin+=vec3(.048,.051,.043)*nail_root;
		tissue=upper*(ridge*.00028+joint*.00023)+vessel*.00016;
	}
	float vein=1.-smoothstep(.002,.027,abs(v-.711-.036*sin(5.8*UV.x)-.022*sin(11.*UV.x)));
	skin=mix(skin,skin*vec3(.82,.99,.97),vein*.44*arm*smoothstep(.16,.72,-UV.x));
	skin*=1.-pore*.07*lod;
	skin=mix(skin,skin*vec3(1.14,1.06,.95)+vec3(.02,.012,.006),strand*lod*.7);
	vec3 nail_bed=skin*vec3(1.08,1.03,1.06)+vec3(.033,.021,.022);
	nail_bed+=vec3(.094,.091,.076)*smoothstep(.876,.921,u);
	skin=mix(skin,nail_bed,nail)*(1.-.117*rim);
	float dust=.23+.32*sin(hand.x*122.+hand.y*44.)+.14*sin(hand.z*310.+hand.y*90.);
	float grit=(grains(floor(hand*1800.))-.5)*lod;
	float flour=floured ? clamp(dust-.1+grit*.26,0.,.51):0.;
	flour*=mix(1.,.38*smoothstep(.48,.99,-UV.x),arm);
	ALBEDO=mix(skin,vec3(.69,.61,.48),flour);
	ALBEDO*=vec3(.89,.85,.84)/(vec3(1.)+.15*ALBEDO);
	float height=tissue+pore*.00004*lod-crease*.00009+knuckle*.00014+nail*.00019-rim*.00008-wrist*.00013;
	vec3 dpdx=dFdx(VERTEX), dpdy=dFdy(VERTEX);
	vec3 grad_x=cross(dpdy,NORMAL), grad_y=cross(NORMAL,dpdx);
	float det=dot(dpdx,grad_x);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(height)*grad_x+dFdy(height)*grad_y)+NORMAL*.0000001);
	ROUGHNESS=mix(mix(.58,.39,strand*lod),.385,nail)+flour*.28;
	SPECULAR=.252+.079*nail;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH=.14;
	SSS_TRANSMITTANCE_COLOR=vec4(.95,.4,.3,1.);
#endif
}
