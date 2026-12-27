#include "res://atlas/meadow_contact.gdshaderinc"
uniform sampler2D previous_bend : hint_default_black, filter_linear, repeat_disable;
uniform float bend_blend=1.;
#ifdef DISTRICT_FOOTSTEPS
uniform sampler2D verge_previous : hint_default_black, filter_linear, repeat_disable;
uniform float verge_blend=1.;
#endif

vec4 meadow_load(mat4 model,vec2 foot,float h){
	vec2 place=(model*vec4(foot.x,0.,foot.y,1.)).xz;
	vec4 marks=meadow_contact(place);

	float progress=bend_blend;
#ifdef DISTRICT_FOOTSTEPS
	bool crossing=on_verge(place);
	vec2 half_span=.5*meadow_extent();
	if(crossing && !all(lessThan(abs(place-meadow_origin-half_span),half_span))){
		progress=verge_blend;
	}
#endif
	if(progress<1.){
		vec4 prior=textureLod(previous_bend,(place-meadow_origin)/meadow_extent(),0.);
#ifdef DISTRICT_FOOTSTEPS
		if(crossing && verge_blend<1.){
			prior=combine_steps(prior,textureLod(verge_previous,(place-verge_origin)/16.,0.));
		}
#endif
		// The tip trails the base slightly. Weight directions by pressure
		// so an old, almost upright stem cannot steer a fresh footfall.
		float lag=.13*smoothstep(.03,.32,h);
		float t=smoothstep(lag,1.,progress);
		vec2 load=mix((prior.ba-.5)*prior.r,(marks.ba-.5)*marks.r,t);
		marks.rg=mix(prior.rg,marks.rg,t);
		marks.ba=vec2(.5)+load/max(.001,marks.r);
	}
	return marks;
}

vec3 meadow_offset(mat4 model,float h,vec4 marks,vec3 gust,float snow){
	vec3 offset=vec3(0.);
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
		// The last few degrees of recovery pass upright once, with less
		// rebound under snow or on a heavily cropped stem.
		float spring=smoothstep(0.,.075,marks.r)*(1.-smoothstep(.075,.19,marks.r));
		angle-=.102*spring*height*(1.-snow)*smoothstep(.015,.22,h);
		offset.xz+=dir*length(model[1].xyz)*sin(angle)*h*height;
		offset.y+=h*height*(cos(angle)-1.);
	}
	offset.y+=h*(height-1.);
	offset+=gust*height*(1.-marks.r);
	return offset;
}

// A 16 m streaming cell disappears as a unit. Taper each tuft about its
// ground point before reaching that boundary, including in the shadow pass.
vec3 meadow_edge(vec3 point,vec4 band,vec3 center,vec3 eye) {
	if(abs(band.b-.5)<.01 && band.g>band.r){
		float fade=smoothstep(band.r*64.,band.g*64.,distance(center,eye));
		point.y*=1.-fade;
		point.xz*=1.-fade*fade;
	}
	return point;
}
