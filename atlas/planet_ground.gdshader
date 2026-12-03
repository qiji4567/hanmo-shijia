shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D surface_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_direction;
uniform vec3 moon_direction;
uniform float moon_phase = 1.0;
uniform float cloud_offset = 0.0;
varying vec3 radial;
varying vec3 east;
varying vec3 position_world;

void vertex() {
	radial = MODEL_NORMAL_MATRIX * NORMAL;
	east = mat3(MODEL_MATRIX) * vec3(cos(TAU * UV.x), 0.0, -sin(TAU * UV.x));
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 satellite_color(vec2 uv) {
	vec2 size = vec2(textureSize(surface_map, 0));
	float footprint = max(length(dFdx(uv)*size), length(dFdy(uv)*size));
	vec3 sample_color = texture(surface_map, uv, -0.25).rgb;
	float resolve = 1.0-smoothstep(0.58,1.65,footprint);
	if (resolve>.001) {
		vec2 step = 0.82/size;
		vec3 neighbours = texture(surface_map,uv+vec2(step.x,0.0)).rgb
			+texture(surface_map,uv-vec2(step.x,0.0)).rgb
			+texture(surface_map,uv+vec2(0.0,step.y)).rgb
			+texture(surface_map,uv-vec2(0.0,step.y)).rgb;
		vec3 contrast = clamp(sample_color-neighbours*0.25,vec3(-0.09),vec3(0.10));
		sample_color = clamp(sample_color+contrast*resolve*0.63,vec3(0.0),vec3(1.0));
	}
	return OUTPUT_IS_SRGB ? pow(sample_color,vec3(2.2)) : sample_color;
}

void fragment() {
	// SphereMesh puts its seam at Greenwich; the satellite maps begin at 180 W.
	vec2 uv = vec2(UV.x + 0.5, clamp(UV.y, 0.0005, 0.9995));
	vec3 photo = satellite_color(uv);
	float elevation = texture(relief_map, uv).r * 20000.0 - 11000.0;
	float deep = smoothstep(0.0, 5700.0, -elevation);
	float ice_or_land = smoothstep(0.014, 0.10, min(photo.r, photo.g));
	float ocean = (1.0 - smoothstep(-160.0, 110.0, elevation)) * (1.0 - ice_or_land);

	vec3 n = normalize(radial);
	vec3 e = normalize(east);
	vec3 north = normalize(cross(n, e));
	vec3 v = normalize(CAMERA_POSITION_WORLD - position_world);
	float solar = dot(n, sun_direction);
	float cos_lat = max(0.16, sin(PI * uv.y));

	// One relief texel spans about 37 km N/S. Emphasize broad slopes, with
	// a smaller gain toward the poles where longitude samples converge.
	vec2 cell = 1.0 / vec2(textureSize(relief_map, 0));
	float rise_e = texture(relief_map, uv + vec2(cell.x, 0.0)).r - texture(relief_map, uv - vec2(cell.x, 0.0)).r;
	float rise_n = texture(relief_map, uv - vec2(0.0, cell.y)).r - texture(relief_map, uv + vec2(0.0, cell.y)).r;
	vec3 terrain_n = normalize(n - (1.0 - ocean) * (e * rise_e / cos_lat + north * rise_n) * 1.24);
	float incoming = max(0.0, dot(terrain_n, sun_direction));
	float daylight = smoothstep(-0.11, 0.23, solar);
	vec3 sea = mix(vec3(0.015,0.104,0.151),vec3(0.0045,0.025,0.067),deep);
	sea += photo * 0.53;
	vec3 color = mix(photo * 1.17, sea, ocean);
	float sun_height = max(solar, 0.12);
	vec2 shadow_shift = vec2(dot(e, sun_direction) / cos_lat, -dot(north, sun_direction) * 2.0) * (0.00028 / sun_height);
	vec2 shadow_uv = vec2(uv.x - cloud_offset + shadow_shift.x, clamp(uv.y + shadow_shift.y, 0.0005, 0.9995));
	float cloud_shadow = smoothstep(0.27,0.91,texture(cloud_map,shadow_uv).r) * 0.095;
	vec3 sunlight = mix(vec3(1.0, 0.64, 0.36), vec3(1.0, 0.985, 0.97), smoothstep(0.01, 0.44, solar));
	float lunar = pow(max(0.0,dot(terrain_n,moon_direction)),0.7)*moon_phase;
	vec3 night_light = vec3(0.091,0.102,0.118) + lunar*vec3(0.08,0.098,0.125);
	vec3 diffuse = mix(night_light,vec3(0.15,0.17,0.19),daylight);
	color *= diffuse + sunlight * pow(incoming,0.78) * (1.0-cloud_shadow)*0.86;
	float shaded_relief = clamp(rise_n*1.13-rise_e*0.68,-0.25,0.27);
	color *= 1.0+shaded_relief*(1.0-ocean);
	vec3 half_light = normalize(v + sun_direction + vec3(0.000001));
	float glint = pow(max(dot(n,half_light),0.0),172.0) + 0.065*pow(max(dot(n,half_light),0.0),31.0);
	color += sunlight*glint*ocean*daylight*(0.12+0.29*pow(1.0-max(dot(v,n),0.0),3.0));
	float limb = pow(1.0 - max(dot(n, v), 0.0), 3.8);
	color += vec3(0.042,0.144,0.32)*limb*smoothstep(-0.17,0.45,solar);
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(color, vec3(0.0)), vec3(1.0 / 2.2)) : color;
}
