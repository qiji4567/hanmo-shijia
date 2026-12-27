shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/terrain_detail.gdshaderinc"
uniform vec4 base_color : source_color = vec4(.6,.5,.35,1.);
uniform int surface_kind = 0;
#include "res://atlas/ground_weather.gdshaderinc"
uniform sampler2D scan : source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float grain=0.;
uniform float tint=0.;
uniform float petals=4.;
uniform float snow;
uniform float wet;
uniform sampler2D wood_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_height : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_wet = 0.;
uniform float surface_snow = 0.;
uniform bool front_only = false;
uniform sampler2D clay_wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D linen_weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying vec3 street;
varying vec3 timber_scale;
varying vec3 timber_m;
varying vec3 timber_normal;
varying float timber_seed;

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
	if(surface_kind==3){
		timber_scale=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
		timber_m=VERTEX*timber_scale;
		timber_normal=NORMAL;
		timber_seed=hash(floor(MODEL_MATRIX[3].xz*.52+.3));
	}
	if(surface_kind==5){
		vec2 scale_xz=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
		vec2 across=normalize(scale_xz.x>scale_xz.y ? MODEL_MATRIX[2].xz : MODEL_MATRIX[0].xz);
		street=vec3(dot(wp.xz-MODEL_MATRIX[3].xz,across),dot(wp.xz,vec2(-across.y,across.x)),min(scale_xz.x,scale_xz.y)*.5);
	}
}
void fragment(){
	if(front_only && !FRONT_FACING) discard;
	vec3 weights=abs(wn);
	vec2 p=weights.y>max(weights.x,weights.z)?wp.xz:(weights.x>weights.z?wp.zy:wp.xy);
	float detail=noise2(p*3.)*.48+noise2(p*.66)*.35+noise2(p*28.)*.17;
	float shade=1.+(detail-.5)*.24;
	float relief=0.;
	float surface_roughness=.94;
	float surface_specular=.12;
	vec3 base=base_color.rgb;
	vec2 uv=p*(surface_kind==5 ? .226 : .51);
	if(surface_kind==3 && abs(wn.y)<.5) uv=vec2(p.x*.74,p.y*.44);
	if(surface_kind==1) uv=UV*.39;
	vec3 scan_color=texture(scan,uv).rgb;
	float grey=dot(scan_color,vec3(.26,.61,.13));
	float exposure=clamp(grey*2.16,.43,1.46);
	shade*=mix(1.,exposure,grain);
	if(surface_kind!=5) shade*=.7+.3*smoothstep(0.,.69,wp.y);
	base*=mix(vec3(.98,.89,.82),vec3(.88,.94,1.04),tint);
	float road_detail=0.;
	if(surface_kind==1){
		// Each pair of pan and cover tiles runs down the slope; UV distances are metres.
		vec2 course=UV/vec2(.26,.39);
		float rib=cos(course.x*6.28318);
		float fade=1.-smoothstep(.16,.85,max(fwidth(course.x),fwidth(course.y)));
		float lap=exp(-pow((fract(course.y)-.13)*13.,2.));
		shade+=fade*(rib*.14-lap*.13+(hash(floor(course))-.5)*.16);
		relief=fade*(.020*rib-.010*lap);
		float cap=surface_snow*smoothstep(.4,.86,wn.y)*(.92-.08*rib*fade);
		base=mix(base*(1.-.18*surface_wet),vec3(.78,.84,.91),cap);
		relief*=1.-.55*cap;
		surface_roughness=mix(.75-.34*surface_wet,.89,cap);
		surface_specular=.23+.14*surface_wet;
	}else if(surface_kind==10){
		// Clay cover tile and pressed, raised medallion at its exposed end.
		if(UV.x<1.1){
			vec2 q=UV*2.-1.;
			float r=length(q);
			float a=atan(q.y,q.x+.0001);
			float ring=abs(r-.857);
			float flower=abs(r-.52-.167*cos(a*petals));
			float line=min(ring,min(flower,abs(r-.218)));
			float edge=max(.045,fwidth(r));
			float raised=1.-smoothstep(.028,.06+edge,line);
			shade*=.74+.48*raised+.26*(1.-smoothstep(.0,.17,r));
		}else{
			shade*=.91+.11*smoothstep(.02,.07,UV.y);
		}
		surface_roughness=.75;
	}else if(surface_kind==2){
		float bedding=sin((wp.y+noise2(p*.55)*.075)*32.);
		shade+=bedding*.023+(noise2(p*vec2(2.,17.))-.5)*.12;
		float earth_tone=dot(texture(earth_scan,p*.27).rgb,vec3(.30,.55,.15));
		shade*=.81+.38*earth_tone;
		vec3 clay=texture(clay_wall,p*.54).rgb;
		base=mix(base,clay,.77);
		relief=.012*dot(clay,vec3(.3,.56,.14));
	}else if(surface_kind==3){
		// Follow each beam's long axis, including turned posts and rafters.
		vec3 n=abs(timber_normal);
		bool upright=timber_scale.y>max(timber_scale.x,timber_scale.z);
		bool crosswise=timber_scale.x>timber_scale.z;
		float along=upright?timber_m.y:(crosswise?timber_m.x:timber_m.z);
		float across=upright?(n.x>n.z?timber_m.z:timber_m.x):(crosswise?(n.y>n.z?timber_m.z:timber_m.y):(n.y>n.x?timber_m.x:timber_m.y));
		float end=upright?n.y:(crosswise?n.x:n.z);
		float curl=noise2(vec2(across*3.1+timber_seed,along*.9))-.5;
		vec2 grain_uv=vec2(across*.55+.41+curl*.018,along*.29+.37);
		vec3 wood_sample=texture(wood_scan,grain_uv).rgb;
		float fibre=dot(wood_sample,vec3(.27,.57,.16));
		float phase=across*66.+curl*2.35+1.9*noise2(vec2(across*6.,along*.41));
		float band=sin(phase)*.5+.5;
		float split=pow(.5+.5*cos(phase*2.37),12.)*(.4+.6*noise2(vec2(across,along*3.)));
		float resolve=1.-smoothstep(.25,1.45,fwidth(phase));
		vec3 seasoned=mix(base,wood_sample*vec3(.90,.71,.53),.66);
		float rings=sin(length(vec2(timber_m.x+timber_m.y*.42,timber_m.z+timber_m.y*.8))*77.+curl*3.);
		base=mix(seasoned*(.74+.40*band*resolve-.35*split*resolve),seasoned*(.87+.13*rings),smoothstep(.72,.93,end));
		shade*=.86+.32*noise2(vec2(across*28.,along*1.4));
		relief=.032*fibre+.0029*(band-split)*resolve;
		surface_roughness=.82;
		surface_specular=.19;
	}else if(surface_kind==4){
		vec2 block=p/vec2(.74,.32);
		block.x+=.5*mod(floor(block.y),2.);
		vec2 edges=min(fract(block),1.-fract(block));
		float joint=1.-smoothstep(.018,.062,min(edges.x,edges.y));
		shade-=joint*.19/(1.+length(fwidth(block)));
		relief=-.008*joint;
		shade+=(hash(floor(block))-.5)*.11;
	}else if(surface_kind==5){
		// Coordinates follow each street's long axis, including the east-west market lanes.
		float drift=.22*sin(street.y*.071)+.11*sin(street.y*.19+.6);
		float lane=street.x-drift;
		float ruts=1.-smoothstep(.05,.24,abs(abs(lane)-.76));
		float worn=1.-smoothstep(.78,street.z*.85,abs(lane));
		vec2 soil_uv=p*.43;
		vec2 patch_uv=mat2(vec2(.8,.6),vec2(-.6,.8))*p*.145;
		vec3 gravel=texture(earth_scan,soil_uv).rgb;
		vec3 patch=texture(earth_scan,patch_uv).rgb;
		float ridge=texture(road_height,soil_uv).r;
		float relief_patch=texture(road_height,patch_uv).r;
		float basin=1.-smoothstep(.25,.65,relief_patch+.1*ridge);
		float water=smoothstep(.48,.93,surface_wet)*clamp(basin+.50*ruts,0.,1.);
		float footprint=max(length(dFdx(wp.xz)),length(dFdy(wp.xz)));
		vec3 pack=terrain_snow(wp.xz,footprint,surface_snow,(1.-worn*.30)*(1.-ruts*.62));
		float snow_cap=pack.x;
		vec3 earth=mix(gravel,patch,.26);
		// Preserve the scan's pebbles and compacted clay, including in clear weather.
		base=mix(earth*vec3(1.17,1.12,1.04),base,.13+.12*worn);
		base=mix(base,scan_color,grain*.68);
		road_detail=grain*(1.-water)*(1.-snow_cap)*smoothstep(.62,.84,wn.y);
		base*=1.+.08*worn-.16*ruts-.24*surface_wet-.20*water;
		float sand=mineral_grain(wp.xz,footprint);
		base=mix(base*(1.+vec3(.24,.29,.35)*sand),snow_reflectance(pack.z),snow_cap);
		relief=((ridge-.5)*.050+(relief_patch-.5)*.031-.024*ruts+.00013*sand)*(1.-water*.90)*(1.-snow_cap)+pack.y;
		surface_roughness=mix(.92-.14*worn-.13*surface_wet,.22,water);
		surface_roughness=mix(surface_roughness,.89,snow_cap);
		surface_specular=mix(.22,.59,water*(1.-snow_cap));
	}else if(surface_kind==9){
		// Straw courses run down the pitch; fibre is read from world slope, not tile UV.
		vec2 slope=abs(wn.x)>abs(wn.z)?wp.zy:wp.xy;
		float fibre=sin(slope.x*46.+noise2(slope*3.4)*2.2);
		float course=fract(slope.y*3.6);
		float lap=1.-smoothstep(.0,.18,course);
		float fade=1.-smoothstep(.12,.7,max(fwidth(slope.x*46.),fwidth(slope.y*3.6)));
		shade+=fade*(fibre*.13-lap*.16+(noise2(slope*vec2(9.,2.2))-.5)*.16);
		relief=fade*(fibre*.014-lap*.018);
		base*=1.-.16*surface_wet;
		float cap=surface_snow*smoothstep(.35,.82,wn.y);
		base=mix(base,vec3(.78,.84,.91),cap);
		surface_roughness=mix(.94-.18*surface_wet,.90,cap);
		surface_specular=.08;
	}else if(surface_kind==8){
		float oxide=smoothstep(.47,.78,noise2(p*16.)*.63+noise2(p*48.)*.37);
		base=mix(base,vec3(.19,.24,.17),oxide*.62);
		shade=.86+.27*noise2(p*21.);
		relief=noise2(p*81.)*.0012;
		surface_roughness=.40+.29*oxide;
		METALLIC=.67-.33*oxide;
	}else if(surface_kind>=6){
		float weave=dot(texture(linen_weave,p*4.).rgb,vec3(.30,.56,.14));
		shade*=.52+.70*weave;
		relief=.0017*weave;
		if(surface_kind==7){
			float edge=min(UV.x,1.-UV.x);
			float embroidery=1.-smoothstep(.009,.019,abs(edge-.048));
			embroidery+=.45*(1.-smoothstep(.003,.010,abs(edge-.085)));
			vec2 thread=abs(fract(UV*vec2(17.,31.))-.5);
			float diamond=1.-smoothstep(.033,.13,abs(thread.x+thread.y-.39));
			float resolve=1.-smoothstep(.012,.055,max(fwidth(UV.x),fwidth(UV.y)));
			base=mix(base,vec3(.76,.62,.42),.69*clamp(embroidery,0.,1.)*resolve);
			shade+=.13*diamond*resolve;
		}
	}
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 across=cross(dy,NORMAL), along=cross(NORMAL,dx);
	float determinant=dot(dx,across);
	NORMAL=normalize((abs(determinant)+.000001)*NORMAL-sign(determinant)*(across*dFdx(relief)+along*dFdy(relief)));
	ALBEDO=base*shade;
	ROUGHNESS=surface_roughness;
	SPECULAR=surface_specular;
	if(surface_kind==5){
		vec3 bumps=texture(relief_map,uv).rgb*2.-1.;
		float proximity=1.-smoothstep(12.,39.,distance(CAMERA_POSITION_WORLD,wp));
		vec3 paving_normal=normalize(vec3(bumps.x,1.25,-bumps.y));
		NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*paving_normal,proximity*road_detail));
		float rough=texture(rough_map,uv).r;
		ROUGHNESS=mix(ROUGHNESS,clamp(.34+rough*.6,.44,.94),road_detail);
		SPECULAR=mix(SPECULAR,.32,road_detail);
	}
	if(surface_kind!=1 && surface_kind!=5 && surface_kind!=9 && (snow>.01 || wet>.01)) {
		float top=smoothstep(.32,.82,wn.y);
		float shelter=detail*top;
		float cover=snow_on_ground(snow,shelter)*top;
		ALBEDO=mix(ALBEDO*(1.-.17*wet*top),vec3(.83,.87,.89)*(.94+.06*detail),cover);
		ROUGHNESS=mix(max(.15,ROUGHNESS-.53*wet*top),.91,cover);
	}
}


