shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, cull_disabled;
void vertex(){
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
    float d=length(UV-.5)*2.;
    ALBEDO=vec3(1.,.39,.078);
    ALPHA=pow(max(0.,1.-d),3.7)*.53;
}
