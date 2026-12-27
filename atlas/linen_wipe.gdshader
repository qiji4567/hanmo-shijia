shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://atlas/palm_shadow.gdshaderinc"
uniform sampler2D flax:source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment(){
	vec2 p=UV2;
	vec2 woven=p*vec2(1150.,934.);
	vec2 thread=sin(woven*TAU);
	vec2 lod=1.-smoothstep(vec2(.18),vec2(.75),fwidth(woven));
	vec3 sample_yarn=texture(flax,UV*2.1).rgb;
	float tone=dot(sample_yarn,vec3(.30,.55,.15));
	float relief=dot(thread,lod)*.04;
	vec2 weave=vec2(.103,.078)-abs(p);
	float border=min(weave.x,weave.y);
	float trim=1.-smoothstep(.00065,.0018,abs(border-.006));
	float seam=1.-smoothstep(.0005,.00125,abs(border-.0028));
	float stitch=.58+.37*cos(1140.*(p.x+p.y));
	float water=smoothstep(.023,.074,length(p+vec2(.017,-.021)))+.24*sin(p.x*53.+tone);
	float contact=palm_contact(p);
	vec3 fibre=vec3(.516,.463,.355)*(.67+tone*.76+relief);
	fibre=mix(fibre,vec3(.145,.197,.172),trim*.59);
	fibre+=vec3(.084,.080,.067)*seam*stitch;
	ALBEDO=fibre*(.88+.093*water)*(1.-contact);
	AO=1.-contact*.53;
	ROUGHNESS=.74+.065*tone+.09*water;
	SPECULAR=.21*(1.-contact);
	float h=relief*.00048+tone*.00034+seam*stitch*.00022-trim*.00017;
	vec3 a=dFdx(VERTEX), b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL), v=cross(NORMAL,a);
	float det=dot(a,u);
	NORMAL=normalize((abs(det)+.00000001)*NORMAL-sign(det)*(dFdx(h)*u+dFdy(h)*v));
}
