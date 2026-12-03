shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;

uniform sampler2D cloud_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_direction;
uniform vec3 moon_direction;
uniform float moon_phase = 1.0;
uniform float cloud_offset = 0.0;
uniform sampler2D weather_map : filter_linear, repeat_enable;
uniform bool weather_visible = false;
varying vec3 radial;
varying vec3 position_world;

void vertex() {
	radial = MODEL_NORMAL_MATRIX * NORMAL;
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2(UV.x + 0.5 - cloud_offset, clamp(UV.y, 0.0005, 0.9995));
	float cover = texture(cloud_map,uv,-0.22).r;
	vec3 n = normalize(radial);
	vec3 v = normalize(CAMERA_POSITION_WORLD - position_world);
	float solar = dot(n, sun_direction);
	float light = max(solar, 0.0);
	float dusk = smoothstep(-0.08, 0.14, solar);
	float limb = pow(1.0 - max(0.0, dot(n, v)), 2.2);
	vec3 tint = mix(vec3(0.99, 0.62, 0.38), vec3(0.93, 0.96, 1.0), smoothstep(-0.01, 0.40, solar));
	float moon = max(0.0,dot(n,moon_direction))*moon_phase;
	vec3 color = tint*(0.13*dusk+0.72*pow(light,0.72))*mix(0.67,0.98,cover);
	color += vec3(0.068,0.081,0.107)*(1.0-dusk)*(0.64+0.36*moon);
	color += vec3(0.022,0.067,0.138)*limb*dusk;
	float slant = length(CAMERA_POSITION_WORLD-position_world);
	float distance_fade = mix(0.38,1.0,smoothstep(0.078,0.58,slant));
	float opacity = smoothstep(0.18,0.90,cover)*mix(0.57,0.76,limb)*mix(0.41,1.0,dusk)*distance_fade;
	if (weather_visible) {
		vec3 data = texture(weather_map, vec2(UV.x + 0.5, uv.y)).rgb;
		float rain = smoothstep(0.05,0.75,data.r);
		float snow = smoothstep(0.10,0.80,data.g);
		float storm = smoothstep(0.49,0.91,data.b);
		vec3 overlay = mix(vec3(0.04,0.36,0.82),vec3(0.83,0.93,1.0),snow);
		overlay = mix(overlay,vec3(0.76,0.28,0.69),storm);
		float amount = max(storm,max(rain,snow));
		color = mix(color*.72,overlay,amount*.88);
		opacity = max(opacity*.54,amount*.72);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
	ALPHA = opacity;
}
