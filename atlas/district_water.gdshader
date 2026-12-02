shader_type spatial;
render_mode cull_disabled;
varying vec2 bank;
void vertex(){bank=VERTEX.xz;}
void fragment(){float r=sin(bank.x*.9+bank.y*.22+TIME*1.1)*sin(bank.y*.37-TIME*.85);
NORMAL=normalize(NORMAL+vec3(r*.07,0.,cos(bank.y*.77+TIME)*.045));
ALBEDO=mix(vec3(.06,.16,.14),vec3(.12,.25,.23),.5+.5*r);SPECULAR=.75;ROUGHNESS=.20;}
