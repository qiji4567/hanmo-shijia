#include "res://atlas/meadow_contact.gdshaderinc"
vec3 meadow_bend(mat4 model,vec3 stem,vec2 foot,float time,float snow){
	vec3 offset=vec3(0.);
	vec2 place=(model*vec4(foot.x,0.,foot.y,1.)).xz;
	vec4 marks=meadow_contact(place);
	float h=max(stem.y,0.);
	float height=(1.-.64*marks.g)*(.59+.41*browse);
	// A single root samples the contact field for stem, leaves and petals.
	// Tilt an arc about the root, accounting for non-uniform clump scale.
	if(marks.r>.001){
		vec2 push=marks.ba*2.-1.;
		push/=max(length(push),.16);
		vec3 x=model[0].xyz;
		vec3 z=model[2].xyz;
		vec2 dir=vec2(dot(push,x.xz)/dot(x,x),dot(push,z.xz)/dot(z,z));
		float angle=1.37*smoothstep(0.,.94,marks.r)*(.64+.36*smoothstep(0.,.25,h));
		offset.xz+=dir*length(model[1].xyz)*sin(angle)*h*height;
		offset.y+=h*height*(cos(angle)-1.);
	}
	offset.y+=h*(height-1.);
	offset+=bend_grass(model,stem,time,snow)*height*(1.-marks.r);
	return offset;
}
