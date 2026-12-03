shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D weather_map : filter_linear, repeat_disable;
uniform float clock_hours;
uniform float opacity=0.48;
uniform float daylight=1.;
varying vec2 ground;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(31.17, 78.13))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){
	ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 air=ground*.16-vec2(.033,-.009)*clock_hours;
	vec2 warp=vec2(noise(air*.52),noise(air*.48+18.))-vec2(.5);
	vec2 uv=(ground+vec2(84.,48.)+warp*4.)/vec2(168.,96.);
	vec4 weather=texture(weather_map,uv);
	vec2 gust=mat2(vec2(.84,.54),vec2(-.54,.84))*(air+warp*1.55);
	float detail=noise(gust)*.54+noise(gust*2.13)*.30+noise(gust*5.2)*.16;
	float cover=smoothstep(.54,.90,weather.r*.47+detail*.75);
	vec2 r=abs(ground)/vec2(84.,48.);
	float radius=pow(pow(r.x,4.)+pow(r.y,4.),.25);
	float edge=1.-smoothstep(.72,.99,radius+warp.x*.09);
	ALBEDO=mix(vec3(.91,.94,.93),vec3(.34,.43,.48),weather.g*.68+(1.-detail)*.19);
	ALBEDO*=mix(.25,1.,daylight);
	ALPHA=opacity*edge*cover;
}
