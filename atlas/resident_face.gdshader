shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 complexion : source_color;
uniform vec4 eyes;
uniform vec4 features;
uniform vec4 levels;
uniform int part = 0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform float hair_style = 0.;
uniform float hair_grey = 0.;
uniform float speech = 0.;
uniform float lip_round = 0.;
uniform float dental = 0.;
uniform float smile = 0.;
uniform float frown = 0.;
uniform float surprise = 0.;
uniform float lid_drop = 0.;
uniform float pursuit = 0.;
uniform float gaze_down = 0.;
uniform float bite_open = 0.;
uniform float inset_eyes = 0.;
#else
instance uniform float hair_style = 0.;
instance uniform float hair_grey = 0.;
instance uniform float speech = 0.;
instance uniform float lip_round = 0.;
instance uniform float dental = 0.;
instance uniform float smile = 0.;
instance uniform float frown = 0.;
instance uniform float surprise = 0.;
instance uniform float lid_drop = 0.;
instance uniform float pursuit = 0.;
instance uniform float gaze_down = 0.;
instance uniform float bite_open = 0.;
instance uniform float inset_eyes = 0.;
#endif

varying vec3 head;
varying vec3 rest;
varying float blink_w;
varying float jaw_w;

void vertex(){
	rest = VERTEX;
	head = VERTEX;
	blink_w = 0.;
	jaw_w = 0.;
	if (part == 0) {
		blink_w = lid_drop*(1.-inset_eyes);
		jaw_w = max(bite_open,speech);
		float front = smoothstep(.010,.052,-VERTEX.z);
		float lateral = abs(VERTEX.x);
		float eye_x = (lateral-.035)/.022;
		float eye_y = VERTEX.y-levels.y;
		float inset=(1.-smoothstep(.012,.021,abs(lateral-.035)))*(1.-smoothstep(.004,.0113,abs(eye_y)));
		VERTEX.z+=front*inset_eyes*inset*.0037;
		float upper_lid = exp(-eye_x*eye_x-pow((eye_y-.007)/.011,2.))*front*smoothstep(-.006,.005,eye_y);
		float lower_lid = exp(-eye_x*eye_x-pow((eye_y+.006)/.009,2.))*front*smoothstep(.005,-.008,eye_y);
		VERTEX.y -= blink_w*.0062*upper_lid;
		VERTEX.y += blink_w*.0021*lower_lid;
		VERTEX.z -= blink_w*.0010*(upper_lid+lower_lid);
		// Split lip rims follow different arcs. The recessed strip shares
		// their border vertices, including at the stationary commissures.
		float height_lip = rest.y - levels.w;
		float span = (1. - smoothstep(.009,.024,lateral)) * front;
		float rim = span * (1. - smoothstep(.001,.023,abs(height_lip)));
		float lower_jaw = smoothstep(.0002,.016,-height_lip) * front
			* (1. - smoothstep(.022,.078,lateral)) * smoothstep(-.46,.0,UV2.y);
		VERTEX.y += jaw_w * (rim * mix(.0035,-.0155,UV2.x) - lower_jaw*.007);
		VERTEX.z += jaw_w * (rim * (.002*UV2.x + UV2.y*sin(PI*UV2.x)*.010) + lower_jaw*.0045);
		float surround = front * (1.-smoothstep(.014,.040,lateral))
			* (1.-smoothstep(.002,.020,abs(height_lip)));
		VERTEX.x -= lip_round * rest.x * surround * .33;
		VERTEX.z -= lip_round * surround * .0047;
		VERTEX.y += dental * rim * UV2.x * .0006;
		float corner = exp(-pow((lateral-.022)/.011,2.)-pow((VERTEX.y-levels.w)/.013,2.))*front;
		VERTEX.y += smile*.008*corner;
		VERTEX.x += sign(VERTEX.x)*smile*.0034*corner;
		VERTEX.y -= frown*.0055*corner;
		float brow = exp(-eye_x*eye_x-pow((eye_y-.022)/.012,2.))*front;
		VERTEX.y -= frown*.0065*brow;
		VERTEX.y += surprise*.009*brow;
	}
}

float portrait_height(float y){
	if (y > levels.y) {
		return mix(eyes.w, features.x, clamp((y-levels.y)/(levels.x-levels.y), 0., 1.));
	}
	if (y > levels.z) {
		return mix(eyes.w, features.y, (levels.y-y)/(levels.y-levels.z));
	}
	if (y > levels.w) {
		return mix(features.y, features.z, (levels.z-y)/(levels.z-levels.w));
	}
	return mix(features.z, features.w, clamp((levels.w-y)/(levels.w+.109), 0., 1.));
}

// Match the scalp outline in ResidentHead and shade the short hairs below it.
float hairline(float a){
	float direction = sin(a);
	float front = max(-direction,0.);
	float height = mix(.037,.097,smoothstep(.02,.85,front))-.115*smoothstep(.03,.94,direction);
	float parting = vec4(0.,.36,-.40,.22)[int(hair_style)];
	float centre = vec4(-.007,.004,.006,-.003)[int(hair_style)];
	float part_angle = a-PI*1.5-parting;
	height += .006*cos(a+hair_style)*front+.0008*sin(a*19.)+centre*front*front;
	height += .008*exp(-pow((front-.52)/.21,2.))-.006*exp(-pow(part_angle/.25,2.));
	return height+max(0.,levels.x-.092)*smoothstep(.2,.8,front);
}

float skin_hash(vec3 p){
	p = fract(p * vec3(.1031, .11369, .13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

// Pore depth in x, vellus coverage in y. Both are continuous so the fragment can take derivatives.
vec2 skin_sample(vec3 p){
	float pore = pow(.5 + .5 * sin(p.x * 2650.0) * sin(p.y * 3180.0) * sin(p.z * 2410.0), 3.2);
	float phase = p.x * 820.0 + p.z * 690.0;
	float lane = abs(fract(phase) - .5);
	float aa = max(fwidth(phase), .001);
	float strand = (1.0 - smoothstep(.012, .012 + aa, lane)) * smoothstep(.55, .98, abs(sin(p.y * 900.0 + phase)));
	strand *= step(.84, skin_hash(floor(p * vec3(820.0, 180.0, 690.0))));
	return vec2(pore, strand);
}

float hair_at_root(float y, float u){
	float a=u*TAU;
	float phase=u+.27*y*sin(a+.46*hair_style);
	float height=y-hairline(a);
	float around=phase*TAU;
	float tufts=.64*sin(around*45.+.7)+.46*sin(around*71.+1.9);
	float fine=1.-smoothstep(.22,.75,fwidth(phase)*222.);
	float fibres=.79*sin(around*217.+tufts)+.5*sin(around*143.-tufts);
	float reach=.0047+.0013*tufts+.0016*min(.8,fibres)*fine;
	reach+=(1.-smoothstep(.11,.39,abs(sin(a))))*.006;
	float aa=clamp(fwidth(height),.00042,.004);
	float layer=smoothstep(-reach-aa,.002+aa,height);
	return layer*mix(.81,1.,clamp(layer+fibres*.59*fine,.0,1.));
}

void fragment(){
	float cheek_y = mix(features.y, features.z, .12);
	vec2 cheek_x = eyes.y + (vec2(eyes.x, eyes.z)-eyes.y)*1.18;
	vec3 reference = .5*(texture(faces, vec2(cheek_x.x,cheek_y)).rgb
		+ texture(faces, vec2(cheek_x.y,cheek_y)).rgb);
	vec3 skin = mix(reference, complexion.rgb, .16);
	float y = head.y;
	float lateral = abs(head.x);
	float front = smoothstep(.014,.057,-head.z)*(1.-smoothstep(.060,.086,lateral));
	float warm = 1.-smoothstep(.0,.08,abs(y+.02));
	ALBEDO = skin*mix(vec3(1.015),vec3(1.02,.96,.935),warm*.45);
	ROUGHNESS = .76;
	SPECULAR = .24;
	float pores = .7;
	float fuzz = .28;
	if (part == 0) {
		// Compress the planar cheek coordinates into the curved side of the face.
		float cheek = min(lateral,.057)+.021*(1.-exp(-max(lateral-.057,0.)/.023));
		float jaw = 1.-smoothstep(levels.w-.022,levels.w+.031,y);
		cheek -= .55*jaw*max(cheek-.034,0.);
		float socket_x=(lateral-.035)/.0162;
		float socket_y=(y-levels.y)/.0078;
		float socket=exp(-socket_x*socket_x-socket_y*socket_y);
		cheek+=.00345*sign(head.x)*pursuit*socket*(1.-inset_eyes);
		float iris = head.x > 0. ? eyes.x : eyes.z;
		float u = mix(eyes.y,iris,cheek/.035);
		float v = portrait_height(y) - .0135*gaze_down*socket*(1.-inset_eyes);
		float nearer_ear = 1.58+.21*cos(head.z*24.+head.y*16.)-.21*jaw;
		float side_u = mix(eyes.y,iris,nearer_ear);
		float side_v = mix(v,cheek_y,.20)+.021*sin(head.z*30.+lateral*12.);
		vec3 side_portrait = texture(faces, vec2(side_u,side_v)).rgb;
		vec3 side_ratio = clamp(side_portrait/max(reference,vec3(.08)),vec3(.83),vec3(1.15));
		float temple = smoothstep(.037,.077,lateral)*(1.-smoothstep(.024,.090,head.z));
		float temple_warmth = smoothstep(.051,.088,lateral)*exp(-pow((y+.012)/.052,2.));
		ALBEDO *= mix(vec3(1.),side_ratio,.34*temple)*mix(vec3(1.),vec3(1.05,.92,.87),.29*temple_warmth);
		vec2 face_uv = vec2(u,v);
		vec3 portrait = texture(faces, face_uv).rgb;
		vec3 soft = textureLod(faces, face_uv, 3.1).rgb;
		vec3 crisp = clamp(portrait + (portrait - soft) * .24, vec3(0.0), vec3(1.0));
		vec3 grade = clamp(skin/max(reference,vec3(.08)),vec3(.52),vec3(1.62));
		float chin = smoothstep(-.115,-.090,y);
		float temples = 1.-smoothstep(.045,.082,lateral)*smoothstep(.036,.085,y);
		float jaw_edge = 1.-.89*jaw*smoothstep(.046,.073,lateral);
		float focus = front*chin*temples*jaw_edge;
		ALBEDO = mix(ALBEDO, crisp*grade, focus);
		float root = hair_at_root(y,UV.x);
		vec3 root_color = mix(vec3(.107,.094,.091),vec3(.295,.278,.249),hair_grey*.76);
		ALBEDO = mix(ALBEDO,root_color,root);
		float tzone = exp(-pow(head.x/.025,2.))*smoothstep(-.070,.0,y)*front;
		float lids = exp(-pow((lateral-.035)/.026,2.)-pow((y-levels.y)/.010,2.))*front;
		float lips = exp(-pow(head.x/.023,2.)-pow((y-levels.w)/.009,2.))*front;
		float blink = blink_w;
		float talk = jaw_w;
		ROUGHNESS -= .12*tzone+.14*lips+.18*lids;
		SPECULAR += .055*tzone+.085*lids;
		float eye = exp(-pow((lateral-.035)/.016,2.)-pow((y-levels.y)/.011,2.));
		float lip = exp(-pow(head.x/.024,2.)-pow((y-levels.w)/.010,2.));
		float eyelid_span = 1.-smoothstep(.66,1.26,abs(socket_x));
		float arc = y-levels.y-.0022+.0063*blink+.0036*socket_x*socket_x;
		float covered = eyelid_span*(1.-smoothstep(.005,.011,abs(y-levels.y)))*front;
		float fold = 1.-smoothstep(.00032,.0014+fwidth(y),abs(arc));
		vec3 lid_skin = mix(skin*vec3(.84,.68,.61),skin*vec3(.42,.29,.20),fold);
		ALBEDO = mix(ALBEDO,lid_skin,covered*smoothstep(.09,.91,blink));
		ALBEDO *= 1.0-.12*lids*blink;
		float throat = max(.0,UV2.y) * (1. - smoothstep(.018,.025,lateral));
		// Recessed upper incisors and a moving tongue seen through the split lip.
		float edge = .24+.25*dental-.12*max(lip_round,0.);
		float tooth = abs(fract(lateral/.0068)-.5);
		float groove = smoothstep(.36,.5,tooth);
		float enamel = (1.-smoothstep(edge-.06,edge+.10,UV2.x+groove*.075))
			* smoothstep(.035,.20,talk) * (1.-smoothstep(.011,.020,lateral));
		float tongue = smoothstep(.51-.26*dental,.93-.23*dental,UV2.x)
			* (1.-smoothstep(.010,.024,lateral));
		vec3 inner = mix(vec3(.051,.012,.010),vec3(.34,.085,.074),tongue);
		vec3 ivory = vec3(.62,.49,.37) * (1.-.22*groove);
		ALBEDO = mix(ALBEDO,mix(inner,ivory,enamel*.84),throat);
		SPECULAR *= 1. - throat*(.74-.40*tongue);
		ROUGHNESS = mix(ROUGHNESS,.31,throat*tongue);
		ALBEDO = mix(ALBEDO, ALBEDO*vec3(1.04,.96,.94), smile*lip*.35);
		pores = front*(1.-eye);
		fuzz = front*(1.-smoothstep(.2,.8,eye))*(1.-lip*.7);
		float cornea = exp(-pow((lateral-.035)/.007,2.)-pow((y-levels.y)/.0045,2.))*front;
		cornea *= 1.-blink;
		ROUGHNESS = mix(ROUGHNESS, .23, cornea);
		SPECULAR = mix(SPECULAR, .62, cornea);
		if(UV2.y<.0){
			float height=1.+UV2.y;
			float a=UV.x*TAU;
			float rear=sin(a);
			float collar=1.-smoothstep(.17,.47,height);
			float ridge=abs(cos(a))-(.37+.58*height);
			float tendon=exp(-pow(ridge/.16,2.))*(1.-smoothstep(.08,.57,rear));
			float under=smoothstep(.44,.84,height)*(1.-smoothstep(-.77,.30,rear));
			float throat_light=exp(-pow((height-.53)/.13,2.)-pow(cos(a)/.29,2.))*max(.0,-rear);
			float side=smoothstep(.54,.76,height);
			float occlusion=.945-.27*collar-.28*under+.061*tendon+.043*throat_light;
			vec3 base=skin*occlusion*vec3(1.03,.971,.94);
			base*=mix(vec3(1.),side_ratio,.23+.23*side);
			float mix_neck=1.-smoothstep(.81,.997,height);
			ALBEDO=mix(ALBEDO,base,mix_neck);
			AO=1.-mix_neck*(.32*under+.35*collar);
			pores=max(pores,mix_neck*.82);
			fuzz=max(fuzz,mix_neck*.46);
		}
	} else if (part == 1) {
		float bowl = exp(-pow((UV.x-.44)/.27,2.)-pow((UV.y-.49)/.36,2.));
		vec3 ear_tex = texture(faces,vec2(cheek_x.x,cheek_y)+(UV-.5)*vec2(.020,.067)).rgb;
		vec3 ear_ratio = clamp(ear_tex/max(reference,vec3(.08)),vec3(.80),vec3(1.17));
		float helix = exp(-pow((length((UV-.5)*vec2(1.09,.92))-.40)/.106,2.));
		float lobe = 1.-smoothstep(.09,.39,UV.y);
		ALBEDO = skin*mix(vec3(1.04,.96,.91),vec3(.80,.53,.44),bowl);
		ALBEDO *= mix(vec3(1.),ear_ratio,.30)*mix(vec3(1.),vec3(1.075,.97,.93),helix*.50+lobe*.22);
		AO = 1.-.14*bowl;
		pores = .85;
		fuzz = .4;
	} else {
		float collar = 1.-smoothstep(.29,.48,UV.y);
		float h = smoothstep(-.019,.072,y);
		float neck_front = 1.-smoothstep(.006,.041,head.z);
		float tendon = abs(cos(UV.x*TAU))-(.38+.56*h);
		float ridge = exp(-pow(tendon/.15,2.))*neck_front;
		float groove = exp(-pow((tendon+.18)/.12,2.))*neck_front;
		float larynx = exp(-pow((y-.007)/.011,2.)-pow(lateral/.015,2.))*neck_front;
		float under_jaw = smoothstep(.40,.76,UV.y-.039*abs(cos(UV.x*TAU)));
		float occlusion = .91-.27*collar-.36*under_jaw;
		ALBEDO = skin*(occlusion+.084*ridge-.078*groove+.053*larynx);
		ALBEDO *= mix(vec3(1.),vec3(1.09,.95,.92),.32*under_jaw);
		AO = 1.-.41*collar-.46*under_jaw;
	}
	vec2 micro = skin_sample(head);
	float lod = 1.0 - smoothstep(.00022, .0015, length(fwidth(head)));
	float height = micro.x * .000045 * lod * pores;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 tangent_u = cross(dpdy, NORMAL);
	vec3 tangent_v = cross(NORMAL, dpdx);
	float det = dot(dpdx, tangent_u);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(height) * tangent_u + dFdy(height) * tangent_v) + NORMAL * .0000001);
	ALBEDO *= 1.0 - micro.x * .065 * lod * pores;
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.08, 1.04, .98) + vec3(.012, .008, .004), micro.y * fuzz * lod * .28);
	ROUGHNESS = mix(ROUGHNESS, .36, micro.y * fuzz * lod);
	ROUGHNESS = clamp(ROUGHNESS + micro.x * .06 * lod * pores, .12, .94);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH = part == 1 ? .26 : .16;
	SSS_TRANSMITTANCE_COLOR = vec4(.95, .38, .28, 1.0);
#endif
	// The reference sheets already contain soft lighting. Compress the
	// light cheek values so they keep colour in direct afternoon sun.
	ALBEDO *= vec3(.91,.905,.89)/(vec3(1.)+.175*ALBEDO);
	SPECULAR *= .79;
	BACKLIGHT=vec3(.038,.017,.010);
}
