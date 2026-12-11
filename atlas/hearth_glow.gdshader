shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform bool flame = false;
varying float strength;
varying float phase;
void vertex() {
	strength = INSTANCE_CUSTOM.r;
	phase = INSTANCE_CUSTOM.g * 18.0;
}
void fragment() {
	if (strength < .012) { discard; }
	float flicker = .965 + .025 * sin(TIME * 4.7 + phase) + .01 * sin(TIME * 8.2 + phase);
	float shade = flame ? 1. : .61 + .39 * (1. - distance(UV, vec2(.43,.66)));
	ALBEDO = mix(vec3(.43,.15,.034), vec3(1.,.73,.32), shade) * strength * flicker;
	if (flame) { EMISSION = vec3(1.,.48,.10) * strength; }
}
