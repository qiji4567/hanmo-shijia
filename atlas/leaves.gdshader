shader_type spatial;
render_mode cull_disabled;
uniform sampler2D botanical_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D weather_map : filter_linear, repeat_disable;
uniform float weather_ready=0.;
uniform vec3 tint : source_color=vec3(.36,.53,.28);
uniform float gust=1.;
varying float temperate;
varying vec2 region;
varying float canopy_light;
void vertex(){
	vec3 base=MODEL_MATRIX[3].xyz;
	region=clamp((base.xz+vec2(84.,48.))/vec2(168.,96.),vec2(0.),vec2(1.));
	temperate=1.-smoothstep(0.,38.,base.z);
	float local_gust=mix(gust,1.+1.4*textureLod(weather_map,region,0.).g,weather_ready);
	float motion=sin(TIME*1.32+base.x*.75+base.z*.21)+.27*sin(TIME*3.1+base.z);
	float push=clamp(VERTEX.y,0.,1.6);
	VERTEX.x+=motion*.018*local_gust*push*push;
	canopy_light=COLOR.r*(.9+.12*fract(sin(dot(base.xz,vec2(2.7,7.4)))*4132.871));
}
void fragment(){
	vec4 leaves=texture(botanical_atlas,UV);
	if(leaves.a<.25) discard;
	vec3 weather=texture(weather_map,region).rgb*weather_ready;
	bool summergreen=UV.x<.5 && UV.y<.5;
	vec3 albedo=leaves.rgb;
	if(summergreen){
		float lum=dot(albedo,vec3(.23,.65,.12));
		albedo=mix(albedo,tint*(.20+lum*1.35),.30+.37*temperate);
		albedo*=vec3(.79,.80,.83);
	}
	float snow=clamp(weather.b*.80,0.,.80);
	ALBEDO=mix(albedo*canopy_light*(1.-.15*weather.r),vec3(.66,.73,.72),snow)* (1.-.16*weather.g);
	ROUGHNESS=.90;
}

void light(){
	// Thin leaf clusters transmit diffuse skylight on both sides.
	float incidence=abs(dot(normalize(NORMAL),LIGHT));
	DIFFUSE_LIGHT+=ATTENUATION*LIGHT_COLOR*(.15+.59*incidence)/PI;
}



