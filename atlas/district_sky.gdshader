shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D panorama : filter_linear, repeat_enable;
uniform float daylight=1.;
uniform float overcast=0.4;
varying vec3 direction;
void vertex(){direction=VERTEX;}
void fragment(){
vec3 d=normalize(direction);
vec2 uv=vec2(fract(atan(d.z,d.x)/6.2831853+.5),acos(clamp(d.y,-1.,1.))/3.14159265);
vec3 radiance=texture(panorama,uv).rgb;
vec3 compressed=1.-exp(-radiance*2.85);
vec3 atmosphere=mix(compressed,vec3(.57,.66,.70),.13+overcast*.22);
float ceiling=smoothstep(.55,.98,overcast);
atmosphere=mix(atmosphere,vec3(.46,.51,.55)*(.82+.22*dot(compressed,vec3(.3,.5,.2))),ceiling*.93);
float mist=exp(-max(d.y,0.)*5.5);
vec3 sky=mix(atmosphere,vec3(.66,.72,.73),mist*.69);
ALBEDO=mix(sky*vec3(.09,.13,.20),sky,daylight);
}
