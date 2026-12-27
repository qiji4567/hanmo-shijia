shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
void fragment(){
	vec2 p=UV*2.-1.;
	float r2=dot(p,p);
	float soft=max(1.-r2,0.);
	ALBEDO=vec3(.012,.009,.006);
	ALPHA=COLOR.a*soft*soft*soft;
}
