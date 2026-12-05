shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color = vec4(.6,.5,.35,1.);
uniform int surface_kind = 0;
#include "res://atlas/ground_weather.gdshaderinc"
uniform float snow;
uniform float wet;
uniform sampler2D wood_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p){
	return fract(sin(dot(p,vec2(27.17,73.73))) * 43758.5453);
}
float noise2(vec2 p){
	vec2 cell=floor(p), r=fract(p);
	r=r*r*(3.-2.*r);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),r.x),mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),r.x),r.y);
}
void vertex(){
	if (surface_kind==6 && length(MODEL_MATRIX[0].xyz)<1.55 && length(MODEL_MATRIX[1].xyz)>.55){
		float swing=clamp(.5-VERTEX.y,0.,1.);
		VERTEX.z+=swing*(.065*sin(TIME*1.65+MODEL_MATRIX[3].x*.21)+.045*sin(TIME*2.05+VERTEX.y*5.))/max(.015,length(MODEL_MATRIX[2].xyz));
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 weights=abs(wn);
	vec2 p=weights.y>max(weights.x,weights.z)?wp.xz:(weights.x>weights.z?wp.zy:wp.xy);
	float detail=noise2(p*3.)*.48+noise2(p*.66)*.35+noise2(p*28.)*.17;
	float shade=1.+(detail-.5)*.24;
	if(surface_kind==1){
		// Each pair of pan and cover tiles runs down the slope; UV distances are metres.
		vec2 course=UV/vec2(.26,.39);
		float rib=cos(course.x*6.28318);
		float fade=1.-smoothstep(.16,.85,max(fwidth(course.x),fwidth(course.y)));
		float lap=exp(-pow((fract(course.y)-.13)*13.,2.));
		shade+=fade*(rib*.14-lap*.13+(hash(floor(course))-.5)*.16);
	}else if(surface_kind==2){
		float bedding=sin((wp.y+noise2(p*.55)*.075)*32.);
		shade+=bedding*.023+(noise2(p*vec2(2.,17.))-.5)*.12;
		float earth_tone=dot(texture(earth_scan,p*.27).rgb,vec3(.30,.55,.15));
		shade*=.81+.38*earth_tone;
	}else if(surface_kind==3){
		shade+=(noise2(p*vec2(12.,.9))-.5)*.10;
		vec2 grain_uv=abs(wn.y)>.6 ? p*.44 : vec2(p.y*.32,p.x*.43);
		shade*=.79+.52*dot(texture(wood_scan,grain_uv).rgb,vec3(.26,.57,.17));
	}else if(surface_kind==4){
		vec2 block=p/vec2(.74,.32);
		block.x+=.5*mod(floor(block.y),2.);
		vec2 edges=min(fract(block),1.-fract(block));
		float joint=1.-smoothstep(.018,.062,min(edges.x,edges.y));
		shade-=joint*.19/(1.+length(fwidth(block)));
		shade+=(hash(floor(block))-.5)*.11;
	}else if(surface_kind==5){
		float wheel=abs(mod(p.x+1.6,3.2)-1.6);
		shade-=exp(-wheel*wheel*16.)*.065;
		shade*=.78+.37*dot(texture(earth_scan,p*.23).rgb,vec3(.30,.55,.15));
	}
	ALBEDO=base_color.rgb*shade;
	ROUGHNESS=surface_kind==1?.75:.94;
	SPECULAR=surface_kind==1?.23:.12;
	if(snow>.01 || wet>.01) {
		float top=smoothstep(.32,.82,wn.y);
		float shelter=detail*top-(surface_kind==5 ? .18 : .0);
		float cover=snow_on_ground(snow,shelter)*top;
		ALBEDO=mix(ALBEDO*(1.-.17*wet*top),vec3(.83,.87,.89)*(.94+.06*detail),cover);
		ROUGHNESS=mix(ROUGHNESS-.20*wet*top,.91,cover);
	}
}


