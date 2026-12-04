shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/water_optics.gdshaderinc"
#include "res://atlas/earth_curvature.gdshaderinc"
#include "res://atlas/terrain_lod.gdshaderinc"
#include "res://atlas/terrain_detail.gdshaderinc"
#include "res://atlas/terrain_relief.gdshaderinc"
uniform sampler2D world_biome : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_height_scan : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet;
uniform float snow;
uniform vec3 anchor_unit;
uniform vec2 detail_origin;
uniform vec3 east_axis;
uniform vec3 south_axis;
varying vec3 ground_pos;
varying vec4 habitat;
varying vec3 terrain_normal;

void vertex() {
	morph_terrain(VERTEX, UV2);
	ground_pos = VERTEX;
	habitat = COLOR;
	terrain_normal = NORMAL;
	curve_surface(VERTEX,NORMAL);
}

void fragment() {
	// Reconstruct the direction per pixel to avoid interpolating across the
	// longitude seam on tiles that straddle the date line or either pole.
	float distance_m = length(ground_pos.xz);
	float arc = distance_m / 6371008.8;
	vec3 dir = anchor_unit*cos(arc) + (east_axis*ground_pos.x + south_axis*ground_pos.z)*(sin(arc)/max(distance_m,.001));
	vec2 atlas_uv = vec2(.5 + atan(dir.x,dir.z)/TAU, .5 - atan(dir.y,length(dir.xz))/PI);
	vec2 dx_uv = dFdx(atlas_uv), dy_uv = dFdy(atlas_uv);
	dx_uv.x -= round(dx_uv.x);
	dy_uv.x -= round(dy_uv.x);
	vec3 satellite = textureGrad(world_biome,atlas_uv,dx_uv,dy_uv).rgb;
	if (OUTPUT_IS_SRGB) { satellite = pow(satellite, vec3(2.2)); }
	vec2 p = ground_pos.xz+detail_origin;
	vec2 eye_offset=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xz;
	vec2 eye_ground=INV_VIEW_MATRIX[3].xz+detail_origin;
	float footprint = max(length(dFdx(eye_offset)), length(dFdy(eye_offset)));
	vec3 aerial = satellite * 1.32;
	float close = 1.0 - smoothstep(1.0, 150.0, footprint);
	float water = 1.0 - smoothstep(0.08, 0.23, habitat.a);
	float ice = smoothstep(0.51, 0.93, habitat.a);
	if(footprint>30.) {
		// Blue Marble resolves many coastal bends between the elevation posts.
		// Use it in the shallow coastal band and blend back to the same physical
		// water mask used for landing, boating and walking at close range.
		float elevation=textureLod(land_height_map,vec2(atlas_uv.x,clamp(atlas_uv.y,.0005,.9995)),0.).r*20000.-11000.;
		float coastal=1.-smoothstep(130.,930.,abs(elevation));
		float photo_water=smoothstep(.002,.033,satellite.b-max(satellite.r,satellite.g));
		water=mix(water,photo_water,smoothstep(30.,210.,footprint)*coastal*.92*(1.-ice));
	}
	vec3 meadow = mix(vec3(0.20, 0.22, 0.107), vec3(0.048, 0.076, 0.035), habitat.r);
	vec3 earth = mix(meadow, vec3(0.48,0.32,0.16), habitat.g);
	earth = mix(earth, vec3(0.25,0.237,0.20), habitat.b * 0.83);
	vec3 grass = texture(grass_scan, p / 8.4).rgb;
	vec3 soil = texture(soil_scan, mat2(vec2(.86,.51),vec2(-.51,.86)) * p / 4.1).rgb;
	float grain = dot(mix(grass, soil, max(habitat.g,habitat.b)), vec3(.28,.52,.20));
	earth = mix(aerial, mix(earth, aerial, .32) * (.67 + .72 * grain), close);
	float ripple = sin(p.x*18. + p.y*7. + sin(p.y*.97)*2.6 + sin(p.x*.48-p.y*.13)*2.1);
	earth *= 1.0 + (ripple*.09 + .055*sin(p.x*.16+p.y*.065)) * habitat.g * close;
	float fine=1.-smoothstep(.008,.14,footprint);
	float grid=mix(.43,.079,habitat.g);
	float fleck=mix(texture(grass_scan,(eye_offset+mod(eye_ground,.29))/.29).g,
		texture(soil_height_scan,(eye_offset+mod(eye_ground,grid))/grid).r,max(habitat.g,habitat.b));
	float granules=terrain_granules(eye_offset+mod(eye_ground,8.),footprint);
	float sand=mineral_grain(eye_offset+mod(eye_ground,8.),footprint)*max(habitat.g,habitat.b);
	earth *= 1.+(fleck-.45)*fine*.32+granules*.27+vec3(.24,.29,.35)*sand;
	float detail=(grain*.039*close*smoothstep(.00025,.003,footprint)+fleck*.0028*fine+granules*.00064+sand*.00013)*(1.-water);
	NORMAL=terrain_bump(NORMAL,VERTEX,detail);
	earth *= 1.0 - wet * .22;
	vec2 mesh_slope=terrain_normal.xz/max(.28,terrain_normal.y);
	vec2 grade=hillshade_slope(mesh_slope,clamp(atlas_uv,vec2(-1.,.0005),vec2(2.,.9995)),p,
		max(habitat.b,smoothstep(.04,.23,length(mesh_slope))),footprint);
	NORMAL=aerial_land_normal(NORMAL,VIEW_MATRIX,grade,ground_pos.xz-tangent_origin,footprint);
	float fallen_snow=aerial_snow_cover(snow,ground_pos.y,footprint);
	vec3 pack=terrain_snow(eye_offset+mod(eye_ground,256.),footprint,max(ice,fallen_snow),
		(1.-water)*(1.-.85*smoothstep(.34,1.15,length(grade))));
	float distant_snow=smoothstep(.15,4.,footprint);
	earth=mix(mix(earth,snow_reflectance(pack.z),pack.x),
		coat_and_shade(earth,satellite,grade,pack.x,footprint),distant_snow);
	if(pack.x>.001 && footprint<2.2){
		vec3 snow_normal=normalize((VIEW_MATRIX*vec4(terrain_normal,0.)).xyz);
		NORMAL=normalize(mix(NORMAL,terrain_bump(snow_normal,VERTEX,pack.y),pack.x));
	}
	vec3 surface = earth;
	if (water > .001) {
		vec3 n = water_normal(p, footprint, 1.6, 1.0, TIME);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n,0.0)).xyz, water));
		vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.0)).xyz);
		float fresnel = .034 + .89 * pow(1.0 - clamp(dot(n,eye),0.0,1.0), 4.0);
		surface = mix(earth, vec3(.015,.056,.085) * (1.0-fresnel), water);
		surface = mix(surface,vec3(.52,.67,.69),water*storm_foam(p,footprint,TIME)*.68);
		EMISSION = water * sky_on_water(reflect(-eye,n),fresnel);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(surface,vec3(0.)),vec3(.55)) * .90 : surface;
	ROUGHNESS = mix(mix(.93-.12*wet,.90,pack.x), .17+.19*water_rain, water);
	SPECULAR = mix(.13,.36,water);
}
