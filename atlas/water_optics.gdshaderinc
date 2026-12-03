#include "res://atlas/ground_horizon.gdshaderinc"
uniform sampler2D water_sky : repeat_enable, filter_linear;
uniform vec3 water_sun = vec3(.3,.7,.3);
uniform vec3 water_moon = vec3(.1,-.9,.2);
uniform vec2 water_wind = vec2(2.,1.);
uniform float water_cloud = .2;
uniform float water_rain = 0.;

vec3 water_normal(vec2 p,float footprint,float drift,float amplitude,float time) {
	vec2 wind=normalize(water_wind+vec2(.017,.003));
	vec2 crosswind=vec2(-wind.y,wind.x);
	vec2 wp=vec2(dot(p,wind),dot(p,crosswind));
	float t=time*(.65+min(1.65,length(water_wind)*.09));
	// Broad changes of phase and amplitude break up long, parallel highlights.
	float envelope=.65+.23*sin(wp.x*.093+wp.y*.074)+.12*cos(wp.y*.21-wp.x*.13);
	wp+=vec2(1.37*sin(wp.y*.12+wp.x*.061),.91*cos(wp.x*.18-wp.y*.09));
	float wide=1.-smoothstep(.12,1.3,footprint);
	float fine=1.-smoothstep(.009,.105,footprint);
	vec2 slope=wind*.062*sin(wp.x*2.7+wp.y*.46-t*1.46+drift)*wide;
	slope+=normalize(wind*.58+crosswind*.82)*.046*sin(wp.x*3.2+wp.y*4.6+t*1.82+drift)*wide;
	slope+=wind*.054*sin(wp.x*19.+wp.y*3.-t*3.8+drift*1.6)*fine;
	slope+=crosswind*.035*sin(wp.y*27.+wp.x*5.-t*4.3+drift*2.3)*fine;
	float gale = smoothstep(6.,24.,length(water_wind));
	slope += wind*.12*sin(wp.x*.42+sin(wp.y*.13)-t*.92)*gale;
	return normalize(vec3(-slope.x*amplitude*envelope*(1.+gale),1.,-slope.y*amplitude*envelope*(1.+gale)));
}

float storm_foam(vec2 p,float footprint,float time) {
	float gale = smoothstep(9.,23.,length(water_wind))*smoothstep(.29,.8,water_rain);
	vec2 wind = normalize(water_wind+vec2(.017,.003));
	float crosswind = dot(p,vec2(-wind.y,wind.x));
	float swell = sin(dot(p,wind)*.66 + sin(crosswind*.38) - time*1.64);
	float patch = sin(crosswind*1.4+sin(dot(p,wind)*.92+time*.75));
	return gale*smoothstep(.83,.99,swell)*smoothstep(.22,.81,patch)*(1.-smoothstep(.3,2.,footprint));
}

vec3 sky_on_water(vec3 mirror,float fresnel) {
	float day=smoothstep(-.12,.13,water_sun.y);
	vec2 uv=vec2(atan(mirror.z,mirror.x)/TAU+.5,acos(clamp(mirror.y,.024,1.))/PI);
	vec3 clouds=texture(water_sky,uv).rgb;
	vec3 sky=horizon_radiance(mirror,clouds,water_sun,water_cloud);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	sky=pow(max(sky,vec3(0.)),vec3(2.2));
#endif
	float shine=pow(max(dot(mirror,water_sun),0.),210.)*smoothstep(-.01,.08,water_sun.y);
	float moonshine=pow(max(dot(mirror,water_moon),0.),450.)*smoothstep(.0,.09,water_moon.y)
		*(1.-day)*(.5-.5*dot(water_sun,water_moon));
	vec3 highlights=vec3(1.,.89,.66)*shine+vec3(.51,.61,.81)*moonshine*.65;
	return sky*fresnel+highlights*(1.-water_cloud*.78)*(.23+.55*fresnel);
}
