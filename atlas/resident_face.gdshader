shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 complexion : source_color;
uniform vec2 tile;
uniform vec4 landmarks;
uniform int part=0;
varying vec3 head;
void vertex(){
	head=VERTEX;
}
void fragment(){
	// Register the iris spacing and the eye, nose and lip heights for each scan.
	float y = head.y;
	float v;
	if (y > .025) {
		v = mix(landmarks.y,.11,clamp((y-.025)/.087,0.,1.));
	} else if (y > -.027) {
		v = mix(landmarks.y,landmarks.z,(.025-y)/.052);
	} else if (y > -.060) {
		v = mix(landmarks.z,landmarks.w,(-.027-y)/.033);
	} else {
		v = mix(landmarks.w,.967,clamp((-.060-y)/.051,0.,1.));
	}
	float u = .5-head.x*(.5-landmarks.x)/.034;
	vec2 uv = clamp(vec2(u,v),vec2(.045),vec2(.955));
	vec3 portrait = texture(faces,(tile+uv)*0.5).rgb;
	float front = smoothstep(.022,.059,-head.z)*(1.-smoothstep(.064,.082,abs(head.x)));
	vec2 cheek_uv=vec2(head.x>0.0 ? .274:.726,clamp(v,.53,.71));
	vec3 cheek = texture(faces,(tile+cheek_uv)*.5).rgb;
	vec3 skin=mix(complexion.rgb,cheek,.64);
	ALBEDO = mix(skin,portrait,front);
	if(part==1){
		ALBEDO=mix(skin,complexion.rgb,.36)*.9;
	}
	if(part==2){
		vec2 patch=vec2(.27+.11*sin(UV.x*6.28318),.59+.12*UV.y);
		ALBEDO=mix(skin,texture(faces,(tile+patch)*.5).rgb,.52)*.96;
	}
	float tzone=exp(-pow(head.x/.025,2.))*smoothstep(-.070,.0,head.y);
	ROUGHNESS = .73-.16*tzone;
	SPECULAR = .27+.045*tzone;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH=.075;
#endif
	BACKLIGHT=vec3(.047,.017,.011);
}
