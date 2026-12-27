shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
void fragment(){
    ALBEDO=vec3(.025,.016,.028);
    ALPHA=.9*pow(1.-smoothstep(.01,.5,length(UV-.5)),1.7);
}
