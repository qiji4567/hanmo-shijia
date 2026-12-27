shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/plant_wind.gdshaderinc"
uniform bool willow=false;
uniform float damp=0.;
uniform float snow=0.;
uniform sampler2D bark_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wood;
varying vec3 grain_axis;
void vertex(){
	wood=VERTEX;
	grain_axis=abs(NORMAL);
	VERTEX.xz += bough_sway(MODEL_MATRIX,VERTEX,UV2,0.,TIME,snow);
}
void fragment(){
	// Project in the undeformed tree frame so moss and fissures move with the bark.
	vec3 p=wood*vec3(5.5,3.6,5.5);
	vec3 grain=mix(texture(bark_map,p.xy).rgb,texture(bark_map,p.zy).rgb,
		smoothstep(-.48,.48,grain_axis.x-grain_axis.z));
	float longitude=atan(wood.z,wood.x);
	float flutes=sin(longitude*39.+wood.y*13.+1.7*sin(longitude*7.-wood.y*5.));
	float cracks=smoothstep(.52,.97,flutes)*.16+smoothstep(.6,1.,sin(wood.y*91.+longitude*4.))*.05;
	ALBEDO=grain*vec3(.88,.77,.69)*(1.-cracks);
	if (willow) {
		vec3 silver_bark=mix(vec3(.24,.21,.165),vec3(.39,.35,.285),.5+.35*flutes);
		vec3 young_shoot=vec3(.48,.36,.185);
		if (!OUTPUT_IS_SRGB) {
			silver_bark=pow(silver_bark,vec3(2.2));
			young_shoot=pow(young_shoot,vec3(2.2));
		}
		ALBEDO=mix(mix(grain*1.26,silver_bark,.32)*(1.-cracks),young_shoot,COLOR.r);
	}
	ALBEDO*=mix(vec3(.71,.86,.62),vec3(1.),smoothstep(.01,.23,wood.y));
	ALBEDO*=1.-.19*damp;
	ROUGHNESS=.96-.17*damp;
	SPECULAR=.12;
}
