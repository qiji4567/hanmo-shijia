shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float greying = 0.0;
uniform bool knot = false;
uniform bool wisps = false;
uniform float parting = 0.0;
uniform vec2 weather_wind = vec2(1.6, 0.35);
uniform float wetness = 0.0;

varying vec3 strand_dir;

void vertex(){
	vec3 n=normalize(NORMAL);
	vec3 down=vec3(.0,-1.,.0);
	vec3 fallback=normalize(down-n*dot(n,down)+vec3(.0002,.0,.0));
	vec3 encoded=CUSTOM0.xyz*2.-1.;
	vec3 flow=CUSTOM0.a>.5?encoded:fallback;
	strand_dir=normalize(mat3(MODELVIEW_MATRIX)*flow);
	if(wisps){
		float speed=length(weather_wind);
		vec2 direction=weather_wind/max(speed,.05);
		vec3 local=(inverse(MODEL_MATRIX)*vec4(direction.x,.0,direction.y,.0)).xyz;
		float tip=smoothstep(.0,1.,UV.y);
		float sway=tip*(.00081+min(speed,12.)*.00054)*(1.-.45*wetness);
		VERTEX+=local*sway*(.62+.38*sin(TIME*(2.4+speed*.18)+VERTEX.x*186.));
		VERTEX.y+=tip*sway*.35*sin(TIME*5.1+VERTEX.z*201.);
	}
}

float lane_hash(float x){
	float p=fract(x*.1031);
	p*=p+33.33;
	return fract(p*(p+p));
}

float locks(float x,float count){
	float t=x*count;
	float a=floor(t);
	float f=fract(t);
	float value=mix(lane_hash(mod(a,count)),lane_hash(mod(a+1.,count)),f*f*(3.-2.*f));
	return mix(value,.5,smoothstep(.27,1.28,fwidth(t)));
}

float sin_angle(vec3 strand,vec3 light){
	float d=dot(strand,light);
	return sqrt(max(.0,1.-d*d));
}

void fragment(){
	vec2 uv=UV;
	float a=uv.x*TAU;
	float v=uv.y;
	float shape=sin(v*PI);
	float part=a-1.5*PI-parting;
	float t=uv.x+.0059*shape*sin(9.*a+parting+v*2.7)+.0016*shape*sin(23.*a-v*4.);
	float broad=locks(t,22.);
	float mid=locks(t+.0023*broad,71.);
	float w=t+.00092*sin(8.*v+mid*6.+broad);
	float fibre=locks(w,knot?137.:233.);
	float thread=locks(w+.00054*fibre,knot?282.:587.);
	float weave=locks(t-.00051*cos(5.1*v+part*11.),knot?65.:147.);
	float streak=(broad*.12+mid*.16+fibre*.39+thread*.16+weave*.17);
	float silver=smoothstep(.91-.39*greying,.97-.15*greying,fibre)*greying;
	float pitch=clamp(.056+.117*streak+greying*.24,.0,.78);
	vec3 dark=vec3(.91,.753,.64)*pitch;
	vec3 colour=mix(dark,vec3(.66,.65,.61),silver);
	float root=1.-smoothstep(.0,.15,v);
	float groove=pow(max(.0,cos(part)),65.)*(1.-smoothstep(.15,.63,v));
	float occlusion=(.47+streak)*(.93-.16*root-.18*groove);
	if(knot)occlusion*=.70+.27*smoothstep(.26,.53,v)-.49*smoothstep(.79,.99,v);
	vec3 T=normalize(strand_dir);
	vec3 S=normalize(cross(NORMAL,T)+vec3(.00001));
	NORMAL=normalize(NORMAL+S*((mid-.5)*.43+(weave-.5)*.49+(fibre-.5)*.21));
	vec3 sky=normalize(mat3(VIEW_MATRIX)*vec3(.21,1.,-.18));
	float shine=pow(sin_angle(T,normalize(VIEW+sky)),13.);
	float glint=shine*(.29+.71*streak)*smoothstep(-.5,.6,dot(NORMAL,sky));
	float rim=pow(1.-max(.0,dot(NORMAL,VIEW)),3.);
	ALBEDO=(colour+vec3(.053,.050,.045)*glint+vec3(.034,.031,.030)*rim)*occlusion;
	ALBEDO*=1.-wetness*.34;
	ROUGHNESS=mix(.56-.18*streak,.26,wetness);
	SPECULAR=.26+.14*wetness;
	if(wisps){
		float edge=abs(uv.x-.5);
		ALPHA=(1.-smoothstep(.38,.5,edge))*(1.-smoothstep(.76,1.,v));
		ALPHA_SCISSOR_THRESHOLD=.36;
		ALBEDO=colour*.88;
	}
}

void light(){
	float ndl=clamp((dot(NORMAL,LIGHT)+.4)/1.4,.0,1.);
	DIFFUSE_LIGHT+=ndl*ATTENUATION*LIGHT_COLOR*.263;
	vec3 tangent=normalize(strand_dir);
	vec3 h=normalize(VIEW+LIGHT);
	float primary=pow(sin_angle(tangent,h),mix(32.,54.,wetness));
	float secondary=pow(sin_angle(normalize(tangent+NORMAL*.127),h),14.);
	vec3 sheen=mix(vec3(.075,.069,.062),vec3(.22,.21,.19),greying);
	SPECULAR_LIGHT+=((primary+.43*secondary)*sheen*ndl*.31)*ATTENUATION*LIGHT_COLOR;
}
