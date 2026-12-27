shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/blade_droplets.gdshaderinc"
#include "res://atlas/plant_wind.gdshaderinc"
#include "res://atlas/meadow_bend.gdshaderinc"
uniform float blade_water;
uniform float snow=0.;
uniform float damp=0.;
uniform float dormancy=0.;
varying vec3 stem;
void vertex(){
	stem=VERTEX;
	VERTEX+=meadow_bend(MODEL_MATRIX,stem,UV2,TIME,snow);
	// The free end flutters while the base follows the gust. Petals
	// all share the stalk translation, then flex away from the disc.
	float free_tip=smoothstep(.55,1.,UV.y)*(1.-step(1.5,UV.y));
	float petal=smoothstep(2.,3.,UV.y)*(1.-step(3.5,UV.y));
	float phase=dot(UV2,vec2(33.,19.))+MODEL_MATRIX[3].z;
	float ripple=sin(TIME*6.4+phase+stem.x*14.-free_tip*1.37);
	ripple+=.35*sin(TIME*9.1+phase*2.3+stem.z*8.-free_tip*.76);
	float flex=min(1.,length(plant_wind)*.14)*(1.-.75*snow);
	vec2 lateral=vec2(-plant_wind.y,plant_wind.x)/max(length(plant_wind),.1);
	vec2 across=vec2(dot(lateral,normalize(MODEL_MATRIX[0].xz)),dot(lateral,normalize(MODEL_MATRIX[2].xz)));
	float curl=flex*ripple*free_tip;
	VERTEX.xz+=across*curl*max(stem.y,0.)*.072;
	VERTEX.y-=abs(curl)*max(stem.y,0.)*.018;
	NORMAL.xz-=across*curl*.23;
	VERTEX.y+=petal*flex*.0021*ripple;
	NORMAL=normalize(NORMAL+vec3(0.,.69,0.));
}
void fragment(){
	float beads=blade_beads(stem,blade_water,max(length(dFdx(stem)),length(dFdy(stem))))*(1.-snow);
	float luma=dot(COLOR.rgb,vec3(.21,.72,.07));
	vec3 blade=mix(COLOR.rgb,vec3(1.22,1.02,.70)*luma,dormancy)*.70;
	float distance_fade=1.-smoothstep(.001,.009,max(length(dFdx(stem)),length(dFdy(stem))));
	float edge=abs(UV.x);
	float vein=1.-smoothstep(.025,.17,edge);
	float rim=smoothstep(.76,.99,edge);
	float streaks=sin(21.*UV.x+UV.y*2.8)*.036+sin(41.*UV.x-1.2*UV.y)*.027;
	if(UV.y>.01 && UV.y<1.5){
		float fresh=smoothstep(.09,.73,UV.y);
		blade*=mix(vec3(.68,.73,.67),vec3(1.08,1.05,.96),fresh);
		blade*=1.+distance_fade*(vein*.26+rim*.15+streaks-.082*UV.x);
	}else if(UV.y>1.5){
		blade*=1.22+distance_fade*(vein*.12+streaks);
	}
	blade=mix(mix(blade,vec3(.63,.67,.65),snow*.72),vec3(.54,.65,.64),beads*.65);
	blade*=1.-.12*damp;
	ALBEDO=OUTPUT_IS_SRGB ? blade : pow(blade,vec3(2.2));
	EMISSION=ALBEDO*.035;
	BACKLIGHT=ALBEDO*vec3(.28,.40,.16)*(1.-snow*.65);
	ROUGHNESS=mix(mix(.94,.48,damp),.12,beads);
	SPECULAR=mix(mix(.10,.32,damp),.76,beads);
}

void light(){
	float incidence=dot(NORMAL,LIGHT);
	vec3 transmission=vec3(.18+.53*abs(incidence))+BACKLIGHT*max(0.,-incidence);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*transmission/PI;
	if(ROUGHNESS<.95){
		float shine=pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))),26.);
		SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*shine*(.95-ROUGHNESS)*.2;
	}
}

