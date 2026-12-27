shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://atlas/palm_shadow.gdshaderinc"

// The planed top has continuous fibres along the length of each board.
// A small contact term stays local to the worker's actual palm and linen.
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 support = vec4(0.,-2000.,0.,0.);
uniform vec2 build = vec2(1.);
uniform vec4 towel = vec4(0.,-2000.,0.,0.);
uniform vec4 cup_a = vec4(0.,-2000.,0.,0.);
uniform vec4 cup_b = vec4(0.,-2000.,0.,0.);
uniform vec4 cup_c = vec4(0.,-2000.,0.,0.);
varying vec3 wp;
varying vec3 local;
varying vec3 n;
varying float offset;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	local = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	n = NORMAL;
	offset = fract(dot(MODEL_MATRIX[3].xz,vec2(.972,.534)));
}
float contact(vec4 point, vec2 size, float edge) {
	float h = abs(point.y-wp.y);
	vec2 delta = wp.xz-point.xz;
	vec2 axis = vec2(cos(point.w),-sin(point.w));
	vec2 d = vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)));
	vec2 k = abs(d) - size + edge;
	float distance_to_pad = length(max(k,vec2(0.))) + min(max(k.x,k.y),0.) - edge;
	return (1. - smoothstep(-.014, .023, distance_to_pad)) * (1. - smoothstep(.002, .018, h));
}
float cup_shadow(vec4 centre) {
	float h=abs(centre.y-wp.y);
	if(h>.2)return 0.;
	vec2 x=vec2(cos(centre.w),-sin(centre.w));
	vec2 d=wp.xz-centre.xz;
	vec2 seat=vec2(dot(x,d),dot(vec2(-x.y,x.x),d))/build;
	float r=length(seat*vec2(1.,.55));
	float base=.46*(1.-smoothstep(.019,.037,r))*(1.-smoothstep(.0,.019,h));
	return base+.31*(1.-smoothstep(.022,.077+h*.24,r))*(1.-smoothstep(.0,.2,h));
}
void fragment() {
	float x=local.x;
	float y=(abs(n.y)>.5?local.z:local.y)+offset;
	float knot=length(vec2((x-.57+1.14*offset)*.66,y-offset-.032));
	float bend=.007*sin(x*5.7+3.1*offset)+.013*exp(-knot*28.)+.002*sin(x*15.3+6.*y);
	vec2 uv=vec2((y+bend)*.51,x*.34+offset);
	vec3 raw=texture(wood,uv).rgb;
	float fibre=dot(raw,vec3(.3,.55,.15));
	float swirls=(y+bend)*218.+2.8*sin(71.*(y+bend)+offset);
	float grain=.5+.5*sin(swirls);
	float fine=1.-smoothstep(.19,2.5,fwidth(swirls));
	float worn=smoothstep(.059,.085,abs(local.z))+.24*smoothstep(1.17,1.325,abs(x));
	float shade=.97-.18*exp(-knot*119.)+.09*(grain-.5)*fine+.09*worn;
	float blocked=.58*contact(towel,vec2(.097,.070)*build,.017);
	blocked+=cup_shadow(cup_a)+cup_shadow(cup_b)+cup_shadow(cup_c);
	if(abs(wp.y-support.y)<.008) {
		vec2 offset_xz=wp.xz-support.xz;
		vec2 axis=vec2(cos(support.w),-sin(support.w));
		vec2 finger=vec2(-dot(offset_xz,axis),dot(offset_xz,vec2(-axis.y,axis.x)))/build;
		blocked+=palm_contact(finger);
	}
	vec3 oak = vec3(.265,.138,.069)*clamp(.54+1.56*fibre,.53,1.22);
	ALBEDO=oak*shade*(1.-blocked);
	float relief=.0025*fibre+grain*.000075*fine-.00042*worn;
	vec3 p=dFdx(VERTEX),q=dFdy(VERTEX);
	vec3 u=cross(q,NORMAL),v=cross(NORMAL,p);
	float det=dot(p,u);
	NORMAL=normalize((abs(det)+.00000001)*NORMAL-sign(det)*(dFdx(relief)*u+dFdy(relief)*v));
	ROUGHNESS=.55+.15*fibre+.07*worn;
	SPECULAR=.265*(1.-blocked);
}
