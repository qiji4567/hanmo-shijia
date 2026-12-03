shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_map : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float layer_base = 1400.;
uniform float layer_top = 4300.;
uniform float cloud_cover : hint_range(0.,1.) = .5;
uniform float precipitation : hint_range(0.,1.) = .0;
uniform float lightning = 0.;
uniform vec3 sun_direction = vec3(.3,.7,.3);
uniform vec3 moon_direction = vec3(.0,-1.,.0);
uniform vec2 weather_origin;
uniform vec2 weather_drift;
uniform vec2 tangent_origin;

const float EARTH_RADIUS = 6371008.8;
const float MAX_REACH = 2600000.;
const int MAX_SAMPLES = 12;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

// Work from the local tangent plane. This form keeps the near root accurate
// when the other intersection is on the far side of the Earth.
vec2 shell_crossings(vec3 camera,vec3 ray,float altitude) {
	float b=dot(camera,ray)+EARTH_RADIUS*ray.y;
	float c=dot(camera,camera)+2.*EARTH_RADIUS*(camera.y-altitude)-altitude*altitude;
	float disc=b*b-c;
	if(disc<=0.) {
		return vec2(MAX_REACH,-1.);
	}
	float root=-b-(b>=0. ? 1. : -1.)*sqrt(disc);
	float second=c/root;
	return vec2(min(root,second),max(root,second));
}

float shell_altitude(vec3 relative_position) {
	float distance_squared=2.*EARTH_RADIUS*relative_position.y+dot(relative_position,relative_position);
	return distance_squared/(sqrt(EARTH_RADIUS*EARTH_RADIUS+distance_squared)+EARTH_RADIUS);
}

float cloud_noise(vec2 p,float mip) {
	float grain=textureLod(noise_map,p,mip).r;
	if(grain>.001 && grain<.999) {
		return grain;
	}
	// NoiseTexture2D creates the texture in the background after scene entry.
	vec2 cycle=p*TAU;
	return .5+.24*sin(cycle.x*7.+sin(cycle.y*5.))*cos(cycle.y*4.-cycle.x*2.);
}

vec3 condensate(vec2 point,float altitude,float thickness,float coverage,float mip) {
	float height_fraction=clamp((altitude-layer_base)/thickness,0.,1.);
	float fronts=cloud_noise(point/710000.,max(0.,mip-3.1));
	vec2 billow=point+vec2(.71,-.47)*(altitude-layer_base);
	float body=cloud_noise(billow/58000.+vec2(.23,.59),max(0.,mip-1.3));
	vec2 wisps=(billow+vec2(-point.y,point.x)*.27)/7600.+vec2(-.00019,.00023)*(altitude-layer_base);
	float froth=cloud_noise(wisps,mip);
	float form=fronts*.64+body*.25+froth*.11;
	float cutoff=mix(.79,.36,coverage);
	float top=mix(.42,1.06,smoothstep(.21,.77,body*.57+fronts*.43+.12*precipitation));
	float bottom=mix(.055,.01,precipitation)+.07*(1.-fronts);
	float slab=smoothstep(bottom,bottom+.19,height_fraction)*(1.-smoothstep(top-.22,top,height_fraction));
	float density=smoothstep(cutoff-.046,cutoff+.11,form)*slab;
	density*=mix(.51,1.,smoothstep(.23,.76,froth));
	return vec3(density,top,froth);
}

void fragment() {
	if(cloud_cover<=.012 || layer_top<=layer_base+1.) {
		discard;
	}
	float depth=texture(scene_depth,SCREEN_UV).r;
	vec2 ndc=SCREEN_UV*2.-1.;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 view=INV_PROJECTION_MATRIX*vec4(ndc,depth*2.-1.,1.);
#else
	vec4 view=INV_PROJECTION_MATRIX*vec4(ndc,depth,1.);
#endif
	vec3 direction=normalize((INV_VIEW_MATRIX*vec4(view.xyz,0.)).xyz);
	vec3 local_camera=INV_VIEW_MATRIX[3].xyz;
	vec3 camera=local_camera-vec3(tangent_origin.x,0.,tangent_origin.y);
	float visible_distance=depth>0. ? min(MAX_REACH,length(view.xyz)/max(abs(view.w),1e-9)) : MAX_REACH;
	vec2 upper=shell_crossings(camera,direction,layer_top);
	float start=max(0.,upper.x);
	float end=min(upper.y,visible_distance);
	if(end<=start) {
		discard;
	}
	vec2 lower=shell_crossings(camera,direction,layer_base);
	if(lower.y>lower.x) {
		if(lower.x<=start) {
			start=max(start,lower.y);
		} else {
			end=min(end,lower.x);
		}
	}
	if(end<=start) {
		discard;
	}
	float section=end-start;
	float thickness=layer_top-layer_base;
	float coverage=clamp(cloud_cover+.10*precipitation,0.,1.);
	float focus_steps=.79*smoothstep(8700.,68000.,section);
	float dither=fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	float phase=mix(.5,mix(.17,.83,dither),smoothstep(13000.,68000.,section));
	float daylight=smoothstep(-.15,.13,sun_direction.y);
	float moonlight=clamp(moon_direction.y*(1.-dot(sun_direction,moon_direction)),0.,1.);
	vec3 base_color=mix(vec3(.025,.039,.067)+moonlight*.036,vec3(.16,.24,.33),daylight);
	base_color*=1.-.44*precipitation;
	vec3 rim_color=mix(vec3(.105,.15,.22)+moonlight*.071,vec3(.88,.90,.92),daylight);
	vec3 sunset=mix(vec3(.64,.73,.89),vec3(1.,.72,.45),smoothstep(-.11,.07,sun_direction.y));
	rim_color=mix(rim_color,rim_color*sunset,(1.-smoothstep(.07,.36,abs(sun_direction.y)))*daylight*.68);
	float glow=pow(max(0.,dot(direction,sun_direction)),13.)*.20*daylight;
	float remaining=1.;
	vec3 integrated=vec3(0.);
	for(int i=0;i<MAX_SAMPLES;i++) {
		if(remaining<.013) {
			break;
		}
		float low=float(i)/float(MAX_SAMPLES);
		float high=float(i+1)/float(MAX_SAMPLES);
		float entry=section*mix(low,low*low,focus_steps);
		float exit=section*mix(high,high*high,focus_steps);
		float stride=exit-entry;
		float distance=start+entry+phase*stride;
		vec3 step_delta=direction*distance;
		vec2 plane=weather_origin+local_camera.xz+step_delta.xz-weather_drift;
		float altitude=shell_altitude(camera+step_delta);
		float fraction=clamp((altitude-layer_base)/thickness,0.,1.);
		float mip=log2(max(1.,max(distance*.000092,stride/125.)));
		vec3 profile=condensate(plane,altitude,thickness,coverage,mip);
		float density=profile.x;
		if(density>.004) {
			float alpha=1.-exp(-density*stride*mix(.00114,.00205,precipitation));
			float top_lit=smoothstep(.15,.91,fraction/max(.42,profile.y));
			vec2 sunward=plane+sun_direction.xz*2600.;
			float shading=cloud_noise(sunward/58000.+vec2(.23,.59),max(0.,mip-1.3));
			float nearby=1.-smoothstep(2700.,18500.,distance);
			float wisp_light=(smoothstep(.29,.71,profile.z)-.5)*nearby;
			float bright=clamp(.14+.57*top_lit+.17*(1.-density)+glow-.26*shading+wisp_light*.26,0.,1.);
			vec3 sample_color=mix(base_color,rim_color,bright);
			sample_color*=1.+wisp_light*.24;
			sample_color+=vec3(.56,.69,.94)*lightning*(.40+.60*(1.-density));
			integrated+=remaining*alpha*sample_color;
			remaining*=1.-alpha;
		}
	}
	float opacity=1.-remaining;
	if(opacity<.004) {
		discard;
	}
	vec3 cloud_color=integrated/opacity;
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(cloud_color,vec3(0.)),vec3(.455)) : cloud_color;
	ALPHA=opacity*(1.-smoothstep(1650000.,MAX_REACH,start));
}
