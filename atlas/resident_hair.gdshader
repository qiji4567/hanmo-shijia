shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform bool greying = false;
uniform bool knot = false;
void fragment(){
	vec2 uv=UV;
	float sweep=knot ? .12*sin(uv.y*8.0)+uv.y*.61 : .14*sin(uv.x*6.28)*sin(uv.y*2.9)+.05*sin(uv.y*4.1);
	float phase=uv.x+sweep;
	float ridge=cos(phase*6.28318*23.0);
	float strand=sin(phase*6.28318*191.0+2.7*sin(phase*164.0));
	float visible=1.0-smoothstep(.17,.68,fwidth(phase)*191.0);
	float fleck=smoothstep(.84,1.0,strand)*visible;
	vec3 base=greying ? vec3(.056,.044,.038) : vec3(.019,.013,.011);
	vec3 light_strand=greying ? vec3(.22,.205,.177) : vec3(.055,.037,.026);
	ALBEDO=mix(base,light_strand,clamp(.22+.16*ridge+fleck*(greying?.49:.21),0.0,1.0));
	float h=(ridge+.17*strand*visible)*(knot?.00014:.00045);
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL), v=cross(NORMAL,dx);
	float det=dot(dx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(h)*u+dFdy(h)*v)+NORMAL*.0000001);
	ROUGHNESS=.48+.13*(1.0-fleck);
	SPECULAR=.39;
	RIM=.17;
	RIM_TINT=.53;
}
