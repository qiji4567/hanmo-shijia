shader_type spatial;
render_mode cull_disabled;

// UV.x is signed lateral distance from the centreline, UV.y chainage.
// Use the same curb offset and gauges as the passing carts.
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float snow=0.;
uniform float lane=.75;
uniform float half_axle=.61;
uniform float small_axle=.5063;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=world.xz;
	vec2 r=mat2(vec2(.8,.6),vec2(-.6,.8))*p;
	vec3 dust=texture(soil_scan,p*.302).rgb;
	vec3 stones=texture(packed_scan,r*.73).rgb;
	float patchiness=texture(soil_scan,r*.054).r;
	float fines=texture(soil_scan,p*1.37).g;
	float light=dot(dust,vec3(.3,.56,.14));
	float grain=dot(stones,vec3(.3,.56,.14));
	float width=fwidth(UV.x);
	float near=1.-smoothstep(.035,.175,width);
	float displacement=.028*sin(.81*UV.y+.34)+.021*sin(1.39*UV.y)+.076*(grain-.24);
	float from_lane=abs(abs(UV.x+displacement)-lane);
	float line=min(abs(from_lane-half_axle),abs(from_lane-small_axle)+.044);
	float rut=(1.-smoothstep(.021,.113+.04*light,line))*near;
	float lip=(1.-smoothstep(.012,.075,abs(line-.128)))*near;
	float compact=(1.-smoothstep(.018,.36,line))*(.68+patchiness*.47);
	vec3 dirt=COLOR.rgb*(.50+.66*light+.48*grain+.33*patchiness+.18*fines);
	float rough=.95-.12*compact-.08*rut;
	float relief=(.56*light+.44*grain)*.024+.007*fines;
	if(UV2.x>1.5){
		// Timber bridge deck. Rain wets the wood without adding earth ruts.
		vec3 board=texture(timber_scan,vec2(UV.x*.36,UV.y*.32)).rgb;
		dirt=COLOR.rgb*(.74+.68*dot(board,vec3(.30,.56,.14)));
		relief=.007*board.g;
		rough=.79;
	}else if(UV2.x<-.5){
		vec2 seed=floor(p*16.);
		float grit=fract(sin(dot(seed,vec2(31.05,17.81)))*4123.);
		if(UV2.y<clamp(.56*grit+.44*grain,.025,.99))discard;
	}else{
		dirt*=1.-.13*compact-.23*rut+.099*lip;
		relief+=.004*lip-.013*rut;
		dirt*=1.-wet*(.12+.27*rut);
		rough-=wet*(.16+.26*rut);
	}
	// Surface gradient in view space, independent of the road heading.
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 tx=cross(dy,NORMAL),ty=cross(NORMAL,dx);
	float det=dot(dx,tx);
	vec3 slope=(dFdx(relief)*tx+dFdy(relief)*ty)*sign(det);
	NORMAL=normalize(NORMAL-clamp(slope/max(abs(det),.0000001),vec3(-.52),vec3(.52))*near);
	float white=clamp(snow*(1.12-.29*compact+.26*(light-.28)),0.,1.);
	ALBEDO=mix(dirt*(1.-wet*.16),vec3(.76,.81,.82),white);
	ROUGHNESS=mix(clamp(rough,.23,.99),.95,white);
	SPECULAR=.19;
}
