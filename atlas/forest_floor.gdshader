shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment(){
	vec2 centered=(UV-.5)*2.;
	float density=clamp(1.-dot(centered,centered),0.,1.);
	ALBEDO=vec3(.08,.095,.056);
	ALPHA=.28*density*density;
}
