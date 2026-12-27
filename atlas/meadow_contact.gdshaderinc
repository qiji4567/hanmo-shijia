// Coordinates correspond to MeadowTracks.AREA. Its outer texel is untouched.
uniform sampler2D meadow_marks : hint_default_black, filter_linear, repeat_disable;
uniform vec2 meadow_origin = vec2(-78.,46.);
uniform float browse = 1.;
#ifdef DISTRICT_FOOTSTEPS
uniform sampler2D verge_marks : hint_default_black, filter_linear, repeat_disable;
uniform vec2 verge_origin;
bool on_verge(vec2 local) {
	return all(lessThan(abs(local-verge_origin-8.),vec2(8.)));
}
vec4 combine_steps(vec4 clearing,vec4 path) {
	if(path.r>clearing.r) {
		clearing.r=path.r;
		clearing.ba=path.ba;
	}
	return clearing;
}
#endif
vec2 meadow_extent() {
#ifdef DISTRICT_FOOTSTEPS
	return vec2(textureSize(meadow_marks,0))*.25;
#else
	return vec2(128.,80.);
#endif
}
vec4 meadow_contact(vec2 local) {
	vec4 contact=textureLod(meadow_marks,(local-meadow_origin)/meadow_extent(),0.);
#ifdef DISTRICT_FOOTSTEPS
	if(on_verge(local)){
		contact=combine_steps(contact,textureLod(verge_marks,(local-verge_origin)/16.,0.));
	}
#endif
	return contact;
}
