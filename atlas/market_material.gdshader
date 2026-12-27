shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform int kind=0;
uniform sampler2D surface_tex:source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform float grain=0.;
uniform float night=0.;
uniform float weathering=0.;
uniform float wet=0.;
uniform float snow=0.;
uniform vec3 region=vec3(1.);
varying vec3 world;
void vertex(){
	if(kind==5) VERTEX.x+=.043*UV.y*sin(TIME*1.46+VERTEX.z*1.69+VERTEX.y);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec4 tex=texture(surface_tex,UV);
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 base=pow(max(COLOR.rgb,vec3(.00001)),vec3(.45455));
	float up=clamp(n.y,0.,1.);
	float occlusion=.75+.25*smoothstep(.0,.76,world.y);
	float grain_scale=dot(tex.rgb,vec3(.28,.6,.12))*2.15;
	base*=mix(1.,clamp(grain_scale,.53,1.49),grain);
	base*=region*occlusion;
	float gloss=.81;
	if(kind==1 || kind==2){
		float lit=(kind==1?.62:.19)+night*(kind==1?1.68:1.14);
		EMISSION=vec3(1.,.435,.115)*lit;
		base*=.35;
	}
	if(kind==3){
		gloss=.46;
		float speckle=fract(sin(dot(floor(world*315.),vec3(17.4,63.1,47.3)))*323.52);
		base*=.95+.045*speckle;
		base+=vec3(.025,.008,.002)*up;
	}
	if(kind==4){
		base*=.94+.06*cos(UV.y*404.)*sin(UV.x*442.);
	}
	if(kind==5){
		if(tex.a<.44) discard;
		base=tex.rgb*mix(vec3(.94,1.12,.74),vec3(1.43,.87,.39),weathering);
	}
	if(kind==6) gloss=.38;
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
	float edge=pow(clamp(1.-abs(dot(n,eye)),0.,1.),3.);
	float top=smoothstep(.5,.98,up);
	float damp=wet*top;
	base=mix(base*(1.-.24*damp),vec3(.81,.84,.89),top*snow);
	if(!OUTPUT_IS_SRGB)base=pow(base,vec3(2.2));
	ALBEDO=base;
	ROUGHNESS=max(.15,gloss-.37*damp);
	SPECULAR=.28;
	if(kind!=1 && kind!=2){
		EMISSION=base*(vec3(.19,.147,.108)*(.57+.43*up)+edge*.086+night*vec3(.067,.038,.015));
	}
}
