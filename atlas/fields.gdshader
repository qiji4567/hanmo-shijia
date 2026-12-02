shader_type spatial;
render_mode cull_disabled;
void fragment(){
	float furrows=sin(UV.x*88.0)*.055+sin(UV.x*44.0)*.035;
	float path=smoothstep(.39,.5,abs(UV.y-.5));
	ALBEDO=mix(COLOR.rgb*(1.0+furrows),COLOR.rgb*.79,path);
	ROUGHNESS=.92;
}
