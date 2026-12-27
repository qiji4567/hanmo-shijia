shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	vec2 p=UV*2.-1.;
	// Farther from the support point the contact broadens into penumbra.
	float edge=1.-smoothstep(.12,1.,dot(p,p));
	float core=1.-smoothstep(.18,.68,dot(p,p));
	ALBEDO=vec3(.014,.009,.006);
	ALPHA=COLOR.a*edge*(.48+.52*core);
}
