shader_type spatial;
render_mode cull_disabled;
uniform float straw=0.;
void vertex(){
	// Bend the free ends down even when the animal raises or tilts its head.
	float u=UV.y;
	vec3 g=vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y);
	VERTEX-=normalize(g)*(.043*u*u);
}
void fragment(){
	vec3 tint=mix(vec3(.62,.79,.205),vec3(.86,.68,.29),straw);
	if(!OUTPUT_IS_SRGB)tint=pow(tint,vec3(2.2));
	float vein=1.-smoothstep(.01,.14,abs(UV.x-.5));
	vec3 fresh=tint*COLOR.rgb*(.95+.27*UV.y+.26*vein);
	ALBEDO=mix(fresh,vec3(.84,.85,.42),.29*smoothstep(.63,.96,UV.y));
	BACKLIGHT=ALBEDO*.46;
	ROUGHNESS=.81;
	if(!FRONT_FACING)NORMAL=-NORMAL;
}
