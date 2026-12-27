shader_type spatial;
render_mode cull_disabled;
varying vec3 local;

void vertex() {
	local=VERTEX;
	// Keep the contact patch in the jaws and the resting edge fixed.
	float end_weight=smoothstep(.036,.085,abs(local.x))*smoothstep(.0,.02,local.y);
	VERTEX.z+=end_weight*(.011*sin(48.*local.x)+.002*sin(330.*local.y));
	VERTEX.y+=end_weight*.003*sin(246.*local.z+92.*local.x);
}

void fragment() {
	float across=local.y+.57*local.z+.003*sin(local.x*85.+16.*local.z);
	float fibre=sin(2041.*across+23.*local.x+.62*sin(130.*local.x));
	float seam=sin(356.*across+.82*cos(54.*local.x));
	float fade=1.-smoothstep(.0006,.0035,fwidth(across));
	vec3 color=COLOR.rgb*(.84+.09*seam+.094*fibre*fade);
	color=mix(color,vec3(.69,.43,.30),smoothstep(.82,1.,seam)*.27);
	ALBEDO=OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
	ROUGHNESS=.61-.065*seam;
	SPECULAR=.18;
}
