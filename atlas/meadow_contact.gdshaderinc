// Coordinates correspond to MeadowTracks.AREA. Its outer texel is untouched.
uniform sampler2D meadow_marks : hint_default_black, filter_linear, repeat_disable;
uniform vec2 meadow_origin = vec2(-78.,46.);
uniform float browse = 1.;
vec4 meadow_contact(vec2 local) {
	return textureLod(meadow_marks,(local-meadow_origin)/vec2(128.,80.),0.);
}
