shader_type spatial;
render_mode cull_disabled;
varying vec3 tint;
void vertex() {
	float phase = INSTANCE_CUSTOM.r * 6.28318;
	VERTEX.y += abs(VERTEX.x) * sin(TIME * 36. + phase) * .85;
	VERTEX.x += .83 * sin(TIME*1.23+phase);
	VERTEX.y += .31 * sin(TIME*2.1 + phase);
	VERTEX.z += .59 * cos(TIME*.96+phase);
	tint = COLOR.rgb;
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = .73;
}
