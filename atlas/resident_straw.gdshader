shader_type spatial;
render_mode cull_disabled, diffuse_burley;
void fragment(){
	float a=UV.x*6.28318;
	float radial=UV.y*35.+.105*sin(a*26.);
	float reed=(UV.x+UV.y*.032)*128.;
	float rings=sin(radial*6.28318);
	float stakes=sin(reed*6.28318);
	float detail=1.-smoothstep(.18,.65,max(fwidth(radial),fwidth(reed)));
	float plait=(rings*.62+stakes*.38*sign(cos(radial*3.14159)))*detail;
	float edge=smoothstep(.955,.982,UV.y);
	vec3 tint=mix(vec3(.238,.153,.071),vec3(.394,.278,.139),.51+.32*sin(a*8.+UV.y*8.));
	ALBEDO=tint*(.91+.21*plait)*(1.-edge*.19);
	ROUGHNESS=.81+.08*rings*detail;
	SPECULAR=.23;
}
