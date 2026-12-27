shader_type spatial;
render_mode cull_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 perch_move;
uniform vec3 hedge_move;
uniform vec2 wind;
uniform float moisture=0.;
uniform float frost=0.;
uniform bool foliage=false;
uniform vec3 canopy : source_color=vec3(.39,.53,.22);
varying vec3 rest;
varying vec3 axis;
void vertex(){
	rest=VERTEX;
	axis=abs(NORMAL);
	bool high=rest.x<-18.;
	float flex=high?smoothstep(1.57,2.12,rest.y):smoothstep(.03,.61,rest.y);
	VERTEX+=flex*(high?perch_move:hedge_move);
	if(foliage){
		float flick=sin(TIME*4.9+rest.x*7.6+rest.z*6.2);
		float free_end=UV.x*UV.x;
		VERTEX.xz+=wind*.0018*free_end*flick*(1.-.53*frost);
		VERTEX.y+=free_end*(.006*flick*min(length(wind)*.19,1.)-.015*frost);
	}
}
void fragment(){
	if(foliage){
		float midrib=1.-smoothstep(.01,.18,abs(UV.y));
		float veins=1.-smoothstep(.08,.31,abs(fract(UV.x*6.-abs(UV.y)*.68)-.5));
		vec3 tint=mix(COLOR.rgb,canopy,.52)*(.68+.28*UV.x+.10*veins+.17*midrib);
		ALBEDO=mix(tint,vec3(.68,.71,.72),frost*.56);
		EMISSION=ALBEDO*.073;
		ROUGHNESS=.80-.27*moisture;
	}else{
		vec3 local=rest-vec3(-20.35,2.28,63.75);
		vec2 horizontal=vec2(local.z+local.y*.60,local.x)*2.5;
		vec2 upright=vec2(mix(local.x,local.z,smoothstep(-.4,.4,axis.x-axis.z)),local.y)*2.3;
		vec3 a=texture(bark,horizontal).rgb;
		vec3 b=texture(bark,upright).rgb;
		ALBEDO=mix(a,b,smoothstep(.03,.33,-local.x))*vec3(.86,.75,.62)*(1.-.27*moisture);
		ALBEDO=mix(ALBEDO,vec3(.71,.72,.69),frost*.68*smoothstep(.6,.96,NORMAL.y));
		ROUGHNESS=.96-.21*moisture;
	}
	SPECULAR=.12;
}
