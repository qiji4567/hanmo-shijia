shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform float opacity=.55;
uniform float lean=.15;
uniform bool snow=false;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	if(!snow) VERTEX.x+=VERTEX.y*lean;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float density=snow ? 1.-smoothstep(.08,1.,length(p)) : (1.-smoothstep(.05,1.,abs(p.x)))*(1.-smoothstep(.15,1.,abs(p.y)));
	ALBEDO=snow?vec3(.95,.96,.97):vec3(.72,.82,.85);
	ALPHA=density*opacity;
}
