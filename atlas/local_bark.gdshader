shader_type spatial;
render_mode cull_disabled;
uniform bool willow=false;
varying vec3 wood;
void vertex(){wood=VERTEX;}
void fragment(){
	float longitude=atan(wood.z,wood.x);
	float flutes=sin(longitude*39.+wood.y*13.+1.7*sin(longitude*7.-wood.y*5.));
	float cracks=smoothstep(.52,.97,flutes)*.16+smoothstep(.6,1.,sin(wood.y*91.+longitude*4.))*.05;
	ALBEDO=mix(vec3(.078,.059,.038),vec3(.205,.167,.105),.46+.3*sin(longitude*11.+wood.y*3.))*(1.-cracks);
	if (willow) {
		vec3 silver_bark=mix(vec3(.24,.21,.165),vec3(.39,.35,.285),.5+.35*flutes);
		vec3 young_shoot=vec3(.48,.36,.185);
		ALBEDO=mix(silver_bark*(1.-cracks),young_shoot,COLOR.r);
	}
	if (!OUTPUT_IS_SRGB) ALBEDO=pow(ALBEDO,vec3(2.2));
	ROUGHNESS=.96;SPECULAR=.12;
}
