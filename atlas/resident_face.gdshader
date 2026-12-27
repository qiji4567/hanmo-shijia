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
uniform float smile = 0.;
uniform float frown = 0.;
uniform float surprise = 0.;
#else
instance uniform float hair_style = 0.;
instance uniform float hair_grey = 0.;
instance uniform float speech = 0.;
instance uniform float smile = 0.;
instance uniform float frown = 0.;
instance uniform float surprise = 0.;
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
		float blink_cycle = fract(TIME*0.27 + VERTEX.x*1.7 + VERTEX.y*0.9);
		blink_w = smoothstep(0.00,0.035,blink_cycle)*(1.0-smoothstep(0.055,0.095,blink_cycle));
		jaw_w = speech*(0.45+0.55*abs(sin(TIME*13.5)));
		float front = smoothstep(.010,.052,-VERTEX.z);
		float lateral = abs(VERTEX.x);
		float eye_x = (lateral-.035)/.022;
		float eye_y = VERTEX.y-levels.y;
		float upper_lid = exp(-eye_x*eye_x-pow((eye_y-.007)/.011,2.))*front*smoothstep(-.006,.005,eye_y);
		float lower_lid = exp(-eye_x*eye_x-pow((eye_y+.006)/.009,2.))*front*smoothstep(.005,-.008,eye_y);
		VERTEX.y -= blink_w*.0145*upper_lid;
		VERTEX.y += blink_w*.0065*lower_lid;
		VERTEX.z -= blink_w*.0024*(upper_lid+lower_lid);
		float mouth = exp(-pow(VERTEX.x/.026,2.)-pow((VERTEX.y-levels.w)/.015,2.))*front;
		float lower_mouth = mouth*(1.-smoothstep(levels.w-.001,levels.w+.011,VERTEX.y));
		VERTEX.y -= jaw_w*.015*lower_mouth;
		VERTEX.z += jaw_w*.0035*lower_mouth;
		float corner = exp(-pow((lateral-.022)/.011,2.)-pow((VERTEX.y-levels.w)/.013,2.))*front;
		VERTEX.y += smile*.008*corner;
		VERTEX.x += sign(VERTEX.x)*smile*.0034*corner;
		VERTEX.y -= frown*.0055*corner;
		float brow = exp(-eye_x*eye_x-pow((eye_y-.022)/.012,2.))*front;
		VERTEX.y -= frown*.0065*brow;
		VERTEX.y += surprise*.009*brow;
		VERTEX.y += jaw_w*.0015*mouth;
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
	float a = u*TAU;
	float phase = u+.41*y*sin(a+.46*hair_style);
	float local_length = .0018*sin(phase*TAU*23.+.8)+.0016*sin(phase*TAU*59.+1.2)+.0011*sin(phase*TAU*97.);
	float height = y-hairline(a)+local_length;
	float thread = smoothstep(-.43,.85,sin(phase*TAU*113.));
	float reach = -mix(.002,.006,thread)-(1.-smoothstep(.11,.39,abs(sin(a))))*.005;
	float antialias = max(fwidth(height),.001);
	float fine = 1.-smoothstep(.22,.64,fwidth(phase)*113.);
	float density = mix(.71,mix(.40,1.,thread),fine);
	return smoothstep(reach-antialias,.006+antialias,height)*mix(density,1.,smoothstep(.001,.010,height));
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
		float iris = head.x > 0. ? eyes.x : eyes.z;
		float u = mix(eyes.y,iris,cheek/.035);
		float v = portrait_height(y);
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
		vec3 crisp = clamp(portrait + (portrait - soft) * .62, vec3(0.0), vec3(1.0));
		vec3 grade = clamp(skin/max(reference,vec3(.08)),vec3(.52),vec3(1.62));
		float chin = smoothstep(-.115,-.090,y);
		float temples = 1.-smoothstep(.045,.082,lateral)*smoothstep(.036,.085,y);
		float jaw_edge = 1.-.89*jaw*smoothstep(.046,.073,lateral);
		float focus = front*chin*temples*jaw_edge;
		ALBEDO = mix(ALBEDO, crisp*grade, focus);
		float root = hair_at_root(y,UV.x);
		vec3 root_color = mix(vec3(.021,.014,.011),vec3(.133,.123,.110),hair_grey*.76);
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
		ALBEDO *= 1.0 - lids*blink*.72 - eye*blink*.55;
		ALBEDO = mix(ALBEDO, ALBEDO*vec3(.42,.18,.16), lip*talk*.85);
		ALBEDO = mix(ALBEDO, ALBEDO*vec3(1.04,.96,.94), smile*lip*.35);
		pores = front*(1.-eye);
		fuzz = front*(1.-smoothstep(.2,.8,eye))*(1.-lip*.7);
		float cornea = exp(-pow((lateral-.035)/.007,2.)-pow((y-levels.y)/.0045,2.))*front;
		ROUGHNESS = mix(ROUGHNESS, .16, cornea);
		SPECULAR = mix(SPECULAR, .62, cornea);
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
		ALBEDO = skin*mix(.89,.98,smoothstep(.19,.86,UV.y));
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
	BACKLIGHT=vec3(.055,.022,.014);
}
