shader_type sky;
#include "res://atlas/ground_horizon.gdshaderinc"

uniform sampler2D panorama : filter_linear, repeat_enable;
uniform sampler2D moon_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D catalog_stars : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_pole = vec3(0.0,0.40,-0.9165);
uniform float sidereal = 0.0;
uniform float latitude = 0.6;
uniform float overcast : hint_range(0.0, 1.0) = 0.3;
uniform float storm_flash = 0.0;
uniform float bolt_azimuth = 0.0;
uniform mat3 observer_frame = mat3(1.0);
uniform float thin_air = 0.0;
uniform bool layered_clouds = false;

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}

void sky() {
	vec3 d = observer_frame * EYEDIR;
	float above = smoothstep(-.008,.055,d.y);
	float day = smoothstep(-.12,.13,sun_dir.y);
	float mist = exp(-max(d.y,0.)*5.);
	vec2 pano_uv = vec2(fract(atan(d.z,d.x)/TAU+.5),acos(clamp(d.y,-1.,1.))/PI);
	vec3 pano = texture(panorama,pano_uv).rgb;
	if (layered_clouds) {
		pano=mix(vec3(1.28,1.70,2.45),vec3(.39,.73,1.48),smoothstep(0.,.87,d.y));
	}
	float clouds = layered_clouds ? 0.0 : overcast*(1.0-thin_air);
	float cloud_mask = smoothstep(.4,1.15,min(pano.r,pano.g));
	vec3 night = mix(vec3(.014,.025,.055),vec3(.075,.099,.14),mist);
	vec3 atmosphere = horizon_radiance(d,pano,sun_dir,clouds);
	// Local sunset colour follows the ephemeris in the observer's sky frame.
	float twilight = (1.-smoothstep(.015,.27,abs(sun_dir.y+.025)))*(1.-.82*overcast);
	float toward = clamp(dot(d,sun_dir),0.,1.);
	float glow = pow(toward,8.)*.45 + pow(toward,64.)*.41;
	float horizon_band = exp(-abs(d.y-.045)*5.4);
	vec3 afterlight = mix(vec3(.89,.55,.32),vec3(1.,.81,.57),glow);
	atmosphere = mix(atmosphere,afterlight,twilight*horizon_band*(.28+.36*glow))+twilight*glow*.18;
	float orbit = thin_air * smoothstep(-.16,.24,d.y);
	atmosphere = mix(atmosphere,vec3(.012,.018,.032),orbit);
	float ceiling = smoothstep(.55,.98,clouds);
	atmosphere = mix(atmosphere,vec3(.46,.51,.55)*(.82+.22*cloud_mask)*(.16+.84*day),ceiling*.64);
	float storm = smoothstep(.78,.99,clouds);
	float storm_light = noise2(d.xz*6. + vec2(TIME*.021,0.)) * .11;
	atmosphere = mix(atmosphere,vec3(.18,.22,.27)*(day*.64+.20+storm_light),storm*.55);
	atmosphere += vec3(.56,.71,.94) * storm_flash * (.6 + cloud_mask*.5) * (1.0-thin_air);
	if (!AT_CUBEMAP_PASS && storm_flash*(1.0-thin_air)>.006 && d.y>.04 && d.y<.61) {
		float event_id = floor(TIME/13.5);
		float azimuth = atan(d.z,d.x) - bolt_azimuth;
		azimuth = atan(sin(azimuth),cos(azimuth));
		float bend = (noise2(vec2(d.y*50.0,event_id))-.5)*.095 + d.y*.19;
		float bolt = (1.0-smoothstep(.001,.006,abs(azimuth-bend)));
		atmosphere += vec3(.69,.82,1.0)*bolt*storm_flash*5.0*(1.0-thin_air)*smoothstep(.04,.14,d.y)*(1.0-smoothstep(.42,.61,d.y));
	}
	if (!AT_CUBEMAP_PASS && d.y > -.008) {
		float transmission = (1.0-.85*clouds*clouds)*(1.0-.61*cloud_mask*clouds);
		float starlight = max(1.-smoothstep(-.21,-.015,sun_dir.y),orbit)*transmission*above;
		if (starlight > .001) {
			// Rotate the field around the geographic pole with the simulated sidereal hour.
			float meridian = d.y*cos(latitude)+d.z*sin(latitude);
			float dec = asin(clamp(d.y*sin(latitude)-d.z*cos(latitude),-1.,1.));
			float ra = sidereal-atan(-d.x,meridian);
			vec2 uv = vec2(fract(ra/TAU+.5),dec/PI+.5);
			vec3 stars = texture(catalog_stars,uv).rgb;
			vec3 equator = vec3(cos(dec)*cos(ra),sin(dec),cos(dec)*sin(ra));
			float band = exp(-10.*abs(dot(equator,normalize(vec3(-.48,.46,.74)))));
			float dust = noise2(equator.xz*9.) * noise2(equator.xy*34.);
			atmosphere += (stars + vec3(.12,.13,.18)*band*dust) * starlight;
		}
		float sun_distance = length(d-sun_dir);
		float disc = 1.-smoothstep(.0043,.0059,sun_distance);
		float sun_glow = exp(-sun_distance*30.)*.50 + exp(-sun_distance*140.)*.35;
		atmosphere += vec3(1.,.88,.65)*(disc*2.1+sun_glow)*transmission*above;
		// Slightly enlarge the moon for legibility at the game's default resolution.
		const float moon_radius = .010;
		float moon_distance = length(d-moon_dir)/moon_radius;
		float limb_width = clamp(fwidth(moon_distance)*.55,.003,.13);
		if (moon_distance < 1.10) {
			vec3 right = normalize(cross(moon_dir,moon_pole));
			vec3 up = cross(right,moon_dir);
			vec2 pos = vec2(dot(d,right),dot(d,up))/moon_radius;
			float z = sqrt(max(0.,1.-dot(pos,pos)));
			vec3 normal = right*pos.x+up*pos.y-moon_dir*z;
			float incidence = dot(normal,sun_dir);
			float lit = smoothstep(-.014,.045,incidence)*(.73+.27*sqrt(max(0.,incidence)));
			// LROC cylindrical mosaic has zero longitude at the centre: the same
			// near-side hemisphere faces the observer throughout the phase cycle.
			vec2 lunar_uv = vec2(.5+atan(pos.x,max(.00001,z))/TAU,.5-asin(clamp(pos.y,-1.,1.))/PI);
			vec3 rock = texture(moon_albedo,lunar_uv).rgb*1.36;
			float mask = (1.-smoothstep(1.-limb_width,1.+limb_width,moon_distance))*transmission*above;
			atmosphere = mix(atmosphere,mix(night*1.18,rock,lit),mask*(1.-day*.62*(1.-orbit)));
		}
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = atmosphere;
#else
	COLOR = pow(max(atmosphere,vec3(0.)),vec3(2.2));
#endif
}
