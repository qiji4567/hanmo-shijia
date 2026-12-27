shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/plant_wind.gdshaderinc"
#include "res://atlas/pine_sprays.gdshaderinc"
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool willow=false;
uniform sampler2D broadleaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow=0.;
uniform float damp=0.;
uniform vec3 season_tint : source_color = vec3(.31,.46,.235);
varying float crown_light;
void vertex(){
	float edge = willow ? UV.y*2. : 1.-UV.y*2.;
	if(UV.x>.5) edge *= .42;
	if(willow && UV.y>=2.){
		vec3 root=CUSTOM0.xyz;
		float u=UV.y-2.;
		float azimuth=CUSTOM0.w;
		// Rotate the blade about its petiole. Closely spaced leaves share
		// a gust but the ripple reaches each tip a little later.
		vec2 flow=plant_flow(MODEL_MATRIX,TIME,root.y*.51+.36*u);
		float phase=UV2.y+azimuth*2.37;
		float flick=sin(TIME*5.42+phase-1.64*u)+.37*sin(TIME*8.33+root.y*18.-.59*u);
		float strength=(1.-.66*damp)*(1.-.76*snow);
		float angle=(.35+.19*flick)*min(1.,length(flow))*strength*(.52+.48*u);
		vec3 axis=normalize(vec3(-flow.y,.00001,flow.x));
		vec3 delta=VERTEX-root;
		float c=cos(angle);
		float s=sin(angle);
		delta=delta*c+cross(axis,delta)*s+axis*dot(axis,delta)*(1.-c);
		NORMAL=NORMAL*c+cross(axis,NORMAL)*s+axis*dot(axis,NORMAL)*(1.-c);
		vec3 attachment=(MODEL_MATRIX*vec4(root,1.)).xyz;
		VERTEX=root+delta*(1.-smoothstep(10.,15.,distance(CAMERA_POSITION_WORLD,attachment)));
		VERTEX.xz+=bough_sway(MODEL_MATRIX,root,UV2,0.,TIME,snow);
	}else{
		VERTEX.xz+=bough_sway(MODEL_MATRIX,VERTEX,UV2,edge,TIME,snow);
	}
	vec3 dome=normalize((VERTEX-vec3(0.,.8,0.))*vec3(1.,.64,1.)+vec3(0.,.42,0.));
	NORMAL=normalize(mix(NORMAL,dome,UV.y>=2. ? .32 : .68));
	crown_light = (.88+.24*fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.081,.094)))*4813.48))
		*mix(.73,1.10,smoothstep(.28,1.45,VERTEX.y));
}
void fragment(){
	vec4 texel=texture(sprigs,willow ? clamp(UV*2.,.001,.999) : UV);
	if(!willow && UV.x<.5 && UV.y<.5){texel=texture(broadleaf,clamp(UV*2.,vec2(.001),vec2(.999)));}
	bool pine=!willow && UV.x>=.5 && UV.y<=.5;
	if(pine){texel=texture(needles,clamp(UV*2.-vec2(1.,0.),vec2(.001),vec2(.999)));}
	vec2 spray = pine_outline(UV,UV2.y,texel.a);
	float green=dot(texel.rgb,vec3(.22,.66,.12));
	ALBEDO=mix(vec3(.025,.045,.015),season_tint,clamp(green*1.65+.04,0.,1.)) * mix(.78,1.08,COLOR.r)*crown_light;
	if (pine) {
		float fresh=clamp(1.-2.*UV.y,0.,1.);
		ALBEDO=texel.rgb*mix(.53,1.08,COLOR.r)*(.84+.34*fresh)*crown_light*spray.y;
	}
	if(willow && UV.y>=2.){
		float u=UV.y-2.;
		float vein=1.-smoothstep(.02,.118,abs(UV.x));
		float ribs=.039*sin(57.*u-4.*abs(UV.x));
		float tissue=(.67+.37*u+.19*vein+ribs+.08*UV.x)*COLOR.r;
		ALBEDO=season_tint*crown_light*tissue*vec3(1.07,1.14,.93);
		if(!FRONT_FACING)ALBEDO=mix(ALBEDO,vec3(.49,.57,.39),.19);
		spray.x=1.;
		green=.53;
	}
	ALBEDO=mix(ALBEDO*(1.-.15*damp),vec3(.70,.76,.79),snow*.88*crown_light*smoothstep(.04,.27,green));
	EMISSION=ALBEDO*.04;
	ALPHA=spray.x;
	ALPHA_SCISSOR_THRESHOLD=.40;
	BACKLIGHT=ALBEDO*vec3(.42,.55,.22)*(1.-snow*.7);
	ROUGHNESS=mix(.90,.42,damp);
	SPECULAR=mix(.16,.38,damp);
}
void light(){
	float incidence=dot(NORMAL,LIGHT);
	vec3 translucent=vec3(.15+.68*abs(incidence))+BACKLIGHT*max(0.,-incidence);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*translucent/PI;
	float shine=pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))),mix(42.,8.,ROUGHNESS));
	SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*shine*(1.-ROUGHNESS)*.2;
}
