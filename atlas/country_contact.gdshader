shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
void fragment(){
	float r=length(UV*2.0-1.0);
	ALBEDO=vec3(.048,.047,.029);
	ALPHA=(1.0-smoothstep(.05,.99,r))*.28;
}
